#!/bin/bash
# Use one new staging bundle per invocation. A running instance can keep its
# original file mapping until the next user-requested launch.
set -euo pipefail
cd "$(dirname "$0")/.."
export COPYFILE_DISABLE=1
config=${1:-release}
app="build/一寸文明.app"
bin=${2:-$(swift build --show-bin-path -c "$config")}
mkdir -p .build build
stage=$(mktemp -d "$PWD/.build/Bundle-XXXXXX")
trap 'rm -rf "$stage"' EXIT
product="$stage/一寸文明.app"
mkdir -p "$product/Contents/MacOS" "$product/Contents/Resources"
cp -X Resources/Info.plist "$product/Contents/"
cp -X "$bin/PixelLife" "$product/Contents/MacOS/PixelLife"
cp -X Resources/AppIcon.icns "$product/Contents/Resources/"
chmod 755 "$product/Contents/MacOS/PixelLife"
# exFAT stores Finder metadata as executable-looking sidecars even with cp -X.
find "$product" -type f -name '._*' -delete
plutil -lint "$product/Contents/Info.plist"
codesign --force --sign - --timestamp=none --options runtime "$product"
codesign --verify --strict "$product"
if [[ -e "$app" ]]; then mv "$app" "$stage/previous.app"; fi
if ! mv "$product" "$app"; then
  if [[ -e "$stage/previous.app" ]]; then mv "$stage/previous.app" "$app"; fi
  exit 1
fi
codesign --verify --strict "$app"
lipo -archs "$app/Contents/MacOS/PixelLife"
printf '%s/%s\n' "$PWD" "$app"
