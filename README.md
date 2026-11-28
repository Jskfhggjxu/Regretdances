# Regretdances

把 [Regretevator](https://www.roblox.com/games/4972273297)（placeId `4972273297`）**emote 系统里的全部单人舞蹈**
导出成客户端执行器可播放的关键帧动画，并通过 Noya 复现通道（reanimate）把动作复制给别人看。

- 数据来源：游戏内 `ReplicatedStorage.Modules.Databases.Emotes` 的 `Registry`（182 条），
  过滤掉双人/多人表情后剩 **173 条**，成功导出 **172 条**（`box` 的动画资源抓取失败）。
- 采样：`KeyframeSequenceProvider:GetKeyframeSequenceAsync` 直读原始 KeyframeSequence → 按 **30 fps** 重采样，
  零采样误差（不是"播放后逐帧读 Transform"，是直接读作者的关键帧）。
- 输出格式与 [NoyaDances](https://github.com/Jskfhggjxu/NoyaDances) 的 `parseKeyframes` 完全兼容。

## 目录

```
Dances/<名字>.txt      172 个表情关键帧（共 36.2MB / 36266 帧 / 20.1 分钟素材）
Default Settings/      Idle Walk Run Jump Fall 5 个基础动作（Regretevator 原版）
Musics/                136 个原版表情音乐 mp3（69MB，见"音乐"）
lib/                   CustomToolBarForMobile.lua (Satchel 手机版工具条)
manifest/dances.json   唯一数据源（名字/文件/帧数/时长/循环起点/speed/volume/音乐 url）
audio/                 ids.txt / map.json / unavailable.txt / links.txt（下载用）
raw/                   导出的原始清单与统计（emotes.json / meta.json）
tools/                 gen_manifest.py / build.py / make_template.py / validate.py / fetch_audio.py
template/              客户端脚本模板（由 FeNoyaDances.lua 改造）
dist/Regretdances.lua  构建产物 → 这就是要执行的脚本
```

## 关键帧文件格式

```
[1]
    Time: 0.0000
    HumanoidRootPart.CFrame = CFrame.new(0, 0, 0, 1, 0, 0, 0, 1, 0, 0, 0, 1)
    Torso.CFrame = CFrame.new(...)
    Head.CFrame = CFrame.new(...)
    Left Leg.CFrame = CFrame.new(...)
    Left Arm.CFrame = CFrame.new(...)
    Right Leg.CFrame = CFrame.new(...)
    Right Arm.CFrame = CFrame.new(...)
```

解析器是正则驱动，**这 7 条不能破**：

1. 帧头 `[n]`，n 从 1 递增。
2. `Time: ` 后面只能是数字和小数点（`[%d%.]+`），不能负号/科学计数法。
3. 每个部件行 `名字.CFrame = CFrame.new(a,...,l)` 必须**正好 12 个数字**，行内不能有右括号。
4. 部件名只能是字母+空格 → 固定 7 个：`HumanoidRootPart Torso Head Left Arm Right Arm Left Leg Right Leg`。
5. 数值一律 `%.6g`，`-0` 归零；时间 `%.4f`。
6. 循环动画末尾会补一帧「首帧副本」放在 `Time = 时长`，保证 `% MaxTime` 回绕无缝。
7. UTF-8 无 BOM，LF。

名字 → 关节映射（运行时只写 `Motor6D.Transform`）：

| 文本 | 关节 | 含义 |
|---|---|---|
| `Torso` | `HumanoidRootPart.RootJoint` | 全身位移 + 躯干旋转（起伏/倾身都在这里） |
| `Head` | `Torso.Neck` | |
| `Right Arm` / `Left Arm` | `Torso.Right Shoulder` / `Left Shoulder` | |
| `Right Leg` / `Left Leg` | `Torso.Right Hip` / `Left Hip` | |
| `HumanoidRootPart` | 运行时忽略 | 单位矩阵占位 |

## 用法

```lua
loadstring(game:HttpGet("https://raw.githubusercontent.com/Jskfhggjxu/Regretdances/refs/heads/main/dist/Regretdances.lua"))()
```

- **必须在支持 reanimate 的地方跑**（底板/baseplate 这类空场景）。电梯、剧情地图等真实游戏里 dummy 会被服务器回收，动作复制不出去。
- 角色必须是 **R6**（只写 6 条 Motor6D 的 Transform）。
- 首次装备某个 Tool 时才下载对应 txt，缓存目录 `Regretdances/{Dances,Musics,Default Settings}`。
- 卸载：`_G.RegretdancesUnload()`。

## 运行时（dist/Regretdances.lua）

- R6 骨架，动作只写 6 条 Motor6D 的 `Transform`；Gelatek Reanimate 生成 dummy 承担显示与服务器复制。
- **懒加载**：工具装备时才下载对应 txt（单个约 200KB），启动只预取 5 个基础动作。
- 本地缓存目录 `Regretdances/{Dances,Musics,Default Settings}`。
- `LoopStart`：`Continue`（前奏，只播一次）+ `Loop`（主体）拼接的表情，回绕时跳回 `LoopStart` 而不是 0。
- 卸载：`_G.RegretdancesUnload()`；聊天 `-sync <名字>` 可同步给同房间的人。

### 移动动画（Regretevator 原版 + 速度驱动）

| 动作 | AnimationId | 时长 |
|---|---|---|
| idle | `13989672454` | 1.70s |
| walk | `125127664887284` | 0.93s |
| run | `14884520229` | 0.60s |
| jump | `17562837166` | 0.27s |
| fall | `17562837963` | 1.00s |

实测（`Animator:LoadAnimation` 钩子）：**walk 在速度 27.4 触发、run 在 51.4 触发** →
是两条独立动画 + 阈值硬切，不是单动画改 `PlaybackSpeed`。因此运行时取 `RunThreshold = 32`
（2× 基础速度）、并把步幅按 `speed/16` 缩放（`0.65~2.5`）避免滑步。
速度来源是**真实角色**的 `HumanoidRootPart` 水平速度（dummy 自身不产生位移，读它的 `MoveDirection` 恒为 0）。

## 音乐

**已导出**。每个表情在游戏内原本就有独立的 `SoundId`，共 133 个唯一音频（132 个已获取，69MB）：

- 音频来自游戏作者上传的资源，属**仅所有者 place** 可用，因此从 Discord 频道按 id 批量抓取（`tools/fetch_audio.py`）。
- 落地为 `Musics/<表情名>.mp3`，与关键帧同名；共用同一音效的 4 组表情各存一份
  （Floss / Floss 2、Oppa Finger Style / Gangnam Style、ITSUDEMO ×2、THERE'S TWO ×2）。
- manifest 里回填 `music.url` → 构建成 `MusicAsset`；客户端**装备该 Tool 时才下载这一个 mp3**，不预取。
- `Funky Unc` 的音效（`131529772784697`）因权限拿不到，导出为**无音频动作**：
  `music.url = ""` + `music.unavailable = true`，记录在 `audio/unavailable.txt`，
  重跑下载器时会自动跳过、不再报缺。
- 游戏里本身没有音效的 35 个表情（Dab / Slow Clap / Stomping 等）同样 `MusicAsset = ""`，只播动作。
- **音乐与动画时间轴解耦**：音乐到末尾只重启音乐，不动 `danceTime`。曾有的 bug 是「音乐播完 → `danceTime = 0`」，
  遇到「前奏音 + 循环音」两段音效的表情（Rat Dance / Chaze / X-Naut Shuffle）会让 2 秒的前奏无限重播、
  永远进不了循环段（仿真验证：旧 100% 停在前奏，新 3.5%）。
- 上述 3 个表情的**循环音轨已补全**（`Musics/<名>_loop.mp3`，`manifest.music.loopUrl` → `LoopMusicAsset`）：
  运行时前奏音播完自动接上循环音轨，由 `Sound.Looped` 自己循环（Rat Dance 87.2s / Chaze 11.8s / X-Naut 27.0s）。
  缺少循环音轨时才退化为 `MusicOnce = true`（前奏只播一次）。
- `music.skip` / `music.end` 可做节拍对齐（秒）；默认 `skip=0`、`end=null`（播完整曲），手工值会被下载器保留。

## 重新生成

```bash
python3 tools/gen_manifest.py   # raw/*.json -> manifest/dances.json（保留人工调参）
python3 tools/build.py          # manifest -> dist/Regretdances.lua
python3 tools/validate.py .     # 校验 Dances/*.txt（格式 + 帧数 + 时长）
```

导出端（Roblox 内）用 `KeyframeSequenceProvider` 采样并把 txt 写进
`/storage/emulated/0/Delta/Workspace/Regretdances/Dances/`，再同步到本仓库。

## 已知问题 / 待办

- `box`（DevOnly）已按要求剔除（动画资源不可读），见 manifest 的 `excluded`。
- 极短表情待人工复核：`float debug`(2 帧)、`Stomping`(0.2s)、`Parrot Party`/`Barrage`/`Sixty Seventh`(0.27s)。
- 音效未导出（占位）。

## 致谢

- [NoyaDances](https://github.com/Jskfhggjxu/NoyaDances)（ToraWa_Noya / Jskfhggjxu）：客户端跳舞 + 复现渲染框架
- GelatekHub `Reanimate.lua`：reanimate 通道
- Satchel v1.4.1（@WinnersTakesAll）：移动端工具条
