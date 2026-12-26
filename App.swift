import AppKit
import SwiftUI

let amber = Color(red: 0.89, green: 0.35, blue: 0.09)
@main struct BrewedUI: App {
  @StateObject private var library = Library(live: true)
  var body: some Scene {
    Window("BrewedUI", id: "main") {
      Dashboard(library: library).frame(minWidth: 930, minHeight: 600)
    }.windowStyle(.hiddenTitleBar).defaultSize(width: 1080, height: 795)
    MenuBarExtra {
      BrewMenu(library: library)
    } label: {
      MenuIcon(library: library, schedule: library.schedule)
    }.menuBarExtraStyle(.window)
  }
}

struct MenuIcon: View {
  @ObservedObject var library: Library
  @ObservedObject var schedule: Schedule
  var body: some View {
    HStack(spacing: 2) {
      Image(systemName: "mug.fill").accessibilityLabel("BrewedUI")
      if !library.busy.isEmpty {
        Text("↻")
      } else if !library.problem.isEmpty {
        Text("!")
      } else if schedule.count && !library.ready.isEmpty {
        Text(String(library.ready.count))
      }
    }
  }
}

struct Dashboard: View {
  @ObservedObject var library: Library
  var body: some View {
    HStack(spacing: 0) {
      sidebar.frame(width: 209).background(Color(nsColor: .windowBackgroundColor))
      Divider()
      VStack(alignment: .leading, spacing: 0) {
        header
        if !library.problem.isEmpty {
          Button(library.problem) { library.page = .history }.buttonStyle(.plain).foregroundStyle(
            .red
          ).padding(.bottom, 12)
        }
        if library.page == .discover {
          DiscoveryView(library: library)
        } else if library.page == .health {
          HealthView(library: library)
        } else if library.page == .queue {
          QueueView(library: library)
        } else if library.page == .preferences {
          UpdateSettings(schedule: library.schedule, library: library)
        } else if library.page == .history {
          ScrollView {
            Text(library.log.isEmpty ? "No commands yet." : library.log).font(
              .system(.body, design: .monospaced)
            )
            .textSelection(.enabled).frame(maxWidth: .infinity, alignment: .leading).padding()
          }.background(Color.primary.opacity(0.04), in: RoundedRectangle(cornerRadius: 12))
        } else {
          if library.page == .policy { settings }
          listing
        }
      }.padding(.horizontal, 28).padding(.top, 31).padding(.bottom, 18)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .background(Color(nsColor: .textBackgroundColor))
    }.ignoresSafeArea(.container, edges: .top).tint(amber)
      .onChange(of: library.page) {
        library.query = ""
      }
      .sheet(item: $library.command) { action in
        Review(
          library: library, action: action, cancel: { library.command = nil },
          confirm: {
            library.command = nil
            if !action.targets.isEmpty { library.page = .queue }
            library.perform(action)
          })
      }
      .sheet(item: $library.snoozing) { c in Snooze(library: library, c: c) }
  }
  var sidebar: some View {
    VStack(alignment: .leading, spacing: 5) {
      HStack(spacing: 10) {
        Image(systemName: "mug.fill").font(.system(size: 21)).foregroundStyle(.white)
          .frame(width: 39, height: 39).background(
            LinearGradient(
              colors: [.orange, amber], startPoint: .topLeading, endPoint: .bottomTrailing),
            in: RoundedRectangle(cornerRadius: 11))
        Text("BrewedUI").font(.system(size: 20, weight: .bold, design: .rounded))
      }.padding(.leading, 9).padding(.bottom, 23)
      ForEach(Page.allCases, id: \.self) { p in
        if p == .installed || p == .health {
          Text(p == .installed ? "LIBRARY" : "MANAGE").font(.system(size: 10, weight: .bold))
            .tracking(1.2).foregroundStyle(.secondary)
            .padding(.leading, 11).padding(.top, p == .health ? 11 : 0).padding(.bottom, 3)
        }
        Button {
          library.page = p
        } label: {
          HStack(spacing: 9) {
            Image(systemName: p.symbol).frame(width: 18)
            Text(p.rawValue).fontWeight(.medium)
            Spacer()
            if p == .installed || p == .updates {
              Text(
                String(
                  p == .installed
                    ? library.inv.casks.count : library.inv.casks.filter(\.outdated).count)
              ).font(.caption.bold())
                .padding(.horizontal, 7).padding(.vertical, 2).background(
                  Color.primary.opacity(0.07), in: Capsule())
            }
          }.padding(.horizontal, 10).frame(height: 35).contentShape(Rectangle())
            .foregroundStyle(library.page == p ? amber : Color.primary)
            .background(
              library.page == p ? amber.opacity(0.13) : Color.clear,
              in: RoundedRectangle(cornerRadius: 8))
        }.buttonStyle(.plain)
      }
      Spacer()
      Button {
        library.page = .policy
      } label: {
        VStack(alignment: .leading, spacing: 6) {
          Label(
            "Greedy \(library.mode == "Latest" || library.mode == "Self-updating" ? "partial" : library.global ? "on" : "off")",
            systemImage: "slider.horizontal.3"
          )
          .fontWeight(.semibold)
          Text(
            "\(library.inv.casks.filter(library.greedy).count) of \(library.inv.casks.count) casks included"
          ).font(.caption).foregroundStyle(.secondary)
        }.frame(maxWidth: .infinity, alignment: .leading).padding(13)
          .background(Color.primary.opacity(0.045), in: RoundedRectangle(cornerRadius: 10))
      }.buttonStyle(.plain)
      Text("Homebrew " + library.inv.version).font(.caption).foregroundStyle(.secondary).padding(10)
    }.padding(.horizontal, 14).padding(.top, 47).padding(.bottom, 12)
  }
  var header: some View {
    HStack(spacing: 9) {
      VStack(alignment: .leading, spacing: 6) {
        Text(library.page.rawValue).font(.system(size: 28, weight: .bold))
        HStack(spacing: 6) {
          if !library.busy.isEmpty {
            ProgressView().controlSize(.small)
            Text(library.busy)
          } else if library.page == .discover {
            Text("Local applications and official Homebrew casks")
          } else if let date = library.inv.checked {
            Image(
              systemName: library.ready.isEmpty ? "checkmark.circle.fill" : "arrow.down.circle.fill"
            ).foregroundStyle(library.ready.isEmpty ? Color.green : amber)
            Text(
              library.ready.isEmpty
                ? "No eligible upgrades" : "\(library.ready.count) ready to upgrade")
            Text("·  Checked " + date.formatted(date: .omitted, time: .shortened))
          } else {
            Text("Not checked yet")
          }
        }.font(.callout).foregroundStyle(.secondary)
      }
      Spacer()
      if library.page == .discover {
        Button {
          library.discover(refresh: true)
        } label: {
          Label("Rescan", systemImage: "arrow.clockwise")
        }.keyboardShortcut("r")
      } else {
        Button {
          library.perform()
        } label: {
          Image(systemName: "arrow.clockwise")
        }.keyboardShortcut("r").help("Check installed casks again")
        Button("Update Homebrew") { library.command = Command(operation: .update) }.help(
          "Refresh Homebrew and package definitions")
        if library.page == .updates && !library.selectedReady.isEmpty {
          Button("Upgrade Selected (\(library.selectedReady.count))") {
            library.stage(library.selectedReady)
          }.buttonStyle(.borderedProminent)
        } else {
          Button("Upgrade All") { library.stage(library.ready) }.buttonStyle(.borderedProminent)
            .disabled(library.ready.isEmpty || library.inv.checked == nil).help(
              "Upgrade all eligible casks, including hidden search results")
        }
      }
    }.controlSize(.large).disabled(!library.idle).padding(.bottom, 23)
  }
  var settings: some View {
    VStack(alignment: .leading, spacing: 9) {
      HStack {
        Text("BrewedUI default").font(.headline)
        Spacer()
        Picker("", selection: $library.mode) {
          ForEach(["Homebrew", "Standard", "Self-updating", "Latest", "Greedy"], id: \.self) {
            Text($0)
          }
        }.pickerStyle(.menu).labelsHidden().frame(width: 165).disabled(library.inv.forcedGlobal)
      }
      Text(
        "Homebrew · Global \(library.inv.global ? "on" : "off") · \(library.inv.source)\nPer-app list · "
          + (library.inv.greedy.isEmpty
            ? "None" : library.inv.greedy.sorted().joined(separator: ", "))
      ).fontWeight(.medium)
      if library.mode == "Self-updating" || library.mode == "Latest" {
        Text(
          library.mode == "Latest"
            ? "Latest adds only unversioned casks to standard results."
            : "Self-updating adds only versioned auto-updating casks to standard results."
        ).font(.callout)
      }
      if library.inv.noAuto {
        Text(
          "Homebrew excludes self-updating casks from ordinary upgrades. Greedy can still include them."
        ).font(.callout)
      }
      if library.inv.enforcedGreedy {
        Text("Homebrew applies greedy settings from brew.env even to standard checks.").font(
          .callout
        ).foregroundStyle(amber)
      }
      Text(
        "Standard follows brew outdated. It can detect older self-updating apps. Greedy adds extra checks, including downloads for unversioned casks. These choices apply only in BrewedUI."
      ).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
    }.padding(15).background(amber.opacity(0.08), in: RoundedRectangle(cornerRadius: 12)).padding(
      .bottom, 15
    ).disabled(!library.busy.isEmpty)
  }
  var listing: some View {
    VStack(spacing: 0) {
      HStack {
        Image(systemName: "magnifyingglass").foregroundStyle(.secondary)
        TextField("Search casks", text: $library.query).textFieldStyle(.plain)
        if !library.query.isEmpty {
          Button {
            library.query = ""
          } label: {
            Image(systemName: "xmark.circle.fill")
          }.buttonStyle(.plain)
        }
      }.padding(10).background(Color.primary.opacity(0.05), in: RoundedRectangle(cornerRadius: 9))
        .padding(.bottom, 17)
      HStack {
        if library.page == .updates {
          Toggle(
            "Select visible",
            isOn: Binding(
              get: {
                let group = library.visible.filter(library.eligible)
                return !group.isEmpty && group.allSatisfy { library.selected.contains($0.target) }
              },
              set: { flag in
                let keys = library.visible.filter(library.eligible).map(\.target)
                if flag {
                  library.selected.formUnion(keys)
                } else {
                  library.selected.subtract(keys)
                }
              })
          ).labelsHidden().toggleStyle(.checkbox).disabled(!library.idle)
        }
        Text("Application").frame(maxWidth: .infinity, alignment: .leading)
        Text("Installed").frame(width: 133, alignment: .leading)
        Text("Greedy").frame(width: 108, alignment: .leading)
        Text(library.page == .policy ? "Override" : "Status").frame(
          width: 120, alignment: .trailing)
        Color.clear.frame(width: 21, height: 1)
      }.font(.callout.weight(.semibold)).foregroundStyle(.secondary).padding(.horizontal, 9)
        .padding(.bottom, 9)
      Divider()
      if library.visible.isEmpty {
        ContentUnavailableView(
          !library.query.isEmpty
            ? "No matches"
            : !library.busy.isEmpty
              ? library.busy
              : library.inv.checked == nil
                ? "Check for updates with ⌘R"
                : library.page == .updates ? "No cask updates found" : "No installed casks",
          systemImage: !library.query.isEmpty ? "magnifyingglass" : "shippingbox")
      } else {
        ScrollView {
          LazyVStack(spacing: 0) {
            ForEach(library.visible) { c in
              row(c)
              Divider()
            }
          }
        }
      }
    }
  }
  func row(_ c: Cask) -> some View {
    HStack {
      if library.page == .updates {
        Toggle(
          "Select " + c.name,
          isOn: Binding(
            get: { library.selected.contains(c.target) },
            set: { flag in
              if flag {
                library.selected.insert(c.target)
              } else {
                library.selected.remove(c.target)
              }
            })
        ).labelsHidden().toggleStyle(.checkbox).disabled(!library.idle || !library.eligible(c))
      }
      HStack(spacing: 11) {
        if !c.path.isEmpty {
          Image(nsImage: NSWorkspace.shared.icon(forFile: c.path)).resizable().frame(
            width: 38, height: 38)
        } else {
          Image(systemName: "shippingbox").font(.title).frame(width: 38)
        }
        VStack(alignment: .leading, spacing: 3) {
          Text(c.name).font(.system(size: 14, weight: .semibold))
          Text(c.target).font(.caption).foregroundStyle(.secondary).help(c.target)
        }.lineLimit(1)
      }.frame(maxWidth: .infinity, alignment: .leading)
      VStack(alignment: .leading, spacing: 3) {
        Text(c.installed.components(separatedBy: ",")[0])
        if c.outdated { Text("→ " + c.latest).foregroundStyle(amber) }
      }.font(.system(size: 12, design: .monospaced)).lineLimit(1).frame(
        width: 133, alignment: .leading
      ).help(c.installed + " → " + c.latest)
      Group {
        if library.page == .policy {
          Text(library.greedy(c) ? "On" : "Off").fontWeight(.medium)
        } else {
          Menu {
            Picker("Greedy", selection: binding(c)) { rulePicker(c) }
              .pickerStyle(.inline)
          } label: {
            Text(
              (library.greedy(c) ? "On" : "Off")
                + (library.inv.forced(c)
                  ? " · File"
                  : library.overrides[c.id] != nil
                    ? " · Custom"
                    : library.mode == "Homebrew" && library.inv.greedy.contains(c.id)
                      ? " · Per app" : " · Global"))
          }.menuStyle(.borderlessButton).fixedSize()
        }
      }.frame(width: 108, alignment: .leading).disabled(!library.idle || library.inv.forced(c))
        .help(
          "Greedy \(library.greedy(c) ? "on" : "off")" + (c.automatic ? " · Self-updating app" : "")
        )
      Group {
        if library.page == .policy {
          Picker("", selection: binding(c)) { rulePicker(c) }.labelsHidden().disabled(
            !library.idle || library.inv.forced(c))
        } else if c.disabled {
          Text("Disabled").foregroundStyle(amber).help("Homebrew has disabled this cask.")
        } else if library.inv.checked == nil {
          Text("Unchecked").foregroundStyle(.secondary)
        } else if c.pinned {
          Text("Pinned").foregroundStyle(.secondary)
        } else if c.outdated, let status = library.holds.status(c) {
          Button(status) { library.hold(c) }.disabled(!library.idle).help(
            "Resume updates · " + (library.holds.until[c.target]?.formatted() ?? c.latest))
        } else if library.eligible(c) {
          Button("Upgrade") { library.stage([c]) }.buttonStyle(.borderedProminent).disabled(
            !library.busy.isEmpty || library.inv.checked == nil)
        } else if c.outdated {
          Text("Greedy only").foregroundStyle(.secondary)
        } else {
          Label(c.deprecated ? "Deprecated" : "No update", systemImage: "checkmark.circle").font(
            .callout
          ).foregroundStyle(
            c.deprecated ? amber : Color(nsColor: .systemGreen))
        }
      }.frame(width: 120, alignment: .trailing)
      Actions(library: library, c: c)
    }.padding(.horizontal, 9).frame(height: 58)
  }
  func binding(_ c: Cask) -> Binding<String> {
    Binding(
      get: { library.overrides[c.id] ?? "Inherit" },
      set: { value in
        library.overrides[c.id] = value == "Inherit" ? nil : value
        UserDefaults.standard.set(library.overrides, forKey: "rules")
      })
  }
  func rulePicker(_ c: Cask) -> some View {
    ForEach(["Inherit", "Standard", "Greedy"], id: \.self) { value in
      Text(value).tag(value)
    }
  }
}
