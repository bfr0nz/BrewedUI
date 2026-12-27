import SwiftUI

typealias LocalState<T> = SwiftUI.State<T>

extension Cask {
  var notes: URL? {
    let links = [
      "1password": "https://releases.1password.com/mac/",
      "antigravity": "https://antigravity.google/docs/changelog/",
      "discord": "https://discord.com/tags/changelog",
      "google-chrome": "https://chromereleases.googleblog.com/",
      "protonvpn": "https://protonvpn.com/support/release-notes-macos",
      "chatgpt": "https://help.openai.com/en/articles/9703738-macos-app-release-notes",
    ]
    if let url = links[target] { return URL(string: url) }
    if let home = homepage, home.host == "github.com", home.pathComponents.count == 3 {
      return home.appendingPathComponent("releases")
    }
    return nil
  }
  @MainActor var isRunning: Bool {
    guard !path.isEmpty else { return false }
    let bundleID = Bundle(path: path)?.bundleIdentifier
    return NSWorkspace.shared.runningApplications.contains {
      $0.bundleURL?.path == path || (bundleID != nil && $0.bundleIdentifier == bundleID)
    }
  }
}

@MainActor enum IconCache {
  private static var cache = [String: NSImage]()
  static func icon(for path: String) -> NSImage {
    if let image = cache[path] { return image }
    if cache.count >= 512 { cache.removeAll(keepingCapacity: true) }
    let image = NSWorkspace.shared.icon(forFile: path)
    cache[path] = image
    return image
  }
}

struct AppIcon: View {
  let c: Cask
  var body: some View {
    if c.path.isEmpty {
      Image(systemName: "shippingbox").font(.title)
    } else {
      Image(nsImage: IconCache.icon(for: c.path)).resizable()
    }
  }
}

struct Actions: View {
  let library: Library
  let c: Cask
  var body: some View {
    Menu {
      if let url = c.notes { Link("Release Notes ↗", destination: url) }
      if let url = c.homepage { Link("Publisher Website ↗", destination: url) }
      Divider()
      if library.holds.status(c) != nil {
        Button("Resume Updates") { library.hold(c) }
      }
      if c.outdated && !c.pinned {
        if c.latest != "latest" && library.holds.skipped[c.target] != c.latest {
          Button("Skip Version " + c.latest) { library.hold(c, skip: true) }
        }
        Menu("Snooze") {
          Button("Until Tomorrow") { snooze(1) }
          Button("For One Week") { snooze(7) }
          Button("Choose Date…") { library.snoozing = c }
        }
      }
      Button(c.pinned ? "Unpin in Homebrew…" : "Pin in Homebrew…") {
        library.command = Command(operation: .pin(c))
      }
      Divider()
      if !c.disabled {
        Button("Reinstall…") {
          library.command = Command(operation: .reinstall(c))
        }
      }
      Menu("Uninstall") {
        Button("Uninstall…", role: .destructive) {
          library.command = Command(operation: .uninstall(c, zap: false))
        }
        Button("Uninstall & Zap…", role: .destructive) {
          library.command = Command(operation: .uninstall(c, zap: true))
        }
      }
    } label: {
      Image(systemName: "ellipsis.circle").font(.title3)
    }
    .menuStyle(.borderlessButton).menuIndicator(.hidden).fixedSize().disabled(!library.idle)
    .accessibilityLabel("Actions for " + c.name).help("Release information and update controls")
  }
  func snooze(_ days: Int) {
    if let date = Calendar.current.date(byAdding: .day, value: days, to: Date()) {
      library.hold(c, until: date)
    }
  }
}

struct Snooze: View {
  let library: Library
  let c: Cask
  @LocalState private var date = Date().addingTimeInterval(86400)
  var body: some View {
    VStack(alignment: .leading, spacing: 18) {
      Text("Snooze " + c.name).font(.title2.bold())
      DatePicker("Resume updates", selection: $date, in: Date()...)
      HStack {
        Spacer()
        Button("Cancel") { library.snoozing = nil }.keyboardShortcut(.cancelAction)
        Button("Snooze") {
          library.hold(c, until: date)
          library.snoozing = nil
        }.buttonStyle(.borderedProminent)
      }
    }.padding(24)
  }
}

struct Review: View {
  let library: Library
  let action: Command
  var compact = false
  var cancel: () -> Void
  var confirm: () -> Void
  @LocalState private var runningTargets = [String]()
  @LocalState private var existingRunning = false
  var body: some View {
    VStack(alignment: .leading, spacing: 14) {
      Text(action.title + "?").font(.title2.bold())
      Text(action.detail).fixedSize(horizontal: false, vertical: true)
      if library.inv.noQuit && !action.targets.isEmpty {
        Text("Homebrew is configured to leave running apps open. Close them first.")
          .foregroundStyle(amber)
      }
      if !runningTargets.isEmpty {
        Label(
          "Running now · " + runningTargets.joined(separator: ", "),
          systemImage: "exclamationmark.triangle.fill"
        ).foregroundStyle(amber).fixedSize(horizontal: false, vertical: true)
      }
      ScrollView {
        VStack(alignment: .leading, spacing: 8) {
          ForEach(action.targets) { c in
            Text(c.name + " · " + c.installed + " → " + c.latest)
            if let deps = c.dependsOn?.summary {
              Text(deps).font(.caption).foregroundStyle(.secondary)
            }
            if let caveats = c.caveats {
              Text("Caveats · " + caveats).font(.caption).foregroundStyle(amber)
            }
          }
          if case .install(let plan, _) = action.operation {
            Text(plan.app.target + " · " + plan.app.version).bold()
            if let deps = plan.app.dependsOn?.summary {
              Text(deps).font(.caption).foregroundStyle(.secondary)
            }
            if let caveats = plan.app.caveats {
              Text("Caveats · " + caveats).font(.caption).foregroundStyle(amber)
            }
            if let app = plan.existing {
              Text(app.path + " · " + app.version)
              Text("Bundle ID · " + app.bundleID)
              if existingRunning {
                Text("Running now · Quit the app before adopting.").foregroundStyle(amber)
              }
            }
            if let site = plan.app.homepage { Link(site.absoluteString, destination: site) }
            Text(plan.preview).font(.system(.caption, design: .monospaced))
          }
          if case .reinstall(let c) = action.operation {
            Text(c.target + " · " + c.installed).bold()
            if let deps = c.dependsOn?.summary {
              Text(deps).font(.caption).foregroundStyle(.secondary)
            }
            if let caveats = c.caveats {
              Text("Caveats · " + caveats).font(.caption).foregroundStyle(amber)
            }
          }
          if case .uninstall(let c, let zap) = action.operation {
            Text(c.target + " · " + c.installed).bold()
            if !c.path.isEmpty { Text(c.path).font(.caption).foregroundStyle(.secondary) }
            if let caveats = c.caveats {
              Text("Caveats · " + caveats).font(.caption).foregroundStyle(amber)
            }
            Text("HOMEBREW_NO_AUTOREMOVE=1 · Unused dependencies will be kept.").font(.caption)
            if zap {
              if c.zapPaths.isEmpty {
                Text("No extra zap paths declared in cask metadata.").font(.caption)
                  .foregroundStyle(.secondary)
              } else {
                Text("Declared zap paths:\n" + c.zapPaths.joined(separator: "\n"))
                  .font(.system(.caption, design: .monospaced)).foregroundStyle(amber)
              }
            }
          }
          Text(action.text).font(.system(.callout, design: .monospaced))
          if case .cleanup = action.operation {
            Text("HOMEBREW_NO_AUTOREMOVE=1 · Unused dependencies will be kept.").font(.caption)
            Text(library.health?.preview ?? "").font(.caption)
          }
        }.textSelection(.enabled).frame(maxWidth: .infinity, alignment: .leading)
      }.frame(height: compact ? 115 : 208).padding(10).background(
        Color.primary.opacity(0.055), in: RoundedRectangle(cornerRadius: 9))
      HStack {
        Spacer()
        Button("Cancel", action: cancel).keyboardShortcut(.cancelAction)
        if case .uninstall = action.operation {
          Button(action.title, role: .destructive, action: confirm).buttonStyle(.borderedProminent)
            .tint(.red).disabled(!library.busy.isEmpty)
        } else {
          Button(action.title, action: confirm).buttonStyle(.borderedProminent).disabled(
            !library.busy.isEmpty)
        }
      }
    }.padding(compact ? 16 : 24).frame(width: compact ? 360 : 500)
      .task(id: action.id) {
        switch action.operation {
        case .upgrade(let list):
          runningTargets = list.filter(\.isRunning).map(\.name)
        case .reinstall(let c), .uninstall(let c, _):
          runningTargets = c.isRunning ? [c.name] : []
        default:
          runningTargets = []
        }
        if case .install(let plan, _) = action.operation, let app = plan.existing {
          existingRunning = NSWorkspace.shared.runningApplications.contains {
            $0.bundleIdentifier == app.bundleID
          }
        } else {
          existingRunning = false
        }
      }
  }
}

struct QueueView: View {
  let library: Library
  var body: some View {
    if library.jobs.isEmpty {
      ContentUnavailableView(
        "No upgrades queued", systemImage: "list.bullet.rectangle",
        description: Text("Choose apps in Updates to start a queue."))
    } else {
      let count = library.jobs.filter {
        $0.state == .done || $0.state == .failed || $0.state == .skipped
      }.count
      ProgressView(value: Double(count), total: Double(library.jobs.count)) {
        Text("\(count) of \(library.jobs.count) finished")
      }.padding(.bottom, 15)
      List(library.jobs) { job in
        HStack {
          AppIcon(c: job.cask).frame(width: 36, height: 36)
          VStack(alignment: .leading) {
            Text(job.cask.name).bold()
            Text(job.cask.installed + " → " + job.cask.latest).font(.caption).foregroundStyle(
              .secondary)
          }
          Spacer()
          if job.state == .running { ProgressView().controlSize(.small) }
          Text(job.state.rawValue).foregroundStyle(
            job.state == .failed ? Color.red : job.state == .done ? Color.green : Color.secondary)
          if job.state == .failed {
            Button("Retry") { library.retry(job) }.disabled(
              !library.idle || !library.ready.contains { $0.target == job.id })
          }
        }.padding(.vertical, 6)
      }.listStyle(.plain)
      Button("View command output") { library.page = .history }
    }
  }
}

struct CaskInspector: View {
  let library: Library
  let c: Cask
  @LocalState private var copied = false

  private var terminalCommand: String {
    if library.eligible(c) {
      return "brew " + BrewCommand.upgrade([c]).arguments.joined(separator: " ")
    }
    return "brew info --cask " + c.target
  }

  var body: some View {
    ScrollView {
      VStack(alignment: .leading, spacing: 16) {
        HStack(alignment: .top, spacing: 12) {
          AppIcon(c: c).frame(width: 44, height: 44)
          VStack(alignment: .leading, spacing: 4) {
            Text(c.name).font(.title3.bold())
            Text(c.target).font(.caption.monospaced()).foregroundStyle(.secondary)
              .textSelection(.enabled)
          }
          Spacer()
          Button {
            library.inspecting = nil
          } label: {
            Image(systemName: "xmark.circle.fill").foregroundStyle(.secondary)
          }.buttonStyle(.plain).help("Close inspector")
        }

        if !c.desc.isEmpty {
          Text(c.desc).font(.callout).foregroundStyle(.secondary)
            .fixedSize(horizontal: false, vertical: true)
        }

        Divider()

        VStack(alignment: .leading, spacing: 8) {
          Text("Details").font(.headline)
          detailRow("Installed", c.installed, mono: true)
          detailRow("Latest", c.latest, mono: true, highlight: c.outdated)
          if let date = c.installedDate {
            detailRow("Installed on", date.formatted(date: .abbreviated, time: .omitted))
          }
          detailRow("Source", c.tap + (c.isThirdParty ? " (Third-party)" : ""))
          detailRow(
            "Updates",
            (c.automatic ? "Self-updating" : "Standard")
              + (c.pinned ? " · Pinned" : "")
              + (c.disabled ? " · Disabled" : "")
              + (c.deprecated ? " · Deprecated" : ""))
          if !c.path.isEmpty {
            HStack(alignment: .top) {
              Text("Location").foregroundStyle(.secondary).frame(width: 84, alignment: .leading)
              VStack(alignment: .leading, spacing: 4) {
                Text(c.path).font(.caption.monospaced()).textSelection(.enabled)
                Button("Show in Finder") {
                  NSWorkspace.shared.activateFileViewerSelecting([URL(fileURLWithPath: c.path)])
                }.buttonStyle(.link).font(.caption)
              }
            }.font(.callout)
          }
          if let home = c.homepage {
            HStack(alignment: .top) {
              Text("Homepage").foregroundStyle(.secondary).frame(width: 84, alignment: .leading)
              Link(home.host ?? home.absoluteString, destination: home)
            }.font(.callout)
          }
          if let notes = c.notes {
            HStack(alignment: .top) {
              Text("Releases").foregroundStyle(.secondary).frame(width: 84, alignment: .leading)
              Link("Release Notes ↗", destination: notes)
            }.font(.callout)
          }
        }

        if let deps = c.dependsOn?.summary {
          Divider()
          VStack(alignment: .leading, spacing: 6) {
            Text("Dependencies").font(.headline)
            Text(deps).font(.callout).foregroundStyle(.secondary)
              .fixedSize(horizontal: false, vertical: true)
          }
        }

        if let caveats = c.caveats {
          Divider()
          VStack(alignment: .leading, spacing: 6) {
            Text("Caveats").font(.headline)
            Text(caveats).font(.callout).foregroundStyle(amber)
              .textSelection(.enabled).fixedSize(horizontal: false, vertical: true)
          }
        }

        Divider()

        VStack(alignment: .leading, spacing: 8) {
          HStack {
            Label("Terminal command", systemImage: "terminal").font(.caption.weight(.semibold))
              .foregroundStyle(.secondary)
            Spacer()
            Button(copied ? "Copied" : "Copy") {
              NSPasteboard.general.clearContents()
              NSPasteboard.general.setString(terminalCommand, forType: .string)
              copied = true
              Task {
                try? await Task.sleep(for: .seconds(1.5))
                copied = false
              }
            }.buttonStyle(.borderless).font(.caption)
          }
          Text(terminalCommand).font(.system(.caption, design: .monospaced))
            .textSelection(.enabled).frame(maxWidth: .infinity, alignment: .leading)
            .padding(10).background(Color.primary.opacity(0.05), in: RoundedRectangle(cornerRadius: 8))
        }

        Divider()

        VStack(spacing: 8) {
          if library.eligible(c) {
            Button {
              library.stage([c])
            } label: {
              Text("Upgrade…").frame(maxWidth: .infinity)
            }.buttonStyle(.borderedProminent).disabled(!library.idle)
          }
          HStack(spacing: 8) {
            if !c.disabled {
              Button("Reinstall…") {
                library.command = Command(operation: .reinstall(c))
              }.frame(maxWidth: .infinity).disabled(!library.idle)
            }
            Button(c.pinned ? "Unpin…" : "Pin…") {
              library.command = Command(operation: .pin(c))
            }.frame(maxWidth: .infinity).disabled(!library.idle)
          }
          Button(role: .destructive) {
            library.command = Command(operation: .uninstall(c, zap: false))
          } label: {
            Text("Uninstall…").frame(maxWidth: .infinity)
          }.disabled(!library.idle)
        }
      }.padding(.horizontal, 18).padding(.top, 31).padding(.bottom, 18)
    }.background(Color(nsColor: .windowBackgroundColor))
  }

  private func detailRow(
    _ label: String, _ value: String, mono: Bool = false, highlight: Bool = false
  ) -> some View {
    HStack(alignment: .top) {
      Text(label).foregroundStyle(.secondary).frame(width: 84, alignment: .leading)
      Text(value)
        .font(mono ? .system(.callout, design: .monospaced) : .callout)
        .foregroundStyle(highlight ? amber : .primary)
        .textSelection(.enabled)
      Spacer(minLength: 0)
    }.font(.callout)
  }
}
