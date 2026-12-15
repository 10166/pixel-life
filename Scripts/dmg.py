#!/usr/bin/env python3
"""Build a two-item Finder installation window and validate the mounted product."""
from contextlib import contextmanager
from hashlib import sha256
from pathlib import Path
from tempfile import TemporaryDirectory
import json
import os
import plistlib
import shutil
import subprocess
import sys
import time
import unicodedata

from ds_store import DSStore
from mac_alias import Alias, Bookmark

ROOT = Path(__file__).resolve().parent.parent
ART = ROOT / ".build" / "Installer"
APP = ROOT / "build" / "一寸文明.app"
BIN = Path("Contents/MacOS/PixelLife")
LINK = "Applications"
VOLUME = "一寸文明 · Pixel Life"
BACKGROUND = ".background.tiff"
VOLUME_ICON = ".VolumeIcon.icns"
VERSION = plistlib.loads((APP / "Contents/Info.plist").read_bytes())["CFBundleShortVersionString"]
PRODUCT = APP.parent / f"Pixel-Life-{VERSION}-universal.dmg"


def require(valid, message):
    if not valid:
        raise ValueError(message)


def sha(path):
    return sha256(path.read_bytes()).hexdigest()


def run(*args):
    return subprocess.run(args, check=True, stdout=subprocess.PIPE).stdout


def files(root):
    return {path.relative_to(root): sha(path) for path in root.rglob("*")
            if path.is_file() and not path.name.startswith("._") and path.name != ".DS_Store"}


def check_bundle(app, expected):
    require((app / BIN).is_file() and os.access(app / BIN, os.X_OK), "Executable missing")
    require(files(app) == expected, "Installed bundle differs from original")
    run("codesign","--verify","--strict","--deep",app)
    require(set(run("lipo","-archs",app / BIN).split()) == {b"arm64",b"x86_64"}, "Run make release first")


@contextmanager
def mounted(image, readonly):
    # Always ask the system which device it allocated. Never reuse a fixed disk number.
    flags = ["--readOnly"] if readonly else []
    plist = run("diskutil","image","attach","--plist","--nobrowse",*flags,image)
    entities = plistlib.loads(plist)["system-entities"]
    disk = entities[0]["dev-entry"]
    try:
        mounts = [Path(e["mount-point"]) for e in entities if "mount-point" in e]
        require(len(mounts) == 1 and mounts[0].is_mount(),"Unexpected disk image layout")
        root = mounts[0]
        require(unicodedata.normalize("NFC",root.name) == VOLUME,"Eject any earlier Pixel Life disk image first")
        yield root
    finally:
        for attempt in range(5):
            p = subprocess.run(["diskutil","eject",disk],capture_output=True)
            if p.returncode == 0:
                break
            time.sleep(0.5*(attempt+1))
        if p.returncode:
            raise RuntimeError(p.stderr.decode(errors="replace"))


def placement(layout):
    return {APP.name:(layout["left"],layout["center"]),LINK:(layout["right"],layout["center"])}


def bounds(layout):
    return "{{140, 100}, {%d, %d}}" % (layout["width"],layout["height"])


def populate(root, layout, manifest):
    app = root / APP.name
    # Copy only the signed contents. The source volume may use AppleDouble sidecars.
    for rel in manifest:
        src, dest = APP / rel, app / rel
        require(not src.is_symlink(),"Unexpected symlink in game bundle")
        dest.parent.mkdir(parents=True,exist_ok=True)
        shutil.copyfile(src,dest)
        dest.chmod(0o755 if rel == BIN else 0o644)
    for d in [app] + [p for p in app.rglob("*") if p.is_dir()]:
        d.chmod(0o755)
    (root / LINK).symlink_to("/Applications",target_is_directory=True)
    shutil.copyfile(ART / "Volume.icns",root / VOLUME_ICON)
    shutil.copyfile(ART / "Background.tiff",root / BACKGROUND)
    run("SetFile","-a","C",root)
    # Leave app extension visibility to Finder. Changing FinderInfo here
    # would invalidate the strict check of an already sealed application.
    check_bundle(app,manifest)

    background = str(root / BACKGROUND)
    with DSStore.open(str(root / ".DS_Store"), "w+") as store:
        base = store["."]
        base["vSrn"] = ("long",1)
        base["icvl"] = ("type",b"icnv")
        base["bwsp"] = dict(WindowBounds=bounds(layout),ShowStatusBar=False,ShowToolbar=False,
                            ShowPathbar=False,ShowTabView=False,ShowSidebar=False,
                            ContainerShowSidebar=False,PreviewPaneVisibility=False,SidebarWidth=0)
        base["icvp"] = dict(viewOptionsVersion=1,backgroundType=2,
                            backgroundImageAlias=Alias.for_file(background).to_bytes(),
                            backgroundColorRed=0.25,backgroundColorGreen=0.44,backgroundColorBlue=0.53,
                            gridOffsetX=0.,gridOffsetY=0.,gridSpacing=120.,arrangeBy="none",
                            showIconPreview=True,showItemInfo=False,labelOnBottom=True,
                            textSize=float(layout["label"]),iconSize=float(layout["icon"]),
                            scrollPositionX=0.,scrollPositionY=0.)
        base["pBBk"] = Bookmark.for_file(background)
        for name, point in placement(layout).items():
            store[name]["Iloc"] = point


def inspect(image, layout, manifest, work):
    run("hdiutil","verify","-quiet",image)
    run("codesign","--verify","--strict",image)
    with mounted(image,readonly=True) as root:
        require(os.statvfs(root).f_flag & os.ST_RDONLY, "Installer should be read only")
        visible = {f.name for f in root.iterdir() if not f.name.startswith(".")}
        require(visible == {APP.name,LINK},"Unexpected Finder objects")
        require(os.readlink(root / LINK) == "/Applications","Drop target is wrong")
        require(sha(root / VOLUME_ICON) == sha(ART / "Volume.icns"),"Wrong volume art")
        require(b"C" in run("GetFileInfo","-a",root),"Custom volume icon flag missing")
        require(sha(root / BACKGROUND) == sha(ART / "Background.tiff"),"Wrong artwork")
        with DSStore.open(str(root / ".DS_Store"), "r") as store:
            base = store["."]
            require(base["icvl"] == (b"type",b"icnv"), "Not in icon view")
            require(base["bwsp"]["WindowBounds"] == bounds(layout) and not base["bwsp"]["ShowToolbar"],
                    "Finder frame is incorrect")
            icon = base["icvp"]
            require(icon["iconSize"] == layout["icon"] and icon["arrangeBy"] == "none","Wrong icon grid")
            for name, point in placement(layout).items():
                require(store[name]["Iloc"] == point, f"Misplaced icon {name}")
            alias = icon["backgroundImageAlias"]
            reference = Alias.from_bytes(alias)
            require(reference.target.cnid == (root / BACKGROUND).stat().st_ino,"Bad background file ID")
            require(reference.target.posix_path == "/" + BACKGROUND, "Nonportable background alias")
            (work / "alias.bin").write_bytes(alias)
            (work / "bookmark.bin").write_bytes(base["pBBk"].to_bytes())
        print(run("xcrun","swift","Scripts/window-check.swift",root / BACKGROUND,work,
                  str(layout["width"]),str(layout["height"])).decode().strip())
        check_bundle(root / APP.name,manifest)
        installed = work / "Applications" / APP.name
        installed.parent.mkdir()
        run("ditto","--norsrc","--noextattr",root / APP.name,installed)
        for sidecar in installed.rglob("._*"):
            sidecar.unlink()
        check_bundle(installed,manifest)
        print("PASS two icons, read-only volume, title, background, /Applications, signatures and bundle hashes")
    # Probe the isolated copy after ejecting the disk. Do not write into /Applications.
    print(run("xcrun","swift","Scripts/launch-check.swift",installed).decode().strip())


def main():
    os.chdir(ROOT)
    manifest = files(APP)
    check_bundle(APP,manifest)
    layout = json.loads((ART / "Layout.json").read_text())
    with TemporaryDirectory(dir=ART,prefix="Ship-") as scratch:
        work = Path(scratch)
        if len(sys.argv) == 2 and sys.argv[1] == "--check":
            inspect(PRODUCT,layout,manifest,work)
            return
        require(len(sys.argv) == 1,"Use --check to verify the existing release")
        run("iconutil","-c","icns",ART / "Volume.iconset","-o",ART / "Volume.icns")
        run("tiffutil","-cathidpicheck",ART / "Background.png",ART / "Background@2x.png",
            "-out",ART / "Background.tiff")
        raw = work / "RW.dmg"
        image = work / PRODUCT.name
        run("hdiutil","create","-quiet","-size","64m","-fs","HFS+","-layout","NONE","-volname",VOLUME,raw)
        with mounted(raw,readonly=False) as root:
            populate(root,layout,manifest)
        run("hdiutil","convert","-quiet",raw,"-format","UDZO","-imagekey","zlib-level=9","-o",image)
        run("codesign","--sign","-","--timestamp=none","--identifier","com.pixel-life.weibay.dmg",image)
        inspect(image,layout,manifest,work)
        image.replace(PRODUCT)
    checksum = sha(PRODUCT)
    PRODUCT.with_suffix(".dmg.sha256").write_text(checksum + "  " + PRODUCT.name + "\n")
    print(f"PASS {PRODUCT.name} · {PRODUCT.stat().st_size:,} bytes · SHA-256 {checksum}")


if __name__ == "__main__":
    main()
