#!/bin/bash
set -eu
cd "$(dirname "$0")"
app="${1:-QuitKit.app}"
mkdir -p "$app/Contents/MacOS" "$app/Contents/Resources"
cp Info.plist "$app/Contents/"
xcrun swiftc -swift-version 5 -target $(uname -m)-apple-macosx14.0 -O Model.swift App.swift -o "$app/Contents/MacOS/QuitKit"
codesign --force --sign - "$app"
codesign --verify --strict "$app"
