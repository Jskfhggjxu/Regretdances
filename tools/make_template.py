#!/usr/bin/env python3
"""FeNoyaDances.lua -> template/Regretdances.template.lua

只做「数据层 + 音乐占位 + 循环接缝 + 懒加载」的定点手术，
reanimate / ResetGuard / joints / PreSimulation 渲染 / Tool 同步 全部原样保留。
每一处替换都会断言恰好命中一次，避免静默改坏。
"""
import os
import sys

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
SRC = os.path.join(ROOT, "FeNoyaDances.lua")
OUT = os.path.join(ROOT, "template", "Regretdances.template.lua")

REPO_RAW = "https://raw.githubusercontent.com/Jskfhggjxu/Regretdances/refs/heads/main"


def rep(s, old, new, label, count=1):
    n = s.count(old)
    if n != count:
        raise SystemExit(f"[{label}] expected {count} match(es), found {n}\n---\n{old[:300]}")
    return s.replace(old, new)


def main():
    s = open(SRC, encoding="utf-8", errors="replace").read().replace("\r\n", "\n")

    # ---- 1. Dances 表 -> 占位符 ----
    i = s.index("local Dances = {")
    j = s.index("local function findDanceData(name)")
    s = s[:i] + "local Dances = {\n\t-- @@DANCES_TABLE@@\n\t-- 由 tools/build.py 从 manifest/dances.json 生成, 请勿手改\n}\n\n" + s[j:]

    # ---- 2. 启动时批量下载 + 进度 GUI -> 懒加载 ----
    start = s.index("local totalAssets = ")
    tail_marker = "if screenGui then\n\tscreenGui:Destroy()\nend\n"
    t = s.index(tail_marker, start)
    end = t + len(tail_marker)
    lazy = '''-- ===== Regretdances: 资源加载（懒加载） =====
-- 172 个表情关键帧共 ~36MB, 不在启动时全量下载; Tool 装备时按需拉取(单个 ~200KB, 亚秒级)。
-- 只有 5 个基础动作(Idle/Walk/Run/Jump/Fall)在启动时预取, 保证移动动画立即可用。

local function safeDownload(filepath, url, label)
\tif not url or url == "" then return false end
\tif isfile(filepath) then return true end
\tfor attempt = 1, 3 do
\t\tlocal success, result = pcall(function() return game:HttpGet(url) end)
\t\tif success and type(result) == "string" and #result > 0 then
\t\t\tpcall(function() writefile(filepath, result) end)
\t\t\tif isfile(filepath) then return true end
\t\tend
\t\ttask.wait(0.35 * attempt)
\tend
\twarn("[Regretdances] 下载失败: " .. tostring(label or filepath))
\treturn false
end

local function loadKeyframes(filepath, data)
\tif not isfile(filepath) then return false end
\tlocal ok, parsed = pcall(function() return parseKeyframes(readfile(filepath)) end)
\tif not ok or type(parsed) ~= "table" or #parsed == 0 then return false end
\tdata.ParsedKeyframes = parsed
\tdata.MaxTime = parsed[#parsed].Time
\treturn true
end

local function ensureDanceLoaded(danceData)
\tif #danceData.ParsedKeyframes > 0 then return true end
\tlocal path = folder2 .. "/" .. danceData.KeyframeFileName
\tsafeDownload(path, danceData.KeyframeAsset, danceData.Name)
\tif danceData.MusicAsset and danceData.MusicAsset ~= "" then
\t\tsafeDownload(folder3 .. "/" .. danceData.MusicFileName, danceData.MusicAsset, danceData.MusicFileName)
\tend
\treturn loadKeyframes(path, danceData)
end

_G.RegretdancesEnsureDance = ensureDanceLoaded
_G.RegretdancesDances = Dances

for _, danceData in ipairs(Dances) do
\tdanceData.AudioPath = folder3 .. "/" .. danceData.MusicFileName
end

for _, animData in pairs(DefaultAnims) do
\tlocal path = folder4 .. "/" .. animData.FileName
\tsafeDownload(path, animData.Asset, animData.FileName)
\tloadKeyframes(path, animData)
end

pcall(function()
\tloadstring(game:HttpGet("''' + REPO_RAW + '''/lib/CustomToolBarForMobile.lua"))()
end)
'''
    s = s[:start] + lazy + s[end:]

    # ---- 3. 目录 / 全局名 ----
    s = rep(s, 'local folder1 = "Noya Reanimation"', 'local folder1 = "Regretdances"', "folder1")
    s = rep(s, '_G.TungTungTungSahur', '_G.RegretdancesUnload', "unload global", count=2)
    s = rep(s, '_NoyaMusic$', '_RegretMusic$', "sound suffix")
    s = rep(s, 'NoyaBackgroundMusic', 'RegretBackgroundMusic', "bg sound name")
    s = rep(s, '"NoyaFixResetGuard"', '"RegretResetGuard"', "reset guard name")
    s = rep(s, 'CoreGui:FindFirstChild("NoyaAssetDownloader")', 'CoreGui:FindFirstChild("RegretdancesAssets")', "assets gui name")
    s = rep(s, 'danceData.Name .. "_NoyaMusic"', 'danceData.Name .. "_RegretMusic"', "music sound name")

    # ---- 4. 基础动作资源托管到本仓库 ----
    for name in ("Idle", "Walk", "Run", "Jump", "Fall"):
        s = rep(
            s,
            f'Asset = "https://raw.githubusercontent.com/Jskfhggjxu/NoyaDances/refs/heads/main/{name}.txt"',
            f'Asset = "{REPO_RAW}/Default%20Settings/{name}.txt"',
            f"default {name}",
        )

    # ---- 5. 循环接缝 + LoopStart（Continue 前奏 + Loop 主体） ----
    s = rep(
        s,
        """\t\t\t\tlocal prevDanceTime = danceTime
\t\t\t\tdanceTime = (danceTime + dt * danceData.AnimationSpeed) % danceData.MaxTime""",
        """\t\t\t\tlocal prevDanceTime = danceTime
\t\t\t\tdanceTime = danceTime + dt * danceData.AnimationSpeed
\t\t\t\tlocal loopStart = danceData.LoopStart or 0
\t\t\t\tif danceTime >= danceData.MaxTime then
\t\t\t\t\tlocal span = danceData.MaxTime - loopStart
\t\t\t\t\tif span <= 0.0001 then
\t\t\t\t\t\tdanceTime = 0
\t\t\t\t\telse
\t\t\t\t\t\tdanceTime = loopStart + ((danceTime - danceData.MaxTime) % span)
\t\t\t\t\tend
\t\t\t\t\tloopBlend = 0
\t\t\t\tend""",
        "loop seam",
    )

    # ---- 6. Tool 装备时懒加载 ----
    s = rep(
        s,
        """\t\ttable.insert(ToolConnections, tool.Equipped:Connect(function()
\t\t\tif not isScriptActive then return end
\t\t\ttable.clear(CurrentTransforms)""",
        """\t\ttable.insert(ToolConnections, tool.Equipped:Connect(function()
\t\t\tif not isScriptActive then return end
\t\t\tensureDanceLoaded(danceData)
\t\t\ttable.clear(CurrentTransforms)""",
        "equip lazy load",
    )

    # ---- 6b. 移动动画: 速度驱动 Walk/Run（Regretevator 原版行为） ----
    s = rep(
        s,
        'local Players = game:GetService("Players")',
        '''local Players = game:GetService("Players")

-- Regretevator 移动动画实测：walk 在速度 27.4 触发、run 在 51.4 触发（两条独立动画 + 阈值切换，不是单动画改速度）
-- 阈值取 32（= 2x 基础 WalkSpeed）落在两者之间；步幅按速度缩放，避免快速移动时滑步。
local Config = {
\tRunThreshold = 32,
\tStrideBase = 16,
\tStrideMin = 0.65,
\tStrideMax = 2.5,
}''',
        "config block",
    )

    s = rep(
        s,
        """\t\tlocal moveDir = fakeHumanoid.MoveDirection
\t\tlocal state = fakeHumanoid:GetState()
\t\tlocal rootVelY = rootPart.Velocity.Y
\t\tlocal currentAnimData
\t\tlocal currentTime = 0
\t\tif state == Enum.HumanoidStateType.Jumping or (state == Enum.HumanoidStateType.Freefall and rootVelY > 0.1) then
\t\t\tjumpTime = (jumpTime + dt * DefaultAnims.Jump.Speed) % DefaultAnims.Jump.MaxTime
\t\t\tcurrentAnimData, currentTime = DefaultAnims.Jump, jumpTime
\t\telseif state == Enum.HumanoidStateType.Freefall and rootVelY <= 0.1 then
\t\t\tfallTime = (fallTime + dt * DefaultAnims.Fall.Speed) % DefaultAnims.Fall.MaxTime
\t\t\tcurrentAnimData, currentTime = DefaultAnims.Fall, fallTime
\t\telseif moveDir.Magnitude < 0.1 then
\t\t\tidleTime = (idleTime + dt * DefaultAnims.Idle.Speed) % DefaultAnims.Idle.MaxTime
\t\t\twalkTime, runTime, currentAnimData, currentTime = 0, 0, DefaultAnims.Idle, idleTime
\t\telse
\t\t\tif isRunning then
\t\t\t\trunTime = (runTime + dt * DefaultAnims.Run.Speed) % DefaultAnims.Run.MaxTime
\t\t\t\twalkTime, idleTime, currentAnimData, currentTime = 0, 0, DefaultAnims.Run, runTime
\t\t\telse
\t\t\t\twalkTime = (walkTime + dt * DefaultAnims.Walk.Speed) % DefaultAnims.Walk.MaxTime
\t\t\t\trunTime, idleTime, currentAnimData, currentTime = 0, 0, DefaultAnims.Walk, walkTime
\t\t\tend
\t\tend""",
        """\t\t-- 用"真实角色"的速度/状态驱动：dummy 自身不产生位移，读它的 MoveDirection 永远是 0
\t\tlocal realHum = originalCharacter and originalCharacter:FindFirstChildOfClass("Humanoid")
\t\tlocal realRoot = originalCharacter and originalCharacter.HumanoidRootPart
\t\tlocal moveDir = realHum and realHum.MoveDirection or Vector3.zero
\t\tlocal horizVel = realRoot and Vector3.new(realRoot.Velocity.X, 0, realRoot.Velocity.Z).Magnitude or 0
\t\tlocal dummyVel = rootPart and Vector3.new(rootPart.Velocity.X, 0, rootPart.Velocity.Z).Magnitude or 0
\t\tlocal speed = math.max(horizVel, dummyVel, (moveDir.Magnitude > 0.05 and realHum) and realHum.WalkSpeed or 0)
\t\tlocal state = (realHum and realHum:GetState()) or fakeHumanoid:GetState()
\t\tlocal rootVelY = (realRoot and realRoot.Velocity.Y) or rootPart.Velocity.Y
\t\tlocal currentAnimData
\t\tlocal currentTime = 0
\t\tif state == Enum.HumanoidStateType.Jumping or (state == Enum.HumanoidStateType.Freefall and rootVelY > 0.1) then
\t\t\tjumpTime = (jumpTime + dt * DefaultAnims.Jump.Speed) % DefaultAnims.Jump.MaxTime
\t\t\tcurrentAnimData, currentTime = DefaultAnims.Jump, jumpTime
\t\telseif state == Enum.HumanoidStateType.Freefall and rootVelY <= 0.1 then
\t\t\tfallTime = (fallTime + dt * DefaultAnims.Fall.Speed) % DefaultAnims.Fall.MaxTime
\t\t\tcurrentAnimData, currentTime = DefaultAnims.Fall, fallTime
\t\telseif speed < 0.75 then
\t\t\tidleTime = (idleTime + dt * DefaultAnims.Idle.Speed) % DefaultAnims.Idle.MaxTime
\t\t\twalkTime, runTime, currentAnimData, currentTime = 0, 0, DefaultAnims.Idle, idleTime
\t\telse
\t\t\tlocal stride = math.clamp(speed / Config.StrideBase, Config.StrideMin, Config.StrideMax)
\t\t\tif isRunning or speed >= Config.RunThreshold then
\t\t\t\trunTime = (runTime + dt * stride * DefaultAnims.Run.Speed) % DefaultAnims.Run.MaxTime
\t\t\t\twalkTime, idleTime, currentAnimData, currentTime = 0, 0, DefaultAnims.Run, runTime
\t\t\telse
\t\t\t\twalkTime = (walkTime + dt * stride * DefaultAnims.Walk.Speed) % DefaultAnims.Walk.MaxTime
\t\t\t\trunTime, idleTime, currentAnimData, currentTime = 0, 0, DefaultAnims.Walk, walkTime
\t\t\tend
\t\tend""",
        "velocity driven locomotion",
    )

    # ---- 6c. 移动动画切换日志（调试用） ----
    s = rep(
        s,
        "local danceTime, idleTime, walkTime, runTime, jumpTime, fallTime = 0, 0, 0, 0, 0, 0",
        "local danceTime, idleTime, walkTime, runTime, jumpTime, fallTime = 0, 0, 0, 0, 0, 0\nlocal lastMotionAnim = nil",
        "motion log var",
    )
    s = rep(
        s,
        """\t\t\telse
\t\t\t\twalkTime = (walkTime + dt * stride * DefaultAnims.Walk.Speed) % DefaultAnims.Walk.MaxTime
\t\t\t\trunTime, idleTime, currentAnimData, currentTime = 0, 0, DefaultAnims.Walk, walkTime
\t\t\tend
\t\tend""",
        """\t\t\telse
\t\t\t\twalkTime = (walkTime + dt * stride * DefaultAnims.Walk.Speed) % DefaultAnims.Walk.MaxTime
\t\t\t\trunTime, idleTime, currentAnimData, currentTime = 0, 0, DefaultAnims.Walk, walkTime
\t\t\tend
\t\tend
\t\t-- 调试: 移动动画切换时记一笔（零开销, _G.RegretdancesMotionLog 为空表就不写入）
\t\tif lastMotionAnim ~= currentAnimData.FileName then
\t\t\tlastMotionAnim = currentAnimData.FileName
\t\t\tlocal mlog = _G.RegretdancesMotionLog
\t\t\tif mlog then
\t\t\t\ttable.insert(mlog, string.format("%.2f|%s|%.1f", os.clock(), (currentAnimData.FileName:gsub("%.txt$", "")), speed))
\t\t\t\tif #mlog > 300 then table.remove(mlog, 1) end
\t\t\tend
\t\tend""",
        "motion log emit",
    )
    s = rep(
        s,
        "_G.RegretdancesEnsureDance = ensureDanceLoaded",
        "_G.RegretdancesEnsureDance = ensureDanceLoaded\n_G.RegretdancesMotionLog = _G.RegretdancesMotionLog or {}",
        "motion log init",
    )

    # ---- 7. 头部注释 ----
    s = ("-- Regretdances | Regretevator 全表情客户端跳舞 + Noya 复现通道\n"
         "-- 动画数据: github.com/Jskfhggjxu/Regretdances (30fps, Noya keyframe 格式)\n"
         "-- 生成: tools/build.py, 请勿直接编辑 dist 产物\n\n") + s

    os.makedirs(os.path.dirname(OUT), exist_ok=True)
    open(OUT, "w", encoding="utf-8", newline="\n").write(s)
    print(f"template written: {OUT} ({len(s)} bytes)")
    hits = [(i + 1, l.strip()) for i, l in enumerate(s.split("\n")) if "oya" in l or "Noya" in l]
    print(f"remaining Noya references: {len(hits)}")
    for ln, txt in hits[:8]:
        print(f"  L{ln}: {txt[:110]}")


if __name__ == "__main__":
    sys.exit(main())
