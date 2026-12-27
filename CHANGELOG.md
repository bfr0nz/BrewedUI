# BrewedUI changes

These milestones describe the source in this repository. Version numbers refer to the app, not downloadable installers.

## 0.6.0 · Complete cask lifecycle

### Uninstall, reinstall and review context

- Uninstall casks from the row menu or detail inspector (`brew uninstall --cask`), or choose **Uninstall & Zap…** (`--zap`) with a destructive confirmation showing declared zap paths and `HOMEBREW_NO_AUTOREMOVE=1`.
- Reinstall casks (`brew reinstall --cask --yes`) with running-app warnings and confirmation.
- Surface Homebrew `caveats` and `depends_on` requirements (macOS version, formulae and casks) directly in the Review confirmation sheet before installing, upgrading, reinstalling or uninstalling.

### Inspector, filtering, Brewfile export and taps

- Click any cask row in **Installed**, **Updates** or **Greedy settings** to open a collapsible detail inspector showing description, install date, tap source, app location (with Finder reveal), dependencies, caveats, a copyable Terminal command and quick actions.
- Filter **Installed** casks with quick segmented pills (**All**, **Updates**, **Held & Pinned**, **Third-party**, **Self-updating**) and search across app descriptions in addition to names and tokens.
- Export installed casks to a `Brewfile` (`brew bundle dump --cask --file=-`) from the **Installed** header using the native macOS Save panel.
- List installed Homebrew taps (`brew tap-info --json=v1 --installed`) in **Health** with Official/Third-party badges, cask/formula counts and HTTPS repository links.

### Fixes

- Fixed a window layout glitch where `NavigationSplitView` could shift the sidebar and Discover content upward under the titlebar; moved to a deterministic `HStack` layout with a native sidebar `List` and right-hand inspector column.
- Isolated `stderr` warnings from `brew bundle dump` so exported `Brewfile`s always stay valid Ruby.

## 0.5.1 · Hardening, stability and native polish

### Hardening and reliability

- Validate both `/Applications` and `~/Applications` app paths for installed casks so adopted user-folder apps display icons and running-app warnings.
- Launch the symlink-resolved Homebrew binary after checking executable and parent directory permissions, standardize inherited `XDG_CONFIG_HOME`, and require a valid host on `https` publisher links.
- Stream-cap the official cask catalog download at 64 MiB while restricting redirects to the official HTTPS host, and preserve the in-memory catalog on transient Homebrew inventory errors.
- Add automatic timeouts for read-only Homebrew queries and clean subprocess cancellation on task cancel.
- Add a brief grace delay after waking from sleep before running overdue update checks, clean up wake observers on deallocation, persist expired snooze cleanup, align button disabled states with the shared idle guard, and keep cached-launch activity entries without overwriting earlier logs.

### Native Apple Silicon architecture

- Migrate shared state and scheduling from Combine/`ObservableObject` to Swift's `@Observable` framework for fine-grained view updates.
- Upgrade the main window to a native `NavigationSplitView` sidebar with keyboard navigation, badges and descriptive menu bar VoiceOver labels.
- Switch Homebrew inventory, outdated checks and catalog parsing to typed `Codable` models, use type-safe enums for greedy modes and overrides, move running-app checks out of `Review` view rendering, precompute adoption candidates and cache local app icons.
- Replace `sed` source patching in isolated integration tests with a compile-time `TEST_FIXTURE` flag (zero runtime overrides in the shipping binary).

## 0.5.0 · Discover and install

### Discover

- Scan both Applications folders on demand. Search local apps by name or bundle ID and reveal a copy in Finder.
- Search supported official single-app casks by name, token or description. See what Homebrew already manages and which apps are present locally.
- Match apps on your Mac. If a catalog refresh fails, keep the last catalog in memory and show a warning.

### Installation and adoption

- Preview a new install or ask Homebrew to adopt a matching app in its current folder. Review one app at a time, including its destination, possible helpers and exact command.
- Withhold adoption for ambiguous matches, duplicate copies, Apple apps and apps with App Store receipts. Block regular installation when a related copy is detected.
- Recheck local metadata, cask details and the dry run after approval. Stop on a changed plan and verify the official cask appears in the refreshed inventory before reporting success.

### Reliability and testing

- Wait asynchronously for the Homebrew process to exit, even if its output streams close early.
- Run isolated integration scenarios from `./test.sh`, including cancellation, changed previews, failed installs, adoption, offline recovery and large command output.

This is a source preview for Apple Silicon Macs running macOS 14 or later. See the [build instructions](README.md#build-on-your-mac) and [adoption guide](docs/USER_GUIDE.md#discover-and-adopt-apps).

## 0.4.1 · Homebrew compatibility

- Compare standard and greedy update results, including self-updating apps Homebrew can check directly.
- Add Self-updating and Latest modes. Show full tap names and distinguish disabled casks and skipped commands.
- Explain cask name collisions in Health and preserve Homebrew’s original output.
- Respect additional Homebrew environment settings and request analytics opt-out for child commands.

## 0.4.0 · Choose what to upgrade

Selective upgrades, running-app warnings, retryable queues, release links, pinning, skip and snooze controls. The mug opens an interactive popover. Health adds diagnostics, cache estimates and a confirmed cleanup preview.

## 0.3.0 · Scheduled checks

Optional notifications, login startup, configurable intervals and overdue checks on wake.

## 0.2.0 · Native menu bar

A shared dashboard and menu bar model, explicit ARM64 builds, Hardened Runtime and a restricted Homebrew command runner.

## 0.1.0 · First dashboard

Installed casks, version comparisons, individual and bulk upgrades, greedy preferences and session activity.
