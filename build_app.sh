#!/bin/bash
# Builds Noggin.app into ./build/ (ad-hoc signed, runs on this Mac).
set -euo pipefail
cd "$(dirname "$0")"

swift build -c release

APP="build/Noggin.app"
rm -rf "$APP"
mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources"
cp .build/release/Noggin "$APP/Contents/MacOS/Noggin"
cp Resources/Info.plist "$APP/Contents/Info.plist"
codesign --force --sign - "$APP"

echo "Built $APP"
echo "Run it with: open $APP"
