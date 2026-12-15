#!/bin/bash
# Some external volumes present metadata as files inside the generated XCTest
# bundle. Only retry that specific signing failure, never failed test assertions.
set -euo pipefail
cd "$(dirname "$0")/.."
mkdir -p .build
result=.build/swift-tests.log
plugin="$(xcode-select -p)/usr/lib/swift/host/plugins/testing/libTestingMacros.dylib"
run_suite() {
  if [[ -f "$plugin" ]]; then
    swift test -Xswiftc -load-plugin-library -Xswiftc "$plugin"
  else
    swift test
  fi
}
if run_suite >"$result" 2>&1; then
  tail -12 "$result"
  exit 0
fi
if grep -qE "CodeSign .+PixelLifeTests.xctest failed" "$result" &&
   grep -qE "In subcomponent: .+/\\._" "$result"; then
  bin=$(swift build -c debug --show-bin-path)
  bundle="$bin/PixelLifeTests.xctest"
  if [[ -d "$bundle" ]] && [[ -n "$(find "$bundle" -type f -name '._*' -print -quit)" ]]; then
    echo "Retrying the generated test bundle without AppleDouble sidecars"
    find "$bundle" -type f -name '._*' -delete
    # SwiftPM built the current test executable but codesign rejected the
    # sidecar as a nested executable. Sign this build and run it as-is.
    codesign --force --sign - --timestamp=none "$bundle"
    codesign --verify --strict "$bundle"
    if swift test --skip-build >"$result" 2>&1; then
      tail -12 "$result"
      exit 0
    fi
  fi
fi
tail -36 "$result"
exit 1
