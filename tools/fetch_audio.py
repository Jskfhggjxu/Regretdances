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
UNAVAIL = os.path.join(ROOT, "audio", "unavailable.txt")
LOOPS = os.path.join(ROOT, "audio", "loop_links.txt")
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
        out[parts[0]] = parts[1].strip().rstrip("&").strip()
    if bad:
        print(f"跳过 {len(bad)} 行无法解析: {bad[:3]}")
    return out


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--dry-run", action="store_true")
    ap.add_argument("--only", type=int, default=0)
    ap.add_argument("--force", action="store_true", help="已存在也重新下载")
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

    # 所有者权限拿不到的音频: 明确标记为无音频（客户端 MusicAsset="" 走静音）
    unavail = {}
    if os.path.exists(UNAVAIL):
        for ln in open(UNAVAIL, encoding="utf-8"):
            ln = ln.strip()
            if not ln or ln.startswith("#"):
                continue
            p = ln.split(None, 1)
            unavail[p[0]] = p[1] if len(p) > 1 else "音频仅所有者可用"
    for sid in list(by_id):
        if sid in unavail:
            for e in by_id.pop(sid):
                mus = e.setdefault("music", {})
                mus["url"] = ""
                mus["unavailable"] = True
                mus["note"] = unavail[sid]
            print(f"  跳过 {sid}（{unavail[sid]}）-> 该表情导出为无音频动作")

    # ---- 两段音效表情的循环音轨(<表情名>_loop.mp3) ----
    loop_links = {}
    if os.path.exists(LOOPS):
        for ln in open(LOOPS, encoding="utf-8"):
            ln = ln.strip()
            if not ln or ln.startswith("#"):
                continue
            p2 = ln.split(None, 1)
            if len(p2) == 2:
                loop_links[p2[0]] = p2[1].strip().rstrip("&").strip()
    if loop_links:
        print(f"循环音轨目标 {len(loop_links)} 个")
        for e in man["dances"]:
            uniq = []
            for sq in (e.get("seq") or []):
                sid = sq.get("soundId")
                if sid and sid not in uniq:
                    uniq.append(sid)
            if len(uniq) < 2:
                continue
            lid = str(int(uniq[1]))
            url = loop_links.get(lid)
            if not url:
                continue
            lname = os.path.splitext(e["file"])[0] + "_loop.mp3"
            lpath = os.path.join(MUSICS, lname)
            if args.force or not (os.path.exists(lpath) and os.path.getsize(lpath) > 10240):
                try:
                    req = urllib.request.Request(url, headers=UA)
                    with urllib.request.urlopen(req, timeout=120) as r:
                        data = r.read()
                except (urllib.error.HTTPError, urllib.error.URLError, TimeoutError, OSError) as ex:
                    print(f"  FAIL loop {lid}: {type(ex).__name__}: {ex}")
                    continue
                if not looks_like_audio(data):
                    print(f"  FAIL loop {lid}: 不是音频/太小 ({len(data)}B)")
                    continue
                os.makedirs(MUSICS, exist_ok=True)
                with open(lpath, "wb") as f:
                    f.write(data)
                print(f"  OK {lname} ({len(data)/1048576:.2f} MB)")
            e.setdefault("music", {})["loopUrl"] = (
                f"https://raw.githubusercontent.com/{REPO}/refs/heads/{BRANCH}/Musics/"
                + urllib.parse.quote(lname, safe=""))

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
    skipped = 0
    for n, sid in enumerate(todo, 1):
        names = [os.path.splitext(e["file"])[0] + ".mp3" for e in by_id[sid]]
        have_all = all(
            os.path.exists(os.path.join(MUSICS, nm)) and os.path.getsize(os.path.join(MUSICS, nm)) > 10240
            for nm in names
        )
        if have_all and not args.force:  # 已经下过 -> 只回填 manifest, 不重复拉
            for e, nm in zip(by_id[sid], names):
                mus = e.setdefault("music", {})
                mus["url"] = f"https://raw.githubusercontent.com/{REPO}/refs/heads/{BRANCH}/Musics/" + urllib.parse.quote(nm, safe="")
                mus.setdefault("skip", 0)
            ok += 1
            skipped += 1
            continue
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
