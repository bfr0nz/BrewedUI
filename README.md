# BrewedUI

**Discover, install and update Mac apps with Homebrew.**

BrewedUI is a native SwiftUI cask manager for Apple Silicon Macs. Find apps you downloaded yourself, bring eligible ones under Homebrew management, and check for updates from your MacBook’s menu bar. You choose what changes and when.

[Build on your Mac](#build-on-your-mac) · [What’s new in 0.5.0](CHANGELOG.md) · [User guide](docs/USER_GUIDE.md) · [Design principles](PRINCIPLES.md) · [Compatibility](HOMEBREW_COMPATIBILITY.md)

## New in 0.5.0 · Discover

![Discover showing Review Adoption for existing apps and Install for new apps](docs/images/discover.png)

*Discover in 0.5.0. All screenshots use sample data. The update, menu bar and health previews below show 0.4.1.*

**Already have the app?** Open **Discover → Outside Homebrew**. BrewedUI compares your Applications folders with Homebrew’s records and puts adoption candidates first. Choose **Review Adoption…** to see how Homebrew would manage the existing copy in place.

**Looking for something new?** Search **App catalog** by name, cask token or description. Check the publisher’s site, see the destination and review Homebrew’s dry run before installing.

**Changed your mind?** Cancel at the preview. If you approve, BrewedUI checks the plan again and stops if it changed. Homebrew can still decline adoption. BrewedUI never forces a replacement.

[How matching works and what each status means](docs/USER_GUIDE.md#discover-and-adopt-apps)

## Pick the right moment to upgrade

![BrewedUI in dark mode with two apps selected, one snoozed and one release skipped](docs/images/updates.png)

<picture><img align="right" width="286" src="docs/images/menu.png" alt="Menu bar popover with individual upgrades, Upgrade All and a shortcut to Health"></picture>

**In the middle of a call?** Snooze your browser until tomorrow, select the apps you can close, and review the exact commands before they run.

**Waiting for a fix?** Skip one release or pin a cask in Homebrew. Open publisher release notes where available.

**Have a minute between meetings?** Click the mug to see what’s ready, check again, or approve an upgrade without opening the main window.

**Prefer to set your own schedule?** Choose hourly, every six hours, daily, weekly, or manual checks. Optional notifications tell you about newly eligible versions. Upgrades always wait for approval.

<br clear="right">

## Built for Apple Silicon

- **Native first.** Swift 6, SwiftUI (`@Observable` and `NavigationSplitView`) and AppKit compile directly to ARM64. The dashboard and menu bar share one queue. Scheduled checks sleep with timer tolerance between runs and need no separate daemon.
- **Privacy first.** No account, app analytics or tracking. Preferences stay on your Mac. BrewedUI asks Homebrew to disable analytics for the commands it runs.
- **You decide.** Set greedy updates globally or per app, see when a target is running, and inspect each command. Retry a failed upgrade without repeating the others.

Read [how these principles shape the app](PRINCIPLES.md) and [what BrewedUI reads and runs](PRIVACY.md).

## See what Homebrew can clean up

A large cache doesn’t tell you how much space you can reclaim. **Health** shows both numbers, explains common doctor warnings and lists missing or unused dependencies. Review the dry run before approving cleanup.

![Health in light mode comparing 2.4 GB of cache with 364 MB of estimated savings](docs/images/health.png)

## Build on your Mac

**0.5.0 is a source preview.** The build script creates a locally signed app. There is no notarized download or BrewedUI cask in this release.

You’ll need an Apple Silicon Mac running macOS 14 or later, [Homebrew](https://brew.sh/) at `/opt/homebrew/bin/brew`, and a Swift 6 toolchain with the macOS SDK. If Apple’s Command Line Tools are missing, run `xcode-select --install` and finish the installation first.

```sh
git clone https://github.com/bfr0nz/BrewedUI.git
cd BrewedUI
./build.sh
open BrewedUI.app
```

Already building from this checkout? Quit BrewedUI, run `git pull --ff-only` on `main`, then rerun `./build.sh` and `open BrewedUI.app`. If you keep a copy in Applications, replace it with the new build.

Start with **Installed** to see apps managed as Homebrew casks. Press **⌘R** to check for updates. **Update Homebrew** refreshes Homebrew and its taps. **Upgrade All** targets every eligible cask across your library, including apps hidden by search.

Close the window to keep the mug in your menu bar. Quit BrewedUI to stop scheduled checks.

## Explore the project

- [User guide](docs/USER_GUIDE.md) covers installation, adoption, the five update modes, holds, notifications and troubleshooting.
- [Compatibility notes](HOMEBREW_COMPATIBILITY.md) map the interface to Homebrew commands and explain their limits.
- [Development guide](CONTRIBUTING.md) covers the code, tests and contribution workflow.
- [What changed](CHANGELOG.md) follows the project through 0.5.0.
- [Report a bug or suggest a feature](https://github.com/bfr0nz/BrewedUI/issues). Remove private paths and credentials before sharing output.

BrewedUI is an independent project for Homebrew casks. Formula management is outside this preview.
