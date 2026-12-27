import SwiftUI

struct HealthView: View {
  let library: Library
  var body: some View {
    ScrollView {
      VStack(alignment: .leading, spacing: 16) {
        HStack {
          VStack(alignment: .leading, spacing: 5) {
            Label(
              "Homebrew " + (library.health?.version ?? library.inv.version),
              systemImage: "terminal"
            ).font(.headline)
            Text(Brew.path).font(.system(.callout, design: .monospaced)).foregroundStyle(.secondary)
          }
          Spacer()
          Button("Run Diagnostics") { library.diagnose() }.disabled(!library.idle)
        }
        if let h = library.health {
          HStack(spacing: 12) {
            stat("Runtime", h.platform, "cpu")
            stat("Cache on disk", h.cache, "internaldrive").help(h.path)
            stat("Reclaimable", h.reclaimable, "trash")
          }
          Text("Diagnostics").font(.title3.bold()).padding(.top, 4)
          ForEach(h.reports) { report in
            DisclosureGroup {
              if let summary = report.summary {
                Text(summary).textSelection(.enabled).frame(
                  maxWidth: .infinity, alignment: .leading
                ).padding(.vertical, 8)
                DisclosureGroup("Original Homebrew output") { raw(report) }
              } else {
                raw(report)
              }
            } label: {
              HStack {
                Text(report.id).fontWeight(.medium)
                Spacer()
                Label(
                  report.advisory
                    ? "Advisory"
                    : report.attention
                      ? "Review" : report.id == "Cleanup preview" ? "Preview" : "Clear",
                  systemImage: report.attention
                    ? "exclamationmark.triangle"
                    : report.id == "Cleanup preview" ? "eye" : "checkmark.circle"
                )
                .foregroundStyle(
                  report.attention
                    ? amber : report.id == "Cleanup preview" ? Color.secondary : Color.green)
              }
            }.padding(.horizontal, 4)
            Divider()
          }
          HStack {
            Text("Checked " + h.checked.formatted()).foregroundStyle(.secondary)
            Spacer()
            Button("Review Cleanup…") { library.command = Command(operation: .cleanup) }.disabled(
              !h.canClean || !library.idle)
          }
          if !h.taps.isEmpty {
            Text("Installed Taps").font(.title3.bold()).padding(.top, 8)
            ForEach(h.taps) { tap in
              HStack {
                VStack(alignment: .leading, spacing: 3) {
                  HStack(spacing: 8) {
                    Text(tap.name).fontWeight(.medium)
                    Text(tap.official ? "Official" : "Third-party")
                      .font(.caption)
                      .padding(.horizontal, 6).padding(.vertical, 2)
                      .background(
                        (tap.official ? Color.green : amber).opacity(0.14), in: Capsule()
                      )
                      .foregroundStyle(tap.official ? Color.green : amber)
                  }
                  Text(
                    "\(tap.caskCount) \(tap.caskCount == 1 ? "cask" : "casks") · \(tap.formulaCount) \(tap.formulaCount == 1 ? "formula" : "formulae")"
                  ).font(.caption).foregroundStyle(.secondary)
                }
                Spacer()
                if let url = tap.remote {
                  Link(destination: url) { Image(systemName: "arrow.up.right.square") }
                    .help(url.absoluteString)
                }
              }.padding(.horizontal, 4)
              Divider()
            }
          }
        }
        Text(
          "Diagnostics check Homebrew, missing and unused dependencies, and cleanup candidates. Nothing is removed during a scan."
        ).font(.callout).foregroundStyle(.secondary)
      }.padding(.vertical, 8).padding(.horizontal, 4)
    }.task(id: library.busy) { if library.health == nil && library.idle { library.diagnose() } }
  }
  func raw(_ report: Report) -> some View {
    Text(report.body).font(.system(.callout, design: .monospaced)).textSelection(.enabled).frame(
      maxWidth: .infinity, alignment: .leading
    ).padding(.vertical, 10)
  }
  func stat(_ name: String, _ value: String, _ image: String) -> some View {
    VStack(alignment: .leading, spacing: 10) {
      Label(name, systemImage: image).foregroundStyle(.secondary)
      Text(value).font(.system(size: 16, weight: .semibold, design: .rounded)).lineLimit(2)
        .minimumScaleFactor(0.8)
    }.padding(14).frame(maxWidth: .infinity, minHeight: 95, alignment: .topLeading).background(
      Color.primary.opacity(0.045), in: RoundedRectangle(cornerRadius: 13))
  }
}
