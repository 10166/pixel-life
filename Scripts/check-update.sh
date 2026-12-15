#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
mkdir -p .build
folder=$(mktemp -d "$PWD/.build/VerifyUpdate-XXXXXX")
trap 'rm -rf "$folder"' EXIT
xcrun swiftc -O -parse-as-library -swift-version 6 Sources/ReleaseKit/[!._]*.swift Scripts/check-update.swift -o "$folder/check"
"$folder/check" "$@"
