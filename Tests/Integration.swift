import Foundation

@main struct Integration {
  @MainActor static func main() async throws {
    let fm = FileManager.default
    let root = URL(fileURLWithPath: CommandLine.arguments[1]).resolvingSymlinksInPath()
    let apps = root.appendingPathComponent("Applications")
    // Fail closed before any subprocess is launched.
    precondition(
      Brew.path == root.appendingPathComponent("brew").path
        && Brew.path != "/opt/homebrew/bin/brew", Brew.path + " " + root.path)
    precondition(LocalApp.roots == [apps.path])
    func file(_ name: String) -> URL { root.appendingPathComponent(name) }
    func put(_ name: String, _ value: String = "") throws {
      try Data(value.utf8).write(to: file(name))
    }
    func get(_ name: String) -> String {
      (try? String(contentsOf: file(name), encoding: .utf8)) ?? ""
    }
    func exists(_ name: String) -> Bool { fm.fileExists(atPath: file(name).path) }
    func remove(_ name: String) throws { try fm.removeItem(at: file(name)) }
    try put(".fixture")
    let raw = """
      {"token":"sample-app","name":["Sample"],"version":"2","installed":null,"tap":"homebrew/cask","sha256":"sample","artifacts":[{"app":["Sample.app"],"target":"\(apps.path)/Sample.app"},{"uninstall":[{"quit":"local.sample"}]}]}
      """
    try put("catalog", "{\"casks\":[\(raw)]}")
    let catalog = try Discovery.decode(Data("[\(raw)]".utf8))
    let sample = catalog[0]
    let m = Library()
    func wait() async throws {
      for _ in 0..<500 where !m.busy.isEmpty { try await Task.sleep(for: .milliseconds(20)) }
      precondition(m.busy.isEmpty, "Timed out")
    }
    func confirm() async throws {
      guard let action = m.command else { fatalError("Expected review. " + m.log) }
      m.command = nil
      m.perform(action)
      try await wait()
    }
    m.perform()
    try await wait()
    precondition(m.inv.checked != nil && m.inv.casks.isEmpty)
    m.prepare(sample)
    try await wait()
    precondition(m.command?.text.contains("--adopt") == false)
    m.command = nil
    precondition(!exists("managed"))
    m.prepare(sample)
    try await wait()
    try put("changed")
    try await confirm()
    precondition(!exists("managed") && m.log.contains("Installation plan changed"))
    try remove("changed")
    try put("fail")
    m.prepare(sample)
    try await wait()
    try await confirm()
    precondition(!m.problem.isEmpty && m.log.contains("Installer refused") && !exists("managed"))
    try remove("fail")
    try put("unconfirmed")
    m.prepare(sample)
    try await wait()
    try await confirm()
    precondition(!m.problem.isEmpty && m.discoveryMessage.isEmpty)
    try remove("unconfirmed")
    m.prepare(sample)
    try await wait()
    try await confirm()
    precondition(m.problem.isEmpty && m.inv.casks.count == 1 && !m.discoveryMessage.isEmpty)
    print(
      "PASS empty inventory, cancel, changed preview, installer failure, missing receipt, install")
    m.perform(Command(operation: .pin(m.inv.casks[0])))
    try await wait()
    precondition(!m.inv.casks.isEmpty, m.log)
    precondition(m.inv.casks[0].pinned && m.ready.isEmpty)
    m.perform(Command(operation: .pin(m.inv.casks[0])))
    try await wait()
    precondition(!m.inv.casks.isEmpty, m.log)
    precondition(!m.inv.casks[0].pinned && m.ready.count == 1)
    m.page = .updates
    m.query = "not present"
    precondition(m.visible.isEmpty)
    m.query = "SAMPLE"
    precondition(m.visible.count == 1)
    try put("offline")
    m.perform()
    try await wait()
    precondition(m.inv.checked == nil && m.ready.isEmpty && !m.problem.isEmpty)
    try remove("offline")
    try put("malformed")
    m.perform()
    try await wait()
    precondition(m.inv.checked == nil && !m.problem.isEmpty)
    try remove("malformed")
    m.perform()
    try await wait()
    m.stage(m.ready)
    try await confirm()
    precondition(m.jobs.first?.state == .done && m.inv.casks[0].installed == "2" && m.ready.isEmpty)
    m.perform(Command(operation: .update))
    try await wait()
    precondition(exists("updated"))
    print("PASS pin, unpin, filtering, offline and malformed data recovery, upgrade, update")
    m.diagnose()
    try await wait()
    precondition(
      m.health?.reclaimable == "5MB" && m.health?.reports.filter(\.attention).count == 3
        && m.health?.taps.count == 1 && m.health?.taps.first?.name == "example/tap"
        && !exists("cleaned"))
    m.perform(Command(operation: .cleanup))
    try await wait()
    precondition(exists("cleaned"))
    let dumped = try await Brew.run(.bundleDump)
    precondition(dumped.contains("cask \"sample-app\"") && !dumped.contains("Warning:"))
    m.perform(Command(operation: .reinstall(m.inv.casks[0])))
    try await wait()
    precondition(exists("reinstalled") && m.inv.casks.count == 1)
    m.perform(Command(operation: .uninstall(m.inv.casks[0], zap: true)))
    try await wait()
    precondition(exists("zapped") && m.inv.casks.isEmpty && m.discovery.checked == nil)
    let contents = "Applications/Sample.app/Contents"
    try fm.createDirectory(at: file(contents), withIntermediateDirectories: true)
    func writeApp(_ build: String) throws {
      try PropertyListSerialization.data(
        fromPropertyList: ["CFBundleIdentifier": "local.sample", "CFBundleVersion": build],
        format: .xml, options: 0
      ).write(to: file(contents + "/Info.plist"))
    }
    try writeApp("10")
    let d = try await Discovery.load(previous: catalog, refresh: false)
    precondition(!d.outside.isEmpty, "Missing sample app")
    let offline = try await Discovery.load(previous: [], refresh: true)
    precondition(offline.issue != nil && offline.catalog.isEmpty && offline.outside.count == 1)
    let fallback = try await Discovery.load(previous: catalog, refresh: true)
    precondition(
      fallback.issue != nil && fallback.catalog == catalog && fallback.outside.count == 1)
    m.discovery = fallback
    try put("malformed")
    m.discover()
    try await wait()
    precondition(m.discovery.issue != nil && m.discovery.catalog == catalog)
    try remove("malformed")
    let local = d.outside[0]
    precondition(d.candidate(for: local) == sample)
    m.prepare(sample)
    try await wait()
    precondition(m.command == nil && !exists("managed"))
    m.prepare(sample, existing: local)
    try await wait()
    precondition(m.command?.text.contains("--adopt") == true)
    try writeApp("11")
    try await confirm()
    precondition(!exists("managed") && !m.problem.isEmpty)
    let updated = LocalApp.scan()[0]
    m.prepare(sample, existing: updated)
    try await wait()
    try await confirm()
    precondition(m.problem.isEmpty && LocalApp.scan()[0] == updated)
    let after = try await Discovery.load(previous: catalog, refresh: false)
    precondition(after.outside.isEmpty && m.inv.casks.count == 1)
    precondition(!get("calls").contains("--force") && !get("calls").contains("--overwrite"))
    try put("flood")
    let output = try await Brew.run(.config)
    precondition(output.contains("[Output truncated]") && output.utf8.count < 263000)
    try remove("flood")
    try put("hang")
    let start = Date()
    let task = Task { try await Brew.run(.config) }
    try await Task.sleep(for: .milliseconds(100))
    task.cancel()
    let cancelled: Bool
    do {
      _ = try await task.value
      cancelled = false
    } catch is CancellationError {
      cancelled = true
    } catch {
      cancelled = true
    }
    precondition(cancelled && Date().timeIntervalSince(start) < 5)
    try remove("hang")
    print("PASS offline catalog, cached fallback, concurrent large output, truncation and cancellation")
    print(
      "PASS diagnostics, confirmed cleanup, duplicate prevention, changed bundle rejection, adoption and rescan"
    )
  }
}
