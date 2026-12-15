#!/usr/bin/env python3
"""Sign metadata for the universal ZIP. Only run this on the release Mac."""
import argparse
from hashlib import sha256
import json
from pathlib import Path
import plistlib
import re
import subprocess
import tempfile
import zipfile

root = Path(__file__).resolve().parent.parent
build = root / "build"
parser = argparse.ArgumentParser()
parser.add_argument("--summary", type=str, required=True)
args = parser.parse_args()
summary = args.summary.strip()
if not 1 <= len(summary) <= 600:
    parser.error("Provide a release summary between 1 and 600 characters.")
app = build / "一寸文明.app"
zip_path = build / "一寸文明-macOS.zip"
executable = app / "Contents/MacOS/PixelLife"
info = plistlib.loads((app / "Contents/Info.plist").read_bytes())
if info != plistlib.loads((root / "Resources/Info.plist").read_bytes()):
    raise ValueError("The application has stale version metadata.")
subprocess.run(["codesign", "--verify", "--strict", "--all-architectures", str(app)], check=True)
if set(subprocess.check_output(["lipo", "-archs", str(executable)], text=True).split()) != {"arm64", "x86_64"}:
    raise ValueError("A universal build is required.")
expected = [p for p in app.rglob("*") if p.is_file() and not p.name.startswith("._") and p.name != ".DS_Store"]
with zipfile.ZipFile(zip_path) as archive:
    if len(archive.namelist()) != len(expected):
        raise ValueError("Unexpected entries in update archive")
    for path in expected:
        if archive.read(str(path.relative_to(build))) != path.read_bytes():
            raise ValueError(f"Stale archive entry: {path.name}")
key = re.search(r'static let signingKey = "([^"]+)"',
                (root / "Sources/ReleaseKit/Release.swift").read_text()).group(1)
metadata = {"schema": 1, "version": info["CFBundleShortVersionString"], "build": int(info["CFBundleVersion"]),
            "bundleID": info["CFBundleIdentifier"], "minimumOS": info["LSMinimumSystemVersion"],
            "bytes": zip_path.stat().st_size, "sha256": sha256(zip_path.read_bytes()).hexdigest(),
            "executableSHA256": sha256(executable.read_bytes()).hexdigest(), "summary": summary}
result = build / "Pixel-Life-Update.json"
with tempfile.TemporaryDirectory(dir=root / ".build") as scratch:
    payload = Path(scratch) / "release.json"
    payload.write_text(json.dumps(metadata, ensure_ascii=False, separators=(",", ":"), sort_keys=True))
    subprocess.run(["xcrun", "swift", str(root / "Scripts/update-key.swift"), "--sign",
                    key, str(payload), str(result)], check=True)
print(f"PASS signed {result.name} · v{metadata['version']} · {metadata['bytes']:,} bytes · ZIP {metadata['sha256']}")
