import Foundation

struct LocalApp: Identifiable, Equatable, Sendable {
  let path, bundleID, version, build: String
  let receipt: Bool
  var fileID: UInt64? = nil
  var modified: Date? = nil
  var id: String { path }
  var name: String { URL(fileURLWithPath: path).deletingPathExtension().lastPathComponent }
  var directory: String { URL(fileURLWithPath: path).deletingLastPathComponent().path }
  var filename: String { URL(fileURLWithPath: path).lastPathComponent }
  var protectedApp: Bool { receipt || bundleID.hasPrefix("com.apple.") }
  static let roots = [
    "/Applications",
    FileManager.default.homeDirectoryForCurrentUser.appendingPathComponent("Applications").path,
  ]

  static func read(_ url: URL) -> LocalApp? {
    guard url.pathExtension.lowercased() == "app",
      url.resolvingSymlinksInPath().path == url.path,
      let values = try? url.resourceValues(forKeys: [.isDirectoryKey, .isSymbolicLinkKey]),
      values.isDirectory == true, values.isSymbolicLink == false,
      let data = try? Data(contentsOf: url.appendingPathComponent("Contents/Info.plist")),
      let plist = try? PropertyListSerialization.propertyList(from: data, format: nil)
        as? [String: Any]
    else { return nil }
    let attrs = try? FileManager.default.attributesOfItem(atPath: url.path)
    return LocalApp(
      path: url.path, bundleID: plist["CFBundleIdentifier"] as? String ?? "",
      version: plist["CFBundleShortVersionString"] as? String ?? "",
      build: plist["CFBundleVersion"] as? String ?? "",
      receipt: FileManager.default.fileExists(
        atPath: url.appendingPathComponent("Contents/_MASReceipt/receipt").path),
      fileID: attrs?[.systemFileNumber] as? UInt64, modified: attrs?[.modificationDate] as? Date)
  }
  static func scan() -> [LocalApp] {
    var apps = [LocalApp]()
    for root in roots {
      guard
        let files = FileManager.default.enumerator(
          at: URL(fileURLWithPath: root), includingPropertiesForKeys: [.isSymbolicLinkKey],
          options: [.skipsHiddenFiles, .skipsPackageDescendants])
      else { continue }
      while let url = files.nextObject() as? URL {
        guard url.pathExtension.lowercased() == "app" else { continue }
        files.skipDescendants()
        if let app = read(url) { apps.append(app) }
      }
    }
    return apps.sorted { $0.name.localizedStandardCompare($1.name) == .orderedAscending }
  }
}

struct CatalogApp: Identifiable, Equatable, Sendable {
  let id, name, version, summary, filename: String
  let identifiers: Set<String>
  let homepage: URL?
  let helpers: Bool
  let checksum: String
  var target: String { "homebrew/cask/" + id }
  var destination: String { "/Applications/" + filename }

  init?(_ row: [String: Any]) {
    guard let token = row["token"] as? String, Brew.validToken(token),
      row["tap"] as? String == "homebrew/cask",
      row["disabled"] as? Bool != true, row["deprecated"] as? Bool != true,
      let release = row["version"] as? String,
      let artifacts = row["artifacts"] as? [[String: Any]]
    else { return nil }
    let allowed: Set<String> = [
      "app", "target", "binary", "command_wrapper", "manpage", "zap", "uninstall",
      "bash_completion", "zsh_completion", "fish_completion",
    ]
    let apps = artifacts.filter { $0["app"] != nil }
    guard apps.count == 1, let path = apps.first?["target"] as? String,
      path.hasPrefix("/Applications/"), path.hasSuffix(".app"),
      path == "/Applications/" + URL(fileURLWithPath: path).lastPathComponent,
      artifacts.allSatisfy({ Set($0.keys).isSubset(of: allowed) })
    else { return nil }
    id = token
    version = release
    filename = URL(fileURLWithPath: path).lastPathComponent
    name = (row["name"] as? [String])?.first ?? token
    summary = row["desc"] as? String ?? ""
    checksum = row["sha256"] as? String ?? ""
    let site = URL(string: row["homepage"] as? String ?? "")
    homepage = site?.scheme == "https" ? site : nil
    helpers = artifacts.contains {
      !$0.keys.allSatisfy(["app", "target", "zap", "uninstall"].contains)
    }
    var ids = Set<String>()
    for artifact in artifacts {
      for rule in artifact["uninstall"] as? [[String: Any]] ?? [] {
        if let value = rule["quit"] as? String { ids.insert(value) }
        if let values = rule["quit"] as? [String] { ids.formUnion(values) }
      }
    }
    identifiers = ids
  }
  func matches(_ app: LocalApp) -> Bool {
    !app.protectedApp && !app.bundleID.isEmpty && identifiers.contains(app.bundleID)
      && app.filename == filename && LocalApp.roots.contains(app.directory)
  }
  func related(_ app: LocalApp) -> Bool {
    app.filename.caseInsensitiveCompare(filename) == .orderedSame
      || identifiers.contains(app.bundleID)
  }
}

struct Discovery: Sendable {
  var local = [LocalApp]()
  var catalog = [CatalogApp]()
  var managed = Set<String>()
  var checked: Date?
  var issue: String?
  var matches: [String: [CatalogApp]] = [:]
  var outside: [LocalApp] { local.filter { !managed.contains($0.path) } }
  func candidate(for app: LocalApp) -> CatalogApp? {
    guard !managed.contains(app.path), let choices = matches[app.path], choices.count == 1,
      let first = choices.first, first.matches(app)
    else { return nil }
    guard local.filter(first.related).count == 1 else { return nil }
    return first
  }
  mutating func index() {
    matches = [:]
    for app in outside where !app.protectedApp {
      matches[app.path] = catalog.filter { $0.related(app) }
    }
    checked = Date()
  }
  static func decode(_ data: Data) throws -> [CatalogApp] {
    guard let rows = try JSONSerialization.jsonObject(with: data) as? [[String: Any]] else {
      throw Brew.Failure(message: "Unexpected Homebrew catalog format.")
    }
    let apps = rows.compactMap(CatalogApp.init)
    guard !apps.isEmpty else {
      throw Brew.Failure(message: "The Homebrew catalog has no compatible apps.")
    }
    return apps.sorted { $0.name.localizedStandardCompare($1.name) == .orderedAscending }
  }
  static func fetch() async throws -> [CatalogApp] {
    let url = URL(string: "https://formulae.brew.sh/api/cask.json")!
    let session = URLSession(configuration: .ephemeral)
    defer { session.finishTasksAndInvalidate() }
    let (data, response) = try await session.data(for: URLRequest(url: url, timeoutInterval: 35))
    guard (response as? HTTPURLResponse)?.statusCode == 200, response.url?.host == url.host,
      data.count < 64 * 1024 * 1024
    else { throw Brew.Failure(message: "Could not load the official Homebrew catalog.") }
    return try decode(data)
  }
  static func load(previous: [CatalogApp], refresh: Bool) async throws -> Discovery {
    var result = Discovery()
    let rows = try await Brew.rows(.installed)
    result.managed = Set(
      rows.flatMap { row in
        (row["artifacts"] as? [[String: Any]] ?? []).compactMap {
          $0["app"] == nil ? nil : $0["target"] as? String
        }
      })
    result.local = LocalApp.scan()
    result.catalog = previous
    if previous.isEmpty || refresh {
      do { result.catalog = try await fetch() } catch {
        result.issue =
          (previous.isEmpty ? "Catalog unavailable. " : "Using the last catalog. ")
          + error.localizedDescription
      }
    }
    result.index()
    return result
  }
}

struct Installation: Sendable {
  let app: CatalogApp
  let existing: LocalApp?
  var preview = ""
  var directory: String { existing?.directory ?? "/Applications" }
  var valid: Bool { Brew.validToken(app.id) && (existing.map(app.matches) ?? true) }
  func checkDestination() throws {
    guard valid else { throw Brew.Failure(message: "This app is not eligible for adoption.") }
    if let existing {
      guard LocalApp.read(URL(fileURLWithPath: existing.path)) == existing,
        LocalApp.scan().filter(app.related).count == 1
      else {
        throw Brew.Failure(message: "The local app changed. Scan again before adopting.")
      }
    } else if FileManager.default.fileExists(atPath: app.destination)
      || LocalApp.scan().contains(where: app.related)
    {
      throw Brew.Failure(
        message: "A related app is already present. Review it in Outside Homebrew.")
    }
  }
  func preflight() async throws -> String {
    try checkDestination()
    let rows = try await Brew.rows(.inspect(app.id))
    guard rows.count == 1, let row = rows.first, row["installed"] is NSNull,
      let current = CatalogApp(row), current.id == app.id, current.filename == app.filename,
      current.version == app.version, current.helpers == app.helpers,
      current.checksum == app.checksum, existing.map(current.matches) ?? true
    else {
      throw Brew.Failure(
        message:
          "Homebrew could not confirm the catalog entry or it is already installed. Refresh Discover and check your taps."
      )
    }
    let output = try await Brew.run(.install(self, dryRun: true))
    guard output.contains("Would install"), !output.contains("[Output truncated]") else {
      throw Brew.Failure(message: "Homebrew did not confirm the installation plan.\n" + output)
    }
    return output
  }
}

extension Library {
  func discover(refresh: Bool = false) {
    guard idle else { return }
    if refresh { discoveryMessage = "" }
    busy = "Scanning applications…"
    Task {
      do {
        discovery = try await Discovery.load(previous: discovery.catalog, refresh: refresh)
      } catch {
        discovery.issue = "Could not check installed casks. " + error.localizedDescription
        discovery.checked = Date()
        discovery.local = []
        discovery.catalog = []
      }
      busy = ""
      if live { schedule.reschedule() }
    }
  }

  func prepare(_ app: CatalogApp, existing: LocalApp? = nil) {
    guard idle else { return }
    discoveryMessage = ""
    problem = ""
    busy = "Checking " + app.name + "…"
    Task {
      var plan = Installation(app: app, existing: existing)
      do {
        plan.preview = try await plan.preflight()
        command = Command(operation: .install(plan, dryRun: false))
      } catch {
        appendLog("Could not prepare " + app.target + "\n" + error.localizedDescription)
        problem = "Could not verify " + app.name + ". See Activity for details."
      }
      busy = ""
      if live { schedule.reschedule() }
    }
  }
}
