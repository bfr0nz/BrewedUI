# Privacy and permissions

BrewedUI has no account system, analytics service, advertising SDK or remote backend. You can use it with notifications and login startup turned off.

## What stays on your Mac

- macOS preferences store the check schedule, alert choices, greedy overrides, skipped releases, snooze dates and which versions have been announced.
- The app reads Homebrew inventory, local app icons and running application information. It checks selected Homebrew settings in environment files and literal exports in local zsh startup files. It does not execute those shell files.
- Health reads the Homebrew cache location and estimates allocated space under the usual user cache directory. Activity retains bounded command output in memory for the current session. Output can contain local paths, package names and URLs.
- If you opt in, macOS notifications may show app names on your Lock Screen. Launch at login uses the macOS Login Items service.

## When the network is used

Opening Discover downloads the [official cask catalog](https://formulae.brew.sh/api/cask.json) over HTTPS using an ephemeral session, restricting redirects to the official HTTPS host and enforcing an incremental size cap before decoding. Rescan requests a fresh catalog. If the download or a local inventory check fails, BrewedUI keeps the last successful catalog in memory until you quit. Scheduled update checks do not trigger Discover scans. Matching and search run locally. BrewedUI does not upload your app inventory, paths, bundle IDs or search terms. It reads application metadata, file identity and App Store receipt presence in the two Applications folders. Reviewing a specific app invokes Homebrew for its official cask and a dry run.

BrewedUI invokes your installed Homebrew. Homebrew can contact its API, tap repositories and software publishers, cache metadata and download artifacts. A greedy check may download an unversioned app to compare checksums, even before an upgrade is approved. Publisher links open in your browser only when clicked.

BrewedUI sets `HOMEBREW_NO_ANALYTICS=1` in its child environment. It leaves your global Homebrew analytics preferences alone. Homebrew also loads its own environment files and honors its policies.

## Execution and trust

The source build uses Hardened Runtime and ad hoc signing. It is unsandboxed and has no privileged helper. Commands run under your account with explicit arguments, a verified resolved Homebrew executable and a restricted environment. Homebrew may load executable definitions from trusted taps and run upstream installers. Review your taps and the command preview before approving changes.

To stop background checks, select **Manual only** or quit the app. To stop automatic startup, turn off **Launch at login** before removing the app. Removing the app does not unpin casks or uninstall Homebrew packages.

Before filing a public issue, remove usernames, private tap URLs, access tokens and identifying paths from logs and screenshots. Do not post credentials or sensitive security reports in public issues.
