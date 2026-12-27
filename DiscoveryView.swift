import SwiftUI

struct DiscoveryView: View {
  @Bindable var library: Library
  @LocalState private var limit = 50
  private var data: Discovery { library.discovery }
  private var search: String { library.query.trimmingCharacters(in: .whitespacesAndNewlines) }
  private var outside: [LocalApp] {
    data.outside.filter {
      search.isEmpty || ($0.name + " " + $0.bundleID).localizedCaseInsensitiveContains(search)
    }
    .sorted { priority($0) < priority($1) }
  }
  private func priority(_ app: LocalApp) -> Int {
    if data.candidate(for: app) != nil { return 0 }
    return app.protectedApp ? 2 : 1
  }
  private var results: [CatalogApp] {
    if search.isEmpty { return data.catalog }
    return data.catalog.filter {
      ($0.name + " " + $0.id + " " + $0.summary).localizedCaseInsensitiveContains(search)
    }
    .sorted { rank($0) < rank($1) }
  }
  private func rank(_ app: CatalogApp) -> Int {
    let key = search.lowercased()
    if app.id == key || app.name.lowercased() == key { return 0 }
    return app.name.lowercased().hasPrefix(key) ? 1 : 2
  }
  var body: some View {
    VStack(alignment: .leading, spacing: 14) {
      Picker("Browse", selection: $library.catalogMode) {
        Text("Outside Homebrew · " + String(data.outside.count)).tag(false)
        Text("App catalog · " + String(data.catalog.count)).tag(true)
      }.labelsHidden().pickerStyle(.segmented).controlSize(.large)
      HStack {
        Image(systemName: "magnifyingglass").foregroundStyle(.secondary)
        TextField(
          library.catalogMode ? "Search apps, casks or descriptions" : "Search local apps",
          text: $library.query
        ).textFieldStyle(.plain)
        if !search.isEmpty {
          Button {
            library.query = ""
          } label: {
            Image(systemName: "xmark.circle.fill")
          }.buttonStyle(.plain)
        }
      }.padding(10).background(Color.primary.opacity(0.05), in: RoundedRectangle(cornerRadius: 9))
      if !library.discoveryMessage.isEmpty {
        Label(library.discoveryMessage, systemImage: "checkmark.circle.fill").foregroundStyle(
          .green)
      }
      if let issue = data.issue {
        Text(issue).foregroundStyle(amber).fixedSize(horizontal: false, vertical: true)
      }
      if data.checked == nil {
        ProgressView("Reading applications and cask metadata…").frame(
          maxWidth: .infinity, maxHeight: .infinity)
      } else if library.catalogMode {
        catalog
      } else {
        local
      }
    }
    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
    .task(id: library.busy) {
      if library.idle && data.checked == nil { library.discover() }
    }
    .onChange(of: library.catalogMode) {
      library.query = ""
      limit = 50
    }
    .onChange(of: library.query) { limit = 50 }
  }

  var local: some View {
    let items = outside
    let eligible = items.filter { data.candidate(for: $0) != nil }.count
    return VStack(alignment: .leading, spacing: 9) {
      if !data.catalog.isEmpty {
        HStack {
          Image(systemName: "arrow.triangle.2.circlepath.circle.fill").font(.title).foregroundStyle(
            amber)
          VStack(alignment: .leading, spacing: 4) {
            Text("\(eligible) " + (eligible == 1 ? "adoption candidate" : "adoption candidates"))
              .font(.headline)
            Text(
              "Review a matching cask to let Homebrew manage an existing app. Nothing changes until you approve."
            ).font(.callout).foregroundStyle(.secondary).fixedSize(
              horizontal: false, vertical: true)
          }
          Spacer()
        }.padding(13).background(amber.opacity(0.09), in: RoundedRectangle(cornerRadius: 12))
      }
      if items.isEmpty {
        ContentUnavailableView(
          search.isEmpty ? "No outside apps found" : "No matches", systemImage: "magnifyingglass")
      } else {
        ScrollView {
          LazyVStack(spacing: 0) {
            ForEach(items) { app in
              HStack(spacing: 12) {
                Image(nsImage: IconCache.icon(for: app.path)).resizable().frame(
                  width: 40, height: 40)
                VStack(alignment: .leading, spacing: 4) {
                  HStack {
                    Text(app.name).font(.headline)
                    Text(app.version).font(.caption).foregroundStyle(.secondary)
                  }
                  Text(app.path).font(.caption).foregroundStyle(.secondary).lineLimit(1)
                    .truncationMode(.middle).help(app.path)
                }
                Spacer()
                if let c = data.candidate(for: app) {
                  VStack(alignment: .trailing, spacing: 3) {
                    Text(c.id).fontWeight(.medium)
                    Text("Cask " + c.version).font(.caption).foregroundStyle(.secondary)
                  }
                  Button("Review Adoption…") { library.prepare(c, existing: app) }.buttonStyle(
                    .borderedProminent
                  ).disabled(!library.idle)
                } else {
                  Text(reason(app)).foregroundStyle(.secondary).font(.callout).help(
                    explanation(app))
                }
                Button {
                  NSWorkspace.shared.activateFileViewerSelecting([URL(fileURLWithPath: app.path)])
                } label: {
                  Image(systemName: "folder")
                }.buttonStyle(.borderless).help("Show in Finder")
              }.padding(.horizontal, 5).frame(height: 63)
              Divider()
            }
          }
        }.id(search).frame(maxWidth: .infinity, maxHeight: .infinity)
      }
      Text(
        "Scans /Applications and ~/Applications. App Store and Apple apps stay with their original updater."
      ).font(.caption).foregroundStyle(.secondary)
    }.frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
  }
  func reason(_ app: LocalApp) -> String {
    if app.receipt { return "App Store" }
    if app.protectedApp { return "Apple app" }
    if data.catalog.isEmpty { return "Not checked" }
    return data.matches[app.path]?.isEmpty == false ? "Unverified match" : "No supported cask"
  }
  func explanation(_ app: LocalApp) -> String {
    let names = (data.matches[app.path] ?? []).map(\.id)
    if names.isEmpty { return reason(app) }
    return names.joined(separator: ", ")
      + " · Adoption requires one match with the same bundle ID, filename and a supported location."
  }
  var catalog: some View {
    let apps = results
    return VStack(alignment: .leading, spacing: 8) {
      Text("Official single-app casks · \(apps.count) results").font(.callout).foregroundStyle(
        .secondary)
      if apps.isEmpty {
        ContentUnavailableView(
          data.catalog.isEmpty ? "Catalog unavailable" : "No supported casks found",
          systemImage: "magnifyingglass")
      } else {
        ScrollView {
          LazyVStack(spacing: 0) {
            ForEach(Array(apps.prefix(limit))) { c in
              HStack(spacing: 12) {
                Text(String(c.name.prefix(1)).uppercased()).font(
                  .system(size: 18, weight: .semibold, design: .rounded)
                ).foregroundStyle(amber).frame(width: 38, height: 38).background(
                  amber.opacity(0.1), in: RoundedRectangle(cornerRadius: 10))
                VStack(alignment: .leading, spacing: 4) {
                  HStack {
                    Text(c.name).font(.headline)
                    Text(c.id).font(.caption).foregroundStyle(.secondary)
                  }
                  Text(c.summary).font(.callout).foregroundStyle(.secondary).help(c.summary)
                }.lineLimit(1)
                Spacer()
                Text(c.version).font(.caption.monospaced()).lineLimit(1).frame(
                  maxWidth: 115, alignment: .trailing
                ).help(c.version)
                if library.inv.casks.contains(where: { $0.id == c.id })
                  || data.managed.contains(c.destination)
                {
                  Text("Managed").foregroundStyle(.secondary)
                } else if let local = data.outside.first(where: c.related) {
                  if data.candidate(for: local)?.id == c.id {
                    Button("Review Adoption…") { library.prepare(c, existing: local) }.disabled(
                      !library.idle)
                  } else {
                    Text("On this Mac").foregroundStyle(.secondary).help(reason(local))
                  }
                } else {
                  Button("Install…") { library.prepare(c) }.buttonStyle(.borderedProminent)
                    .disabled(!library.idle)
                }
                if let url = c.homepage {
                  Link(destination: url) { Image(systemName: "arrow.up.right.square") }.help(
                    "Publisher website")
                }
              }.padding(.horizontal, 5).frame(height: 62)
              Divider()
            }
            if apps.count > limit { Button("Show more apps") { limit += 50 }.padding() }
          }
        }.id(search).frame(maxWidth: .infinity, maxHeight: .infinity)
      }
    }.frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
  }
}
