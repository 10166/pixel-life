#!/bin/bash
# A real crisis, a closed process and a second session with the lens open.
# A third process witnesses the same district lighting up and going back to work.
set -euo pipefail
cd "$(dirname "$0")/.."
mkdir -p .build/RadioAudit
run=$(mktemp -d "$PWD/.build/RadioAudit/Signal-XXXXXX")
printf 'Test folder: %s\n' "$run"
cp -X build/一寸文明.app/Contents/MacOS/PixelLife "$run/Runner"
shasum -a 256 "$run/Runner" > "$run/baseline.sha256"
xcrun swiftc -O -whole-module-optimization -swift-version 6 -parse-as-library \
    Sources/WorldCore/[!._]*.swift Scripts/check-radio.swift -o "$run/check"
run_session() {
    local key="$1"
    shift
    "$run/Runner" --seed 79 --probe --profile --soak --public-ui --data "$run/files" \
        --peaceful --pace 1 "$@" 2>&1 | tee "$run/$key.log"
    grep -q 'PASS longevity' "$run/$key.log"
    "$run/check" "$run" "$key"
}
"$run/check" "$run" prepare
run_session first --radio --duration 21
run_session dawn --radio --guide --interval 30 --duration "${DURATION:-325}"
grep -q 'phase=decision rescued=8 lens=true rendered=true' "$run/dawn.log"
run_session return --duration 11
shasum -a 256 -c "$run/baseline.sha256"
