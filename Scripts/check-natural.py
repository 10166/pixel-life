#!/usr/bin/env python3
"""Observe a real desktop process across four power cuts. No UI input,
prepared settlement, save injection or forced weather. Feed only the on-disk
checkpoints and final world to the independent replay executable."""
from datetime import datetime, timezone
from hashlib import sha256
from pathlib import Path
import plistlib
import shutil
import subprocess
import tempfile


ROOT = Path(__file__).resolve().parents[1]
BINARY = ROOT / "build/一寸文明.app/Contents/MacOS/PixelLife"
AUDIT = ROOT / ".build/NaturalAudit"
SEED = 1316


def utc():
    return datetime.now(timezone.utc).isoformat(timespec="seconds")


def digest(path):
    return sha256(path.read_bytes()).hexdigest()


def main():
    AUDIT.mkdir(exist_ok=True, parents=True)
    run = Path(tempfile.mkdtemp(prefix="Night-", dir=AUDIT))
    print(f"Test folder: {run}", flush=True)
    runner, control = run / "Runner", run / "control"
    samples, data = run / "Samples", run / "files"
    samples.mkdir()
    shutil.copyfile(BINARY, runner)
    runner.chmod(0o755)
    sources = sorted((ROOT / "Sources/WorldCore").glob("[!._]*.swift"))
    sources.append(ROOT / "Scripts/check-natural.swift")
    baseline = {p: digest(p) for p in sources + [runner]}
    if digest(BINARY) != baseline[runner]:
        raise ValueError("Runner differs from the app")
    (run / "baseline.sha256").write_text("".join(f"{v}  {p}\n" for p, v in baseline.items()))
    subprocess.run(["xcrun", "swiftc", "-O", "-whole-module-optimization", "-swift-version", "6",
                    "-parse-as-library", *sources, "-o", control], check=True)
    flags = ["--profile", "--soak", "--probe", "--public-ui", "--guide", "--fresh",
             "--seed", str(SEED), "--pace", "16", "--interval", "15", "--duration", "14645"]
    (run / "options.txt").write_text("\n".join(flags) + "\n")
    (run / "started.utc").write_text(utc())
    observed = set()

    def sample():
        for slot in ("before-crisis", "bay"):
            path = data / (slot + ".plist")
            if not path.exists():
                continue
            raw = path.read_bytes()
            w = plistlib.loads(raw)["world"]
            tick = w["tick"]
            if tick in observed:
                continue
            signal = w.get("lastLight", {})
            if slot == "before-crisis" or signal.get("connected") or (
                    signal.get("origin", {}).get("epoch") == w["epoch"] and
                    tick - signal["origin"]["tick"] < 5000):
                observed.add(tick)
                (samples / f"{tick:09}-{slot}.plist").write_bytes(raw)
                name = signal.get("phase", "-") if signal.get("connected") else slot
                print(f"[saved] epoch={w['epoch']} day={(tick-w['dawn'])//450+1} tick={tick} {name}", flush=True)

    with (run / "runtime.log").open("w") as log:
        with subprocess.Popen([runner, "--data", data, *flags], stdout=subprocess.PIPE,
                              stderr=subprocess.STDOUT, text=True) as game:
            try:
                for line in game.stdout:
                    log.write(line)
                    log.flush()
                    print(line, end="", flush=True)
                    if " cpu=" in line:
                        sample()
            except BaseException:
                if game.poll() is None:
                    game.terminate()
                raise
            if game.wait():
                raise RuntimeError("App failed")
    sample()
    if "PASS longevity" not in (run / "runtime.log").read_text():
        raise ValueError("Missing completion record")
    if any(digest(p) != value for p, value in baseline.items()):
        raise ValueError("Test inputs changed")
    subprocess.run([control, run], check=True)
    (run / "finished.utc").write_text(utc())


if __name__ == "__main__":
    main()
