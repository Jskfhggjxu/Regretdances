# Regretdances Audio Grabber（Revenge 插件）

配套 [Regretdances](../README.md) 项目用：把 Discord 上 **Sound Downloader** 机器人回复里的音频 CDN 链接
汇总成一份 `id url` 文本，一次复制整段交给作者去批量下载。

## 它做什么

1. 挂 `FluxDispatcher.dispatch`，捕获 `MESSAGE_CREATE` / `MESSAGE_UPDATE`。
2. 从 embed 里抠 **Audio ID**（支持 `Audio ID` 字段名+值、`**Audio ID:** 123` 这类描述文本）。
3. 从附件里取链接（优先 `mp3/ogg/wav/m4a/flac/aac/opus/mp4/webm`，多个附件时跳过图片）。
4. 只保留 `audio/ids.txt` 里那 133 个目标 id，其他消息不会污染。
5. 设置页支持：**复制全部**、**扫描当前频道历史**（插件装好前就发过的也能收回来）、**复制缺失 id**、**清空**。

## 安装

1. 先复制这个**目录地址**（不要带 `/manifest.json`，也不要结尾斜杠）：

   ```
   https://raw.githubusercontent.com/Jskfhggjxu/Regretdances/refs/heads/main/revenge-plugin
   ```

   客户端会把地址当目录，自己拼 `/manifest.json` 去取清单。

2. Discord → 设置 → **Revenge** → **Plugins** → `+` → **Import from clipboard** → **Install**。
3. 启用插件，点齿轮进设置页。

> 踩过的坑：直接把 `.../revenge-plugin/manifest.json` 粘进去会失败——客户端会把它当目录，
> 拼成 `.../manifest.json/manifest.json` 然后 404。

## 使用流程

1. 设置页先确认 `0 / 133`。
2. 去机器人频道，按 30 个一批发 id。
3. 机器人一条条回复的过程中，插件自动记账（可在设置页看进度）。
4. 抓完点 **复制全部**，整段贴给作者。

> ⚠️ CDN 链接带过期签名（约 24 小时），抓完尽快发出去；过期只能重抓。

## 实现说明

- 手写 Vendetta 格式 IIFE，无构建步骤：运行时通过全局 `vendetta` 拿
  `metro` / `patcher` / `plugin.storage` / `ui.components` / `ui.toasts` / `ui.assets`。
- `index.js` 由 `tools/build_plugin.py` 从 `plugin.template.js` 注入 id 列表并计算 `sha256` 写进
  `manifest.json`；**改模板后要重跑构建**（否则 hash 对不上，安装会被拒）。
- 逻辑有离线测试：`node tools/test_plugin.js`（mock `vendetta`，覆盖字段名/值、粗体描述、多附件、非目标 id、无附件失败、缺失列表、清空共 7 项断言）。
