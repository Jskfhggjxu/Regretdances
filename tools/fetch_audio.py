#!/usr/bin/env python3
"""audio/links.txt (每行 "id url") -> Musics/*.mp3 + manifest 回填 + 重新构建

用法:
  python3 tools/fetch_audio.py            # 下载全部
  python3 tools/fetch_audio.py --dry-run  # 只报告会下什么
  python3 tools/fetch_audio.py --only 133 # 只处理前 N 条(试跑)

要点:
  * 一个音频 id 可能被多个表情共用(Floss / Floss 2 等) -> 下一次, 复制成多个文件名
  * 文件名 = 表情的关键帧文件名去掉 .txt + .mp3 (与 manifest 里的 MusicFileName 一致)
  * 校验: 至少 10KB 且是真音频(MP3 帧头 / ID3), 否则判定链接过期或下载失败
  * 回填 manifest: music.url = 仓库 raw 地址, music.skip/end 保留人工值
"""
import argparse
import json
import os
import sys
import urllib.error
import urllib.parse
import urllib.request

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
LINKS = os.path.join(ROOT, "audio", "links.txt")
MAP = os.path.join(ROOT, "audio", "map.json")
MAN = os.path.join(ROOT, "manifest", "dances.json")
MUSICS = os.path.join(ROOT, "Musics")
REPO = "Jskfhggjxu/Regretdances"
BRANCH = "main"
UA = {"User-Agent": "Mozilla/5.0 (Linux; Android 12) AppleWebKit/537.36 Chrome/120 Mobile Safari/537.36"}


def looks_like_audio(data):
    if len(data) < 10240:
        return False
    if data[:3] == b"ID3":
        return True
    if data[:2] in (b"\xff\xfb", b"\xff\xf3", b"\xff\xf2"):
        return True
    if data[:4] == b"OggS" or data[:4] == b"fLaC" or data[:4] == b"RIFF":
        return True
    return b"\xff\xfb" in data[:4096] or b"\xff\xf3" in data[:4096]


def read_links():
    if not os.path.exists(LINKS):
        raise SystemExit(f"缺少 {LINKS}（把插件复制出来的 id url 列表存进去）")
    out, bad = {}, []
    for line in open(LINKS, encoding="utf-8"):
        line = line.strip()
        if not line:
            continue
        parts = line.split(None, 1)
        if len(parts) != 2 or not parts[0].isdigit():
            bad.append(line[:60])
            continue
        out[parts[0]] = parts[1].strip()
    if bad:
        print(f"跳过 {len(bad)} 行无法解析: {bad[:3]}")
    return out


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--dry-run", action="store_true")
    ap.add_argument("--only", type=int, default=0)
    args = ap.parse_args()

    links = read_links()
    amap = json.load(open(MAP, encoding="utf-8"))
    man = json.load(open(MAN, encoding="utf-8"))

    targets = [e for e in man["dances"] if e.get("enabled", True)]
    by_id = {}
    for e in targets:
        sid = (e.get("music") or {}).get("soundAssetId")
        if sid:
            by_id.setdefault(str(int(sid)), []).append(e)

    have = [i for i in by_id if i in links]
    miss = [i for i in by_id if i not in links]
    print(f"目标 id {len(by_id)} 个 | 有链接 {len(have)} | 缺 {len(miss)}")
    if miss:
        print("  缺:", " ".join(miss[:40]) + (" ..." if len(miss) > 40 else ""))
    if args.dry_run:
        for sid in have[:3]:
            names = [e["file"][:-4] + ".mp3" for e in by_id[sid]]
            print(f"  {sid} -> {names}")
        return 0

    os.makedirs(MUSICS, exist_ok=True)
    ok, failed, bytes_total = 0, [], 0
    todo = have[: args.only] if args.only else have
    for n, sid in enumerate(todo, 1):
        url = links[sid]
        try:
            req = urllib.request.Request(url, headers=UA)
            with urllib.request.urlopen(req, timeout=120) as r:
                data = r.read()
        except (urllib.error.HTTPError, urllib.error.URLError, TimeoutError, OSError) as e:
            failed.append((sid, f"{type(e).__name__}: {e}"))
            continue
        if not looks_like_audio(data):
            failed.append((sid, f"不是音频 / 太小 ({len(data)}B)，链接可能已过期"))
            continue
        bytes_total += len(data)
        for e in by_id[sid]:
            name = os.path.splitext(e["file"])[0] + ".mp3"
            with open(os.path.join(MUSICS, name), "wb") as f:
                f.write(data)
            mus = e.setdefault("music", {})
            mus["url"] = f"https://raw.githubusercontent.com/{REPO}/refs/heads/{BRANCH}/Musics/" + urllib.parse.quote(name, safe="")
            mus.setdefault("skip", 0)
        ok += 1
        if n % 20 == 0:
            print(f"  ... {n}/{len(todo)}")

    json.dump(man, open(MAN, "w", encoding="utf-8"), ensure_ascii=False, indent=1)
    print(f"\n下载成功 {ok} 个 id ({bytes_total/1048576:.1f} MB)，失败 {len(failed)}")
    for sid, why in failed[:15]:
        print(f"  FAIL {sid}: {why}")
    if failed:
        print("  失败的 id 可在插件里用「复制缺失的 id」重新抓一遍")
    if ok:
        print("下一步: python3 tools/build.py  然后 commit/push")
    return 0 if not failed else 1


if __name__ == "__main__":
    sys.exit(main())
