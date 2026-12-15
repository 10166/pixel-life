#!/usr/bin/env python3
"""Package the native project and prove that it rebuilds outside its checkout."""
from hashlib import sha256
from pathlib import Path
from tempfile import TemporaryDirectory
from zipfile import ZipFile, ZipInfo, ZIP_DEFLATED
import subprocess

root = Path(__file__).resolve().parent.parent
product = root / "build/一寸文明-源码.zip"
stage = root / ".build"
stage.mkdir(exist_ok=True)
product.parent.mkdir(exist_ok=True)
# Use an explicit inventory. No git metadata, Xcode user state, local saves,
# diagnostics or previous builds should be present in the portable project.
files = [Path(p) for p in (
    "Package.swift", "Makefile", "START-HERE.md", "README.md", ".gitignore",
    "PixelLife.xcodeproj/project.pbxproj",
    "PixelLife.xcodeproj/xcshareddata/xcschemes/PixelLife.xcscheme",
    "Resources/AppIcon.icns", "Resources/Info.plist", "Scripts/requirements-dmg.txt",
)]
for pattern in ("Sources/*/*.swift", "Tests/*/*.swift", "Tools/*/*.swift", "Scripts/*.py", "Scripts/*.swift",
                "Scripts/*.sh", "docs/*.md", "docs/media/*.png"):
    for p in root.glob(pattern):
        item = p.relative_to(root)
        if all(not part.startswith(".") for part in item.parts):
            files.append(item)
files.sort()
with TemporaryDirectory(prefix="Rebuild-",dir=stage) as scratch:
    scratch = Path(scratch)
    temporary = scratch / "project.zip"
    with ZipFile(temporary, "w") as out:
        for name in files:
            source = root / name
            if not source.is_file() or source.is_symlink() or root not in source.resolve().parents:
                raise ValueError(f"Unexpected file {name}")
            # Repeated exports of the same tree are byte-identical. The
            # permission bits do not depend on the host volume format.
            info = ZipInfo(f"PixelLife/{name.as_posix()}")
            info.create_system = 3
            executable = name.parts[0] == "Scripts" and name.suffix in {".sh",".py"}
            info.external_attr = (0o100755 if executable else 0o100644) << 16
            out.writestr(info,source.read_bytes(),compress_type=ZIP_DEFLATED,compresslevel=8)
    with ZipFile(temporary) as archive:
        if archive.testzip() is not None or len(archive.infolist()) != len(files):
            raise ValueError("Incomplete archive")
        archive.extractall(scratch)
    checkout = scratch / "PixelLife"
    for name in files:
        if (checkout / name).read_bytes() != (root / name).read_bytes():
            raise ValueError(f"Copy mismatch {name}")
    subprocess.run(["make","check-project","app","test","unit","epochs","storms","homelands","signals","continuity","check-pace","COUNT=40"],cwd=checkout,check=True)
    temporary.replace(product)
digest = sha256(product.read_bytes()).hexdigest()
product.with_suffix(".zip.sha256").write_text(digest+"  "+product.name+"\n")
print(f"PASS clean rebuild from {len(files)} source files · {product.name} · SHA-256 {digest}")
