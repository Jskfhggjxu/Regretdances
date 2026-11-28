#!/usr/bin/env python3
"""audio/ids.txt -> revenge-plugin/index.js + manifest.json (含 sha256 hash)

插件是手写的 Vendetta 格式 IIFE，无需 bundler；这里只做 id 注入和 hash 计算。
"""
import hashlib
import json
import os
import sys

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
IDS = os.path.join(ROOT, "audio", "ids.txt")
TPL = os.path.join(ROOT, "revenge-plugin", "plugin.template.js")
OUT_JS = os.path.join(ROOT, "revenge-plugin", "index.js")
OUT_MAN = os.path.join(ROOT, "revenge-plugin", "manifest.json")


def main():
    ids = []
    for line in open(IDS, encoding="utf-8"):
        for tok in line.split():
            tok = tok.strip()
            if tok and tok.isdigit() and tok not in ids:
                ids.append(tok)
    tpl = open(TPL, encoding="utf-8").read()
    marker = "/*__EXPECTED__*/[]"
    if marker not in tpl:
        raise SystemExit("marker not found")
    js = tpl.replace(marker, "/*__EXPECTED__*/" + json.dumps(ids))
    with open(OUT_JS, "w", encoding="utf-8", newline="\n") as f:
        f.write(js)

    digest = hashlib.sha256(js.encode("utf-8")).hexdigest()
    manifest = {
        "version": "1.3.0",
        "name": "Regretdances Audio Grabber",
        "description": "汇总 Sound Downloader 机器人回复里的音频 CDN 链接，一键复制成 id + url 列表（Regretdances 项目配套）",
        "authors": [{"name": "Jskfhggjxu", "id": "0"}],
        "main": "index.js",
        "vendetta": {"icon": "ic_download_24px"},
        "hash": digest,
    }
    with open(OUT_MAN, "w", encoding="utf-8", newline="\n") as f:
        json.dump(manifest, f, ensure_ascii=False, indent=1)
        f.write("\n")
    print(f"index.js {len(js)} bytes, ids={len(ids)}, sha256={digest}")


if __name__ == "__main__":
    sys.exit(main())
