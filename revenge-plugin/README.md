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

## 资源下载频道

机器人频道（Regretevator 音频实际在 Discord 上的下载位置）：

```
https://discord.com/channels/1372874723364442184/1576175459916447905
```

## 使用流程

1. 设置页先确认 `0 / 133`。
2. 去机器人频道，按 30 个一批发 id。
3. 机器人一条条回复的过程中，插件自动记账（可在设置页看进度）。
4. 抓完点 **复制全部**，整段贴给作者。

> ⚠️ CDN 链接带过期签名（约 24 小时），抓完尽快发出去；过期只能重抓。

## 设置页里的「诊断」段

若功能异常，设置页底部会列出每个运行时命名空间的解析结果（`metro=ok` / `plugin=MISSING` …）、
`dispatcher=hooked`、以及模块级错误原文。出问题截这一段就能定位。

## 实现说明

- 手写 Vendetta 格式 IIFE，无构建步骤：运行时通过全局 `vendetta` 拿
  `metro` / `patcher` / `plugin.storage` / `ui.components` / `ui.toasts` / `ui.assets`。
- **文件第一个字符必须是代码，不能是注释**：旧通道用 `vendetta=>{return <整个文件>}` 包裹，
  文件若以多行块注释开头，`return /*\n*/ (function…)` 会触发 ASI 变成 `return;` → 返回 undefined，
  插件表现为「已安装、开关开着、但什么都不执行、设置图标灰」。这是本项目踩过的最久的坑。
- **新 addon 通道**用 `(bunny,definePlugin)=>{<文件>;return plugin?.default ?? plugin}`，
  要求文件作用域存在 `plugin` 绑定，且生命周期是 `start/stop/SettingsComponent`（大写 S），
  所以出口写成 `(function(g){ g.plugin = (function(d){…})({}); return g.plugin })(globalThis)`，两套同时满足。
- **不要把 `vendetta.*` 作为 IIFE 参数传入**：任一命名空间缺失会在模块求值阶段抛异常，
  导致插件进入 error 状态、扳手变灰（这是踩过的坑，现在是模块内部惰性解析）。
- 导出同时挂三处（返回对象 / `.default` / `module.exports`），兼容不同加载器。
- `index.js` 由 `tools/build_plugin.py` 从 `plugin.template.js` 注入 id 列表并计算 `sha256` 写进
  `manifest.json`；**改模板后要重跑构建**（否则 hash 对不上，安装会被拒）。
- 逻辑有离线测试：`node tools/test_plugin.js`（mock `vendetta`，覆盖字段名/值、粗体描述、多附件、非目标 id、无附件失败、缺失列表、清空共 7 项断言）。
