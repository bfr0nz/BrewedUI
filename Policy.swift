import Foundation

// Read only literal policy values. Homebrew itself loads brew.env for every invocation.
struct BrewPolicy {
  static let globalKey = "HOMEBREW_UPGRADE_GREEDY"
  static let listKey = "HOMEBREW_UPGRADE_GREEDY_CASKS"
  static let autoKey = "HOMEBREW_NO_UPGRADE_AUTO_UPDATES_CASKS"
  static let quitKey = "HOMEBREW_NO_UPGRADE_QUIT_CASKS"
  static let keys = [globalKey, listKey, autoKey, quitKey]
  var values = [String: String]()
  var sources = [String: String]()
  var source: String { sources[Self.globalKey] ?? "Homebrew default" }
  static func enabled(_ value: String?) -> Bool {
    !["", "false", "no", "off", "nil", "0"].contains((value ?? "").lowercased())
  }
  var global: Bool { Self.enabled(values[Self.globalKey]) }
  var list: Set<String> {
    Set((values[Self.listKey] ?? "").split(whereSeparator: { $0.isWhitespace }).map(String.init))
  }
  var noAuto: Bool { !(values[Self.autoKey] ?? "").isEmpty }
  var noQuit: Bool { Self.enabled(values[Self.quitKey]) }
  mutating func read(_ content: String, source: String, shell: Bool) {
    for line in content.components(separatedBy: "\n") {
      for key in Self.keys {
        let prefix = (shell ? "export " : "") + key + "="
        guard line.hasPrefix(prefix) else { continue }
        var value = String(line.dropFirst(prefix.count))
        if shell {
          value = value.components(separatedBy: "#")[0].trimmingCharacters(in: .whitespaces)
          if let first = value.first, first == "'" || first == "\"", value.last == first {
            value = String(value.dropFirst().dropLast())
          } else if value.contains(where: { $0.isWhitespace }) {
            continue
          }
          guard value.allSatisfy({ $0.isLetter || $0.isNumber || " -_+.@/".contains($0) }) else {
            continue
          }
        }
        values[key] = value
        sources[key] = source
      }
    }
  }
}
extension Brew {
  static func policy() -> BrewPolicy {
    let home = FileManager.default.homeDirectoryForCurrentUser.path
    let env = ProcessInfo.processInfo.environment
    var rules = BrewPolicy()
    func load(_ path: String, shell: Bool = false) {
      if let content = try? String(contentsOfFile: path, encoding: .utf8) {
        rules.read(content, source: path.replacingOccurrences(of: home, with: "~"), shell: shell)
      }
    }
    for file in [".zprofile", ".zshrc", ".zlogin"] { load(home + "/" + file, shell: true) }
    for key in BrewPolicy.keys {
      if let value = env[key] {
        rules.values[key] = value
        rules.sources[key] = "Environment"
      }
    }
    let system = "/etc/homebrew/brew.env"
    load(system)
    load("/opt/homebrew/etc/homebrew/brew.env")
    let config = environment["XDG_CONFIG_HOME"].map { $0 + "/homebrew" } ?? home + "/.homebrew"
    load(config + "/brew.env")
    if let text = try? String(contentsOfFile: system, encoding: .utf8),
      text.split(separator: "\n").contains(where: {
        $0.hasPrefix("HOMEBREW_SYSTEM_ENV_TAKES_PRIORITY=") && $0.last != "="
      })
    {
      load(system)
    }
    return rules
  }
}
