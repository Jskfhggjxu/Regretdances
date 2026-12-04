-- Regretdances | Regretevator 全表情客户端跳舞 + Noya 复现通道
-- 动画数据: github.com/Jskfhggjxu/Regretdances (30fps, Noya keyframe 格式)
-- 生成: tools/build.py, 请勿直接编辑 dist 产物




if not game:IsLoaded() then game.Loaded:Wait() end

local TS = game:GetService("TweenService")
local LocalPlayer = game:GetService("Players").LocalPlayer
local RunService = game:GetService("RunService")
local UIS = game:GetService("UserInputService")
local SoundService = game:GetService("SoundService")
local Workspace = game:GetService("Workspace")
local StarterGui = game:GetService("StarterGui")
local CoreGui = game:GetService("CoreGui")
local Players = game:GetService("Players")

-- Regretevator 移动动画实测：walk 在速度 27.4 触发、run 在 51.4 触发（两条独立动画 + 阈值切换，不是单动画改速度）
-- 阈值取 32（= 2x 基础 WalkSpeed）落在两者之间；步幅按速度缩放，避免快速移动时滑步。
local Config = {
	RunThreshold = 32,
	StrideBase = 16,
	StrideMin = 0.65,
	StrideMax = 2.5,
}

local Connections = {}
local ToolConnections = {}

local originalCharacter = LocalPlayer.Character
local currentCharacter = nil
local fakeHumanoid = nil
local rootPart = nil
local torso = nil
local headPart = nil
local activeJoints = {}

local bgMusicObj = nil
local isScriptActive = true
local hasReanimated = false

local function clearToolConnections()
	for _, conn in ipairs(ToolConnections) do
		if conn and typeof(conn) == "RBXScriptConnection" and conn.Connected then
			conn:Disconnect()
		end
	end
	table.clear(ToolConnections)
end

local Dances = {
	-- @@DANCES_TABLE@@
	-- 由 tools/build.py 从 manifest/dances.json 生成, 请勿手改
}

local function findDanceData(name)
	for _, dance in ipairs(Dances) do
		if dance.Name:lower() == name:lower() then return dance end
	end
	return nil
end

_G.RegretdancesUnload = function()
	isScriptActive = false
	-- 把相机还给真角色, 否则相机还挂在(即将销毁的)假角色头上
	pcall(function()
		local cam = Workspace.CurrentCamera
		local realHum = originalCharacter and originalCharacter:FindFirstChildOfClass("Humanoid")
		if cam and realHum and realHum.Health > 0 then cam.CameraSubject = realHum end
	end)
	hasReanimated = false
	for _, conn in ipairs(Connections) do
		if conn and typeof(conn) == "RBXScriptConnection" and conn.Connected then
			conn:Disconnect()
		end
	end
	table.clear(Connections)
	clearToolConnections()
	for _, obj in pairs(SoundService:GetChildren()) do
		if obj:IsA("Sound") and (obj.Name:match("_RegretMusic$") or obj.Name:match("_RegretMusicLoop$") or obj.Name == "RegretBackgroundMusic") then
			pcall(function()
				obj:Stop()
				obj:Destroy()
			end)
		end
	end
	if bgMusicObj then
		pcall(function() bgMusicObj:Stop(); bgMusicObj:Destroy() end)
		bgMusicObj = nil
	end
	local backpack = LocalPlayer:FindFirstChildOfClass("Backpack")
	if backpack then
		for _, obj in ipairs(backpack:GetChildren()) do
			if obj:IsA("Tool") and (findDanceData(obj.Name) or obj.Name == "[Char] Run") then obj:Destroy() end
		end
	end
	if currentCharacter then
		for _, obj in ipairs(currentCharacter:GetChildren()) do
			if obj:IsA("Tool") and (findDanceData(obj.Name) or obj.Name == "[Char] Run") then obj:Destroy() end
		end
	end
	local oldGui = CoreGui:FindFirstChild("RegretdancesAssets")
	if oldGui then oldGui:Destroy() end
end

if _G.OldNoyaCleanup then pcall(_G.OldNoyaCleanup) end
_G.OldNoyaCleanup = _G.RegretdancesUnload

local DefaultAnims = {
	Idle = { FileName = "Idle.txt", Asset = "https://raw.githubusercontent.com/Jskfhggjxu/Regretdances/refs/heads/main/Default%20Settings/Idle.txt", ParsedKeyframes = {}, MaxTime = 0, Speed = 1 },
	Walk = { FileName = "Walk.txt", Asset = "https://raw.githubusercontent.com/Jskfhggjxu/Regretdances/refs/heads/main/Default%20Settings/Walk.txt", ParsedKeyframes = {}, MaxTime = 0, Speed = 1 },
	Run = { FileName = "Run.txt", Asset = "https://raw.githubusercontent.com/Jskfhggjxu/Regretdances/refs/heads/main/Default%20Settings/Run.txt", ParsedKeyframes = {}, MaxTime = 0, Speed = 1 },
	Jump = { FileName = "Jump.txt", Asset = "https://raw.githubusercontent.com/Jskfhggjxu/Regretdances/refs/heads/main/Default%20Settings/Jump.txt", ParsedKeyframes = {}, MaxTime = 0, Speed = 1 },
	Fall = { FileName = "Fall.txt", Asset = "https://raw.githubusercontent.com/Jskfhggjxu/Regretdances/refs/heads/main/Default%20Settings/Fall.txt", ParsedKeyframes = {}, MaxTime = 0, Speed = 1 }
}

local folder1 = "Regretdances"
local folder2 = folder1 .. "/Dances"
local folder3 = folder1 .. "/Musics"
local folder4 = folder1 .. "/Default Settings"

if not isfolder(folder1) then makefolder(folder1) end
if not isfolder(folder2) then makefolder(folder2) end
if not isfolder(folder3) then makefolder(folder3) end
if not isfolder(folder4) then makefolder(folder4) end

local bgMusicPath = folder4 .. "/BackgroundMusic.mp3"

local function parseKeyframes(fileContent)
	local Keyframes = {}
	local currentFrame = {}
	for line in fileContent:gmatch("[^\r\n]+") do
		if line:match("%[%d+%]") then
			if currentFrame.Time then table.insert(Keyframes, currentFrame) end
			currentFrame = {}
		elseif line:match("Time: ([%d%.]+)") then
			currentFrame.Time = tonumber(line:match("Time: ([%d%.]+)"))
		elseif line:match("(%w[%w%s]+)%.CFrame = CFrame%.new%(([^%)]+)%)") then
			local partName, cfData = line:match("(%w[%w%s]+)%.CFrame = CFrame%.new%(([^%)]+)%)")
			local args = {}
			for val in cfData:gmatch("[^,]+") do table.insert(args, tonumber(val)) end
			if #args == 12 then currentFrame[partName] = CFrame.new(unpack(args)) end
		end
	end
	if currentFrame.Time then table.insert(Keyframes, currentFrame) end
	return Keyframes
end

-- ===== Regretdances: 资源加载（懒加载） =====
-- 172 个表情关键帧共 ~36MB, 不在启动时全量下载; Tool 装备时按需拉取(单个 ~200KB, 亚秒级)。
-- 只有 5 个基础动作(Idle/Walk/Run/Jump/Fall)在启动时预取, 保证移动动画立即可用。

local function safeDownload(filepath, url, label)
	if not url or url == "" then return false end
	if isfile(filepath) then return true end
	for attempt = 1, 3 do
		local success, result = pcall(function() return game:HttpGet(url) end)
		if success and type(result) == "string" and #result > 0 then
			pcall(function() writefile(filepath, result) end)
			if isfile(filepath) then return true end
		end
		task.wait(0.35 * attempt)
	end
	warn("[Regretdances] 下载失败: " .. tostring(label or filepath))
	return false
end

local function loadKeyframes(filepath, data)
	if not isfile(filepath) then return false end
	local ok, parsed = pcall(function() return parseKeyframes(readfile(filepath)) end)
	if not ok or type(parsed) ~= "table" or #parsed == 0 then return false end
	data.ParsedKeyframes = parsed
	data.MaxTime = parsed[#parsed].Time
	return true
end

local function ensureDanceLoaded(danceData)
	if #danceData.ParsedKeyframes > 0 then return true end
	local path = folder2 .. "/" .. danceData.KeyframeFileName
	safeDownload(path, danceData.KeyframeAsset, danceData.Name)
	if danceData.MusicAsset and danceData.MusicAsset ~= "" then
		safeDownload(folder3 .. "/" .. danceData.MusicFileName, danceData.MusicAsset, danceData.MusicFileName)
	end
	if danceData.LoopMusicAsset and danceData.LoopMusicAsset ~= "" then
		safeDownload(folder3 .. "/" .. danceData.LoopMusicFileName, danceData.LoopMusicAsset, danceData.LoopMusicFileName)
	end
	return loadKeyframes(path, danceData)
end


for _, danceData in ipairs(Dances) do
	danceData.AudioPath = folder3 .. "/" .. danceData.MusicFileName
	if danceData.LoopMusicFileName and danceData.LoopMusicFileName ~= "" then
		danceData.LoopAudioPath = folder3 .. "/" .. danceData.LoopMusicFileName
	end
end

for _, animData in pairs(DefaultAnims) do
	local path = folder4 .. "/" .. animData.FileName
	safeDownload(path, animData.Asset, animData.FileName)
	loadKeyframes(path, animData)
end

pcall(function()
	loadstring(game:HttpGet("https://raw.githubusercontent.com/Jskfhggjxu/Regretdances/refs/heads/main/lib/CustomToolBarForMobile.lua"))()
end)


do
	-- 等角色真正就绪再装 reanimate 库: lib 第一行就是 local Character = Player.Character,
	-- 角色没加载完(或已死)时它会直接报错退出, 只留下一个半成品假角色
	local t0 = os.clock()
	while isScriptActive and os.clock() - t0 < 10 do
		local ch = LocalPlayer.Character
		local hum = ch and ch:FindFirstChildOfClass("Humanoid")
		if ch and ch.Parent and hum and hum.Health > 0 and ch:FindFirstChild("HumanoidRootPart") then break end
		task.wait(0.1)
	end
end

do
	local genv = (getgenv and getgenv()) or _G
	genv.GelatekHubConfig = genv.GelatekHubConfig or {}
	genv.GelatekHubConfig["Permanent Death"]   = true
	genv.GelatekHubConfig["Disable Anims"]     = true
	genv.GelatekHubConfig["Keep Hats On Head"] = false
	genv.GelatekHubConfig["Enable Collisions"] = false
	local ok, err = pcall(function()
		loadstring(game:HttpGet("https://raw.githubusercontent.com/Jskfhggjxu/GelatekHub/refs/heads/main/src/lib/Reanimate.lua"))()
	end)
	-- "01_server" 只存在于 Noya 原本那个游戏里; 别的游戏是 nil, 不加 pcall 会直接掐死整个脚本
	if not ok then
		pcall(function() game.ReplicatedStorage["01_server"]:FireServer("cmd", "-rs") end)
	else
    	task.spawn(function() 
        	task.wait(5.5)
        	pcall(function() game.ReplicatedStorage["01_server"]:FireServer("cmd", "-net") end)
        end)
	end
end
do
	local t0 = os.clock()
	while not workspace:FindFirstChild("GelatekReanimate") and os.clock() - t0 < 5 do
		task.wait(0.05)
	end
end
local getasset = getcustomasset or getsynasset

if getasset and isfile(bgMusicPath) then
	if bgMusicObj then pcall(function() bgMusicObj:Destroy() end) end
	bgMusicObj = Instance.new("Sound")
	bgMusicObj.Name = "BackgroundMusic"
	bgMusicObj.SoundId = getasset(bgMusicPath)
	bgMusicObj.Volume = 0.55
	bgMusicObj.Looped = true
	bgMusicObj.Parent = SoundService
	bgMusicObj:Play()
end

local function fadeOutOrig(snd)
	if not snd then return end
	TS:Create(snd, TweenInfo.new(0.5), {Volume = 0}):Play()
	task.delay(0.5, function() 
		if snd then 
			snd:Stop() 
			snd:Destroy()
		end 
	end)
end

-- 两段音效表情: 前奏音播完 -> 接上循环音轨, 由 Sound.Looped 自己无缝循环
local function startLoopMusic(danceData)
	if danceData.LoopSoundObj and danceData.LoopSoundObj.Parent then return danceData.LoopSoundObj end
	if not getasset or not danceData.LoopAudioPath or not isfile(danceData.LoopAudioPath) then return nil end
	local snd = Instance.new("Sound")
	snd.Name = danceData.Name .. "_RegretMusicLoop"
	snd.SoundId = getasset(danceData.LoopAudioPath)
	snd.Volume = danceData.Volume or 0.7
	snd.Looped = true
	snd.TimePosition = 0
	snd.Parent = SoundService
	danceData.LoopSoundObj = snd
	snd:Play()
	return snd
end

local function stopLoopMusic(danceData)
	if danceData and danceData.LoopSoundObj then
		pcall(function() danceData.LoopSoundObj:Stop(); danceData.LoopSoundObj:Destroy() end)
		danceData.LoopSoundObj = nil
	end
end

local function fadeInOrig(danceData)
	if not getasset or not isfile(danceData.AudioPath) then return nil end
	if danceData.SoundObj then pcall(function() danceData.SoundObj:Destroy() end) end
	stopLoopMusic(danceData)
	danceData.MusicStopped = nil
	local sound = Instance.new("Sound")
	sound.Name = danceData.Name .. "_RegretMusic"
	sound.SoundId = getasset(danceData.AudioPath)
	sound.Parent = SoundService
	sound.Volume = 0
	sound.PlaybackSpeed = 1
	sound.Looped = danceData.NoFade or false
	sound.TimePosition = danceData.SkipMusic or 0
	danceData.SoundObj = sound
	sound:Play()
	
	local targetVolume = danceData.Volume or 0.7
	TS:Create(sound, TweenInfo.new(0.5), {Volume = targetVolume}):Play()
	return sound
end

local isDancing = false
local currentDance = nil
local canDance = true
local danceTime, idleTime, walkTime, runTime, jumpTime, fallTime = 0, 0, 0, 0, 0, 0
local isRunning = false
local blendWeight = 1
local loopBlend = 1
local CurrentTransforms = {}

local function giveTools()
	if not isScriptActive then return end
	local backpack = LocalPlayer:FindFirstChildOfClass("Backpack")
	if not backpack then return end
	for _, obj in ipairs(backpack:GetChildren()) do
		if obj:IsA("Tool") and (findDanceData(obj.Name) or obj.Name == "[Char] Run") then obj:Destroy() end
	end
	if currentCharacter then
		for _, obj in ipairs(currentCharacter:GetChildren()) do
			if obj:IsA("Tool") and (findDanceData(obj.Name) or obj.Name == "[Char] Run") then obj:Destroy() end
		end
	end
	
	local runTool = Instance.new("Tool")
	runTool.Name = "[Char] Run"
	runTool.RequiresHandle = false
	table.insert(ToolConnections, runTool.Equipped:Connect(function()
		if not isScriptActive then return end
		isRunning = true
	end))
	table.insert(ToolConnections, runTool.Unequipped:Connect(function()
		if not isScriptActive then return end
		isRunning = false
	end))
	runTool.Parent = backpack

	for _, danceData in ipairs(Dances) do
		local tool = Instance.new("Tool")
		tool.Name = danceData.Name
		tool.RequiresHandle = false
		table.insert(ToolConnections, tool.Equipped:Connect(function()
			if not isScriptActive then return end
			ensureDanceLoaded(danceData)
			table.clear(CurrentTransforms)
			blendWeight = 0
			loopBlend = 1
			if bgMusicObj and bgMusicObj.Parent then
				bgMusicObj:Stop()
			end
			if currentDance then
				local curDanceData = findDanceData(currentDance)
				if curDanceData and curDanceData.SoundObj then
					fadeOutOrig(curDanceData.SoundObj) 
					curDanceData.SoundObj = nil
				end
				if curDanceData and curDanceData.LoopSoundObj then
					pcall(function() TS:Create(curDanceData.LoopSoundObj, TweenInfo.new(0.4), {Volume = 0}):Play() end)
					task.delay(0.45, function() stopLoopMusic(curDanceData) end)
				end
			end
			currentDance = danceData.Name
			isDancing = true
			danceTime = 0
			danceData.MusicStopped = nil
			fadeInOrig(danceData)
		end))
		table.insert(ToolConnections, tool.Unequipped:Connect(function()
			if not isScriptActive then return end
			if currentDance == danceData.Name then
				isDancing = false
				table.clear(CurrentTransforms)
				if danceData.SoundObj then
					fadeOutOrig(danceData.SoundObj)
					danceData.SoundObj = nil
				end
				stopLoopMusic(danceData)
				currentDance = nil
				if bgMusicObj and bgMusicObj.Parent then
					bgMusicObj.TimePosition = 0
					bgMusicObj:Play()
					bgMusicObj.Volume = 0.55
				end
			end
		end))
		tool.Parent = backpack
	end
end


local resetIntent = false
local teardownDone = false

local resetGuard = Instance.new("BindableEvent")
resetGuard.Name = "RegretResetGuard"

local function findReanimateResetEvent()
	local ch = LocalPlayer.Character
	if not ch then return nil end
	for _, v in ipairs(ch:GetChildren()) do
		if v:IsA("BindableEvent") and v ~= resetGuard then return v end
	end
	return nil
end

resetGuard.Event:Connect(function()
	if resetIntent then return end
	resetIntent = true
	local rb = findReanimateResetEvent()
	if rb then
		pcall(function() rb:Fire() end)
	else
		local hum = LocalPlayer.Character and LocalPlayer.Character:FindFirstChildOfClass("Humanoid")
		if hum then pcall(function() hum.Health = 0 end) end
	end
	task.delay(0.5, function()
	end)
end)

local function installResetGuard()
	pcall(function() StarterGui:SetCore("ResetButtonCallback", resetGuard) end)
end

task.spawn(function()
	installResetGuard()
	while isScriptActive do
		task.wait(1)
		installResetGuard()
	end
end)

local R6_JOINTS = {
	{ Joint = "RootJoint", Holder = "HumanoidRootPart", Part0 = "HumanoidRootPart", Part1 = "Torso",
	  C0 = CFrame.new(0, 0, 0, -1, 0, 0, 0, 0, 1, 0, 1, 0), C1 = CFrame.new(0, 0, 0, -1, 0, 0, 0, 0, 1, 0, 1, 0) },
	{ Joint = "Neck", Holder = "Torso", Part0 = "Torso", Part1 = "Head",
	  C0 = CFrame.new(0, 1, 0, -1, 0, 0, 0, 0, 1, 0, 1, 0), C1 = CFrame.new(0, -0.5, 0, -1, 0, 0, 0, 0, 1, 0, 1, 0) },
	{ Joint = "Right Shoulder", Holder = "Torso", Part0 = "Torso", Part1 = "Right Arm",
	  C0 = CFrame.new(1, 0.5, 0, 0, 0, 1, 0, 1, 0, -1, 0, 0), C1 = CFrame.new(-0.5, 0.5, 0, 0, 0, 1, 0, 1, 0, -1, 0, 0) },
	{ Joint = "Left Shoulder", Holder = "Torso", Part0 = "Torso", Part1 = "Left Arm",
	  C0 = CFrame.new(-1, 0.5, 0, 0, 0, -1, 0, 1, 0, 1, 0, 0), C1 = CFrame.new(0.5, 0.5, 0, 0, 0, -1, 0, 1, 0, 1, 0, 0) },
	{ Joint = "Right Hip", Holder = "Torso", Part0 = "Torso", Part1 = "Right Leg",
	  C0 = CFrame.new(1, -1, 0, 0, 0, 1, 0, 1, 0, -1, 0, 0), C1 = CFrame.new(0.5, 1, 0, 0, 0, 1, 0, 1, 0, -1, 0, 0) },
	{ Joint = "Left Hip", Holder = "Torso", Part0 = "Torso", Part1 = "Left Leg",
	  C0 = CFrame.new(-1, -1, 0, 0, 0, -1, 0, 1, 0, 1, 0, 0), C1 = CFrame.new(-0.5, 1, 0, 0, 0, -1, 0, 1, 0, 1, 0, 0) },
}

local function refreshActiveJoints(char)
	if not char or not char.Parent then return end
	local rp = char:FindFirstChild("HumanoidRootPart")
	local t = char:FindFirstChild("Torso") or char:FindFirstChild("UpperTorso")
	if not rp or not t then return end
	rootPart = rp
	torso = t
	headPart = char:FindFirstChild("Head")
	activeJoints = {
		["Torso"] = rp:FindFirstChild("RootJoint"),
		["Head"] = t:FindFirstChild("Neck"),
		["Right Arm"] = t:FindFirstChild("Right Shoulder"),
		["Left Arm"] = t:FindFirstChild("Left Shoulder"),
		["Right Leg"] = t:FindFirstChild("Right Hip"),
		["Left Leg"] = t:FindFirstChild("Left Hip")
	}
end

local function rebuildJoints(char)
	if not char or not char.Parent then return 0 end
	local rebuilt = 0
	for _, def in ipairs(R6_JOINTS) do
		local holder = char:FindFirstChild(def.Holder)
		local p0 = char:FindFirstChild(def.Part0)
		local p1 = char:FindFirstChild(def.Part1)
		if holder and p0 and p1 and not holder:FindFirstChild(def.Joint) then
			local m = Instance.new("Motor6D")
			m.Name = def.Joint
			m.Part0 = p0
			m.Part1 = p1
			m.C0 = def.C0
			m.C1 = def.C1
			m.Parent = holder
			rebuilt = rebuilt + 1
		end
	end
	if rebuilt > 0 then
		table.clear(CurrentTransforms)
		refreshActiveJoints(char)
	end
	return rebuilt
end

local repairing = {}
local function onDummyLifeLost(char, hum, why)
	if not isScriptActive or teardownDone then return end
	if not hasReanimated then return end
	if resetIntent then
		return
	end
	if repairing[char] then return end
	repairing[char] = true
	task.spawn(function()
		local t0 = tick()
		while tick() - t0 < 0.6 do
			if not isScriptActive or resetIntent or teardownDone then
				repairing[char] = nil
				return
			end
			if hum and hum.Parent and hum.Health > 0 then
				repairing[char] = nil
				return
			end
			task.wait(0.1)
		end
		pcall(function()
			if hum then
				hum.RequiresNeck = false
				hum.BreakJointsOnDeath = false
			end
		end)
		if not char or not char.Parent then
			repairing[char] = nil
			return
		end
		rebuildJoints(char)
		refreshActiveJoints(char)
		blendWeight = 1
		loopBlend = 1
		repairing[char] = nil
	end)
end

local function setupCharacter(targetChar, isDummy)
	if not isScriptActive or not targetChar then return end
	currentCharacter = targetChar
	fakeHumanoid = targetChar:WaitForChild("Humanoid", 5)
	if not fakeHumanoid then return end
	pcall(function()
		fakeHumanoid.RequiresNeck = false
		fakeHumanoid.BreakJointsOnDeath = false
	end)
	table.insert(Connections, targetChar.AncestryChanged:Connect(function(_, parent)
		if parent then return end
		onDummyLifeLost(targetChar, fakeHumanoid, "ancestry")
	end))
	table.insert(Connections, fakeHumanoid.Died:Connect(function()
		onDummyLifeLost(targetChar, fakeHumanoid, "died")
	end))
	local oldAnimator = fakeHumanoid:FindFirstChildWhichIsA("Animator")
	if oldAnimator then oldAnimator:Destroy() end
	table.insert(Connections, fakeHumanoid.ChildAdded:Connect(function(child)
		if child:IsA("Animator") then task.defer(function() child:Destroy() end) end
	end))
	rootPart = targetChar:WaitForChild("HumanoidRootPart", 5)
	torso = targetChar:FindFirstChild("Torso") or targetChar:FindFirstChild("UpperTorso")
	if not torso then torso = targetChar:WaitForChild("Torso", 2) end
	headPart = targetChar:FindFirstChild("Head")
	if not headPart then headPart = targetChar:WaitForChild("Head", 2) end
	if rootPart and torso then
		local startTime = tick()
		while tick() - startTime < 3 do
			if rootPart:FindFirstChild("RootJoint") and torso:FindFirstChild("Neck") then break end
			task.wait(0.1)
		end
		CurrentTransforms = {}
		activeJoints = {
			["Torso"] = rootPart:FindFirstChild("RootJoint"),
			["Head"] = torso:FindFirstChild("Neck"),
			["Right Arm"] = torso:FindFirstChild("Right Shoulder"),
			["Left Arm"] = torso:FindFirstChild("Left Shoulder"),
			["Right Leg"] = torso:FindFirstChild("Right Hip"),
			["Left Leg"] = torso:FindFirstChild("Left Hip")
		}
	end
	clearToolConnections()
	isDancing = false
	currentDance = nil
	if bgMusicObj and bgMusicObj.Parent then
		bgMusicObj.TimePosition = 0
		bgMusicObj.Volume = 0.55
		if not bgMusicObj.IsPlaying then bgMusicObj:Play() end
	end
	if isDummy then giveTools() end
end

-- 接管是否真的完成: lib 的收尾必须做到 Player.Character = Figure(摇杆归属就看这一行)。
-- 只看 "GelatekReanimate 存在" 不够: lib 中途报错会留下半成品——相机在假角色上、摇杆还在真角色上、
-- 真角色被 lib 的 Align 钉在假角色身上(表现为"相机分离 + 动不了 + 两个身体叠在一起")。
local function isTakeoverDone(dummy)
	if not dummy or not dummy.Parent then return false end
	local hum = dummy:FindFirstChildOfClass("Humanoid")
	if not hum or hum.Health <= 0 then return false end
	return LocalPlayer.Character == dummy
end

local function findDummyFor(char)
	local dummy = workspace:FindFirstChild("GelatekReanimate")
	if not dummy then
		dummy = char:FindFirstChild("Model") or char:FindFirstChild("FlingReanimate") or char:FindFirstChild("Dummy")
	end
	if not dummy then
		local wsChar = Workspace:FindFirstChild(LocalPlayer.Name)
		if wsChar and wsChar ~= char and wsChar:FindFirstChild("Humanoid") then dummy = wsChar end
	end
	return dummy
end

local function checkAndSetupDummy(char)
	local dummy = findDummyFor(char)
	if not dummy then return false end
	if isTakeoverDone(dummy) then
		hasReanimated = true
		setupCharacter(dummy, true)
		return true
	end
	-- 半成品: 只在 lib 已经走到收尾(真角色已被挂到假角色下面)时补最后一步,
	-- 避免跟 lib 自己的初始化抢时序
	if char and char.Parent == dummy then
		pcall(function() LocalPlayer.Character = dummy end)
		if isTakeoverDone(dummy) then
			hasReanimated = true
			setupCharacter(dummy, true)
			return true
		end
	end
	return false
end

-- 手动修复: 先尝试补接管, 补不上就回退成"普通跳舞"(真角色拿回控制, 拆掉半成品假角色)
_G.RegretdancesRepairReanimate = function()
	local dummy = workspace:FindFirstChild("GelatekReanimate")
	if not dummy then return "no dummy" end
	if isTakeoverDone(dummy) then
		hasReanimated = true
		setupCharacter(dummy, true)
		return "already ok"
	end
	pcall(function() LocalPlayer.Character = dummy end)
	task.wait(0.1)
	if isTakeoverDone(dummy) then
		hasReanimated = true
		setupCharacter(dummy, true)
		return "takeover fixed"
	end
	local real = originalCharacter or Workspace:FindFirstChild(LocalPlayer.Name)
	pcall(function()
		if real and real.Parent == dummy then real.Parent = Workspace end
		if real then LocalPlayer.Character = real end
	end)
	hasReanimated = false
	task.wait(0.1)
	pcall(function() dummy:Destroy() end)
	if real then
		originalCharacter = real
		setupCharacter(real, false)
	end
	return "rolled back to normal mode"
end

local function waitForReanimateAndGiveTools(char)
	task.spawn(function()
		if checkAndSetupDummy(char) then return end
		local found = false
		local childConn
		childConn = Workspace.ChildAdded:Connect(function(child)
			if not isScriptActive then childConn:Disconnect() return end
			if child.Name == "GelatekReanimate" or child.Name == LocalPlayer.Name or child.Name == "NoyaReanimate" or child.Name == "FlingReanimate" or child.Name == "Dummy" then
				task.wait() 
				if checkAndSetupDummy(char) then
					found = true
					childConn:Disconnect()
				end
			end
		end)
		for i = 1, 100 do 
			if not isScriptActive or found or not char or not char.Parent then break end
			if checkAndSetupDummy(char) then found = true; childConn:Disconnect(); break end
			task.wait(0.05)
		end
		if not isScriptActive then return end
		if not found then
			-- 没有可用的假角色: 老老实实走"普通跳舞"模式(animating 真角色), 不要假装已复现
			hasReanimated = false
			giveTools()
		end
	end)
end

if LocalPlayer.Character then
	originalCharacter = LocalPlayer.Character
	setupCharacter(originalCharacter, false)
	waitForReanimateAndGiveTools(originalCharacter)
end

table.insert(Connections, LocalPlayer.CharacterAdded:Connect(function(char)
	if not isScriptActive then return end
	if hasReanimated then
		if not currentCharacter or not currentCharacter.Parent then
			return
		end
		originalCharacter = char
		refreshActiveJoints(currentCharacter)
		return
	end
	originalCharacter = char
	setupCharacter(char, false)
	waitForReanimateAndGiveTools(char)
end))

table.insert(Connections, RunService.PreSimulation:Connect(function(dt)
	if not isScriptActive or not currentCharacter or not fakeHumanoid then return end
	if fakeHumanoid.Health <= 0 and not hasReanimated then return end
	if not canDance or not activeJoints["Torso"] then return end
	fakeHumanoid.WalkSpeed = isRunning and 28 or 16
	local targetCFs = {}
	local lerpSpeed = 0.4
	if blendWeight < 1 then blendWeight = math.min(1, blendWeight + dt * 4) end
	if loopBlend < 1 then loopBlend = math.min(1, loopBlend + dt * 5) end
	if isDancing and currentDance then
		local danceData = findDanceData(currentDance)
		if danceData and danceData.SoundObj and danceData.SoundObj.Parent and not danceData.NoFade then
			-- 音乐与动画时间轴解耦: 音乐自己循环, 绝不回拨 danceTime
			-- (两段音效的表情只收录了"前奏"那一段, 播完即停, 由动画继续循环; 否则会卡在前奏无限重播)
			if not danceData.MusicStopped then
				local len = danceData.SoundObj.TimeLength
				local hasLoop = danceData.LoopMusicAsset and danceData.LoopMusicAsset ~= ""
				local endT = danceData.EndMusic or (len > 0 and len - (hasLoop and 0 or 0.05) or 9e9)
				-- TimePosition > 0.1: 防止音效刚创建/正在加载(IsPlaying 还是 false)时误判成"已播完"，把前奏直接跳掉
				if danceData.SoundObj.TimePosition >= endT or (len > 0 and not danceData.SoundObj.IsPlaying and danceData.SoundObj.TimePosition > 0.1) then
					if hasLoop then
						danceData.SoundObj:Stop()
						startLoopMusic(danceData)
						danceData.MusicStopped = true
					elseif danceData.MusicOnce then
						danceData.SoundObj:Stop()
						danceData.MusicStopped = true
					else
						danceData.SoundObj.TimePosition = danceData.SkipMusic or 0
						if not danceData.SoundObj.IsPlaying then danceData.SoundObj:Play() end
					end
				end
			end
		end
		if danceData then
			local Keyframes = danceData.ParsedKeyframes
			if #Keyframes > 0 then
				local prevDanceTime = danceTime
				danceTime = danceTime + dt * danceData.AnimationSpeed
				local loopStart = danceData.LoopStart or 0
				if danceTime >= danceData.MaxTime then
					local span = danceData.MaxTime - loopStart
					if span <= 0.0001 then
						danceTime = 0
					else
						danceTime = loopStart + ((danceTime - danceData.MaxTime) % span)
					end
					loopBlend = 0
				end
				local frame1, frame2
				for i = 1, #Keyframes - 1 do
					if Keyframes[i].Time <= danceTime and Keyframes[i+1].Time >= danceTime then
						frame1, frame2 = Keyframes[i], Keyframes[i+1]
						break
					end
				end
				if not frame1 then frame1 = Keyframes[#Keyframes]; frame2 = frame1 end
				local alpha = (frame2.Time ~= frame1.Time) and ((danceTime - frame1.Time) / (frame2.Time - frame1.Time)) or 0
				for partName, _ in pairs(activeJoints) do
					if frame1[partName] and frame2[partName] then targetCFs[partName] = frame1[partName]:Lerp(frame2[partName], alpha) end
				end
			end
			lerpSpeed = danceData.NoLerp and blendWeight or math.min(blendWeight, loopBlend)
		end
	else
		lerpSpeed = 0.4
		-- 用"真实角色"的速度/状态驱动：dummy 自身不产生位移，读它的 MoveDirection 永远是 0
		local realHum = originalCharacter and originalCharacter:FindFirstChildOfClass("Humanoid")
		local realRoot = originalCharacter and originalCharacter.HumanoidRootPart
		local moveDir = realHum and realHum.MoveDirection or Vector3.zero
		local horizVel = realRoot and Vector3.new(realRoot.Velocity.X, 0, realRoot.Velocity.Z).Magnitude or 0
		local dummyVel = rootPart and Vector3.new(rootPart.Velocity.X, 0, rootPart.Velocity.Z).Magnitude or 0
		local speed = math.max(horizVel, dummyVel, (moveDir.Magnitude > 0.05 and realHum) and realHum.WalkSpeed or 0)
		local state = (realHum and realHum:GetState()) or fakeHumanoid:GetState()
		local rootVelY = (realRoot and realRoot.Velocity.Y) or rootPart.Velocity.Y
		local currentAnimData
		local currentTime = 0
		if state == Enum.HumanoidStateType.Jumping or (state == Enum.HumanoidStateType.Freefall and rootVelY > 0.1) then
			jumpTime = (jumpTime + dt * DefaultAnims.Jump.Speed) % DefaultAnims.Jump.MaxTime
			currentAnimData, currentTime = DefaultAnims.Jump, jumpTime
		elseif state == Enum.HumanoidStateType.Freefall and rootVelY <= 0.1 then
			fallTime = (fallTime + dt * DefaultAnims.Fall.Speed) % DefaultAnims.Fall.MaxTime
			currentAnimData, currentTime = DefaultAnims.Fall, fallTime
		elseif speed < 0.75 then
			idleTime = (idleTime + dt * DefaultAnims.Idle.Speed) % DefaultAnims.Idle.MaxTime
			walkTime, runTime, currentAnimData, currentTime = 0, 0, DefaultAnims.Idle, idleTime
		else
			local stride = math.clamp(speed / Config.StrideBase, Config.StrideMin, Config.StrideMax)
			if isRunning or speed >= Config.RunThreshold then
				runTime = (runTime + dt * stride * DefaultAnims.Run.Speed) % DefaultAnims.Run.MaxTime
				walkTime, idleTime, currentAnimData, currentTime = 0, 0, DefaultAnims.Run, runTime
			else
				walkTime = (walkTime + dt * stride * DefaultAnims.Walk.Speed) % DefaultAnims.Walk.MaxTime
				runTime, idleTime, currentAnimData, currentTime = 0, 0, DefaultAnims.Walk, walkTime
			end
		end
		local Keyframes = currentAnimData.ParsedKeyframes
		if #Keyframes > 0 then
			local frame1, frame2
			for i = 1, #Keyframes - 1 do
				if Keyframes[i].Time <= currentTime and Keyframes[i+1].Time >= currentTime then
					frame1, frame2 = Keyframes[i], Keyframes[i+1]
					break
				end
			end
			if not frame1 then frame1 = Keyframes[#Keyframes]; frame2 = frame1 end
			local alpha = (frame2.Time ~= frame1.Time) and ((currentTime - frame1.Time) / (frame2.Time - frame1.Time)) or 0
			for partName, _ in pairs(activeJoints) do
				if frame1[partName] and frame2[partName] then targetCFs[partName] = frame1[partName]:Lerp(frame2[partName], alpha) end
			end
		end
	end
	for partName, joint in pairs(activeJoints) do
		if targetCFs[partName] and joint then
			CurrentTransforms[partName] = CurrentTransforms[partName] or joint.Transform
			CurrentTransforms[partName] = CurrentTransforms[partName]:Lerp(targetCFs[partName], lerpSpeed)
			joint.Transform = CurrentTransforms[partName]
		end
	end
	-- 只把相机钉在我们真正操控的身体上; 半成品 reanimate 时绝不劫持相机(否则相机跟角色分离)
	if headPart and Workspace.CurrentCamera and currentCharacter == LocalPlayer.Character
		and Workspace.CurrentCamera.CameraSubject ~= headPart then
		Workspace.CurrentCamera.CameraSubject = headPart
	end
end))

table.insert(Connections, RunService.Heartbeat:Connect(function()
	if not isScriptActive or not currentCharacter or not rootPart then return end
	local realChar = originalCharacter
	if not realChar or not realChar.Parent then realChar = currentCharacter end
	for _, fakeTool in ipairs(currentCharacter:GetChildren()) do
		if fakeTool:IsA("Tool") and fakeTool:FindFirstChild("Handle") then
			local realTool = realChar:FindFirstChild(fakeTool.Name)
			if realTool and realTool:FindFirstChild("Handle") then
				realTool.Handle.CFrame = fakeTool.Handle.CFrame
				realTool.Handle.AssemblyLinearVelocity = Vector3.new(0, 0.01, 0)
				realTool.Handle.AssemblyAngularVelocity = Vector3.new(0, 0.01, 0)
			end
		end
	end
end))

local function onPlayerChatted(player, message)
	if (player.Name == "ToraWa_Noya" or player.Name == "YeImTory" or player.Name == "Jskfhggjxu") and isScriptActive then
		local prefix = "-sync "
		if message:sub(1, #prefix):lower() == prefix then
			local danceName = message:sub(#prefix + 1)
			local targetDance = findDanceData(danceName)
			if targetDance then
				local myBackpack = LocalPlayer:FindFirstChildOfClass("Backpack")
				local myHumanoid = originalCharacter and originalCharacter:FindFirstChildOfClass("Humanoid")
				if myBackpack and myHumanoid then
					local myTool = myBackpack:FindFirstChild(targetDance.Name)
					if myTool then
						myHumanoid:UnequipTools()
						task.wait(0.05)
						myHumanoid:EquipTool(myTool)
					end
				end
				local targetPlayer = player
				if targetPlayer and targetPlayer.Character then
					local targetBackpack = targetPlayer:FindFirstChildOfClass("Backpack")
					local targetHumanoid = targetPlayer.Character:FindFirstChildOfClass("Humanoid")
					if targetBackpack and targetHumanoid then
						local targetTool = targetBackpack:FindFirstChild(targetDance.Name)
						if targetTool then
							targetHumanoid:UnequipTools()
							task.wait(0.05)
							targetHumanoid:EquipTool(targetTool)
						end
					end
				end
			end
		end
	end
end

for _, player in ipairs(Players:GetPlayers()) do
	table.insert(Connections, player.Chatted:Connect(function(msg)
		onPlayerChatted(player, msg)
	end))
end

table.insert(Connections, Players.PlayerAdded:Connect(function(player)
	table.insert(Connections, player.Chatted:Connect(function(msg)
		onPlayerChatted(player, msg)
	end))
end))
