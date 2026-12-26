#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")"
tmp=$(mktemp -d)
trap 'rm -r "$tmp"' EXIT
swiftc -swift-version 6 -warnings-as-errors Management.swift Discovery.swift Health.swift Schedule.swift Library.swift Runner.swift Policy.swift Brew.swift Tests.swift -o "$tmp/checks"
"$tmp/checks"
./Tests/integration.sh
