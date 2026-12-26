import ServiceManagement
import SwiftUI
import UserNotifications

struct UpdateSettings: View {
  @ObservedObject var schedule: Schedule
  @ObservedObject var library: Library
  @Environment(\.scenePhase) private var phase
  var body: some View {
    Form {
      Section("Update checks") {
        Picker("Check for updates", selection: $schedule.frequency) {
          ForEach(Frequency.allCases, id: \.self) { Text($0.title).tag($0) }
        }
        if schedule.frequency != .manual {
          Toggle("Check on launch", isOn: $schedule.onLaunch)
        }
        HStack {
          Text(
            library.busy.isEmpty
              ? schedule.next.map {
                "Next check " + $0.formatted(date: .abbreviated, time: .shortened)
              } ?? "Automatic checks are off" : library.busy
          ).foregroundStyle(.secondary)
          Spacer()
          Button("Check Now") { library.perform() }.disabled(
            !library.busy.isEmpty || library.command != nil)
        }
        Text(
          "Checks use Homebrew’s API cache and may download unversioned casks for comparison. Use Update Homebrew to refresh local taps. Upgrades always require confirmation."
        ).font(
          .callout
        ).foregroundStyle(.secondary)
      }
      Section("Menu bar and notifications") {
        Toggle("Show upgrade count in the menu bar", isOn: $schedule.count)
        Toggle("Notify me about new eligible upgrades", isOn: $schedule.alerts)
          .onChange(of: schedule.alerts) {
            if schedule.alerts { Task { _ = await schedule.authorize() } }
          }
        if schedule.alerts && schedule.permission == .notDetermined {
          Button("Allow Notifications…") { Task { _ = await schedule.authorize() } }
        } else if schedule.alerts && schedule.permission == .denied {
          Text("Allow BrewedUI in System Settings → Notifications to receive alerts.")
            .foregroundStyle(.secondary)
        }
      }
      Section("Startup") {
        Toggle(
          "Launch at login",
          isOn: Binding(
            get: { schedule.login == .enabled || schedule.login == .requiresApproval },
            set: { value in Task { await schedule.setLogin(value) } }))
        if schedule.login == .requiresApproval {
          Button("Approve in Login Items…") { SMAppService.openSystemSettingsLoginItems() }
        }
        Text("Close the window to keep checking in the menu bar. Quitting BrewedUI stops checks.")
          .font(.callout).foregroundStyle(.secondary)
        if !schedule.issue.isEmpty { Text(schedule.issue).foregroundStyle(.red) }
      }
    }.formStyle(.grouped).scrollContentBackground(.hidden)
      .task(id: phase) { await schedule.refreshPermissions() }
  }
}
