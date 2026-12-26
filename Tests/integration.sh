#!/bin/bash
# Compile an isolated copy. The shipping binary has no executable or app-root override.
set -euo pipefail
cd "$(dirname "$0")/.."
tmp=$(mktemp -d "$HOME/.brewedui-test.XXXXXXXX")
trap 'rm -r "$tmp"' EXIT
mkdir "$tmp/Applications"
cp Tests/fixture-brew.sh "$tmp/brew"
chmod 700 "$tmp/brew"
# Use Swift's own source-file path to avoid interpolating a checkout path into source.
sed -e 's|"/opt/homebrew/bin/brew"|URL(fileURLWithPath: #filePath).deletingLastPathComponent().resolvingSymlinksInPath().appendingPathComponent("brew").path|' \
    -e 's|.hasPrefix("/opt/homebrew/")| == path|' Runner.swift > "$tmp/Runner.swift"
sed -e 's|"/Applications|URL(fileURLWithPath: #filePath).deletingLastPathComponent().resolvingSymlinksInPath().path + "/Applications|g' \
    -e '/FileManager.default.homeDirectoryForCurrentUser.appendingPathComponent("Applications").path,/d' \
    -e 's|https://formulae.brew.sh/api/cask.json|file:///dev/null|' Discovery.swift > "$tmp/Discovery.swift"
swiftc -swift-version 6 -warnings-as-errors Management.swift "$tmp/Discovery.swift" Health.swift Schedule.swift Library.swift "$tmp/Runner.swift" Policy.swift Brew.swift Tests/Integration.swift -o "$tmp/scenarios"
"$tmp/scenarios" "$tmp"
