#!/bin/sh
# Compiles the app sources with the check as the entry point (main.swift excluded).
set -e
d=$(mktemp -d)
cp scripts/check-rule-compat.swift "$d/main.swift"
swiftc -swift-version 5 -o "$d/check" "$d/main.swift" $(ls Sources/EdgeSlide/*.swift | grep -v /main.swift)
"$d/check"
