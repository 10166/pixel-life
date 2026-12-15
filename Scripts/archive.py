#!/usr/bin/env python3
"""Make and validate a signed macOS distribution zip without exFAT sidecars."""
from datetime import datetime
from hashlib import sha256
from pathlib import Path
from shutil import copyfileobj
import os
import stat
import subprocess
import tempfile
import zipfile

repo = Path(__file__).resolve().parent.parent
build = repo / "build"
app = build / "一寸文明.app"
executable = Path("Contents/MacOS/PixelLife")
archive = build / "一寸文明-macOS.zip"


def verify(path):
    subprocess.run(["codesign", "--verify", "--strict", str(path)], check=True)
    archs = subprocess.check_output(["lipo", "-archs", str(path / executable)], text=True)
    if set(archs.split()) != {"arm64", "x86_64"}:
        raise ValueError(f"Expected both supported architectures, got {archs.strip()}")


verify(app)
with tempfile.TemporaryDirectory(prefix="Ship-", dir=repo / ".build") as folder:
    staging = Path(folder)
    target = staging / archive.name
    with zipfile.ZipFile(target, "w", compression=zipfile.ZIP_DEFLATED, compresslevel=9) as out:
        for path in sorted(app.rglob("*")):
            if not path.is_file() or path.name.startswith("._") or path.name == ".DS_Store":
                continue
            info = zipfile.ZipInfo(str(path.relative_to(build)), datetime.fromtimestamp(path.stat().st_mtime).timetuple()[:6])
            info.compress_type = zipfile.ZIP_DEFLATED
            info.create_system = 3
            mode = 0o755 if path.relative_to(app) == executable else 0o644
            info.external_attr = (stat.S_IFREG | mode) << 16
            with out.open(info, "w") as writer, path.open("rb") as source:
                copyfileobj(source, writer)
    with zipfile.ZipFile(target) as check:
        if check.testzip() is not None:
            raise ValueError("Invalid CRC in release archive")
        for entry in check.infolist():
            name = Path(entry.filename)
            path = staging / name
            path.parent.mkdir(exist_ok=True, parents=True)
            with check.open(entry) as source, path.open("wb") as writer:
                copyfileobj(source, writer)
            os.chmod(path, entry.external_attr >> 16 & 0o777)
    extracted = staging / app.name
    for sidecar in extracted.rglob("._*"):
        sidecar.unlink()
    verify(extracted)
    expected = sha256((app / executable).read_bytes()).digest()
    if sha256((extracted / executable).read_bytes()).digest() != expected:
        raise ValueError("Extracted executable changed")
    target.replace(archive)

digest = sha256(archive.read_bytes()).hexdigest()
checksum = archive.with_suffix(".zip.sha256")
checksum.write_text(digest + "  " + archive.name + "\n")
print(f"PASS {archive}  {archive.stat().st_size:,} bytes  SHA-256 {digest}")
