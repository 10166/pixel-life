#!/usr/bin/env python3
"""Summarise only native diagnostics that match this source tree AND app."""
from argparse import ArgumentParser
from bisect import bisect_left
from collections import Counter
from datetime import datetime, timezone
from hashlib import sha256
from pathlib import Path
from statistics import median
from tempfile import TemporaryDirectory
import csv
import json
import plistlib
import re
import subprocess

ROOT = Path(__file__).resolve().parent.parent
BUILD = ROOT / "build"
BINARY = BUILD / "一寸文明.app/Contents/MacOS/PixelLife"
CHECKS = ROOT / ".build/Checks"
KINDS = "smoke screening weather stress preview effects profile contrast lens guide journey soak standard calamities radio radio-lens".split()
RUNS = set("profile contrast lens guide journey soak standard calamities radio radio-lens".split())
INTERVAL = re.compile(
    r"(?P<utc>[\dTZ:-]+) cpu=(?P<cpu_pct>[\d.]+)% rss=(?P<rss_mib>[\d.]+)MiB "
    r"fps=(?P<fps>[\d.]+) render=(?P<render_ms>[\d.]+)ms max=(?P<max_ms>[\d.]+)ms "
    r"epoch=(?P<epoch>\d+) day=(?P<day>\d+) era=(?P<era>\d+) count=(?P<residents>\d+) "
    r"active=(?P<active>true|false) overlay=(?P<overlay>true|false) tick=(?P<tick>\d+)"
)
TOTAL = re.compile(
    r"PASS longevity uptime=([\d.]+)s frames=(\d+) cpu=([\d.]+)% sampledPeakRSS=([\d.]+)MiB "
    r"maxFrame=([\d.]+)ms epoch=(\d+) day=(\d+) era=(\S+) residents=(\d+) saves=true panels=(\d+) tick=(\d+)"
)

def digest(path):
    return sha256(path.read_bytes()).hexdigest()

def fingerprints():
    files = (p for p in (ROOT / "Sources").rglob("*.swift") if not p.name.startswith("._"))
    return {str(p.relative_to(ROOT)): digest(p) for p in sorted(files)}

def matches(directory, binary, sources):
    baseline = directory / "baseline.sha256"
    if not baseline.exists():
        return False
    lines = baseline.read_text().splitlines()
    if not lines or lines[0].split()[0] != binary:
        return False
    listed = {}
    for line in lines[1:]:
        parts = line.split(maxsplit=1)
        if len(parts) != 2:
            return False
        listed[parts[1]] = parts[0]
    return listed == sources

def inspect_run(kind, folder):
    log = (folder / "runtime.log").read_text()
    if "FAIL" in log:
        raise ValueError("unexpected failure marker")
    args = (folder / "options.txt").read_text().splitlines()
    def option(key, default=None):
        return args[args.index("--"+key)+1] if "--"+key in args else default

    result = dict(started_utc=(folder / "started.utc").read_text().strip(),
                  finished_utc=(folder / "finished.utc").read_text().strip(),
                  seed=int(option("seed")), log_sha256=digest(folder / "runtime.log"))
    samples = [x.groupdict() for x in INTERVAL.finditer(log)]
    if kind in RUNS:
        elapsed, frames, cpu, rss, peak, epoch, day, era, people, panels, tick = TOTAL.findall(log)[-1]
        result.update(uptime_s=float(elapsed), frames=int(frames), cpu_pct=float(cpu),
                      sampled_peak_rss_mib=float(rss), max_frame_ms=float(peak), samples=len(samples),
                      final_epoch=int(epoch), final_day=int(day), final_era=era, residents=int(people),
                      panels=int(panels), tick=int(tick), save_round_trip=True, band_pt=int(option("band",20)))
        result["start_pace"] = option("pace")
        # Cross-check the saved generation against the running process and
        # include the inherited signals without exporting names or diaries.
        saved = plistlib.loads((folder / "files/bay.plist").read_bytes())["world"]
        if (saved["epoch"], saved["tick"], len(saved["people"])) != (int(epoch), int(tick), int(people)):
            raise ValueError("final state disagrees with save file")
        result["satellites"] = saved["satellites"]
        result["received"] = [{"epoch":e["epoch"],"day":e["day"]}
                              for e in saved["journal"] if e["kind"] == "signal"]
        if float(elapsed)+0.11 < float(option("duration")):
            raise ValueError("short run")
        if kind in ("radio","radio-lens"):
            first, last, phase, count, lens = re.findall(
                r"\[radio\] begin=(\d+) end=(\d+) phase=(\w+) rescued=(\d+) lens=(\w+) rendered=true",log)[-1]
            rescue = saved["lastLight"]
            if (int(first) != 0 or saved["tick"] != rescue["origin"]["tick"] + int(last) or
                    rescue["origin"]["tick"] != 125 or len(set(rescue["origin"]["crew"])) != 8 or
                    rescue["origin"]["epoch"] != saved["epoch"] or not rescue["connected"] or
                    not rescue["automatic"] or rescue["elapsed"] != int(last) or rescue["phase"] != phase or
                    (lens == "true") != (kind == "radio-lens")):
                raise ValueError("invalid emergency campaign")
            result.update(radio_steps=int(last),radio_phase=phase,at_shelter=int(count))
        if kind == "calamities":
            recorded = re.findall(r"\[crisis\] tick=(\d+) epoch=(\d+) area=(\w+) cause=(.+?) "
                                  r"outcome=(\S+) before=(\d+) after=(\d+) checkpoint=true", log)
            area = sorted({e[2] for e in recorded})
            causes = sorted({e[3] for e in recorded})
            results = sorted({e[4] for e in recorded})
            if not recorded or log.count("[crisis]") != len(recorded) or "--storms" not in args:
                raise ValueError("missing checkpoint verification")
            for _,_,_,_,outcome,before,after in recorded:
                if int(before)-int(after) != {"倒退一代":1,"倒退两代":2}.get(outcome,0):
                    raise ValueError("wrong number of lost eras")
            final = plistlib.loads((folder / "files/before-crisis.plist").read_bytes())["world"]
            if final["tick"]+1 != int(recorded[-1][0]) or final["crisis"]["remaining"] != 1:
                raise ValueError("last rollback not at the boundary")
            result.update(events=len(recorded),regions=area,causes=causes,consequences=results,
                          outcome_counts=dict(Counter(e[4] for e in recorded)))
            # Each sample ends at its last simulated tick. Two events in the
            # same window share one maximum. A partial last window has no
            # measurement. These times include rendering and test read-back.
            ticks = [int(row["tick"]) for row in samples]
            windows = {bisect_left(ticks,int(e[0])) for e in recorded}
            peaks = [float(samples[i]["max_ms"]) for i in windows if i < len(samples)]
            if peaks:
                result.update(event_intervals=len(peaks),median_event_interval_max_ms=median(peaks))
        if "--journey" in args:
            if "PASS 6 eras" not in log:
                raise ValueError("no orbital recovery")
            before = plistlib.loads((folder / "files/before-impact.plist").read_bytes())["world"]
            chapters = [entry for entry in before["journal"]
                        if entry.get("story") == 0 and entry["epoch"] == 1]
            if (before["epoch"] != 1 or before["satellites"] != [1] or
                    [e["era"] for e in chapters] != list(range(6)) or 1 not in saved["satellites"] or
                    saved["epoch"] < 2 or saved["tick"] <= before["tick"]):
                raise ValueError("invalid pre-impact archive, chapters or orbit")
            result["chapter_days"] = [e["day"] for e in chapters]
            result["before_impact_tick"] = before["tick"]
            result["eras"] = [
                dict(seconds=float(t), era=e, day=int(d), epoch=int(g), route=route, people=int(n))
                for t,e,d,g,route,n in re.findall(
                    r"\[journey ([\d.]+)s\] era=(\S+) day=(\d+) epoch=(\d+) route=(\S+) people=(\d+)", log)
            ]
            result["launch_s"] = float(re.findall(r"\[journey ([\d.]+)s\] orbit \[1\] effect=\w+ chapters=6",log)[0])
            n,t = re.findall(r"不落星, (\d+) new residents in ([\d.]+)s",log)[0]
            result.update(rebirth_s=float(t), newcomers=int(n))
        if kind == "guide":
            if "PASS first star and observer framed" not in log:
                raise ValueError("missing second glint")
            result["shots_to_rebirth"] = int(re.findall(r"PASS guide (\d+) shots",log)[0])
    elif kind == "preview":
        result["native_views"] = log.count("PAGE ")
        if not all("PAGE "+page in log for page in ["河湾近景","少一拍的歌","编年史","工坊","第二次仰望","手册-北门长夜","余灯-前夜","余灯-来电","余灯-调频","余灯-沿河点灯","余灯-向海发报","余灯-复明","余灯-年表"]):
            raise ValueError("missing views")
    elif kind == "effects":
        if "PASS SpriteKit" not in log:
            raise ValueError("missing SpriteKit captures")
        result["images"] = sum(1 for p in (folder / "files").rglob("*.png") if not p.name.startswith("._"))
    else:
        if "PASS desktop integration" not in log:
            raise ValueError("incomplete desktop checks")
        if "PASS station, write failures" not in log:
            raise ValueError("missing in-town blackout integration checks")
        if kind == "screening" and "PASS native rescue film" not in log:
            raise ValueError("missing rescue film")
        result["assertion_groups"] = log.count("PASS ")
        result["physical_input"] = "WindowServer" in log and "PASS real WindowServer hit tests" in log
        m = re.search(r"PASS 100 effects, visible panels=(\d+), RSS each 20 casts \(MiB\) (\[[0-9, ]+\])",log)
        if m:
            result.update(panels_after_effects=int(m[1]), rss_every_twenty_casts_mib=json.loads(m[2]))
    return result, samples

def replay(paths):
    # Compile from source to avoid silently linking a stale debug module.
    sources = sorted((ROOT / "Sources/WorldCore").glob("[!._]*.swift"))
    with TemporaryDirectory(prefix="Replay-",dir=ROOT / ".build") as scratch:
        app = Path(scratch) / "replay"
        subprocess.run(["xcrun","swiftc","-O","-whole-module-optimization","-swift-version","6",
                        "-parse-as-library",*sources,ROOT / "Scripts/replay.swift","-o",app],check=True)
        subprocess.run([app,*paths.values()],check=True)

def main():
    parser = ArgumentParser(description=__doc__)
    parser.add_argument("--complete",action="store_true",help="require all app checks and both endurance runs")
    parser.add_argument("--check",action="store_true",help="read only, do not publish files")
    parser.add_argument("--replay",action="store_true",help="recompute completed clock runs from their seeds")
    args = parser.parse_args()
    if not BINARY.is_file():
        parser.error("请先构建应用")
    sources = fingerprints()
    binary = digest(BINARY)
    report = dict(generated_utc=datetime.now(timezone.utc).isoformat(timespec="seconds"),
                  executable_sha256=binary,
                  source_sha256=sha256(json.dumps(sources,sort_keys=True).encode()).hexdigest(),
                  architectures=subprocess.check_output(["lipo","-archs",str(BINARY)],text=True).split(),
                  results={}, missing=[], unfinished={})
    samples = []
    clocks = {}
    for kind in KINDS:
        choices = []
        for p in (CHECKS / kind).glob("Run-*"):
            if not matches(p,binary,sources):
                continue
            if not (p / "finished.utc").exists():
                report["unfinished"][kind] = report["unfinished"].get(kind,0)+1
                continue
            choices.append(p)
        if not choices:
            report["missing"].append(kind)
            continue
        folder = max(choices,key=lambda p: (p / "finished.utc").read_text())
        try:
            if digest(folder / "Runner") != binary:
                raise ValueError("binary changed")
            stats, data = inspect_run(kind,folder)
        except (IndexError,KeyError,ValueError,OSError,plistlib.InvalidFileException) as exc:
            parser.error(f"{kind} · {exc}")
        samples.extend(dict(test=kind,**sample) for sample in data)
        report["results"][kind] = stats
        if kind in RUNS:
            clocks[kind] = folder
        print(f"{kind:10s} {stats['finished_utc']}  {len(data)} samples")
    if not report["results"]:
        parser.error("没有与当前应用和源文件匹配的完整记录")
    if report["missing"]:
        print("缺少同版本记录",", ".join(report["missing"]))
    if args.complete:
        if report["missing"]:
            parser.error("尚未完成整套验收")
        for kind,minimum in [("soak",28800),("standard",36000)]:
            if report["results"][kind]["uptime_s"] < minimum:
                parser.error(f"{kind} · 时长不足")
        for key in ("radio","radio-lens"):
            record = report["results"][key]
            if record["radio_phase"] != "decision" or record["at_shelter"] != 8:
                parser.error(f"{key} · 搜救尚未完成")
        dangers = report["results"]["calamities"]
        if (len(dangers["causes"]) != 8 or len(dangers["regions"]) != 3 or
                not {"倒退一代","倒退两代","开启新纪","受损"}.issubset(dangers["consequences"])):
            parser.error("随机灾变覆盖不足，请用种子 79 复跑")
    if args.replay:
        if not clocks:
            parser.error("尚无可重放的完整实时时钟记录")
        replay(clocks)
        for kind in clocks:
            report["results"][kind]["exact_replay"] = True
    if args.check:
        return
    (BUILD / "验收记录.json").write_text(json.dumps(report,ensure_ascii=False,indent=2)+"\n")
    with (BUILD / "性能采样.csv").open("w",newline="") as fp:
        out = csv.DictWriter(fp,fieldnames=["test",*INTERVAL.groupindex])
        out.writeheader()
        out.writerows(samples)
    print(f"已汇总 {len(report['results'])} 项诊断和 {len(samples)} 条定时采样。")

if __name__ == "__main__":
    main()
