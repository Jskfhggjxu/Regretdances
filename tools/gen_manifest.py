#!/usr/bin/env python3
"""raw/emotes.json + raw/meta.json -> manifest/dances.json

manifest 是唯一数据源；人工调参字段（speed / volume / enabled / music.*）在重跑时会被保留。
"""
import json
import os
import sys

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
RAW = os.path.join(ROOT, "raw")
MAN = os.path.join(ROOT, "manifest", "dances.json")

KEEP_FIELDS = ("speed", "volume", "enabled", "name", "music_skip", "music_end", "music_url", "note")

DEFAULT_SPEED = 1.0
DEFAULT_VOLUME = 0.7

# 明确剔除的条目（不进 manifest）
EXCLUDED = {
    "box": "动画资源 130223734185133 抓取失败（资源不可读），按要求剔除",
}


def main():
    emotes = json.load(open(os.path.join(RAW, "emotes.json"), encoding="utf-8"))
    meta = json.load(open(os.path.join(RAW, "meta.json"), encoding="utf-8"))
    old = {}
    if os.path.exists(MAN):
        prev = json.load(open(MAN, encoding="utf-8"))
        old = {e["id"]: e for e in prev.get("dances", [])}

    out, skipped = [], []
    for e in emotes:
        if e["id"] in EXCLUDED:
            continue
        m = meta.get(e["id"])
        if not m:
            skipped.append((e["id"], "no meta (export failed)"))
            continue
        p = old.get(e["id"], {})
        entry = {
            "id": e["id"],
            "name": p.get("name") or e["name"],
            "file": e["file"],
            "rarity": e["rarity"],
            "desc": e.get("desc", ""),
            "seq": e["seq"],
            "frames": m["frames"],
            "maxTime": m["maxTime"],
            "loopStart": m["loopStart"],
            "speed": p.get("speed", DEFAULT_SPEED),
            "volume": p.get("volume", DEFAULT_VOLUME),
            "enabled": p.get("enabled", m["frames"] >= 4),
            "music": {
                "soundAssetId": e.get("soundId"),
                "url": p.get("music_url", ""),
                "skip": p.get("music_skip", 0),
                "end": p.get("music_end"),
            },
        }
        if p.get("note"):
            entry["note"] = p["note"]
        out.append(entry)

    out.sort(key=lambda x: (x["rarity"], x["name"].lower()))
    doc = {
        "project": "Regretdances",
        "source": {"game": "Regretevator", "placeId": 4972273297, "gameId": 1709917610},
        "repo": "Jskfhggjxu/Regretdances",
        "branch": "main",
        "fps": 30,
        "defaults": {
            "speedBlend": [16, 28],
            "motionMode": "blend",
            "volume": DEFAULT_VOLUME,
        },
        "counts": {
            "dances": len(out),
            "enabled": sum(1 for x in out if x["enabled"]),
            "frames": sum(x["frames"] for x in out),
            "withMusicSource": sum(1 for x in out if x["music"]["soundAssetId"]),
        },
        "excluded": [{"id": k, "reason": v} for k, v in EXCLUDED.items()],
        "dances": out,
    }
    os.makedirs(os.path.dirname(MAN), exist_ok=True)
    with open(MAN, "w", encoding="utf-8") as f:
        json.dump(doc, f, ensure_ascii=False, indent=1)

    print(f"manifest: {len(out)} dances ({doc['counts']['enabled']} enabled), {doc['counts']['frames']} frames")
    for sid, why in skipped:
        print(f"  skipped {sid}: {why}")
    long_ones = sorted(out, key=lambda x: -x["maxTime"])[:5]
    print("longest:", ", ".join(f"{x['name']}({x['maxTime']}s)" for x in long_ones))
    short = sorted(out, key=lambda x: x["maxTime"])[:5]
    print("shortest:", ", ".join(f"{x['name']}({x['maxTime']}s)" for x in short))


if __name__ == "__main__":
    sys.exit(main())
