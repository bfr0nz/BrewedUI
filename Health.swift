import Foundation

struct Report: Identifiable {
  let id: String
  let body: String
  let attention: Bool
  var summary: String? = nil
  var advisory: Bool = false
  static func doctor(_ raw: String) -> Report {
    let warning = raw.contains("Warning:") && !raw.contains("Error:")
    let marker = "The following casks have the same name as core casks:"
    var summary =
      "Homebrew reported potential problems. Read the warnings below. If everything works, you may not need to change anything."
    if let range = raw.range(of: marker) {
      let names = raw[range.upperBound...].split(separator: "\n").map {
        $0.trimmingCharacters(in: .whitespaces)
      }.prefix { name in
        let parts = name.components(separatedBy: "/")
        return parts.count == 3 && parts.allSatisfy(Brew.validToken)
      }
      if !names.isEmpty {
        summary =
          "A third-party tap and Homebrew use the same cask name. This warning alone does not mean two apps are installed. In Terminal, use the full name for the tapped cask. BrewedUI already does this.\n\n"
          + names.joined(separator: "\n")
        if raw.components(separatedBy: "Warning:").count > 2 {
          summary += "\nOther warnings are listed below."
        }
      }
    }
    return Report(
      id: "Homebrew doctor", body: raw, attention: true, summary: warning ? summary : nil,
      advisory: warning)
  }
}
struct InstalledTap: Identifiable, Decodable, Equatable, Sendable {
  let name: String
  let official: Bool
  let trusted: Bool
  let remote: URL?
  let caskCount: Int
  let formulaCount: Int
  var id: String { name }

  private enum CodingKeys: String, CodingKey {
    case name, official, trusted, remote
    case caskTokens = "cask_tokens"
    case formulaNames = "formula_names"
  }

  init(from decoder: Decoder) throws {
    let c = try decoder.container(keyedBy: CodingKeys.self)
    name = try c.decode(String.self, forKey: .name)
    official = (try? c.decode(Bool.self, forKey: .official)) ?? false
    trusted = (try? c.decode(Bool.self, forKey: .trusted)) ?? false
    let site = (try? c.decode(String.self, forKey: .remote)).flatMap(URL.init(string:))
    remote = site?.scheme == "https" && site?.host != nil ? site : nil
    caskCount = ((try? c.decode([String].self, forKey: .caskTokens)) ?? []).count
    formulaCount = ((try? c.decode([String].self, forKey: .formulaNames)) ?? []).count
  }

  static func decode(_ data: Data) throws -> [InstalledTap] {
    try JSONDecoder().decode([InstalledTap].self, from: data)
      .sorted { $0.name.localizedStandardCompare($1.name) == .orderedAscending }
  }
}

struct Health {
  var reports = [Report]()
  var taps = [InstalledTap]()
  var cache = "Unknown"
  var path = ""
  var preview = ""
  var canClean: Bool {
    preview.contains("would free approximately") && !preview.contains("[Output truncated]")
  }
  var reclaimable: String {
    guard let after = preview.components(separatedBy: "would free approximately ").dropFirst().first
    else {
      return reports.last?.attention == false && preview.isEmpty ? "0 bytes" : "See report"
    }
    return after.components(separatedBy: " of disk space").first ?? "See report"
  }
  var platform = "Unknown"
  var version = "Unknown"
  var checked = Date()
  static func scan() async -> Health {
    var result = Health()
    do {
      let config = try await Brew.run(.config)
      func field(_ name: String) -> String {
        String(
          config.split(separator: "\n").first { $0.hasPrefix(name + ": ") }?.dropFirst(
            name.count + 2) ?? "Unknown")
      }
      result.version = field("HOMEBREW_VERSION")
      let os = field("macOS")
      result.platform =
        (os.contains("arm64") ? "Apple Silicon" : os) + "\nRosetta 2 "
        + (field("Rosetta 2") == "false" ? "off" : field("Rosetta 2"))
      let path = try await Brew.run(.cache).trimmingCharacters(in: .whitespacesAndNewlines)
      result.path = path
      if let tapJSON = try? await Brew.run(.taps),
        let parsed = try? InstalledTap.decode(Data(tapJSON.utf8))
      {
        result.taps = parsed
      }
      let root = URL(fileURLWithPath: path).resolvingSymlinksInPath()
      if root.path.hasPrefix(
        FileManager.default.homeDirectoryForCurrentUser.path + "/Library/Caches/"),
        let files = FileManager.default.enumerator(
          at: root, includingPropertiesForKeys: [.isRegularFileKey, .fileAllocatedSizeKey],
          options: .skipsPackageDescendants)
      {
        var bytes: Int64 = 0
        while let file = files.nextObject() as? URL {
          if let info = try? file.resourceValues(forKeys: [
            .isRegularFileKey, .fileAllocatedSizeKey,
          ]), info.isRegularFile == true {
            bytes += Int64(info.fileAllocatedSize ?? 0)
          }
        }
        result.cache = ByteCountFormatter.string(fromByteCount: bytes, countStyle: .file)
      }
    } catch {
      result.reports.append(
        Report(id: "Installation", body: error.localizedDescription, attention: true))
    }
    let checks: [(String, BrewCommand, String)] = [
      ("Homebrew doctor", .doctor, "No warnings."),
      ("Missing dependencies", .missing, "No missing dependencies."),
      ("Unused dependencies", .unused, "No unused dependencies."),
      ("Cleanup preview", .preview, "Nothing to clean up."),
    ]
    for (title, command, empty) in checks {
      do {
        let output = try await Brew.run(command)
        if case .preview = command { result.preview = output }
        let text = output.trimmingCharacters(in: .whitespacesAndNewlines)
        let warning = text.contains("Warning:") || text.contains("Error:")
        result.reports.append(
          Report(
            id: title, body: text.isEmpty ? empty : text,
            attention: warning || (title == "Unused dependencies" && !text.isEmpty)))
      } catch {
        if case .doctor = command {
          result.reports.append(.doctor(error.localizedDescription))
        } else {
          result.reports.append(
            Report(id: title, body: error.localizedDescription, attention: true))
        }
      }
    }
    result.checked = Date()
    return result
  }
}

extension Library {
  func diagnose() {
    guard idle else { return }
    busy = "Checking Homebrew…"
    Task {
      health = await Health.scan()
      busy = ""
      if live { schedule.reschedule() }
    }
  }
}
