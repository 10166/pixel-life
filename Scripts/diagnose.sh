#!/bin/bash
# Run the actual application binary in an isolated game directory. A private
# executable per run lets another build take place during an overnight test.
set -euo pipefail
cd "$(dirname "$0")/.."
kind=${1:-smoke}
case "$kind" in
  smoke) args=(--smoke);;
  screening) args=(--smoke --film-check);;
  stress) args=(--smoke --stress);;
  weather) args=(--smoke --weather-check);;
  effects) args=(--render-ui --fx-only --probe --fresh --duration 60);;
  preview) args=(--render-ui --all-pages --public-ui --probe --fresh --life-day "${DAY:-249}" --hour 14 --duration 60);;
  radio|radio-lens)
    args=(--profile --soak --probe --fresh --radio --public-ui --peaceful --interval 15 --duration "${DURATION:-345}")
    if [[ "$kind" == radio-lens ]]; then args+=(--guide); fi;;
  profile) args=(--profile --soak --probe --fresh --pace 1 --fixture 5 --population 48 --interval 15 --duration "${DURATION:-120}");;
  lens) args=(--profile --soak --probe --fresh --guide --public-ui --pace 1 --fixture 5 --population 48 --interval 15 --duration "${DURATION:-180}");;
  guide) args=(--profile --soak --probe --fresh --journey --guide --public-ui --pace tour --interval 60 --duration "${DURATION:-630}");;
  contrast) args=(--profile --soak --probe --fresh --crisp --band "${BAND:-20}" --pace 1 --fixture 5 --population 48 --interval 10 --duration "${DURATION:-120}");;
  journey) args=(--profile --soak --probe --fresh --journey --pace tour --interval 60 --duration "${DURATION:-630}");;
  calamities) args=(--profile --soak --probe --fresh --pace 16 --fixture 6 --storms --interval 60 --duration "${DURATION:-5405}")
              SEED=${SEED:-79};;
  soak) args=(--profile --soak --probe --fresh --journey --pace tour --interval 300 --duration "${DURATION:-28805}");;
  standard) args=(--profile --soak --probe --fresh --journey --pace 1 --interval 300 --duration "${DURATION:-36005}");;
  *) echo "Unknown diagnostic: $kind" >&2; exit 64;;
esac
# Keep the historical journey a no-intervention control. 'make storms'
# runs the separate seeded population with active calamities.
case "$kind" in
  guide|journey|soak|standard|screening|smoke|stress|weather|effects|profile|contrast|lens) args+=(--peaceful);;
esac
dir="$PWD/.build/Checks/$kind"
mkdir -p "$dir"
run=$(mktemp -d "$dir/Run-XXXXXX")
cp -X "build/一寸文明.app/Contents/MacOS/PixelLife" "$run/Runner"
{ shasum -a 256 "$run/Runner"; find Sources -name '*.swift' ! -name '._*' | sort | xargs shasum -a 256; } > "$run/baseline.sha256"
# These arguments describe isolated fixtures, never a player's save path.
printf '%s\n' --seed "${SEED:-1206}" "${args[@]}" > "$run/options.txt"
date -u '+%Y-%m-%dT%H:%M:%SZ' > "$run/started.utc"
echo "Test folder: $run"
runner="$run/Runner"
# Keep the actual app version and icon in public SwiftUI captures. Other
# diagnostics can use the same executable as a command-line tool.
if [[ "$kind" == preview ]]; then
  cp -RX "build/一寸文明.app" "$run/"
  runner="$run/一寸文明.app/Contents/MacOS/PixelLife"
  cmp "$run/Runner" "$runner"
fi
# A build may update the checkout during a ten-hour run. Have bash
# parse the checks now, before blocking on the isolated process.
run_diagnostic() {
  "$runner" --seed "${SEED:-1206}" --data "$run/files" "${args[@]}" 2>&1 | tee "$run/runtime.log"
  case "$kind" in
    effects) grep -q 'PASS SpriteKit' "$run/runtime.log";;
    smoke|stress|weather|screening) grep -q 'PASS desktop integration' "$run/runtime.log";;
    preview)
      grep -q 'PAGE 河湾近景' "$run/runtime.log"
      mkdir -p build/Preview
      cp -X "$run/files/UI/"[!._]*.png build/Preview/
      ;;
    guide) grep -q 'PASS first star and observer framed' "$run/runtime.log" && grep -q 'PASS guide' "$run/runtime.log" && grep -q 'PASS longevity' "$run/runtime.log";;
    radio|radio-lens) grep -q "rendered=true" "$run/runtime.log" && grep -q 'PASS longevity' "$run/runtime.log";;
    profile|contrast|lens) grep -q 'PASS longevity' "$run/runtime.log";;
    calamities) grep -q 'checkpoint=true' "$run/runtime.log" && grep -q 'PASS longevity' "$run/runtime.log";;
    *) grep -q 'PASS 6 eras' "$run/runtime.log" && grep -q 'PASS longevity' "$run/runtime.log";;
  esac
  date -u '+%Y-%m-%dT%H:%M:%SZ' > "$run/finished.utc"
}
run_diagnostic
