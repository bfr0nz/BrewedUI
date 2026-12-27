import Foundation

struct CaskDependsOn: Decodable, Equatable, Sendable {
  let macos: String?
  let formulae: [String]
  let casks: [String]

  var summary: String? {
    var parts = [String]()
    if let macos { parts.append("macOS " + macos) }
    if !formulae.isEmpty { parts.append("Formulae: " + formulae.joined(separator: ", ")) }
    if !casks.isEmpty { parts.append("Casks: " + casks.joined(separator: ", ")) }
    return parts.isEmpty ? nil : "Requires " + parts.joined(separator: " · ")
  }

  private enum CodingKeys: String, CodingKey {
    case macos, formula, cask
  }

  init(macos: String? = nil, formulae: [String] = [], casks: [String] = []) {
    self.macos = macos
    self.formulae = formulae
    self.casks = casks
  }

  init(from decoder: Decoder) throws {
    let c = try decoder.container(keyedBy: CodingKeys.self)
    if let req = try? c.decode([String: [String]].self, forKey: .macos),
      let (op, versions) = req.first, let ver = versions.first
    {
      macos = op == ">=" ? ver + "+" : "\(op) \(ver)"
    } else {
      macos = nil
    }
    formulae = (try? c.decode([String].self, forKey: .formula)) ?? []
    casks = (try? c.decode([String].self, forKey: .cask)) ?? []
  }
}

struct Cask: Identifiable {
  let id, name, installed, latest, path: String
  let automatic, pinned, outdated: Bool
  var standardUpdate: Bool? = nil
  var disabled = false
  var deprecated = false
  var qualified: String? = nil
  var homepage: URL? = nil
  var desc = ""
  var tap = "homebrew/cask"
  var installedDate: Date? = nil
  var caveats: String? = nil
  var dependsOn: CaskDependsOn? = nil
  var zapPaths: [String] = []
  var isThirdParty: Bool { tap != "homebrew/cask" }
  var target: String { qualified ?? id }
  var valid: Bool {
    let parts = target.components(separatedBy: "/")
    return (parts.count == 1 || parts.count == 3) && parts.last == id
      && parts.allSatisfy(Brew.validToken)
  }
  func isEligible(greedy: Bool) -> Bool {
    outdated && !disabled && !pinned && (!needsGreedy || greedy)
  }
  var needsGreedy: Bool { !(standardUpdate ?? (!automatic && latest != "latest")) }
}
struct Inventory {
  var casks = [Cask]()
  var global = false
  var greedy = Set<String>()
  var source = "Default"
  var forcedGlobal = false
  var forcedList = Set<String>()
  var enforcedGreedy:Bool { forcedGlobal || !forcedList.isEmpty }
  func forced(_ c:Cask) -> Bool {forcedGlobal || forcedList.contains(c.id)}
  var noAuto = false
  var noQuit = false
  var version = ""
  var checked: Date?
}
struct CaskArtifact: Decodable, Sendable {
  let keys: Set<String>
  let target: String?
  let uninstallQuits: [String]
  let zapPaths: [String]
  var hasApp: Bool { keys.contains("app") }

  private struct DynamicKey: CodingKey {
    var stringValue: String
    var intValue: Int? { nil }
    init?(stringValue: String) { self.stringValue = stringValue }
    init?(intValue: Int) { nil }
  }

  private struct UninstallRule: Decodable {
    let quit: [String]
    private enum CodingKeys: String, CodingKey { case quit }
    init(from decoder: Decoder) throws {
      let container = try decoder.container(keyedBy: CodingKeys.self)
      if let single = try? container.decode(String.self, forKey: .quit) {
        quit = [single]
      } else if let list = try? container.decode([String].self, forKey: .quit) {
        quit = list
      } else {
        quit = []
      }
    }
  }

  private struct ZapRule: Decodable {
    let paths: [String]
    private enum CodingKeys: String, CodingKey { case trash, delete, rmdir }
    init(from decoder: Decoder) throws {
      let container = try decoder.container(keyedBy: CodingKeys.self)
      var collected = [String]()
      for key in [CodingKeys.trash, .delete, .rmdir] {
        if let single = try? container.decode(String.self, forKey: key) {
          collected.append(single)
        } else if let list = try? container.decode([String].self, forKey: key) {
          collected.append(contentsOf: list)
        }
      }
      paths = collected
    }
  }

  init(from decoder: Decoder) throws {
    let container = try decoder.container(keyedBy: DynamicKey.self)
    keys = Set(container.allKeys.map(\.stringValue))
    target =
      DynamicKey(stringValue: "target").flatMap { try? container.decode(String.self, forKey: $0) }
    let rules =
      DynamicKey(stringValue: "uninstall").flatMap {
        try? container.decode([UninstallRule].self, forKey: $0)
      } ?? []
    uninstallQuits = rules.flatMap(\.quit)
    let zaps =
      DynamicKey(stringValue: "zap").flatMap {
        try? container.decode([ZapRule].self, forKey: $0)
      } ?? []
    zapPaths = zaps.flatMap(\.paths)
  }
}

struct CaskPayload: Decodable, Sendable {
  let token: String
  let fullToken: String?
  let tap: String?
  let name: [String]?
  let desc: String?
  let homepage: String?
  let version: String
  let installed: String?
  let installedTime: Double?
  let sha256: String?
  let autoUpdates: Bool?
  let pinned: Bool?
  let disabled: Bool?
  let deprecated: Bool?
  let caveats: String?
  let dependsOn: CaskDependsOn?
  let artifacts: [CaskArtifact]?

  private enum CodingKeys: String, CodingKey {
    case token, tap, name, desc, homepage, version, installed, sha256, pinned, disabled,
      deprecated, caveats, artifacts
    case fullToken = "full_token"
    case autoUpdates = "auto_updates"
    case installedTime = "installed_time"
    case dependsOn = "depends_on"
  }

  init(from decoder: Decoder) throws {
    let c = try decoder.container(keyedBy: CodingKeys.self)
    token = try c.decode(String.self, forKey: .token)
    version = try c.decode(String.self, forKey: .version)
    fullToken = try? c.decode(String.self, forKey: .fullToken)
    tap = try? c.decode(String.self, forKey: .tap)
    name = try? c.decode([String].self, forKey: .name)
    desc = try? c.decode(String.self, forKey: .desc)
    homepage = try? c.decode(String.self, forKey: .homepage)
    installed = try? c.decode(String.self, forKey: .installed)
    installedTime = try? c.decode(Double.self, forKey: .installedTime)
    sha256 = try? c.decode(String.self, forKey: .sha256)
    autoUpdates = try? c.decode(Bool.self, forKey: .autoUpdates)
    pinned = try? c.decode(Bool.self, forKey: .pinned)
    disabled = try? c.decode(Bool.self, forKey: .disabled)
    deprecated = try? c.decode(Bool.self, forKey: .deprecated)
    let rawCaveats = (try? c.decode(String.self, forKey: .caveats))?.trimmingCharacters(
      in: .whitespacesAndNewlines)
    caveats = rawCaveats?.isEmpty == false ? rawCaveats : nil
    dependsOn = try? c.decode(CaskDependsOn.self, forKey: .dependsOn)
    artifacts = try? c.decode([CaskArtifact].self, forKey: .artifacts)
  }
}

enum Brew {
  struct Failure: LocalizedError {
    let message: String
    var errorDescription: String? { message }
  }

  private struct CaskInfoResponse: Decodable {
    let casks: [CaskPayload]
  }

  private struct OutdatedResponse: Decodable {
    struct Entry: Decodable { let name: String }
    let casks: [Entry]
  }

  static func casks(_ command: BrewCommand) async throws -> [CaskPayload] {
    let data = Data(try await run(command).utf8)
    guard let response = try? JSONDecoder().decode(CaskInfoResponse.self, from: data) else {
      throw Failure(message: "Homebrew returned an unrecognized cask list.")
    }
    return response.casks
  }

  static func names(_ command: BrewCommand) async throws -> Set<String> {
    let data = Data(try await run(command).utf8)
    guard let response = try? JSONDecoder().decode(OutdatedResponse.self, from: data),
      response.casks.allSatisfy({ !$0.name.isEmpty })
    else {
      throw Failure(message: "Unrecognized Homebrew update record.")
    }
    return Set(response.casks.map(\.name))
  }

  static func validAppPath(_ target: String) -> Bool {
    target.hasSuffix(".app")
      && URL(fileURLWithPath: target).standardizedFileURL.path == target
      && LocalApp.roots.contains { target.hasPrefix($0 + "/") }
  }

  static func scan(cached: Bool = false) async throws -> Inventory {
    var inv = Inventory()
    let config = try await run(.config)
    inv.version =
      config.components(separatedBy: "\n").first?.replacingOccurrences(
        of: "HOMEBREW_VERSION: ", with: "") ?? ""
    let policy = Brew.policy()
    let configLines = config.components(separatedBy: "\n")
    inv.global = policy.global
    inv.greedy = policy.list
    inv.noAuto = configLines.contains("HOMEBREW_NO_UPGRADE_AUTO_UPDATES_CASKS: set")
    inv.noQuit = configLines.contains("HOMEBREW_NO_UPGRADE_QUIT_CASKS: set")
    inv.source = policy.source
    // Homebrew may apply brew.env independently of the shell.
    if configLines.contains("HOMEBREW_UPGRADE_GREEDY: set") {
      inv.global = true
      inv.forcedGlobal = true
    }
    if let list = configLines.first(where: { $0.hasPrefix("HOMEBREW_UPGRADE_GREEDY_CASKS: ") }) {

      inv.greedy = Set(
        list.dropFirst("HOMEBREW_UPGRADE_GREEDY_CASKS: ".count).split(separator: " ").map(
          String.init))
      inv.forcedList = inv.greedy
    }
    let standard = cached ? Set<String>() : try await names(.standard)
    let pending = cached ? Set<String>() : try await names(.outdated).union(standard)
    var seen = Set<String>()
    for item in try await casks(.installed) {
      guard validToken(item.token), let installed = item.installed else {
        throw Failure(message: "Unexpected Homebrew cask metadata.")
      }
      let token = item.token
      let latest = item.version
      let target = item.artifacts?.first(where: \.hasApp)?.target ?? ""
      let path = validAppPath(target) ? target : ""
      let name =
        path.isEmpty
        ? item.name?.first ?? token
        : URL(fileURLWithPath: path).deletingPathExtension().lastPathComponent
      let tap = item.tap ?? "homebrew/cask"
      let full = tap == "homebrew/cask" ? token : tap + "/" + token
      guard seen.insert(token).inserted, (item.fullToken ?? full) == full else {
        throw Failure(
          message: "Ambiguous cask identity for " + token + ". Review brew list --cask --full-name."
        )
      }
      let regular = standard.contains(token) || standard.contains(full)
      let website = URL(string: item.homepage ?? "")
      let zaps = (item.artifacts ?? []).flatMap(\.zapPaths)
      let installedDate = item.installedTime.map { Date(timeIntervalSince1970: $0) }
      inv.casks.append(
        Cask(
          id: token, name: name, installed: installed, latest: latest, path: path,
          automatic: item.autoUpdates ?? false,
          pinned: item.pinned ?? false,
          outdated: pending.contains(token) || pending.contains(full),
          standardUpdate: regular, disabled: item.disabled ?? false,
          deprecated: item.deprecated ?? false, qualified: full,
          homepage: website?.scheme == "https" && website?.host != nil ? website : nil,
          desc: item.desc ?? "", tap: tap, installedDate: installedDate,
          caveats: item.caveats, dependsOn: item.dependsOn, zapPaths: zaps))
      guard inv.casks.last?.valid == true else {
        throw Failure(message: "Invalid Homebrew cask name.")
      }
    }
    let known = Set(inv.casks.flatMap { [$0.id, $0.target] })
    guard pending.isSubset(of: known) else {
      throw Failure(message: "The cask inventory changed during the check. Refresh to retry.")
    }
    inv.casks.sort { $0.name.localizedStandardCompare($1.name) == .orderedAscending }
    inv.checked = cached ? nil : Date()
    return inv
  }

}
