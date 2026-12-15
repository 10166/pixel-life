#!/usr/bin/env python3
"""Exercise the actual app's writer lock across separate processes."""
import fcntl
import pathlib
import plistlib
import subprocess
import sys
import tempfile
import time

root = pathlib.Path(__file__).resolve().parent.parent
app = root / "build/一寸文明.app/Contents/MacOS/PixelLife"
(root / ".build").mkdir(exist_ok=True)
with tempfile.TemporaryDirectory(prefix="Lock-", dir=root / ".build") as directory:
    data = pathlib.Path(directory)
    lock = data / ".bay.lock"
    archive = data / "bay.plist"
    base = [str(app), "--probe", "--soak", "--profile", "--data", directory]
    owner = subprocess.Popen(
        base + ["--fresh", "--duration", "4", "--seed", "1206"],
        stdout=subprocess.PIPE, stderr=subprocess.STDOUT, text=True,
    )
    acquired = False
    try:
        for _ in range(100):
            if lock.exists():
                with lock.open("rb") as fd:
                    try:
                        fcntl.flock(fd, fcntl.LOCK_EX | fcntl.LOCK_NB)
                    except BlockingIOError:
                        acquired = True
                        break
            time.sleep(0.015)
        if not acquired:
            raise RuntimeError("The first app failed to obtain the writer lock")
        contender = subprocess.run(
            base + ["--fresh", "--duration", "1", "--seed", "42"],
            capture_output=True, text=True, timeout=6,
        )
        if contender.returncode != 75:
            raise RuntimeError(f"The second writer did not stop: {contender.stderr}")
    finally:
        output = owner.communicate(timeout=12)[0]
    if owner.returncode != 0 or "PASS longevity" not in output:
        sys.exit(output)
    first = plistlib.loads(archive.read_bytes())["world"]
    if first["seed"] != 1206:
        sys.exit("The original owner lost its save")
    resumed = subprocess.run(base + ["--duration", "2"], capture_output=True, text=True, timeout=10)
    second = plistlib.loads(archive.read_bytes())["world"]
    if resumed.returncode != 0 or second["seed"] != 1206 or second["tick"] <= first["tick"]:
        sys.exit(resumed.stdout + resumed.stderr)
    print("PASS  second process stopped, owner retained the seed, new owner restored and advanced the save")
