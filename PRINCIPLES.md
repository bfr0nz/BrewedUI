# How we design BrewedUI

The mug should answer one question at a glance. **What can I update on this Mac, and can it wait?** Three principles guide every feature and release.

## Native first

Use Swift, SwiftUI, AppKit and macOS services. Build for Apple Silicon and follow the system’s appearance and accessibility settings. A small menu bar view and a full window should agree about which apps are ready. Share one model and one queue.

MacBooks sleep, wake and travel. Schedule the next check with a cancellable sleep, revisit the deadline on wake and avoid constant polling. Keep Homebrew work off the main thread.

## Privacy first

Keep the app usable without an account. Store preferences locally, limit in-memory diagnostics and avoid collecting credentials. No telemetry, app analytics or unnecessary network requests. Use Homebrew for package metadata. Open publisher pages only when someone asks.

Explain network and permission boundaries in the [privacy notes](PRIVACY.md). Use sample data in public screenshots.

## User control

Update checks can run on a schedule. Keep the local app scan and catalog in Discover on demand. Require a unique match before offering adoption and leave ambiguous copies alone. Installation, upgrades, removals, cleanup and changes to Homebrew policy require explicit approval. Show the command and its scope first. Never expand a selection silently. Explain when Homebrew can change dependencies or quit an app.

Make local choices easy to undo. Distinguish a snooze inside BrewedUI from a pin that also affects Terminal. Preserve warnings and command output so people can investigate unexpected results.

## Before shipping

Verify command scope, cancellation before approval, recovery from errors, and the empty and offline states. Check the popover and dashboard together. Document limitations and test with simulated changes and dry runs.
