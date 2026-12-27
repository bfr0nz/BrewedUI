import Foundation

enum BrewCommand: Sendable {
  case config, standard, outdated, installed, update
  case upgrade([Cask])
  case inspect(String)
  case install(Installation, dryRun: Bool)
  case uninstall(Cask, zap: Bool)
  case reinstall(Cask)
  case pin(Cask)
  case doctor, missing, unused, preview, cache, cleanup, taps, bundleDump

  var arguments: [String] {
    switch self {
    case .inspect(let token): ["info", "--cask", "--json=v2", "homebrew/cask/" + token]
    case .install(let plan, let dryRun):
      ["install", "--cask", "--yes"] + (dryRun ? ["--dry-run"] : [])
        + (plan.existing == nil ? [] : ["--adopt"]) + [
          "--appdir=" + plan.directory, plan.app.target,
        ]
    case .uninstall(let c, let zap):
      ["uninstall", "--cask"] + (zap ? ["--zap"] : []) + [c.target]
    case .reinstall(let c):
      ["reinstall", "--cask", "--yes", c.target]
    case .pin(let c): [c.pinned ? "unpin" : "pin", "--cask", c.target]
    case .cache: ["--cache"]
    case .doctor: ["doctor"]
    case .missing: ["missing"]
    case .unused: ["autoremove", "--dry-run"]
    case .preview: ["cleanup", "--dry-run"]
    case .cleanup: ["cleanup"]
    case .taps: ["tap-info", "--json=v1", "--installed"]
    case .bundleDump: ["bundle", "dump", "--cask", "--file=-"]
    case .config: ["config"]
    case .standard: ["outdated", "--cask", "--json=v2"]
    case .outdated: ["outdated", "--cask", "--greedy", "--json=v2"]
    case .installed: ["info", "--installed", "--cask", "--json=v2"]
    case .update: ["update"]
    case .upgrade(let targets):
      ["upgrade", "--cask", "--yes"] + (targets.contains(where: \.needsGreedy) ? ["--greedy"] : [])
        + targets.map(\.target)
    }
  }
  var readOnlyTimeout: Duration? {
    switch self {
    case .standard, .outdated: .seconds(180)
    case .config, .installed, .inspect, .doctor, .missing, .unused, .preview, .cache, .taps,
      .bundleDump:
      .seconds(60)
    case .update, .upgrade, .install, .uninstall, .reinstall, .pin, .cleanup: nil
    }
  }
  func validate() throws {
    if case .inspect(let token) = self, !Brew.validToken(token) {
      throw Brew.Failure(message: "Invalid cask token.")
    }
    if case .install(let plan, let dryRun) = self {
      guard plan.valid, dryRun || !plan.preview.isEmpty else {
        throw Brew.Failure(message: "Missing installation preview.")
      }
      try plan.checkDestination()
    }
    if case .uninstall(let c, _) = self, !c.valid {
      throw Brew.Failure(message: "Invalid uninstall target.")
    }
    if case .reinstall(let c) = self, (!c.valid || c.disabled) {
      throw Brew.Failure(message: "Invalid reinstall target.")
    }
    if case .pin(let c) = self, !c.valid { throw Brew.Failure(message: "Invalid pin target.") }
    if case .upgrade(let targets) = self {
      guard !targets.isEmpty,
        targets.allSatisfy({ $0.valid && $0.outdated && !$0.pinned && !$0.disabled })
      else {
        throw Brew.Failure(message: "Invalid upgrade selection. Refresh the cask list.")
      }
    }
  }
}

extension Brew {
  #if TEST_FIXTURE
    static let path = URL(fileURLWithPath: CommandLine.arguments[1])
      .resolvingSymlinksInPath().appendingPathComponent("brew").path
    private static func allowedExecutable(_ resolved: URL) -> Bool { resolved.path == path }
  #else
    static let path = "/opt/homebrew/bin/brew"
    private static func allowedExecutable(_ resolved: URL) -> Bool {
      resolved.path.hasPrefix("/opt/homebrew/")
    }
  #endif
  static func validToken(_ token: String) -> Bool {
    guard let first = token.utf8.first, first != 45, first != 46, token.utf8.count <= 255 else {
      return false
    }
    return token.utf8.allSatisfy {
      (97...122).contains($0) || (48...57).contains($0) || "-_.+@".utf8.contains($0)
    }
  }

  static var environment: [String: String] {
    var env = [
      "HOMEBREW_NO_ANALYTICS": "1",
      "PATH": "/usr/bin:/bin:/usr/sbin:/sbin:/opt/homebrew/bin",
      "HOME": FileManager.default.homeDirectoryForCurrentUser.path,
      "USER": NSUserName(), "LOGNAME": NSUserName(),
      "LANG": "en_US.UTF-8", "HOMEBREW_NO_AUTO_UPDATE": "1",
      "HOMEBREW_NO_COLOR": "1", "GIT_TERMINAL_PROMPT": "0",
    ]
    if let xdg = ProcessInfo.processInfo.environment["XDG_CONFIG_HOME"], xdg.hasPrefix("/"),
      URL(fileURLWithPath: xdg).standardizedFileURL.path == xdg
    {
      env["XDG_CONFIG_HOME"] = xdg
    }
    return env
  }

  // Continue draining both streams even when the retained output hits the limit.
  private static func drain(_ handle: FileHandle, limit: Int) async -> (String, Bool) {
    await withCheckedContinuation { continuation in
      DispatchQueue.global(qos: .utility).async {
        var data = Data()
        var truncated = false
        while true {
          guard let part = try? handle.read(upToCount: 65536), !part.isEmpty else { break }
          let space = limit - data.count
          if part.count > space { truncated = true }
          data.append(part.prefix(space))
        }
        continuation.resume(returning: (String(decoding: data, as: UTF8.self), truncated))
      }
    }
  }

  static func hasIncompleteResults(_ details: String) -> Bool {
    details.split(separator: "\n").contains { line in
      let lower = line.lowercased()
      return lower.contains("error:") || lower.contains("using cached")
        || lower.contains("failed to") || lower.contains("untrusted")
        || lower.contains("falling back") || lower.contains("download failed")
    }
  }

  static func run(_ command: BrewCommand) async throws -> String {
    try command.validate()
    let executable = URL(fileURLWithPath: path)
    let resolved = executable.resolvingSymlinksInPath()
    let parentDir = resolved.deletingLastPathComponent()
    guard allowedExecutable(resolved),
      FileManager.default.isExecutableFile(atPath: resolved.path),
      let attributes = try? FileManager.default.attributesOfItem(atPath: resolved.path),
      attributes[.type] as? FileAttributeType == .typeRegular,
      let bits = attributes[.posixPermissions] as? Int, bits & 0o002 == 0,
      let dirAttrs = try? FileManager.default.attributesOfItem(atPath: parentDir.path),
      let dirBits = dirAttrs[.posixPermissions] as? Int, dirBits & 0o002 == 0
    else {
      throw Failure(
        message: "Check the Apple Silicon Homebrew installation and file permissions at " + path)
    }
    let p = Process()
    let output = Pipe()
    let errors = Pipe()
    let args = command.arguments
    let json = args.contains("--json=v2") || args.contains("--json=v1")
    p.executableURL = resolved
    p.arguments = args
    var env = environment
    let preferences = policy()
    if preferences.noAuto { env["HOMEBREW_NO_UPGRADE_AUTO_UPDATES_CASKS"] = "1" }
    if preferences.noQuit { env["HOMEBREW_NO_UPGRADE_QUIT_CASKS"] = "1" }
    switch command {
    case .install, .reinstall:
      env["HOMEBREW_NO_INSTALL_UPGRADE"] = "1"
      env["HOMEBREW_NO_INSTALL_CLEANUP"] = "1"
    case .cleanup, .preview, .uninstall: env["HOMEBREW_NO_AUTOREMOVE"] = "1"
    default: break
    }
    if case .upgrade = command { env["HOMEBREW_NO_INSTALL_CLEANUP"] = "1" }
    if case .standard = command {
      env["HOMEBREW_FORCE_API_AUTO_UPDATE"] = "1"
    }
    p.environment = env
    p.currentDirectoryURL = FileManager.default.homeDirectoryForCurrentUser
    p.standardInput = FileHandle.nullDevice
    p.standardOutput = output
    p.standardError = errors
    // Register for termination before launch. A child may close both pipes before it exits.
    let (exit, completion) = AsyncStream<Int32>.makeStream(bufferingPolicy: .bufferingNewest(1))
    p.terminationHandler = { task in
      completion.yield(task.terminationStatus)
      completion.finish()
    }
    let box = ProcessBox(p)
    try p.run()
    let watchdog: Task<Void, Never>? = command.readOnlyTimeout.map { limit in
      Task {
        do { try await Task.sleep(for: limit) } catch { return }
        box.timeout()
      }
    }
    defer { watchdog?.cancel() }
    let ((result, overflow), (details, errOverflow), status) = await withTaskCancellationHandler {
      async let stdout = drain(output.fileHandleForReading, limit: json ? 32 * 1024 * 1024 : 131072)
      async let stderr = drain(errors.fileHandleForReading, limit: 131072)
      let out = await stdout
      let err = await stderr
      var iterator = exit.makeAsyncIterator()
      let code = await iterator.next()
      return (out, err, code)
    } onCancel: {
      box.terminate()
    }
    if box.didTimeout {
      throw Failure(message: "brew \(args.joined(separator: " ")) timed out.")
    }
    if Task.isCancelled {
      throw CancellationError()
    }
    guard let status else { throw Failure(message: "Homebrew ended without an exit status.") }
    let notice = overflow || errOverflow ? "\n[Output truncated]" : ""
    guard status == 0 else {
      throw Failure(
        message:
          "brew \(args.joined(separator:" ")) exited with \(status)\n\(json ? "" : result)\n\(details)\(notice)"
      )
    }
    if json && (errOverflow || hasIncompleteResults(details)) {
      throw Failure(message: "Homebrew could not verify all results.\n" + details)
    }
    if json && overflow { throw Failure(message: "Homebrew inventory exceeded 32 MiB.") }
    if case .bundleDump = command {
      guard !overflow else { throw Failure(message: "Brewfile output exceeded the size limit.") }
      return result
    }
    return json ? result : result + details + notice
  }
}

private final class ProcessBox: @unchecked Sendable {
  private let lock = NSLock()
  private let process: Process
  private var timedOut = false

  init(_ process: Process) {
    self.process = process
  }

  var didTimeout: Bool {
    lock.lock()
    defer { lock.unlock() }
    return timedOut
  }

  func timeout() {
    lock.lock()
    timedOut = true
    let running = process.isRunning
    lock.unlock()
    if running { process.terminate() }
  }

  func terminate() {
    lock.lock()
    let running = process.isRunning
    lock.unlock()
    if running { process.terminate() }
  }
}
