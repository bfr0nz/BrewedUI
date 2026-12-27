# BrewedUI 0.5.0 compatibility review

BrewedUI 0.5.0 was checked against Homebrew 7.0.22 on Apple Silicon. Consult the [online documentation](https://docs.brew.sh/) and your installed CLI’s help when using a different release.

## When two taps use the same name

A third-party tap can publish a cask with the same short name as one in Homebrew’s official catalog. They may be different projects with unrelated version numbers. Use `brew list --cask --full-name` to identify the installed source. For example, `brew info --cask owner/tap/example` selects a particular tap. Substitute the full name from your own list.

Homebrew doctor can exit with a nonzero status for warnings. BrewedUI explains common naming conflicts and keeps the original output available. Review the details before changing anything. See [Taps](https://docs.brew.sh/Taps), [Tap Trust](https://docs.brew.sh/Tap-Trust) and [Troubleshooting](https://docs.brew.sh/Troubleshooting).

## Feature reference

| Feature | Contract and decision |
| --- | --- |
| Runtime | Use the native Apple Silicon prefix and the account running the app. No Intel fallback or privilege helper. See [Installation](https://docs.brew.sh/Installation) and [Support Tiers](https://docs.brew.sh/Support-Tiers). |
| Discovery | Load the official [cask index](https://formulae.brew.sh/docs/api/) on demand. Only supported single-app artifacts are shown. A unique case-sensitive filename and exact bundle ID in the cask’s uninstall quit metadata provide evidence of a match, not a signature or identity guarantee. |
| Install and adopt | Check the qualified token with Homebrew’s JSON info and preview with `install --cask --dry-run`. After approval recheck the destination, version, checksum field and preview before executing. Adoption uses `--adopt` in the same Applications directory. No force or overwrite fallback. The dry run cannot prove adoption will succeed. Homebrew 7.0.22 can skip version comparisons for self-updating apps. |
| Inventory and identity | Use `brew info --installed --cask --json=v2` decoded with typed `Codable` models. Show recorded versions, full third-party tokens and validated app paths in `/Applications` and `~/Applications`. Check identity against the tap and refuse ambiguous inventory. Use short tokens for Homebrew's greedy list. See [Querying brew](https://docs.brew.sh/Querying-Brew) and [Inventory](https://docs.brew.sh/Homebrew-Inventory-and-SBOM). |
| Check for Updates | Compare ordinary `brew outdated --cask --json=v2` with the same command plus `--greedy`. A normal result may include a self-updating app when its readable bundle is older. The explicit greedy check may download unversioned artifacts to compare checksums. Discovery includes held items. “No update” means Homebrew found no candidate. It does not certify the installed app matches the vendor's latest build. See the [FAQ](https://docs.brew.sh/FAQ) and [Cask Cookbook](https://docs.brew.sh/Cask-Cookbook). |
| Greedy settings | Homebrew follows detected global and per-token preferences. Standard takes ordinary results. Self-updating and Latest add the categories covered by `--greedy-auto-updates` and `--greedy-latest` respectively. These are local filters on the two result sets. Greedy adds both. Unversioned casks belong to Latest. A named greedy-only upgrade uses `--greedy` for that one target. |
| Environment | Homebrew loads system, prefix and user brew.env files. The app reads selected literal zsh exports as a convenience, respects the config directory and system-priority rule, and reports effective file-based greedy settings. It honors the self-update and quit opt-outs. Dynamic shell logic, custom proxies and private tap credentials may differ from Terminal. See [Package policies](https://docs.brew.sh/Homebrew-Package-Policies) and [Mac administration](https://docs.brew.sh/Homebrew-for-Mac-Admins). |
| Update Homebrew | Only a confirmed `brew update` performs a full refresh of Homebrew and local taps, including possible migrations. Manual and scheduled discovery allow Homebrew API cache refresh without implicitly running the full update. Homebrew generally recommends keeping automatic updates enabled. BrewedUI limits that exception to child processes to preserve approval. Refresh Homebrew before reporting stale tap results. |
| Upgrade and queue | Display targets and commands before running one `brew upgrade --cask --yes` per approved target. The GUI replaces the interactive prompt. Homebrew may change dependencies and dependents and quit apps. The app suppresses periodic install cleanup, preserves checks for dependents, and never requests force or overwrite. Running-app detection is best effort. Explicit Homebrew skip messages are marked skipped. Other successful exits reflect command completion, not independent verification of installed binaries. |
| Pin and hold | Pin and unpin use native `--cask` commands after confirmation. An app can self-update while pinned. Skip, snooze and release links are local UI features. No version skip is offered for literal latest. Homebrew-disabled casks are excluded from upgrades. |
| Health | Doctor advisories, missing dependencies, unused formulae via `autoremove --dry-run`, and cleanup estimates are separate. Cache size estimates allocated files under the normal user cache. Custom locations may display Unknown. Cleanup requires a dry run, confirmation and an unchanged second preview. `HOMEBREW_NO_AUTOREMOVE=1` requests preservation of unused dependencies. Reports rely on English text where Homebrew provides no structured output. |
| Menu bar, login, alerts and schedule | These are macOS features. The six-hour default is a BrewedUI choice. macOS can defer work, and overdue checks wait briefly after wake so networking can reconnect. Closing the window leaves the app active. Quitting stops checks. Alerts use eligible targets and versions. No background task approves upgrades. |
| Privacy and trust | Child processes request `HOMEBREW_NO_ANALYTICS=1`. No global analytics setting is changed. Homebrew configuration can affect its own process. The app does not grant tap trust, bypass package policies or upload diagnostics. Third-party tap definitions may execute with user privileges. See [Analytics](https://docs.brew.sh/Analytics) and [Security and supply chain](https://docs.brew.sh/Homebrew-Security-and-Supply-Chain). |

The [Homebrew manual](https://docs.brew.sh/Manpage) documents command flags, maintenance commands and environment variables. The matching source checks included cmd/outdated.rb, cask/cask.rb, cask/upgrade.rb, env_config.rb, api.rb, bin/brew, cmd/cleanup.rb and cleanup.rb.

## What Discover runs

For a supported token, BrewedUI uses `brew info --cask --json=v2 homebrew/cask/<token>`. The preview runs `brew install --cask --yes --dry-run --appdir=/Applications homebrew/cask/<token>`. Adoption adds `--adopt` and uses the existing app’s directory. After approval, the same preview must succeed again with identical output before BrewedUI drops `--dry-run`.

Install commands set `HOMEBREW_NO_INSTALL_UPGRADE=1` and `HOMEBREW_NO_INSTALL_CLEANUP=1`. Dependencies and bundled helpers can still be installed. BrewedUI checks the refreshed Homebrew inventory for the official token. This verifies registration only. It does not authenticate the installed binary.

## Verification and limits

- For 0.5.0, twelve live dry runs covered eleven new installation plans and one adoption plan. Simulated commands covered successful writes, refusal, changed plans and missing inventory confirmation. A dry run cannot test installer permissions or guarantee Homebrew will accept an existing bundle.
- The 0.4.1 check compared all four Homebrew update query modes, inspected full cask names and exercised named upgrades with `--dry-run`. It covered a real tap name collision and verified the expanded advisory in the ARM64 build.
- [Development instructions](CONTRIBUTING.md) describe the local tests and signing checks. Mutating command paths use simulations. Live upgrades, removals, full updates, pin changes and installer permissions require separate, deliberate testing.
- Homebrew controls package behavior, metadata freshness and upstream downloads. Some diagnostics rely on English CLI text. Recheck the manual and tests after major Homebrew releases.
