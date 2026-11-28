#!/usr/bin/env python3
"""manifest/dances.json -> dist/Regretdances.lua (注入模板占位符 @@DANCES_TABLE@@)"""
import json
import os
import sys
from urllib.parse import quote

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
TPL = os.path.join(ROOT, "template", "Regretdances.template.lua")
MAN = os.path.join(ROOT, "manifest", "dances.json")
OUT = os.path.join(ROOT, "dist", "Regretdances.lua")
PLACEHOLDER = "\t-- @@DANCES_TABLE@@"


def lua_str(v):
    return '"' + str(v).replace("\\", "\\\\").replace('"', '\\"') + '"'


def num(v):
    if isinstance(v, float):
        if v == int(v):
            return str(int(v))
        return f"{v:g}"
    return str(v)


def entry_lua(e, raw_base):
    music_url = ""
    m = e.get("music") or {}
    if m.get("url"):
        music_url = m["url"]
    end_music = "nil" if m.get("end") in (None, "", 0) else num(m["end"])
    # 一段表情有多条不同音效 = "前奏音 + 循环音"(游戏里分两段播)，我们只收录了前一段 -> 只播一次
    uniq_snd = []
    for sq in (e.get("seq") or []):
        sid = sq.get("soundId")
        if sid and sid not in uniq_snd:
            uniq_snd.append(sid)
    music_once = len(uniq_snd) > 1
    loop_url = m.get("loopUrl") or ""
    loop_name = (os.path.splitext(e["file"])[0] + "_loop.mp3") if loop_url else ""
    lines = [
        "\t{",
        f"\t\tName = {lua_str(e['name'])},",
        f"\t\tId = {lua_str(e['id'])},",
        f"\t\tRarity = {lua_str(e['rarity'])},",
        f"\t\tKeyframeFileName = {lua_str(e['file'])},",
        f"\t\tMusicFileName = {lua_str(os.path.splitext(e['file'])[0] + '.mp3')},",
        f"\t\tKeyframeAsset = {lua_str(raw_base + '/Dances/' + quote(e['file'], safe=''))},",
        f"\t\tMusicAsset = {lua_str(music_url)},",
        f"\t\tMusicOnce = {'true' if music_once else 'false'},",
        f"\t\tLoopMusicFileName = {lua_str(loop_name)},",
        f"\t\tLoopMusicAsset = {lua_str(loop_url)},",
        f"\t\tSkipMusic = {num(m.get('skip') or 0)},",
        f"\t\tEndMusic = {end_music},",
        f"\t\tLoopStart = {num(e.get('loopStart') or 0)},",
        f"\t\tAnimationSpeed = {num(e.get('speed') or 1)},",
        f"\t\tVolume = {num(e.get('volume') or 0.7)},",
        f"\t\tSourceFrames = {e['frames']},",
        "\t\tParsedKeyframes = {},",
        "\t\tMaxTime = 0,",
        "\t\tSoundObj = nil,",
        "\t\tIsCrossfading = false,",
        "\t},",
    ]
    return "\n".join(lines), e["maxTime"]


def main():
    man = json.load(open(MAN, encoding="utf-8"))
    tpl = open(TPL, encoding="utf-8").read()
    raw_base = f"https://raw.githubusercontent.com/{man['repo']}/refs/heads/{man['branch']}"
    table, names, total = [], set(), 0.0
    for e in man["dances"]:
        if not e.get("enabled", True):
            continue
        if e["name"].lower() in names:
            print(f"  WARN duplicate display name: {e['name']} ({e['id']})")
        names.add(e["name"].lower())
        chunk, mt = entry_lua(e, raw_base)
        table.append(chunk)
        total += mt
    if PLACEHOLDER not in tpl:
        raise SystemExit("placeholder not found in template")
    out = tpl.replace(PLACEHOLDER, "\n".join(table))
    os.makedirs(os.path.dirname(OUT), exist_ok=True)
    with open(OUT, "w", encoding="utf-8", newline="\n") as f:
        f.write(out)
    print(f"built {OUT}")
    print(f"  dances={len(table)} clipSeconds={total:.1f} (~{total/60:.1f} min) size={len(out)/1024:.0f}KB")


if __name__ == "__main__":
    sys.exit(main())
