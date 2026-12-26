# BrewedUI

**Homebrew cask updates, right in your Mac’s menu bar.**

See which apps have updates, compare versions, and choose what to upgrade before Homebrew closes anything. BrewedUI is a native SwiftUI app for Apple Silicon Macs, including MacBook Air and MacBook Pro.

[Build on your Mac](#build-on-your-mac) · [User guide](docs/USER_GUIDE.md) · [Design principles](PRINCIPLES.md) · [Homebrew compatibility](HOMEBREW_COMPATIBILITY.md)

![BrewedUI in dark mode with two apps selected, one snoozed and one release skipped](docs/images/updates.png)

*BrewedUI 0.4.1 · Preview images use sample apps, versions and diagnostic results.*

## Pick the right moment to upgrade

<picture><img align="right" width="286" src="docs/images/menu.png" alt="Menu bar popover with individual upgrades, Upgrade All and a shortcut to Health"></picture>

**In the middle of a call?** Snooze your browser until tomorrow, select the apps you can close, and review the exact commands before they run.

**Waiting for a fix?** Skip one release or pin a cask in Homebrew. Open publisher release notes where available.

**Have a minute between meetings?** Click the mug to see what’s ready, check again, or approve an upgrade without opening the main window.

**Prefer to set your own schedule?** Choose hourly, every six hours, daily, weekly, or manual checks. Optional notifications tell you about newly eligible versions. Upgrades always wait for approval.

<br clear="right">

## Built for Apple Silicon

- **Native first.** Swift 6, SwiftUI and AppKit compile to ARM64. The dashboard and menu bar share one queue. Scheduled checks sleep between runs and need no separate daemon.
- **Privacy first.** No account, app analytics or tracking. Preferences stay on your Mac. BrewedUI asks Homebrew to disable analytics for the commands it runs.
- **You decide.** Set greedy updates globally or per app, see when a target is running, and inspect each command. Retry a failed upgrade without repeating the others.

Read [how these principles shape the app](PRINCIPLES.md) and [what BrewedUI reads and runs](PRIVACY.md).

## See what Homebrew can clean up

A large cache doesn’t tell you how much space you can reclaim. **Health** shows both numbers, explains common doctor warnings and lists missing or unused dependencies. Review the dry run before approving cleanup.

![Health in light mode comparing 2.4 GB of cache with 364 MB of estimated savings](docs/images/health.png)

## Build on your Mac

**0.4.1 is a source preview.** The build script creates a locally signed app. There is no notarized download or BrewedUI cask in this release.

You’ll need an Apple Silicon Mac running macOS 14 or later, [Homebrew](https://brew.sh/) at `/opt/homebrew/bin/brew`, and a Swift 6 toolchain with the macOS SDK. If Apple’s Command Line Tools are missing, run `xcode-select --install` and finish the installation first.

```sh
git clone https://github.com/bfr0nz/BrewedUI.git
cd BrewedUI
./build.sh
open BrewedUI.app
```

Start with **Installed** to see apps managed as Homebrew casks. Press **⌘R** to check for updates. **Update Homebrew** refreshes Homebrew and its taps. **Upgrade All** targets every eligible cask across your library, including apps hidden by search.

Close the window to keep the mug in your menu bar. Quit BrewedUI to stop scheduled checks.

## Explore the project

- [User guide](docs/USER_GUIDE.md) covers the five update modes, holds, notifications and troubleshooting.
- [Compatibility notes](HOMEBREW_COMPATIBILITY.md) map the interface to Homebrew commands and explain their limits.
- [Development guide](CONTRIBUTING.md) covers the code, tests and contribution workflow.
- [What changed](CHANGELOG.md) follows the project through 0.4.1.
- [Report a bug or suggest a feature](https://github.com/bfr0nz/BrewedUI/issues). Remove private paths and credentials before sharing output.

BrewedUI is an independent project for managing installed casks. Formula management and discovering new apps are outside this preview.
