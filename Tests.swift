import Foundation

@main struct Checks {
  static func main() async throws {
    func mock(
      _ id: String, auto: Bool = false, pinned: Bool = false, outdated: Bool = true,
      version: String = "2"
    ) -> Cask {
      Cask(
        id: id, name: id, installed: "1", latest: version, path: "", automatic: auto,
        pinned: pinned, outdated: outdated)
    }
    try discoveryChecks()
    let list = [
      mock("regular"), mock("self-updating", auto: true), mock("pinned", pinned: true),
      mock("current", outdated: false), mock("rolling", version: "latest"),
    ]
    let standard = list.filter { $0.isEligible(greedy: false) }
    let greedy = list.filter { $0.isEligible(greedy: true) }
    let mixed = list.filter { $0.isEligible(greedy: $0.id == "rolling") }
    precondition(
      BrewCommand.upgrade(standard).arguments == ["upgrade", "--cask", "--yes", "regular"])
    precondition(
      BrewCommand.upgrade(greedy).arguments == [
        "upgrade", "--cask", "--yes", "--greedy", "regular", "self-updating", "rolling",
      ])
    precondition(
      BrewCommand.upgrade(mixed).arguments == [
        "upgrade", "--cask", "--yes", "--greedy", "regular", "rolling",
      ])
    precondition(
      BrewCommand.upgrade([list[1]]).arguments == [
        "upgrade", "--cask", "--yes", "--greedy", "self-updating",
      ])
    for rejected in [[Cask](), [list[2]], [list[3]]] {
      precondition((try? BrewCommand.upgrade(rejected).validate()) == nil)
    }
    try BrewCommand.upgrade(greedy).validate()
    precondition(
      Brew.environment.keys.filter { $0 != "XDG_CONFIG_HOME" }.sorted() == [
        "GIT_TERMINAL_PROMPT", "HOME", "HOMEBREW_NO_ANALYTICS", "HOMEBREW_NO_AUTO_UPDATE",
        "HOMEBREW_NO_COLOR", "LANG",
        "LOGNAME", "PATH", "USER",
      ])
    precondition(Brew.environment["HOMEBREW_NO_ANALYTICS"] == "1")
    precondition(Brew.hasIncompleteResults("Warning: Download failed. Using cached API metadata."))
    precondition(Brew.hasIncompleteResults("Warning: Untrusted tap"))
    precondition(!Brew.hasIncompleteResults("==> Downloading Homebrew API data"))
    var native = list[1]
    native.standardUpdate = true
    precondition(native.isEligible(greedy: false))
    precondition(!BrewCommand.upgrade([native]).arguments.contains("--greedy"))
    native.disabled = true
    precondition(!native.isEligible(greedy: true))
    precondition((try? BrewCommand.upgrade([native]).validate()) == nil)
    var policy = BrewPolicy()
    policy.read(
      "export HOMEBREW_UPGRADE_GREEDY=on\nexport HOMEBREW_UPGRADE_GREEDY_CASKS='discord chatgpt'",
      source: "shell", shell: true)
    precondition(policy.global && policy.list == ["discord", "chatgpt"])
    policy.read(
      "HOMEBREW_UPGRADE_GREEDY=off\nHOMEBREW_NO_UPGRADE_AUTO_UPDATES_CASKS=1\nHOMEBREW_NO_UPGRADE_QUIT_CASKS=true",
      source: "brew.env", shell: false)
    precondition(!policy.global && policy.noAuto && policy.noQuit && policy.source == "brew.env")
    let note = Report.doctor(
      "Warning: The following casks have the same name as core casks:\n  foredotstudio/tap/vitals\n\nTheir taps are in use."
    )
    precondition(note.advisory && note.summary?.contains("foredotstudio/tap/vitals") == true)
    precondition(!Report.doctor("Error: Could not run brew doctor").advisory)
    precondition(BrewCommand.standard.arguments == ["outdated", "--cask", "--json=v2"])
    precondition(BrewCommand.outdated.arguments == ["outdated", "--cask", "--greedy", "--json=v2"])
    precondition(BrewCommand.preview.arguments == ["cleanup", "--dry-run"])
    precondition(BrewCommand.unused.arguments == ["autoremove", "--dry-run"])
    var tapped = mock("regular")
    tapped.qualified = "example/tap/regular"
    precondition(BrewCommand.pin(tapped).arguments == ["pin", "--cask", "example/tap/regular"])
    precondition(BrewCommand.upgrade([tapped]).arguments.last == tapped.target)
    precondition(BrewCommand.pin(list[2]).arguments.first == "unpin")
    try BrewCommand.pin(tapped).validate()
    let model = Library()
    model.inv.casks = list
    model.inv.checked = Date()
    model.overrides = ["regular": .greedy, "self-updating": .greedy, "rolling": .greedy]
    model.mode = .latest
    model.overrides = [:]
    precondition(model.ready.map(\.id) == ["regular", "rolling"])
    model.mode = .selfUpdating
    precondition(model.ready.map(\.id) == ["regular", "self-updating"])
    model.mode = .standard
    model.inv.forcedList = ["self-updating"]
    precondition(model.greedy(list[1]))
    model.inv.forcedList = []
    model.mode = .greedy
    model.page = .installed
    model.filter = .updates
    precondition(model.visible.map(\.id) == ["regular", "self-updating", "pinned", "rolling"])
    model.filter = .held
    precondition(model.visible.map(\.id) == ["pinned"])
    model.filter = .selfUpdating
    precondition(model.visible.map(\.id) == ["self-updating"])
    model.filter = .thirdParty
    precondition(model.visible.isEmpty)
    model.filter = .all
    model.inspecting = "regular"
    precondition(model.inspectedCask?.id == "regular")
    model.inspecting = nil
    precondition(BrewCommand.config.readOnlyTimeout != nil)
    precondition(BrewCommand.outdated.readOnlyTimeout != nil)
    precondition(BrewCommand.taps.readOnlyTimeout != nil)
    precondition(BrewCommand.bundleDump.readOnlyTimeout != nil)
    precondition(BrewCommand.update.readOnlyTimeout == nil)
    precondition(BrewCommand.cleanup.readOnlyTimeout == nil)
    precondition(BrewCommand.uninstall(tapped, zap: false).readOnlyTimeout == nil)
    precondition(BrewCommand.reinstall(tapped).readOnlyTimeout == nil)
    precondition(
      BrewCommand.uninstall(tapped, zap: false).arguments == [
        "uninstall", "--cask", "example/tap/regular",
      ])
    precondition(
      BrewCommand.uninstall(tapped, zap: true).arguments == [
        "uninstall", "--cask", "--zap", "example/tap/regular",
      ])
    precondition(
      BrewCommand.reinstall(tapped).arguments == [
        "reinstall", "--cask", "--yes", "example/tap/regular",
      ])
    precondition(BrewCommand.taps.arguments == ["tap-info", "--json=v1", "--installed"])
    precondition(BrewCommand.bundleDump.arguments == ["bundle", "dump", "--cask", "--file=-"])
    try BrewCommand.uninstall(tapped, zap: true).validate()
    try BrewCommand.reinstall(tapped).validate()
    precondition((try? BrewCommand.reinstall(native).validate()) == nil)
    let tapData = Data(
      """
      [{"name":"example/tap","official":false,"trusted":false,"remote":"https://github.com/example/tap","cask_tokens":["example/tap/a"],"formula_names":[]},
       {"name":"bad/tap","official":false,"trusted":false,"remote":"http://insecure.example/tap","cask_tokens":[],"formula_names":["f"]}]
      """.utf8)
    let decodedTaps = try InstalledTap.decode(tapData)
    precondition(decodedTaps.count == 2)
    precondition(decodedTaps[0].name == "bad/tap" && decodedTaps[0].remote == nil && decodedTaps[0].formulaCount == 1)
    precondition(decodedTaps[1].name == "example/tap" && decodedTaps[1].remote?.host == "github.com" && decodedTaps[1].caskCount == 1)
    model.selected = ["regular", "pinned", "current"]
    precondition(model.selectedReady.map(\.id) == ["regular"])
    model.hold(list[0], skip: true)
    precondition(!model.eligible(list[0]) && model.eligible(mock("regular", version: "3")))
    let end = Date().addingTimeInterval(3600)
    model.hold(list[0], until: end)
    precondition(!model.eligible(list[0]) && model.holds.status(list[0], now: end) == nil)
    model.hold(list[0])
    model.stage(model.ready)
    let queued = model.command!
    precondition(queued.steps.count == 3)
    model.command = nil
    precondition(model.jobs.isEmpty)
    await model.execute(
      queued,
      run: { step in
        if step.arguments.last == "self-updating" { throw Brew.Failure(message: "test failure") }
        return "simulated"
      })
    precondition(model.jobs.map(\.state) == [.done, .failed, .done])
    model.busy = ""  // The inventory refresh normally clears this after execution.
    model.retry(model.jobs[1])
    precondition(model.command?.targets.map(\.id) == ["self-updating"])
    let retry = model.command!
    model.command = nil
    await model.execute(retry, run: { _ in "simulated retry" })
    precondition(model.jobs.map(\.state) == [.done, .done, .done])
    await model.execute(
      Command(operation: .upgrade([list[0]])),
      run: { _ in "Warning: Not upgrading regular, no newer app version was detected" })
    precondition(model.jobs.first?.state == .skipped)
    let report = Health(preview: "This operation would free approximately 2MB of disk space.")
    precondition(report.canClean && report.reclaimable == "2MB")
    model.health = report
    await model.execute(
      Command(operation: .cleanup),
      run: { step in
        precondition(step.arguments == ["cleanup", "--dry-run"])
        return "updated list"
      })
    precondition(model.log.contains("Cleanup preview changed"))
    let liveHealth = await Health.scan()
    print(
      liveHealth.version, liveHealth.platform, liveHealth.cache, liveHealth.reclaimable,
      liveHealth.reports.map { $0.id })
    let suite = "BrewedTests." + UUID().uuidString
    let defaults = UserDefaults(suiteName: suite)!
    defer { defaults.removePersistentDomain(forName: suite) }
    let schedule = Schedule(defaults: defaults)
    precondition(
      schedule.frequency == .sixHours && schedule.onLaunch && schedule.alerts && schedule.count)
    let now = Date()
    precondition(
      Frequency.allCases.map { $0.next(after: now)?.timeIntervalSince(now) } == [
        nil, 3600, 21600, 86400, 604800,
      ])
    precondition(Schedule.newUpdates(greedy, prior: Schedule.versions(greedy)).isEmpty)
    precondition(
      Schedule.newUpdates(
        greedy, prior: ["regular": "1", "self-updating": "2", "rolling": "latest"]
      ).map(\.id) == ["regular"])
    schedule.frequency = .manual
    schedule.alerts = false
    precondition(Schedule(defaults: defaults).frequency == .manual)
    let library = Library(live: true, schedule: schedule)
    for _ in 0..<300 where !library.busy.isEmpty {
      try await Task.sleep(for: .milliseconds(100))
    }
    precondition(schedule.next == nil && library.inv.checked == nil && library.problem.isEmpty)
    library.command = Command(operation: .update)
    schedule.frequency = .hourly
    schedule.completed(at: now.addingTimeInterval(-3601))
    schedule.reschedule()
    library.perform()
    precondition(library.busy.isEmpty && schedule.next! < Date())
    library.command = nil
    for _ in 0..<100 where library.busy.isEmpty && library.inv.checked == nil {
      try await Task.sleep(for: .milliseconds(10))
    }
    precondition(!library.busy.isEmpty || library.inv.checked != nil)
    library.perform()
    library.perform()
    for _ in 0..<300 where !library.busy.isEmpty {
      try await Task.sleep(for: .milliseconds(100))
    }
    precondition(schedule.next! > Date())
    let inv = library.inv
    precondition(inv.checked != nil && library.problem.isEmpty, library.log)
    precondition(library.log.components(separatedBy: "eligible upgrades").count == 2)
    print(
      "Passed. Read", inv.casks.count, "casks,", inv.casks.filter(\.outdated).count,
      "outdated. Greedy:", inv.global, inv.source, inv.greedy, inv.version)
  }
}

extension Checks {
  @MainActor static func discoveryChecks() throws {
    let row: [String: Any] = [
      "token": "demo-app", "name": ["Demo"], "version": "2.0", "tap": "homebrew/cask",
      "caveats": "Open Demo once to grant permissions.\n",
      "depends_on": ["macos": [">=": ["14"]], "formula": ["ffmpeg"]],
      "artifacts": [
        ["uninstall": [["quit": "org.example.demo"]]],
        ["zap": [["trash": ["~/Library/Preferences/org.example.demo.plist"]]]],
        ["app": ["Demo.app"], "target": "/Applications/Demo.app"],
      ],
    ]
    let c = try Discovery.decode(JSONSerialization.data(withJSONObject: [row]))[0]
    precondition(c.caveats == "Open Demo once to grant permissions.")
    precondition(c.dependsOn?.summary == "Requires macOS 14+ · Formulae: ffmpeg")
    let payload = try JSONDecoder().decode(
      CaskPayload.self, from: JSONSerialization.data(withJSONObject: row))
    precondition(
      (payload.artifacts ?? []).flatMap(\.zapPaths) == [
        "~/Library/Preferences/org.example.demo.plist",
      ])
    let app = LocalApp(
      path: "/Applications/Demo.app", bundleID: "org.example.demo", version: "2", build: "42",
      receipt: false)
    let store = LocalApp(
      path: app.path, bundleID: app.bundleID, version: "2", build: "42", receipt: true)
    let unrelated = LocalApp(
      path: app.path, bundleID: "org.example.another", version: "2", build: "42", receipt: false)
    let nested = LocalApp(
      path: "/Applications/Tools/Demo.app", bundleID: app.bundleID, version: "2", build: "42",
      receipt: false)
    var d = Discovery(local: [app], catalog: [c])
    d.index()
    precondition(d.candidate(for: app) == c)
    precondition(!c.matches(store) && !c.matches(unrelated) && !c.matches(nested))
    d.managed.insert(app.path)
    precondition(d.outside.isEmpty && d.candidate(for: app) == nil)
    d.managed = []
    d.catalog.append(c)
    d.index()
    precondition(d.candidate(for: app) == nil)
    func decodeCatalog(_ dict: [String: Any]) -> CatalogApp? {
      let data = try! JSONSerialization.data(withJSONObject: dict)
      let payload = try! JSONDecoder().decode(CaskPayload.self, from: data)
      return CatalogApp(payload)
    }
    var invalid = row
    invalid["homepage"] = "https://"
    precondition(decodeCatalog(invalid)?.homepage == nil)
    invalid = row
    invalid["tap"] = "other/tap"
    precondition(decodeCatalog(invalid) == nil)
    invalid = row
    invalid["disabled"] = true
    precondition(decodeCatalog(invalid) == nil)
    invalid = row
    invalid["artifacts"] = [["pkg": ["Demo.pkg"]]]
    precondition(decodeCatalog(invalid) == nil)
    let userApps = FileManager.default.homeDirectoryForCurrentUser
      .appendingPathComponent("Applications/Demo.app").path
    precondition(Brew.validAppPath("/Applications/Demo.app"))
    precondition(Brew.validAppPath(userApps))
    precondition(!Brew.validAppPath("/Applications/../tmp/Demo.app"))
    precondition(!Brew.validAppPath("/tmp/Demo.app"))
    precondition(!Brew.validAppPath("/Applications/Demo.pkg"))
    let adoption = Installation(app: c, existing: app)
    let install = Installation(app: c, existing: nil)
    let dry = BrewCommand.install(adoption, dryRun: true).arguments
    precondition(
      dry == [
        "install", "--cask", "--yes", "--dry-run", "--adopt", "--appdir=/Applications",
        "homebrew/cask/demo-app",
      ])
    let live = BrewCommand.install(install, dryRun: false)
    precondition(!live.arguments.contains("--adopt") && !live.arguments.contains("--force"))
    precondition((try? live.validate()) == nil)
    precondition((try? adoption.checkDestination()) == nil)
    let model = Library()
    model.command = Command(operation: .install(adoption, dryRun: false))
    model.command = nil
    precondition(model.busy.isEmpty && model.log.isEmpty)
  }
}
