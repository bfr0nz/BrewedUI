import AppKit
import Observation
import ServiceManagement
import UserNotifications

enum Frequency: Int, CaseIterable {
  case manual = 0
  case hourly = 1
  case sixHours = 6
  case daily = 24
  case weekly = 168
  var title: String {
    switch self {
    case .manual: "Manual only"
    case .hourly: "Hourly"
    case .sixHours: "Every 6 hours"
    case .daily: "Daily"
    case .weekly: "Weekly"
    }
  }
  func next(after date: Date) -> Date? {
    self == .manual ? nil : date.addingTimeInterval(Double(rawValue) * 3600)
  }
}

@MainActor @Observable final class Schedule {
  @ObservationIgnored private let defaults: UserDefaults
  @ObservationIgnored private var timer: Task<Void, Never>?
  @ObservationIgnored nonisolated(unsafe) private var wake: (any NSObjectProtocol)?
  @ObservationIgnored private var anchor = Date()
  @ObservationIgnored private weak var library: Library?
  private(set) var next: Date?
  var frequency: Frequency {
    didSet {
      defaults.set(frequency.rawValue, forKey: "hours")
      reschedule()
    }
  }
  var onLaunch: Bool { didSet { defaults.set(onLaunch, forKey: "onLaunch") } }
  var count: Bool { didSet { defaults.set(count, forKey: "showCount") } }
  var alerts: Bool { didSet { defaults.set(alerts, forKey: "alerts") } }
  var permission: UNAuthorizationStatus = .notDetermined
  var login: SMAppService.Status = .notRegistered
  var issue = ""
  init(defaults: UserDefaults = .standard) {
    self.defaults = defaults
    frequency = Frequency(rawValue: defaults.object(forKey: "hours") as? Int ?? 6) ?? .sixHours
    onLaunch = defaults.object(forKey: "onLaunch") as? Bool ?? true
    count = defaults.object(forKey: "showCount") as? Bool ?? true
    alerts = defaults.object(forKey: "alerts") as? Bool ?? true
  }

  deinit {
    if let wake { NSWorkspace.shared.notificationCenter.removeObserver(wake) }
  }

  func start(_ model: Library) {
    guard library == nil else { return }
    library = model
    wake = NSWorkspace.shared.notificationCenter.addObserver(
      forName: NSWorkspace.didWakeNotification, object: nil, queue: .main
    ) { [weak self] _ in
      Task { @MainActor in
        self?.library?.resumeTimer()
        self?.reschedule(minDelay: 15)
      }
    }
    if frequency != .manual && onLaunch { model.perform() } else { model.perform(cached: true) }
  }
  func completed(at date: Date = Date()) {
    anchor = date
    reschedule()
  }
  func reschedule(minDelay: TimeInterval = 0) {
    timer?.cancel()
    next = frequency.next(after: anchor)
    guard let next, let library, library.idle else { return }
    let delay = max(minDelay, next.timeIntervalSinceNow)
    timer = Task { [weak self] in
      do {
        try await Task.sleep(for: .seconds(delay), tolerance: .seconds(min(60, delay / 10)))
      } catch { return }
      guard !Task.isCancelled, let self, let model = self.library, model.idle else {
        return
      }
      model.perform()
    }
  }
  func refreshPermissions() async {
    login = SMAppService.mainApp.status
    permission = await UNUserNotificationCenter.current().notificationSettings().authorizationStatus
  }
  func setLogin(_ enabled: Bool) async {
    issue = ""
    do {
      if enabled {
        try SMAppService.mainApp.register()
      } else {
        try await SMAppService.mainApp.unregister()
      }
    } catch { issue = error.localizedDescription }
    login = SMAppService.mainApp.status
  }
  func authorize() async -> Bool {
    let center = UNUserNotificationCenter.current()
    do {
      if await center.notificationSettings().authorizationStatus == .notDetermined {
        _ = try await center.requestAuthorization(options: [.alert, .sound])
      }
      permission = await center.notificationSettings().authorizationStatus
      return permission == .authorized || permission == .provisional
    } catch {
      issue = error.localizedDescription
      return false
    }
  }
  static func versions(_ casks: [Cask]) -> [String: String] {
    var result = [String: String]()
    for c in casks { result[c.target] = c.latest }
    return result
  }
  static func newUpdates(_ ready: [Cask], prior: [String: String]) -> [Cask] {
    ready.filter { prior[$0.target] != $0.latest }
  }
  func forget(_ token: String) {
    var prior = defaults.dictionary(forKey: "announced") as? [String: String] ?? [:]
    prior[token] = nil
    defaults.set(prior, forKey: "announced")
  }
  func notify(_ ready: [Cask]) async {
    guard alerts else { return }
    let versions = Self.versions(ready)
    let prior = defaults.dictionary(forKey: "announced") as? [String: String] ?? [:]
    let fresh = Self.newUpdates(ready, prior: prior)
    guard !fresh.isEmpty else {
      defaults.set(versions, forKey: "announced")
      if ready.isEmpty {
        UNUserNotificationCenter.current().removeDeliveredNotifications(withIdentifiers: ["updates"]
        )
      }
      return
    }
    guard await authorize(), alerts else { return }
    let message = UNMutableNotificationContent()
    message.title = fresh.count == 1 ? "1 new cask update" : "\(fresh.count) new cask updates"
    message.body =
      fresh.prefix(3).map(\.name).joined(separator: ", ")
      + (fresh.count > 3 ? " and \(fresh.count-3) more" : "")
    message.sound = .default
    do {
      try await UNUserNotificationCenter.current().add(
        UNNotificationRequest(identifier: "updates", content: message, trigger: nil))
      defaults.set(versions, forKey: "announced")
    } catch { issue = error.localizedDescription }
  }
}
