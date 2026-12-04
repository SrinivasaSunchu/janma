#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")"
vendor="$PWD/Vendor/SwissEphemeris"
build="$PWD/.build"
app="$build/Janma.app"
mkdir -p "$build/objects" "$app/Contents/MacOS" "$app/Contents/Resources"
objects=()
for name in swecl swedate swehel swehouse swejpl swemmoon swemplan sweph swephlib; do
  object="$build/objects/$name.o"
  xcrun clang -O2 -mmacosx-version-min=14.0 -I "$vendor" -c "$vendor/$name.c" -o "$object"
  objects+=("$object")
done
xcrun swiftc -O -target "$(uname -m)-apple-macosx14.0" -module-cache-path "$build/module-cache" \
  -import-objc-header "$vendor/swephexp.h" Sources/*.swift "${objects[@]}" -o "$app/Contents/MacOS/Janma"
cp Info.plist "$app/Contents/Info.plist"
cp "$vendor/LICENSE.TXT" "$vendor/agpl-3.0.txt" "$app/Contents/Resources/"
codesign --force --sign - "$app"
"$app/Contents/MacOS/Janma" --self-test
printf '%s\n' "$app"
