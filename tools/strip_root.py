#!/usr/bin/env python3
"""剥离关键帧里的水平根位移（X/Z 平移），保留 Y（上下起伏）。

用途：个别表情的关键帧把整段躯体平移了 3~16 stud（游戏里是"瞬移梗"），
而运行时只写 Motor6D.Transform，HRP 不会跟着动 → 躯体会离身体很远、看起来断手断脚。
对 manifest 里标记 stripRootXY=true 的条目跑一次即可（幂等：已归零的会跳过）。
"""
import json
import os
import re
import sys

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
MAN = os.path.join(ROOT, "manifest", "dances.json")
TORSO = re.compile(r"^(\s+Torso\.CFrame = CFrame\.new\()([^)]+)(\))$")
LIMIT = float(os.environ.get("STRIP_LIMIT", "3.0"))


def one(path, strip):
    out, changed = [], 0
    for line in open(path, encoding="utf-8"):
        m = TORSO.match(line.rstrip("\n"))
        if not m:
            out.append(line)
            continue
        nums = m.group(2).split(",")
        vals = [float(x) for x in nums]
        if strip and (abs(vals[0]) > LIMIT or abs(vals[2]) > LIMIT):
            vals[0] = 0.0
            vals[2] = 0.0
            changed += 1
        out.append(m.group(1) + ", ".join(("%.6g" % v) if v != 0 else "0" for v in vals) + ")\n")
    return out, changed


def main():
    apply = "--apply" in sys.argv
    man = json.load(open(MAN, encoding="utf-8"))
    targets = []
    for e in man["dances"]:
        if e.get("stripRootXY"):
            targets.append(e)
    if not targets:
        # 没有标记时，自动找出超限的条目供参考
        for e in man["dances"]:
            p = os.path.join(ROOT, "Dances", e["file"])
            over = 0
            for line in open(p, encoding="utf-8"):
                m = TORSO.match(line.rstrip("\n"))
                if m:
                    v = [float(x) for x in m.group(2).split(",")]
                    if abs(v[0]) > LIMIT or abs(v[2]) > LIMIT:
                        over += 1
            if over:
                targets.append((e, over))
        print(f"未标记 stripRootXY；以下 {len(targets)} 个条目超过 {LIMIT} stud（加 stripRootXY 后再跑）：")
        for e, over in sorted(targets, key=lambda t: -t[1]):
            print(f"  {e['name'][:36]:36s} frames-over={over:4d}  {e['file']}")
        print("\n用法: 在 manifest 里给条目加 \"stripRootXY\": true, 然后 python3 tools/strip_root.py --apply")
        return 0

    for e in targets:
        p = os.path.join(ROOT, "Dances", e["file"])
        lines, changed = one(p, True)
        if changed:
            if apply:
                open(p, "w", encoding="utf-8", newline="\n").writelines(lines)
            print(f"  {'fixed' if apply else 'would-fix'}: {e['name']} ({changed} frames)")
        else:
            print(f"  skip (已归零): {e['name']}")
    return 0


if __name__ == "__main__":
    sys.exit(main())
