import Foundation

struct Cask: Identifiable {
  let id, name, installed, latest, path: String
  let automatic, pinned, outdated: Bool
  var standardUpdate: Bool? = nil
  var disabled = false
  var deprecated = false
  var qualified: String? = nil
  var homepage: URL? = nil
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
enum Brew {
  struct Failure: LocalizedError {
    let message: String
    var errorDescription: String? { message }
  }

  static func rows(_ command: BrewCommand) async throws -> [[String: Any]] {
    let json = try JSONSerialization.jsonObject(with: Data(await run(command).utf8))
    guard let rows = (json as? [String: Any])?["casks"] as? [[String: Any]] else {
      throw Failure(message: "Homebrew returned an unrecognized cask list.")
    }
    return rows
  }

  static func names(_ command: BrewCommand) async throws -> Set<String> {
    Set(
      try await rows(command).map { row in
        guard let name = row["name"] as? String, !name.isEmpty else {
          throw Failure(message: "Unrecognized Homebrew update record.")
        }
        return name
      })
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
    for item in try await rows(.installed) {
      guard let token = item["token"] as? String, validToken(token),
        let installed = item["installed"] as? String, let latest = item["version"] as? String
      else {
        throw Failure(message: "Unexpected Homebrew cask metadata.")
      }
      let artifacts = item["artifacts"] as? [[String: Any]] ?? []
      let target = artifacts.first { $0["app"] != nil }?["target"] as? String ?? ""
      let path = validAppPath(target) ? target : ""
      let name =
        path.isEmpty
        ? (item["name"] as? [String])?.first ?? token
        : URL(fileURLWithPath: path).deletingPathExtension().lastPathComponent
      let tap = item["tap"] as? String ?? "homebrew/cask"
      let full = tap == "homebrew/cask" ? token : tap + "/" + token
      guard seen.insert(token).inserted, (item["full_token"] as? String ?? full) == full else {
        throw Failure(
          message: "Ambiguous cask identity for " + token + ". Review brew list --cask --full-name."
        )
      }
      let regular = standard.contains(token) || standard.contains(full)
      let website = URL(string: item["homepage"] as? String ?? "")
      inv.casks.append(
        Cask(
          id: token, name: name, installed: installed, latest: latest, path: path,
          automatic: item["auto_updates"] as? Bool ?? false,
          pinned: item["pinned"] as? Bool ?? false,
          outdated: pending.contains(token) || pending.contains(full),
          standardUpdate: regular, disabled: item["disabled"] as? Bool ?? false,
          deprecated: item["deprecated"] as? Bool ?? false, qualified: full,
          homepage: website?.scheme == "https" && website?.host != nil ? website : nil))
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
