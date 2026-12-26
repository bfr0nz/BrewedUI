import SwiftUI

struct BrewMenu: View {
  @ObservedObject var library: Library
  @Environment(\.openWindow) private var openWindow
  @Environment(\.dismiss) private var dismiss
  func show(_ page: Page) {
    library.page = page
    library.query = ""
    dismiss()
    openWindow(id: "main")
    NSApp.activate(ignoringOtherApps: true)
  }
  func stage(_ list: [Cask]) {
    guard library.idle, !list.isEmpty, list.allSatisfy(library.eligible), library.inv.checked != nil
    else { return }
    library.quick = Command(operation: .upgrade(list))
  }
  var body: some View {
    VStack(spacing: 0) {
      if let action = library.quick {
        Review(
          library: library, action: action, compact: true, cancel: { library.quick = nil },
          confirm: {
            library.quick = nil
            library.perform(action)
          })
      } else {
        content
      }
    }.tint(amber).onDisappear { library.quick = nil }
  }
  var content: some View {
    VStack(alignment: .leading, spacing: 13) {
      HStack {
        Image(systemName: "mug.fill").foregroundStyle(.white).frame(width: 30, height: 30)
          .background(amber.gradient, in: RoundedRectangle(cornerRadius: 9))
        Text("BrewedUI").font(.system(size: 18, weight: .bold, design: .rounded))
        Spacer()
        Button {
          library.perform()
        } label: {
          Image(systemName: "arrow.clockwise")
        }.help("Check for updates").disabled(!library.idle)
        Button {
          show(.preferences)
        } label: {
          Image(systemName: "gearshape")
        }.help("Settings")
      }.buttonStyle(.borderless)
      if !library.problem.isEmpty {
        Button("Review issue in Activity") { show(.history) }.foregroundStyle(.red)
      }
      if !library.busy.isEmpty {
        HStack {
          ProgressView().controlSize(.small)
          Text(library.busy)
        }
      } else if library.inv.checked == nil {
        Button("Check for Updates") { library.perform() }.disabled(!library.idle)
      } else if library.ready.isEmpty {
        VStack(spacing: 7) {
          Image(systemName: "checkmark.circle.fill").font(.system(size: 30)).foregroundStyle(.green)
          Text("No eligible upgrades").font(.headline)
          Text(
            "\(library.inv.casks.count) installed · \(library.inv.casks.filter(\.outdated).count) pending"
          ).foregroundStyle(.secondary)
        }.frame(maxWidth: .infinity).padding(.vertical, 15).background(
          Color.primary.opacity(0.045), in: RoundedRectangle(cornerRadius: 12))
      } else {
        Text("\(library.ready.count) ready to upgrade").font(.headline)
        ScrollView {
          VStack(spacing: 0) {
            ForEach(library.ready) { c in
              HStack {
                AppIcon(c: c).frame(width: 34, height: 34)
                VStack(alignment: .leading, spacing: 3) {
                  Text(c.name).fontWeight(.medium)
                  Text(c.installed + " → " + c.latest).font(.caption).foregroundStyle(.secondary)
                }.lineLimit(1)
                Spacer()
                Button("Upgrade") { stage([c]) }.disabled(!library.idle)
              }.frame(height: 52)
              Divider()
            }
          }
        }.frame(height: CGFloat(min(5, library.ready.count)) * 53)
        Button {
          stage(library.ready)
        } label: {
          Text("Upgrade All").frame(maxWidth: .infinity)
        }.controlSize(.large).buttonStyle(.borderedProminent).disabled(!library.idle)
      }
      if let date = library.inv.checked {
        HStack {
          Text("Checked")
          Text(date, style: .relative)
          Text("ago")
          Spacer()
          Button("Updates") { show(.updates) }.buttonStyle(.link)
        }.font(.callout).foregroundStyle(.secondary)
      }
      Divider()
      HStack {
        Button("Open BrewedUI") { show(.installed) }.keyboardShortcut("o")
        Spacer()
        Button("Health") { show(.health) }
        if !library.jobs.isEmpty { Button("Queue") { show(.queue) } }
        Button {
          NSApp.terminate(nil)
        } label: {
          Image(systemName: "power")
        }.help("Quit BrewedUI")
      }.buttonStyle(.borderless)
    }.padding(17).frame(width: 360)
  }
}
