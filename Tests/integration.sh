#!/bin/bash
# Compile an isolated copy with TEST_FIXTURE. The shipping binary has no executable or app-root override.
set -euo pipefail
cd "$(dirname "$0")/.."
tmp=$(mktemp -d "$HOME/.brewedui-test.XXXXXXXX")
trap 'rm -r "$tmp"' EXIT
mkdir "$tmp/Applications"
cp Tests/fixture-brew.sh "$tmp/brew"
chmod 700 "$tmp/brew"
swiftc -D TEST_FIXTURE -swift-version 6 -warnings-as-errors Management.swift Discovery.swift Health.swift Schedule.swift Library.swift Runner.swift Policy.swift Brew.swift Tests/Integration.swift -o "$tmp/scenarios"
"$tmp/scenarios" "$tmp"
