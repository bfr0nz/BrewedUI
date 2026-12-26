# Working on BrewedUI

Start with the [design principles](PRINCIPLES.md) and [build requirements](README.md#build-on-your-mac). The project uses Swift source files and shell scripts. No Xcode project, package manager or third-party UI library is required.

## Build and test

From the repository root on an Apple Silicon Mac, run these commands.

```sh
./test.sh
./build.sh
codesign --verify --strict --verbose=2 BrewedUI.app
lipo -archs BrewedUI.app/Contents/MacOS/BrewedUI
open BrewedUI.app
```

Expect an ARM64 binary. The build replaces the generated app in the checkout. Quit the previous copy before rebuilding. Keep generated bundles out of commits.

Tests exercise catalog filtering and adoption eligibility and simulate upgrades, holds, retry and cleanup decisions. They also call your real Homebrew for inventory and diagnostics. These checks can access the network and refresh caches. They do not run live upgrades, pin changes or destructive cleanup. Use sample data to exercise pending updates when your Mac is current.

The suite also runs [isolated integration tests](Tests/integration.sh). Run `./Tests/integration.sh` separately to exercise installation, adoption, upgrades, cleanup and failure recovery with a temporary app directory and a simulated Homebrew executable. This command works offline without Homebrew.

## Code map

| Area | Files |
| --- | --- |
| Main window, popover and controls | [App.swift](App.swift), [Popover.swift](Popover.swift), [Controls.swift](Controls.swift) |
| Local discovery, catalog, adoption and install plans | [Discovery.swift](Discovery.swift), [DiscoveryView.swift](DiscoveryView.swift) |
| Shared state, review and queue | [Library.swift](Library.swift), [Management.swift](Management.swift) |
| Homebrew JSON, policy and process execution | [Brew.swift](Brew.swift), [Policy.swift](Policy.swift), [Runner.swift](Runner.swift) |
| Diagnostics and cleanup | [Health.swift](Health.swift), [HealthView.swift](HealthView.swift) |
| Scheduling and preferences | [Schedule.swift](Schedule.swift), [Settings.swift](Settings.swift) |
| Icon, build and test entry points | [Icon.swift](Icon.swift), [build.sh](build.sh), [Tests.swift](Tests.swift), [test.sh](test.sh), [integration scenarios](Tests/Integration.swift), [Homebrew fixture](Tests/fixture-brew.sh) |

## Proposing changes

Branch from `main`. Keep each pull request focused. Describe the user-visible behavior, commands affected and how you tested it. Include sample-data screenshots for UI work. Update both scripts when adding shared Swift files.

For command changes, verify arguments against the [compatibility notes](HOMEBREW_COMPATIBILITY.md) and the installed CLI. Exercise cancellation, empty selections, pins, skipped versions, offline data and partial failures. Never test by changing someone’s installed software without explicit approval.
