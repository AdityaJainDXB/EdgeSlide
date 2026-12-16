#!/usr/bin/env bash
# Build EdgeSlide.app (release, ad-hoc signed) and zip it for a GitHub release.
# Usage: scripts/build_zip.sh [version]      Output: dist/EdgeSlide-<version>.zip and its sha256
set -euo pipefail
cd "$(dirname "$0")/.."
version="${1:-$(grep -m1 -oE '[0-9]+\.[0-9]+\.[0-9]+' Resources/VERSION)}"
./build.sh
mkdir -p dist
rm -f "dist/EdgeSlide-$version.zip"
ditto -c -k --keepParent build/EdgeSlide.app "dist/EdgeSlide-$version.zip"
( cd dist && shasum -a 256 "EdgeSlide-$version.zip" | tee "EdgeSlide-$version.zip.sha256" )
echo "Built dist/EdgeSlide-$version.zip"
