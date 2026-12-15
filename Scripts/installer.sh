#!/bin/bash
# Artwork comes from the game's renderer. Only the disk packaging step needs
# Python dependencies. Use a local environment and hash-pinned binary wheels.
set -euo pipefail
cd "$(dirname "$0")/.."
envdir=.build/dmg-tools
python="$envdir/bin/python"
if [[ ! -x "$python" ]]; then
    python3 -c 'import sys; sys.exit(0 if sys.version_info >= (3,11) else "DMG packaging needs Python 3.11+")'
    python3 -m venv "$envdir"
fi
if [[ ! -f "$envdir/installed.txt" ]] || ! cmp -s Scripts/requirements-dmg.txt "$envdir/installed.txt"; then
    "$python" -m pip install --disable-pip-version-check --require-hashes --only-binary=:all: -r Scripts/requirements-dmg.txt
    cp -X Scripts/requirements-dmg.txt "$envdir/installed.txt"
fi
if [[ "$#" == 0 ]]; then
    swift run -c release InstallerArt
fi
"$python" -B Scripts/dmg.py "$@"
