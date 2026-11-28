#!/usr/bin/env python3
"""Validate Regretdances keyframe txt files against NoyaDances' parseKeyframes rules."""
import json
import os
import re
import sys

FRAME_RE = re.compile(r"\[\d+\]")
TIME_RE = re.compile(r"Time: ([\d.]+)")
PART_RE = re.compile(r"(\w[\w\s]+)\.CFrame = CFrame\.new\(([^\)]+)\)")
PARTS = ["HumanoidRootPart", "Torso", "Head", "Left Leg", "Left Arm", "Right Leg", "Right Arm"]


def parse(path):
    kfs, cur = [], None
    with open(path, "r", encoding="utf-8", errors="replace") as f:
        txt = f.read()
    for line in txt.splitlines():
        if FRAME_RE.search(line):
            if cur is not None:
                kfs.append(cur)
            cur = {}
        elif cur is not None:
            m = TIME_RE.search(line)
            if m:
                cur["Time"] = float(m.group(1))
            else:
                m = PART_RE.search(line)
                if m:
                    cur[m.group(1).strip()] = [float(x) for x in m.group(2).split(",")]
    if cur is not None and "Time" in cur:
        kfs.append(cur)
    return kfs, txt


def main(root):
    ddir = os.path.join(root, "Dances")
    meta_path = os.path.join(root, "raw", "meta.json")
    meta = {}
    if os.path.exists(meta_path):
        meta = json.load(open(meta_path, encoding="utf-8"))
    by_file = {v["file"]: v for v in meta.values() if isinstance(v, dict) and "file" in v}

    problems, total_bytes, total_frames, worst = [], 0, 0, []
    files = sorted(f for f in os.listdir(ddir) if f.endswith(".txt"))
    for fn in files:
        p = os.path.join(ddir, fn)
        kfs, txt = parse(p)
        total_bytes += len(txt.encode("utf-8"))
        total_frames += len(kfs)
        errs = []
        if len(kfs) < 2:
            errs.append("frames<2")
        prev = -1.0
        for i, k in enumerate(kfs):
            if "Time" not in k:
                errs.append(f"frame{i+1}: no Time")
                break
            if k["Time"] <= prev + 1e-9:
                errs.append(f"frame{i+1}: time not increasing ({k['Time']} <= {prev})")
                break
            prev = k["Time"]
            for part in PARTS:
                if part not in k:
                    errs.append(f"frame{i+1}: missing {part}")
                    break
                if len(k[part]) != 12:
                    errs.append(f"frame{i+1}: {part} has {len(k[part])} nums")
                    break
            if errs:
                break
        m = by_file.get(fn)
        if m:
            if abs(kfs[-1]["Time"] - m["maxTime"]) > 0.0002:
                errs.append(f"maxTime mismatch {kfs[-1]['Time']} vs {m['maxTime']}")
            if len(kfs) != m["frames"]:
                errs.append(f"frame count {len(kfs)} vs {m['frames']}")
        else:
            errs.append("no meta entry")
        if errs:
            problems.append((fn, errs[:3]))
        worst.append((len(txt), fn, len(kfs)))

    print(f"files={len(files)} frames={total_frames} bytes={total_bytes/1048576:.1f}MB")
    worst.sort(reverse=True)
    print("largest:", ", ".join(f"{fn}({n}f,{b//1024}KB)" for b, fn, n in worst[:5]))
    print("smallest:", ", ".join(f"{fn}({n}f,{b//1024}KB)" for b, fn, n in worst[-3:]))
    if problems:
        print(f"PROBLEMS {len(problems)}:")
        for fn, errs in problems[:20]:
            print("  ", fn, "|", "; ".join(errs))
    else:
        print("ALL OK")
    return 0 if not problems else 1


if __name__ == "__main__":
    sys.exit(main(sys.argv[1] if len(sys.argv) > 1 else "."))
