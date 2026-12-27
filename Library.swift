import Foundation
import Observation

enum GreedyMode: String, CaseIterable, Sendable {
  case homebrew = "Homebrew"
  case standard = "Standard"
  case selfUpdating = "Self-updating"
  case latest = "Latest"
  case greedy = "Greedy"
}
enum OverrideMode: String, CaseIterable, Sendable {
  case inherit = "Inherit"
  case standard = "Standard"
  case greedy = "Greedy"
}
enum CaskFilter: String, CaseIterable, Sendable {
  case all = "All"
  case updates = "Updates"
  case held = "Held & Pinned"
  case thirdParty = "Third-party"
  case selfUpdating = "Self-updating"
}
enum Page: String, CaseIterable {
  case installed = "Installed"
  case discover = "Discover"
  case updates = "Updates"
  case health = "Health"
  case queue = "Upgrade queue"
  case policy = "Greedy settings"
  case preferences = "Settings"
  case history = "Activity"
  var symbol: String {
    switch self {
    case .installed: "square.grid.2x2"
    case .discover: "safari"
    case .updates: "arrow.down.circle"
    case .health: "heart.text.square"
    case .queue: "list.bullet.rectangle"
    case .policy: "slider.horizontal.3"
    case .preferences: "gearshape"
    case .history: "terminal"
    }
  }
}
@MainActor @Observable final class Library {
  let schedule: Schedule
  let live: Bool
  init(live: Bool = false, schedule: Schedule = Schedule()) {
    self.schedule = schedule
    self.live = live
    if live {
      if let data = UserDefaults.standard.data(forKey: "holds"),
        let saved = try? JSONDecoder().decode(Holds.self, from: data)
      {
        holds = saved
      }
      resumeTimer()
      schedule.start(self)
    }
  }
  var discovery = Discovery()
  var catalogMode = false
  var discoveryMessage = ""
  var holds = Holds()
  var selected = Set<String>()
  var jobs = [Job]()
  var health: Health?
  var snoozing: Cask?
  @ObservationIgnored var resumeTask: Task<Void, Never>?
  var inv = Inventory()
  var page = Page.installed
  var filter = CaskFilter.all
  var inspecting: String?
  var query = ""
  var busy = ""
  var quick: Command? { didSet { if quick == nil && live { schedule.reschedule() } } }
  var command: Command? {
    didSet { if command == nil && live { schedule.reschedule() } }
  }
  var log = ""
  var problem = ""
  var mode =
    UserDefaults.standard.string(forKey: "mode").flatMap(GreedyMode.init(rawValue:)) ?? .homebrew
  {
    didSet { if live { UserDefaults.standard.set(mode.rawValue, forKey: "mode") } }
  }
  var overrides: [String: OverrideMode] = {
    let saved = UserDefaults.standard.dictionary(forKey: "rules") as? [String: String] ?? [:]
    return saved.compactMapValues(OverrideMode.init(rawValue:))
  }() {
    didSet {
      if live { UserDefaults.standard.set(overrides.mapValues(\.rawValue), forKey: "rules") }
    }
  }
  var global: Bool { inv.forcedGlobal || (mode == .homebrew ? inv.global : mode == .greedy) }
  func greedy(_ c: Cask) -> Bool {
    if inv.forced(c) { return true }
    if let rule = overrides[c.id] { return rule == .greedy }
    if mode == .selfUpdating { return c.automatic && c.latest != "latest" }
    if mode == .latest { return c.latest == "latest" }
    return global || (mode == .homebrew && inv.greedy.contains(c.id))
  }
  func eligible(_ c: Cask) -> Bool { c.isEligible(greedy: greedy(c)) && holds.status(c) == nil }
  var inspectedCask: Cask? {
    inspecting.flatMap { target in inv.casks.first { $0.target == target } }
  }
  func matchesFilter(_ c: Cask) -> Bool {
    guard page == .installed else { return true }
    switch filter {
    case .all: return true
    case .updates: return c.outdated
    case .held: return c.pinned || holds.status(c) != nil
    case .thirdParty: return c.isThirdParty
    case .selfUpdating: return c.automatic
    }
  }
  var ready: [Cask] { inv.checked == nil ? [] : inv.casks.filter(eligible) }
  var visible: [Cask] {
    inv.casks.filter { c in
      (page != .updates || c.outdated)
        && matchesFilter(c)
        && (query.isEmpty
          || (c.name + " " + c.target + " " + c.desc).localizedCaseInsensitiveContains(query))
    }
  }
  func perform(_ action: Command? = nil, cached: Bool = false) {
    guard idle else { return }
    problem = ""
    busy =
      action.map { $0.title + "…" }
      ?? (cached ? "Loading casks…" : "Checking casks…")
    Task {
      if let action {
        await execute(action)
        switch action.operation {
        case .install, .uninstall: discovery.checked = nil
        default: break
        }
        busy = "Checking casks…"
      }
      do {
        let snapshot = try await Brew.scan(cached: cached)
        inv = snapshot
        if let action, case .install(let plan, _) = action.operation, problem.isEmpty {
          if snapshot.casks.contains(where: { $0.id == plan.app.id && $0.target == plan.app.id }) {
            discoveryMessage = plan.app.name + " is now managed by Homebrew."
          } else {
            problem = "Homebrew did not confirm the installation. See Activity."
          }
        }
        selected.formIntersection(ready.map(\.target))
        appendLog(
          cached
            ? "Loaded installed casks from Homebrew."
            : "Checked \(snapshot.casks.count) casks at \(Date().formatted()) • \(ready.count) eligible upgrades"
        )
      } catch {
        inv.checked = nil
        problem = "Check failed. See Activity for details."
        appendLog(error.localizedDescription)
      }
      busy = ""
      if live {
        schedule.completed()
        if inv.checked != nil && action == nil { await schedule.notify(ready) }
      }
    }
  }
  func stage(_ list: [Cask]) {
    guard idle, !list.isEmpty, list.allSatisfy(eligible), inv.checked != nil else { return }
    command = Command(operation: .upgrade(list))
  }
}
