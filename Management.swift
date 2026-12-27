import AppKit

struct Command: Identifiable {
  let id = UUID()
  let operation: BrewCommand
  var retrying = false
  var targets: [Cask] {
    if case .upgrade(let list) = operation { return list }
    return []
  }
  var steps: [BrewCommand] { targets.isEmpty ? [operation] : targets.map { .upgrade([$0]) } }
  var text: String {
    steps.map { "brew " + $0.arguments.joined(separator: " ") }.joined(separator: "\n")
  }
  var title: String {
    switch operation {
    case .install(let plan, _):
      return (plan.existing == nil ? "Install " : "Adopt ") + plan.app.name
    case .uninstall(let c, let zap):
      return (zap ? "Uninstall & Zap " : "Uninstall ") + c.name
    case .reinstall(let c): return "Reinstall " + c.name
    case .pin(let c): return (c.pinned ? "Unpin " : "Pin ") + c.name
    case .cleanup: return "Clean Up"
    case .update: return "Update Homebrew"
    default: return "Upgrade " + (targets.count == 1 ? targets[0].name : "\(targets.count) apps")
    }
  }
  var detail: String {
    switch operation {
    case .install(let plan, _):
      return
        (plan.existing == nil
        ? "Homebrew will download and install this app."
        : "Homebrew will try to manage the existing app in place. Future upgrades and removal will be handled by Homebrew. Adoption can fail if the files differ.")
        + " Dependencies may be installed."
        + (plan.app.helpers ? " This cask also includes command-line helpers." : "")
    case .uninstall(_, let zap):
      return zap
        ? "Homebrew will remove this app and delete its declared preferences, caches and support files. This cannot be undone. Unused dependencies will be kept."
        : "Homebrew will remove this app from Homebrew management. App preferences and user data are normally left behind. Unused dependencies will be kept."
    case .reinstall:
      return
        "Save your work. Homebrew will download and reinstall this app, and may quit it if it is running."
    case .pin(let c):
      return c.pinned
        ? "Homebrew can upgrade this cask again."
        : "This prevents Homebrew upgrades, including in Terminal. The app can still update itself."
    case .cleanup:
      return
        "Homebrew will remove the old downloads, stale locks and old versions in this preview. This cannot be undone."
    case .update: return "Refresh Homebrew and package definitions. Homebrew may run migrations."
    default:
      return
        "Save your work. Homebrew may quit apps, install dependencies, update dependent packages and remove old versions. Each app runs separately."
    }
  }
}

struct Job: Identifiable {
  let cask: Cask
  var id: String { cask.target }
  enum State: String {
    case waiting = "Waiting"
    case running = "Upgrading"
    case skipped = "Skipped"
    case done = "Completed"
    case failed = "Failed"
  }
  var state: State = .waiting
}

struct Holds: Codable {
  var skipped = [String: String]()
  var until = [String: Date]()
  func status(_ c: Cask, now: Date = Date()) -> String? {
    if skipped[c.target] == c.latest { return "Skipped" }
    if let date = until[c.target], date > now { return "Snoozed" }
    return nil
  }
}

extension Library {
  var selectedReady: [Cask] { ready.filter { selected.contains($0.target) } }
  var idle: Bool { busy.isEmpty && command == nil && quick == nil }
  func hold(_ c: Cask, skip: Bool = false, until date: Date? = nil) {
    guard idle else { return }
    holds.skipped[c.target] = skip ? c.latest : nil
    holds.until[c.target] = date
    selected.remove(c.target)
    if live {
      UserDefaults.standard.set(try? JSONEncoder().encode(holds), forKey: "holds")
      schedule.forget(c.target)
      resumeTimer()
    }
  }
  func resumeTimer() {
    resumeTask?.cancel()
    let expired = holds.until.filter { $0.value <= Date() }.map(\.key)
    for key in expired { holds.until[key] = nil }
    if !expired.isEmpty && live {
      UserDefaults.standard.set(try? JSONEncoder().encode(holds), forKey: "holds")
      if inv.checked != nil && idle {
        Task { await schedule.notify(ready) }
      }
    }
    guard let date = holds.until.values.min() else { return }
    resumeTask = Task { [weak self] in
      do { try await Task.sleep(for: .seconds(max(0, date.timeIntervalSinceNow))) } catch { return }
      self?.resumeTimer()
    }
  }
  func retry(_ job: Job) {
    guard idle, job.state == .failed, let c = ready.first(where: { $0.target == job.id }) else {
      return
    }
    command = Command(operation: .upgrade([c]), retrying: true)
  }
  func appendLog(_ entry: String) { log = String((entry + "\n\n" + log).prefix(262144)) }
  func exportBrewfile() {
    guard idle else { return }
    let panel = NSSavePanel()
    panel.title = "Export Cask Brewfile"
    panel.nameFieldStringValue = "Brewfile"
    panel.canCreateDirectories = true
    guard panel.runModal() == .OK, let url = panel.url else { return }
    problem = ""
    busy = "Exporting Brewfile…"
    Task {
      do {
        let content = try await Brew.run(.bundleDump)
        guard !content.contains("[Output truncated]") else {
          throw Brew.Failure(message: "Brewfile output exceeded the size limit.")
        }
        try Data(content.utf8).write(to: url, options: .atomic)
        appendLog("$ brew bundle dump --cask --file=-\nSaved Brewfile to " + url.path)
      } catch {
        problem = "Export failed. See Activity for details."
        appendLog("$ brew bundle dump --cask --file=-\n" + error.localizedDescription)
      }
      busy = ""
      if live { schedule.reschedule() }
    }
  }
  func execute(_ action: Command, run: @Sendable (BrewCommand) async throws -> String = Brew.run)
    async
  {
    let list = action.targets
    if !list.isEmpty {
      if action.retrying, let index = jobs.firstIndex(where: { $0.id == list[0].target }) {
        jobs[index] = Job(cask: list[0])
      } else {
        jobs = list.map { Job(cask: $0) }
      }
      selected.removeAll()
    }
    for (index, step) in action.steps.enumerated() {
      let jobIndex = list.isEmpty ? nil : jobs.firstIndex(where: { $0.id == list[index].target })
      if let jobIndex {
        jobs[jobIndex].state = .running
        busy = "\(index+1)/\(list.count) · \(list[index].name)"
      }
      let label = "$ brew " + step.arguments.joined(separator: " ")
      do {
        if case .install(let plan, false) = step {
          guard !plan.preview.isEmpty, try await plan.preflight() == plan.preview else {
            throw Brew.Failure(message: "Installation plan changed. Review it again.")
          }
        }
        if case .cleanup = step {
          let fresh = try await run(.preview)
          guard let health, health.canClean, health.preview == fresh else {
            throw Brew.Failure(
              message: "Cleanup preview changed. Run Health again and review the new list.")
          }
        }
        let output = try await run(step)
        let skipped =
          jobIndex != nil
          && output.split(separator: "\n").contains { line in
            line.hasPrefix("Warning: Not upgrading ") || line.hasPrefix("Not upgrading ")
          }
        if let jobIndex { jobs[jobIndex].state = skipped ? .skipped : .done }
        appendLog(label + "\n" + output + (skipped ? "\nSkipped" : "\nCompleted"))
      } catch {
        if let jobIndex { jobs[jobIndex].state = .failed }
        problem = "Command failed. See Activity for details."
        appendLog(label + "\n" + error.localizedDescription)
      }
    }
    health = nil
  }
}
