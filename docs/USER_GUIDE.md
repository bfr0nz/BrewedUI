# Using BrewedUI

[Build and open the app](../README.md#build-on-your-mac), then start in **Installed**. A cask is Homebrew’s package definition for an app or other downloadable software. Apps installed outside Homebrew generally won’t appear here.

## Discover and adopt apps

1. Open **Discover**. **Outside Homebrew** compares readable app bundles in `/Applications` and `~/Applications` to Homebrew’s installed app targets. System folders, hidden items, symlinks and nested apps inside packages are excluded. A package installer may manage an app without declaring its target, so this list is a starting point.
2. Choose **Review Adoption…** on a candidate. Check the publisher, local path, bundle ID, version and exact command. Quit the app first. You can cancel here.
3. Choose **Adopt** to ask Homebrew to take over management with `brew install --cask --adopt`. Homebrew may download the package, install dependencies and add command-line helpers. It can reject differing files. BrewedUI never retries with force, deletes your original app or switches to a regular install as a fallback.
4. Check **Installed** after the refresh. Future Homebrew upgrades can replace the app and a later Homebrew uninstall can remove it. Licenses and user data are not transferred by BrewedUI.

### Read the results

Use the search field in **Outside Homebrew** to find an app by name or bundle ID. The folder button reveals that copy in Finder.

| Status | What it means |
| --- | --- |
| **Review Adoption…** | One supported cask matches one local copy. The filename and bundle ID match exactly, and the app sits directly in one of the two Applications folders. Matching metadata cannot verify a publisher’s identity. |
| **Unverified match** | Only part of the metadata matches, there are multiple possibilities, or the app is in a subfolder. Hover over the label for candidate names. |
| **Apple app** or **App Store** | BrewedUI detected an Apple bundle ID or an App Store receipt. Keep using the original updater. |
| **No supported cask** | The current catalog has no related entry. Other taps or package formats may exist. |
| **Not checked** | No catalog was available for comparison. Reconnect and choose **Rescan**. |
| **Managed** | Homebrew already lists this token or app destination. Look in **Installed**. |
| **On this Mac** | A related copy blocks a new install. Inspect it in **Outside Homebrew**. |

### Install a new app

For a new app, open **App catalog**. Search by name, token or description, choose **Install…**, review the preview and confirm. The catalog includes supported, active, single-app casks from Homebrew’s official tap. Standalone package installers, scripts, multi-app bundles and third-party taps are excluded. Review the publisher link before installing.

New installs target `/Applications`. The first 50 results appear immediately. Choose **Show more apps** to expand the list. After you approve, BrewedUI repeats the checks and stops if the plan changed. If Homebrew reports success but the cask is missing from **Installed**, check **Activity** and the destination in Finder before trying again.

Use **Rescan** to refresh the local list and catalog after moving an app. If the catalog and local Homebrew definitions disagree, review **Update Homebrew** in Installed, then rescan. Check **Activity** for failure details.

## Your first update

1. Press **⌘R** to check. Search by app name, Homebrew token or description, and use the filter bar on **Installed** (**All**, **Updates**, **Held & Pinned**, **Third-party**, **Self-updating**) to narrow the list. Click any cask row to open the right-hand detail inspector with its install date, location, dependencies, caveats and copyable Terminal command. Third-party apps show their full tap name.
2. Open **Updates**. Select the apps you want, then choose **Upgrade Selected**. If an app needs to stay open, use its **…** menu to snooze it.
3. Review the versions, running-app warnings and commands. Cancel to leave everything as it was, or approve to start the queue.
4. Follow **Upgrade queue** and open **Activity** for Homebrew output. A skipped job can mean the app has already updated itself.

## Which command should I use?

| Control | Effect |
| --- | --- |
| **⌘R** | Ask Homebrew about available updates. Installed versions come from Homebrew records and may differ from an app’s internal updater. |
| **Update Homebrew** | Run `brew update` to refresh Homebrew and its taps, then check again. |
| **Upgrade Selected** | Review just the apps you selected, including selections hidden by search. |
| **Upgrade All** | Review every eligible cask across the library. Search does not limit this action. |

See the [compatibility notes](../HOMEBREW_COMPATIBILITY.md) for command behavior and limitations.

## Greedy settings

| Mode | Eligible updates before pins and holds |
| --- | --- |
| Homebrew | Follow detected global and per-cask settings. |
| Standard | Use ordinary Homebrew results. These can include self-updating apps with a readable older bundle. |
| Self-updating | Add versioned self-updating apps that require greedy checking. |
| Latest | Add unversioned casks marked `latest`. |
| Greedy | Include both extra groups. |

Set a default in **Greedy settings**. Change individual rows to Standard or Greedy, or select Inherit to follow the default again. A setting enforced by a Homebrew environment file can also affect standard checks. The greedy update check looks for both extra groups, so the Updates list can include more apps than the menu bar count.

## Managing updates

- Use the checkboxes on Updates to choose apps. The header checkbox selects the visible eligible rows. The confirmation lists every target, including selections outside the current search. The mug popover supports individual and bulk upgrades with its own confirmation.
- The row menu opens publisher release notes for supported apps, GitHub releases for repository homepages, or the publisher homepage. No release pages load automatically. A release feed can cover multiple versions.
- Reinstall, Uninstall and **Uninstall & Zap…** are also in the row menu and always show a confirmation sheet with running-app warnings, caveats and declared zap paths before running. Unused dependencies are preserved during uninstall.
- From **Installed**, use the share button in the header to export your installed casks to a `Brewfile` via `brew bundle dump --cask --file=-`.
- Skip applies to the exact Homebrew version. Casks with the literal version latest cannot be skipped by version. Snooze until tomorrow, next week or any future date. Resume from the row menu. Local holds exclude apps from bulk actions, alerts and the menu count. They do not affect Terminal. Pinned casks are managed by Homebrew and may still self-update.
- Running app detection compares application paths and bundle IDs when reviewing upgrades. Background helpers and packages without a known app path may be missed. Save work before approving.
- Upgrade queue runs one approved cask at a time. Progress reflects completed commands. A failed command does not stop later jobs. Retry uses the refreshed inventory and asks again. The queue and Activity are session-only.

## Health

Opening Health runs diagnostics. The dashboard shows the Homebrew runtime, cache allocation estimate, doctor report, missing dependencies, unused dependencies, cleanup preview and installed taps (with Official/Third-party status and repository links). Diagnostics can show local paths. Cache size is not reclaimable space. A successful cleanup dry run with an estimated saving enables review. Cleanup rechecks the preview after confirmation and stops if it differs. Both preview and cleanup disable automatic dependency removal. Unused dependencies are reported only. External changes during Homebrew execution are outside the app’s control.

## Automatic checks

Settings defaults to checks on launch and every six hours. Choose hourly, daily, weekly or manual only. A manual check resets the timer, and overdue checks wait briefly after waking from sleep before contacting Homebrew. In manual mode or with launch checks disabled, startup reads installed metadata and marks statuses unchecked. Closing the window keeps checks running. Quitting stops them. Launch at login is optional and managed through macOS Login Items.

The first outdated query allows an API refresh on Homebrew’s cache interval. The greedy update check can download unversioned artifacts for comparison even when an app is excluded from upgrades. Local taps may require Update Homebrew. Neither brew update nor brew upgrade runs on a timer. Checks pause during command confirmation and resume when dismissed.

The mug shows the eligible count, a refresh symbol while busy, or an exclamation point on failure. Notifications require macOS permission and cover newly eligible versions only. Grant access in Settings or when prompted at the first available update.

## Troubleshooting

| What you see | What to try |
| --- | --- |
| Discover says it is using the last catalog | Matching uses an earlier download from this session. Reconnect and choose **Rescan** for fresh data. |
| Adoption fails or the local app changed | Quit the app, check **Activity** and rescan. If Homebrew rejects the files, keep using the existing copy. Avoid forcing an overwrite. |
| No mug in the menu bar | Look behind macOS’s overflow chevrons and check that BrewedUI is running. |
| A cask is unchecked | Press ⌘R. Manual mode can open with installed metadata only. |
| A doctor advisory mentions two casks with the same name | Expand the advisory. Use the full tap name in Terminal. A warning alone does not establish that two apps are installed. |
| Versions differ from Terminal | Check the [environment and tap notes](../HOMEBREW_COMPATIBILITY.md). Shell functions, private credentials and proxy settings can change results. |
| A check fails | Review Activity, restore network access and check again. Homebrew may use cached metadata. |
| An installer needs interaction | BrewedUI cannot answer terminal prompts. Review the command and run it in Terminal only if you want to proceed. A stalled install or upgrade has no automatic timeout; read-only checks time out automatically. |

See [privacy and permissions](../PRIVACY.md) for local data, notifications and tap trust.
