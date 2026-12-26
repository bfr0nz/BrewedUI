import Combine
import Foundation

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
@MainActor final class Library: ObservableObject {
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
  @Published var discovery = Discovery()
  @Published var catalogMode = false
  @Published var discoveryMessage = ""
  @Published var holds = Holds()
  @Published var selected = Set<String>()
  @Published var jobs = [Job]()
  @Published var health: Health?
  @Published var snoozing: Cask?
  var resumeTask: Task<Void, Never>?
  @Published var inv = Inventory()
  @Published var page = Page.installed
  @Published var query = ""
  @Published var busy = ""
  @Published var quick: Command? { didSet { if quick == nil && live { schedule.reschedule() } } }
  @Published var command: Command? {
    didSet { if command == nil && live { schedule.reschedule() } }
  }
  @Published var log = ""
  @Published var problem = ""
  @Published var mode = UserDefaults.standard.string(forKey: "mode") ?? "Homebrew" {
    didSet { UserDefaults.standard.set(mode, forKey: "mode") }
  }
  @Published var overrides =
    UserDefaults.standard.dictionary(forKey: "rules") as? [String: String] ?? [:]
  var global: Bool { inv.forcedGlobal || (mode == "Homebrew" ? inv.global : mode == "Greedy") }
  func greedy(_ c: Cask) -> Bool {
    if inv.forced(c) { return true }
    if let rule = overrides[c.id] { return rule == "Greedy" }
    if mode == "Self-updating" { return c.automatic && c.latest != "latest" }
    if mode == "Latest" { return c.latest == "latest" }
    return global || (mode == "Homebrew" && inv.greedy.contains(c.id))
  }
  func eligible(_ c: Cask) -> Bool { c.isEligible(greedy: greedy(c)) && holds.status(c) == nil }
  var ready: [Cask] { inv.checked == nil ? [] : inv.casks.filter(eligible) }
  var visible: [Cask] {
    inv.casks.filter { c in
      (page != .updates || c.outdated)
        && (query.isEmpty || (c.name + " " + c.target).localizedCaseInsensitiveContains(query))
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
        if case .install = action.operation { discovery.checked = nil }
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
        log =
          cached
          ? "Loaded installed casks from Homebrew.\n"
          : "Checked \(snapshot.casks.count) casks at \(Date().formatted()) • \(ready.count) eligible upgrades\n\n"
            + log
      } catch {
        inv.checked = nil
        problem = "Check failed. See Activity for details."
        log = error.localizedDescription + "\n\n" + log
      }
      log = String(log.prefix(262144))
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
