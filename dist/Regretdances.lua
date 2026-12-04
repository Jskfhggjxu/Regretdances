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
	{
		Name = "Aerostep",
		Id = "aero",
		Rarity = "Collab",
		KeyframeFileName = "Aerostep.txt",
		MusicFileName = "Aerostep.mp3",
		KeyframeAsset = "https://raw.githubusercontent.com/Jskfhggjxu/Regretdances/refs/heads/main/Dances/Aerostep.txt",
		MusicAsset = "https://raw.githubusercontent.com/Jskfhggjxu/Regretdances/refs/heads/main/Musics/Aerostep.mp3",
		MusicOnce = false,
		LoopMusicFileName = "",
		LoopMusicAsset = "",
		SkipMusic = 0,
		EndMusic = nil,
		LoopStart = 0,
		AnimationSpeed = 1,
		Volume = 0.7,
		SourceFrames = 29,
		ParsedKeyframes = {},
		MaxTime = 0,
		SoundObj = nil,
		IsCrossfading = false,
	},
	{
		Name = "Megaphone",
		Id = "megaphone",
		Rarity = "Collab",
		KeyframeFileName = "Megaphone.txt",
		MusicFileName = "Megaphone.mp3",
		KeyframeAsset = "https://raw.githubusercontent.com/Jskfhggjxu/Regretdances/refs/heads/main/Dances/Megaphone.txt",
		MusicAsset = "https://raw.githubusercontent.com/Jskfhggjxu/Regretdances/refs/heads/main/Musics/Megaphone.mp3",
		MusicOnce = false,
		LoopMusicFileName = "",
		LoopMusicAsset = "",
		SkipMusic = 0,
		EndMusic = nil,
		LoopStart = 0,
		AnimationSpeed = 1,
		Volume = 0.7,
		SourceFrames = 49,
		ParsedKeyframes = {},
		MaxTime = 0,
		SoundObj = nil,
		IsCrossfading = false,
	},
	{
		Name = "Birthday Bash",
		Id = "birthdaypotion",
		Rarity = "Common",
		KeyframeFileName = "Birthday Bash.txt",
		MusicFileName = "Birthday Bash.mp3",
		KeyframeAsset = "https://raw.githubusercontent.com/Jskfhggjxu/Regretdances/refs/heads/main/Dances/Birthday%20Bash.txt",
		MusicAsset = "https://raw.githubusercontent.com/Jskfhggjxu/Regretdances/refs/heads/main/Musics/Birthday%20Bash.mp3",
		MusicOnce = false,
		LoopMusicFileName = "",
		LoopMusicAsset = "",
		SkipMusic = 0,
		EndMusic = nil,
		LoopStart = 0,
		AnimationSpeed = 1,
		Volume = 0.7,
		SourceFrames = 208,
		ParsedKeyframes = {},
		MaxTime = 0,
		SoundObj = nil,
		IsCrossfading = false,
	},
	{
		Name = "BRODYQUEST",
		Id = "brodyquest",
		Rarity = "Common",
		KeyframeFileName = "BRODYQUEST.txt",
		MusicFileName = "BRODYQUEST.mp3",
		KeyframeAsset = "https://raw.githubusercontent.com/Jskfhggjxu/Regretdances/refs/heads/main/Dances/BRODYQUEST.txt",
		MusicAsset = "https://raw.githubusercontent.com/Jskfhggjxu/Regretdances/refs/heads/main/Musics/BRODYQUEST.mp3",
		MusicOnce = false,
		LoopMusicFileName = "",
		LoopMusicAsset = "",
		SkipMusic = 0,
		EndMusic = nil,
		LoopStart = 0,
		AnimationSpeed = 1,
		Volume = 0.7,
		SourceFrames = 42,
		ParsedKeyframes = {},
		MaxTime = 0,
		SoundObj = nil,
		IsCrossfading = false,
	},
	{
		Name = "Dab",
		Id = "dab",
		Rarity = "Common",
		KeyframeFileName = "Dab.txt",
		MusicFileName = "Dab.mp3",
		KeyframeAsset = "https://raw.githubusercontent.com/Jskfhggjxu/Regretdances/refs/heads/main/Dances/Dab.txt",
		MusicAsset = "",
		MusicOnce = false,
		LoopMusicFileName = "",
		LoopMusicAsset = "",
		SkipMusic = 0,
		EndMusic = nil,
		LoopStart = 0,
		AnimationSpeed = 1,
		Volume = 0.7,
		SourceFrames = 25,
		ParsedKeyframes = {},
		MaxTime = 0,
		SoundObj = nil,
		IsCrossfading = false,
	},
	{
		Name = "Dance Potion",
		Id = "dance",
		Rarity = "Common",
		KeyframeFileName = "Dance Potion.txt",
		MusicFileName = "Dance Potion.mp3",
		KeyframeAsset = "https://raw.githubusercontent.com/Jskfhggjxu/Regretdances/refs/heads/main/Dances/Dance%20Potion.txt",
		MusicAsset = "https://raw.githubusercontent.com/Jskfhggjxu/Regretdances/refs/heads/main/Musics/Dance%20Potion.mp3",
		MusicOnce = false,
		LoopMusicFileName = "",
		LoopMusicAsset = "",
		SkipMusic = 0,
		EndMusic = nil,
		LoopStart = 0,
		AnimationSpeed = 1,
		Volume = 0.7,
		SourceFrames = 91,
		ParsedKeyframes = {},
		MaxTime = 0,
		SoundObj = nil,
		IsCrossfading = false,
	},
	{
		Name = "dance2013",
		Id = "dance2013",
		Rarity = "Common",
		KeyframeFileName = "dance2013.txt",
		MusicFileName = "dance2013.mp3",
		KeyframeAsset = "https://raw.githubusercontent.com/Jskfhggjxu/Regretdances/refs/heads/main/Dances/dance2013.txt",
		MusicAsset = "https://raw.githubusercontent.com/Jskfhggjxu/Regretdances/refs/heads/main/Musics/dance2013.mp3",
		MusicOnce = false,
		LoopMusicFileName = "",
		LoopMusicAsset = "",
		SkipMusic = 0,
		EndMusic = nil,
		LoopStart = 0,
		AnimationSpeed = 1,
		Volume = 0.7,
		SourceFrames = 91,
		ParsedKeyframes = {},
		MaxTime = 0,
		SoundObj = nil,
		IsCrossfading = false,
	},
	{
		Name = "Don't Need You",
		Id = "dontneedyou",
		Rarity = "Common",
		KeyframeFileName = "Dont Need You.txt",
		MusicFileName = "Dont Need You.mp3",
		KeyframeAsset = "https://raw.githubusercontent.com/Jskfhggjxu/Regretdances/refs/heads/main/Dances/Dont%20Need%20You.txt",
		MusicAsset = "https://raw.githubusercontent.com/Jskfhggjxu/Regretdances/refs/heads/main/Musics/Dont%20Need%20You.mp3",
		MusicOnce = false,
		LoopMusicFileName = "",
		LoopMusicAsset = "",
		SkipMusic = 0,
		EndMusic = nil,
		LoopStart = 0,
		AnimationSpeed = 1,
		Volume = 0.7,
		SourceFrames = 61,
		ParsedKeyframes = {},
		MaxTime = 0,
		SoundObj = nil,
		IsCrossfading = false,
	},
	{
		Name = "FleshCousin Talk",
		Id = "fleshcousin",
		Rarity = "Common",
		KeyframeFileName = "FleshCousin Talk.txt",
		MusicFileName = "FleshCousin Talk.mp3",
		KeyframeAsset = "https://raw.githubusercontent.com/Jskfhggjxu/Regretdances/refs/heads/main/Dances/FleshCousin%20Talk.txt",
		MusicAsset = "https://raw.githubusercontent.com/Jskfhggjxu/Regretdances/refs/heads/main/Musics/FleshCousin%20Talk.mp3",
		MusicOnce = false,
		LoopMusicFileName = "",
		LoopMusicAsset = "",
		SkipMusic = 0,
		EndMusic = nil,
		LoopStart = 0,
		AnimationSpeed = 1,
		Volume = 0.7,
		SourceFrames = 161,
		ParsedKeyframes = {},
		MaxTime = 0,
		SoundObj = nil,
		IsCrossfading = false,
	},
	{
		Name = "Get Funki",
		Id = "funki",
		Rarity = "Common",
		KeyframeFileName = "Get Funki.txt",
		MusicFileName = "Get Funki.mp3",
		KeyframeAsset = "https://raw.githubusercontent.com/Jskfhggjxu/Regretdances/refs/heads/main/Dances/Get%20Funki.txt",
		MusicAsset = "https://raw.githubusercontent.com/Jskfhggjxu/Regretdances/refs/heads/main/Musics/Get%20Funki.mp3",
		MusicOnce = false,
		LoopMusicFileName = "",
		LoopMusicAsset = "",
		SkipMusic = 0,
		EndMusic = nil,
		LoopStart = 0,
		AnimationSpeed = 1,
		Volume = 0.7,
		SourceFrames = 65,
		ParsedKeyframes = {},
		MaxTime = 0,
		SoundObj = nil,
		IsCrossfading = false,
	},
	{
		Name = "Get Sturdy",
		Id = "sturdy",
		Rarity = "Common",
		KeyframeFileName = "Get Sturdy.txt",
		MusicFileName = "Get Sturdy.mp3",
		KeyframeAsset = "https://raw.githubusercontent.com/Jskfhggjxu/Regretdances/refs/heads/main/Dances/Get%20Sturdy.txt",
		MusicAsset = "https://raw.githubusercontent.com/Jskfhggjxu/Regretdances/refs/heads/main/Musics/Get%20Sturdy.mp3",
		MusicOnce = false,
		LoopMusicFileName = "",
		LoopMusicAsset = "",
		SkipMusic = 0,
		EndMusic = nil,
		LoopStart = 0,
		AnimationSpeed = 1,
		Volume = 0.7,
		SourceFrames = 152,
		ParsedKeyframes = {},
		MaxTime = 0,
		SoundObj = nil,
		IsCrossfading = false,
	},
	{
		Name = "Hear Me Tonight",
		Id = "hearmetonight",
		Rarity = "Common",
		KeyframeFileName = "Hear Me Tonight.txt",
		MusicFileName = "Hear Me Tonight.mp3",
		KeyframeAsset = "https://raw.githubusercontent.com/Jskfhggjxu/Regretdances/refs/heads/main/Dances/Hear%20Me%20Tonight.txt",
		MusicAsset = "https://raw.githubusercontent.com/Jskfhggjxu/Regretdances/refs/heads/main/Musics/Hear%20Me%20Tonight.mp3",
		MusicOnce = false,
		LoopMusicFileName = "",
		LoopMusicAsset = "",
		SkipMusic = 0,
		EndMusic = nil,
		LoopStart = 0,
		AnimationSpeed = 1,
		Volume = 0.7,
		SourceFrames = 142,
		ParsedKeyframes = {},
		MaxTime = 0,
		SoundObj = nil,
		IsCrossfading = false,
	},
	{
		Name = "legokid",
		Id = "legokiddisco",
		Rarity = "Common",
		KeyframeFileName = "legokid.txt",
		MusicFileName = "legokid.mp3",
		KeyframeAsset = "https://raw.githubusercontent.com/Jskfhggjxu/Regretdances/refs/heads/main/Dances/legokid.txt",
		MusicAsset = "https://raw.githubusercontent.com/Jskfhggjxu/Regretdances/refs/heads/main/Musics/legokid.mp3",
		MusicOnce = false,
		LoopMusicFileName = "",
		LoopMusicAsset = "",
		SkipMusic = 0,
		EndMusic = nil,
		LoopStart = 0,
		AnimationSpeed = 1,
		Volume = 0.7,
		SourceFrames = 25,
		ParsedKeyframes = {},
		MaxTime = 0,
		SoundObj = nil,
		IsCrossfading = false,
	},
	{
		Name = "Monster Mash",
		Id = "mash",
		Rarity = "Common",
		KeyframeFileName = "Monster Mash.txt",
		MusicFileName = "Monster Mash.mp3",
		KeyframeAsset = "https://raw.githubusercontent.com/Jskfhggjxu/Regretdances/refs/heads/main/Dances/Monster%20Mash.txt",
		MusicAsset = "https://raw.githubusercontent.com/Jskfhggjxu/Regretdances/refs/heads/main/Musics/Monster%20Mash.mp3",
		MusicOnce = false,
		LoopMusicFileName = "",
		LoopMusicAsset = "",
		SkipMusic = 0,
		EndMusic = nil,
		LoopStart = 0,
		AnimationSpeed = 1,
		Volume = 0.7,
		SourceFrames = 361,
		ParsedKeyframes = {},
		MaxTime = 0,
		SoundObj = nil,
		IsCrossfading = false,
	},
	{
		Name = "Parrot Party",
		Id = "parrotparty",
		Rarity = "Common",
		KeyframeFileName = "Parrot Party.txt",
		MusicFileName = "Parrot Party.mp3",
		KeyframeAsset = "https://raw.githubusercontent.com/Jskfhggjxu/Regretdances/refs/heads/main/Dances/Parrot%20Party.txt",
		MusicAsset = "https://raw.githubusercontent.com/Jskfhggjxu/Regretdances/refs/heads/main/Musics/Parrot%20Party.mp3",
		MusicOnce = false,
		LoopMusicFileName = "",
		LoopMusicAsset = "",
		SkipMusic = 0,
		EndMusic = nil,
		LoopStart = 0,
		AnimationSpeed = 1,
		Volume = 0.7,
		SourceFrames = 9,
		ParsedKeyframes = {},
		MaxTime = 0,
		SoundObj = nil,
		IsCrossfading = false,
	},
	{
		Name = "Proud To Be Infinite",
		Id = "infinite",
		Rarity = "Common",
		KeyframeFileName = "Proud To Be Infinite.txt",
		MusicFileName = "Proud To Be Infinite.mp3",
		KeyframeAsset = "https://raw.githubusercontent.com/Jskfhggjxu/Regretdances/refs/heads/main/Dances/Proud%20To%20Be%20Infinite.txt",
		MusicAsset = "https://raw.githubusercontent.com/Jskfhggjxu/Regretdances/refs/heads/main/Musics/Proud%20To%20Be%20Infinite.mp3",
		MusicOnce = false,
		LoopMusicFileName = "",
		LoopMusicAsset = "",
		SkipMusic = 0,
		EndMusic = nil,
		LoopStart = 0,
		AnimationSpeed = 1,
		Volume = 0.7,
		SourceFrames = 191,
		ParsedKeyframes = {},
		MaxTime = 0,
		SoundObj = nil,
		IsCrossfading = false,
	},
	{
		Name = "Rat Dance",
		Id = "rat",
		Rarity = "Common",
		KeyframeFileName = "Rat Dance.txt",
		MusicFileName = "Rat Dance.mp3",
		KeyframeAsset = "https://raw.githubusercontent.com/Jskfhggjxu/Regretdances/refs/heads/main/Dances/Rat%20Dance.txt",
		MusicAsset = "https://raw.githubusercontent.com/Jskfhggjxu/Regretdances/refs/heads/main/Musics/Rat%20Dance.mp3",
		MusicOnce = true,
		LoopMusicFileName = "Rat Dance_loop.mp3",
		LoopMusicAsset = "https://raw.githubusercontent.com/Jskfhggjxu/Regretdances/refs/heads/main/Musics/Rat%20Dance_loop.mp3",
		SkipMusic = 0,
		EndMusic = nil,
		LoopStart = 2.1333,
		AnimationSpeed = 1,
		Volume = 0.7,
		SourceFrames = 135,
		ParsedKeyframes = {},
		MaxTime = 0,
		SoundObj = nil,
		IsCrossfading = false,
	},
	{
		Name = "Slow Clap",
		Id = "clap",
		Rarity = "Common",
		KeyframeFileName = "Slow Clap.txt",
		MusicFileName = "Slow Clap.mp3",
		KeyframeAsset = "https://raw.githubusercontent.com/Jskfhggjxu/Regretdances/refs/heads/main/Dances/Slow%20Clap.txt",
		MusicAsset = "",
		MusicOnce = false,
		LoopMusicFileName = "",
		LoopMusicAsset = "",
		SkipMusic = 0,
		EndMusic = nil,
		LoopStart = 0,
		AnimationSpeed = 1,
		Volume = 0.7,
		SourceFrames = 20,
		ParsedKeyframes = {},
		MaxTime = 0,
		SoundObj = nil,
		IsCrossfading = false,
	},
	{
		Name = "Spooky Dance",
		Id = "spookymonth",
		Rarity = "Common",
		KeyframeFileName = "Spooky Dance.txt",
		MusicFileName = "Spooky Dance.mp3",
		KeyframeAsset = "https://raw.githubusercontent.com/Jskfhggjxu/Regretdances/refs/heads/main/Dances/Spooky%20Dance.txt",
		MusicAsset = "https://raw.githubusercontent.com/Jskfhggjxu/Regretdances/refs/heads/main/Musics/Spooky%20Dance.mp3",
		MusicOnce = false,
		LoopMusicFileName = "",
		LoopMusicAsset = "",
		SkipMusic = 0,
		EndMusic = nil,
		LoopStart = 0,
		AnimationSpeed = 1,
		Volume = 0.7,
		SourceFrames = 11,
		ParsedKeyframes = {},
		MaxTime = 0,
		SoundObj = nil,
		IsCrossfading = false,
	},
	{
		Name = "Take The L",
		Id = "l",
		Rarity = "Common",
		KeyframeFileName = "Take The L.txt",
		MusicFileName = "Take The L.mp3",
		KeyframeAsset = "https://raw.githubusercontent.com/Jskfhggjxu/Regretdances/refs/heads/main/Dances/Take%20The%20L.txt",
		MusicAsset = "https://raw.githubusercontent.com/Jskfhggjxu/Regretdances/refs/heads/main/Musics/Take%20The%20L.mp3",
		MusicOnce = false,
		LoopMusicFileName = "",
		LoopMusicAsset = "",
		SkipMusic = 0,
		EndMusic = nil,
		LoopStart = 0,
		AnimationSpeed = 1,
		Volume = 0.7,
		SourceFrames = 24,
		ParsedKeyframes = {},
		MaxTime = 0,
		SoundObj = nil,
		IsCrossfading = false,
	},
	{
		Name = "The Chicken Nugget Dance",
		Id = "chickennugget",
		Rarity = "Common",
		KeyframeFileName = "The Chicken Nugget Dance.txt",
		MusicFileName = "The Chicken Nugget Dance.mp3",
		KeyframeAsset = "https://raw.githubusercontent.com/Jskfhggjxu/Regretdances/refs/heads/main/Dances/The%20Chicken%20Nugget%20Dance.txt",
		MusicAsset = "https://raw.githubusercontent.com/Jskfhggjxu/Regretdances/refs/heads/main/Musics/The%20Chicken%20Nugget%20Dance.mp3",
		MusicOnce = false,
		LoopMusicFileName = "",
		LoopMusicAsset = "",
		SkipMusic = 0,
		EndMusic = nil,
		LoopStart = 0,
		AnimationSpeed = 1,
		Volume = 0.7,
		SourceFrames = 26,
		ParsedKeyframes = {},
		MaxTime = 0,
		SoundObj = nil,
		IsCrossfading = false,
	},
	{
		Name = "Trinidad",
		Id = "trinidad",
		Rarity = "Common",
		KeyframeFileName = "Trinidad.txt",
		MusicFileName = "Trinidad.mp3",
		KeyframeAsset = "https://raw.githubusercontent.com/Jskfhggjxu/Regretdances/refs/heads/main/Dances/Trinidad.txt",
		MusicAsset = "https://raw.githubusercontent.com/Jskfhggjxu/Regretdances/refs/heads/main/Musics/Trinidad.mp3",
		MusicOnce = false,
		LoopMusicFileName = "",
		LoopMusicAsset = "",
		SkipMusic = 0,
		EndMusic = nil,
		LoopStart = 0,
		AnimationSpeed = 1,
		Volume = 0.7,
		SourceFrames = 25,
		ParsedKeyframes = {},
		MaxTime = 0,
		SoundObj = nil,
		IsCrossfading = false,
	},
	{
		Name = "Trogtor",
		Id = "trogtor",
		Rarity = "Common",
		KeyframeFileName = "Trogtor.txt",
		MusicFileName = "Trogtor.mp3",
		KeyframeAsset = "https://raw.githubusercontent.com/Jskfhggjxu/Regretdances/refs/heads/main/Dances/Trogtor.txt",
		MusicAsset = "https://raw.githubusercontent.com/Jskfhggjxu/Regretdances/refs/heads/main/Musics/Trogtor.mp3",
		MusicOnce = false,
		LoopMusicFileName = "",
		LoopMusicAsset = "",
		SkipMusic = 0,
		EndMusic = nil,
		LoopStart = 0,
		AnimationSpeed = 1,
		Volume = 0.7,
		SourceFrames = 137,
		ParsedKeyframes = {},
		MaxTime = 0,
		SoundObj = nil,
		IsCrossfading = false,
	},
	{
		Name = "Ultimatum",
		Id = "ultimatum",
		Rarity = "Common",
		KeyframeFileName = "Ultimatum.txt",
		MusicFileName = "Ultimatum.mp3",
		KeyframeAsset = "https://raw.githubusercontent.com/Jskfhggjxu/Regretdances/refs/heads/main/Dances/Ultimatum.txt",
		MusicAsset = "https://raw.githubusercontent.com/Jskfhggjxu/Regretdances/refs/heads/main/Musics/Ultimatum.mp3",
		MusicOnce = false,
		LoopMusicFileName = "",
		LoopMusicAsset = "",
		SkipMusic = 0,
		EndMusic = nil,
		LoopStart = 0,
		AnimationSpeed = 1,
		Volume = 0.7,
		SourceFrames = 248,
		ParsedKeyframes = {},
		MaxTime = 0,
		SoundObj = nil,
		IsCrossfading = false,
	},
	{
		Name = "Vegetable Juice",
		Id = "vegetable",
		Rarity = "Common",
		KeyframeFileName = "Vegetable Juice.txt",
		MusicFileName = "Vegetable Juice.mp3",
		KeyframeAsset = "https://raw.githubusercontent.com/Jskfhggjxu/Regretdances/refs/heads/main/Dances/Vegetable%20Juice.txt",
		MusicAsset = "https://raw.githubusercontent.com/Jskfhggjxu/Regretdances/refs/heads/main/Musics/Vegetable%20Juice.mp3",
		MusicOnce = false,
		LoopMusicFileName = "",
		LoopMusicAsset = "",
		SkipMusic = 0,
		EndMusic = nil,
		LoopStart = 0,
		AnimationSpeed = 1,
		Volume = 0.7,
		SourceFrames = 191,
		ParsedKeyframes = {},
		MaxTime = 0,
		SoundObj = nil,
		IsCrossfading = false,
	},
	{
		Name = "Barrage",
		Id = "barrage",
		Rarity = "DevOnly",
		KeyframeFileName = "Barrage.txt",
		MusicFileName = "Barrage.mp3",
		KeyframeAsset = "https://raw.githubusercontent.com/Jskfhggjxu/Regretdances/refs/heads/main/Dances/Barrage.txt",
		MusicAsset = "",
		MusicOnce = false,
		LoopMusicFileName = "",
		LoopMusicAsset = "",
		SkipMusic = 0,
		EndMusic = nil,
		LoopStart = 0,
		AnimationSpeed = 1,
		Volume = 0.7,
		SourceFrames = 9,
		ParsedKeyframes = {},
		MaxTime = 0,
		SoundObj = nil,
		IsCrossfading = false,
	},
	{
		Name = "be a car",
		Id = "car",
		Rarity = "DevOnly",
		KeyframeFileName = "be a car.txt",
		MusicFileName = "be a car.mp3",
		KeyframeAsset = "https://raw.githubusercontent.com/Jskfhggjxu/Regretdances/refs/heads/main/Dances/be%20a%20car.txt",
		MusicAsset = "",
		MusicOnce = false,
		LoopMusicFileName = "",
		LoopMusicAsset = "",
		SkipMusic = 0,
		EndMusic = nil,
		LoopStart = 0,
		AnimationSpeed = 1,
		Volume = 0.7,
		SourceFrames = 151,
		ParsedKeyframes = {},
		MaxTime = 0,
		SoundObj = nil,
		IsCrossfading = false,
	},
	{
		Name = "Capacitor Punch",
		Id = "capacitor",
		Rarity = "DevOnly",
		KeyframeFileName = "Capacitor Punch.txt",
		MusicFileName = "Capacitor Punch.mp3",
		KeyframeAsset = "https://raw.githubusercontent.com/Jskfhggjxu/Regretdances/refs/heads/main/Dances/Capacitor%20Punch.txt",
		MusicAsset = "",
		MusicOnce = false,
		LoopMusicFileName = "",
		LoopMusicAsset = "",
		SkipMusic = 0,
		EndMusic = nil,
		LoopStart = 0,
		AnimationSpeed = 1,
		Volume = 0.7,
		SourceFrames = 12,
		ParsedKeyframes = {},
		MaxTime = 0,
		SoundObj = nil,
		IsCrossfading = false,
	},
	{
		Name = "Chaze",
		Id = "chase",
		Rarity = "DevOnly",
		KeyframeFileName = "Chaze.txt",
		MusicFileName = "Chaze.mp3",
		KeyframeAsset = "https://raw.githubusercontent.com/Jskfhggjxu/Regretdances/refs/heads/main/Dances/Chaze.txt",
		MusicAsset = "https://raw.githubusercontent.com/Jskfhggjxu/Regretdances/refs/heads/main/Musics/Chaze.mp3",
		MusicOnce = true,
		LoopMusicFileName = "Chaze_loop.mp3",
		LoopMusicAsset = "https://raw.githubusercontent.com/Jskfhggjxu/Regretdances/refs/heads/main/Musics/Chaze_loop.mp3",
		SkipMusic = 0,
		EndMusic = nil,
		LoopStart = 16.7,
		AnimationSpeed = 1,
		Volume = 0.7,
		SourceFrames = 1003,
		ParsedKeyframes = {},
		MaxTime = 0,
		SoundObj = nil,
		IsCrossfading = false,
	},
	{
		Name = "Floss 2",
		Id = "floss2",
		Rarity = "DevOnly",
		KeyframeFileName = "Floss 2.txt",
		MusicFileName = "Floss 2.mp3",
		KeyframeAsset = "https://raw.githubusercontent.com/Jskfhggjxu/Regretdances/refs/heads/main/Dances/Floss%202.txt",
		MusicAsset = "https://raw.githubusercontent.com/Jskfhggjxu/Regretdances/refs/heads/main/Musics/Floss%202.mp3",
		MusicOnce = false,
		LoopMusicFileName = "",
		LoopMusicAsset = "",
		SkipMusic = 0,
		EndMusic = nil,
		LoopStart = 0,
		AnimationSpeed = 1,
		Volume = 0.7,
		SourceFrames = 49,
		ParsedKeyframes = {},
		MaxTime = 0,
		SoundObj = nil,
		IsCrossfading = false,
	},
	{
		Name = "Oppa Finger Style",
		Id = "oppa2",
		Rarity = "DevOnly",
		KeyframeFileName = "Oppa Finger Style.txt",
		MusicFileName = "Oppa Finger Style.mp3",
		KeyframeAsset = "https://raw.githubusercontent.com/Jskfhggjxu/Regretdances/refs/heads/main/Dances/Oppa%20Finger%20Style.txt",
		MusicAsset = "https://raw.githubusercontent.com/Jskfhggjxu/Regretdances/refs/heads/main/Musics/Oppa%20Finger%20Style.mp3",
		MusicOnce = false,
		LoopMusicFileName = "",
		LoopMusicAsset = "",
		SkipMusic = 0,
		EndMusic = nil,
		LoopStart = 0,
		AnimationSpeed = 1,
		Volume = 0.7,
		SourceFrames = 218,
		ParsedKeyframes = {},
		MaxTime = 0,
		SoundObj = nil,
		IsCrossfading = false,
	},
	{
		Name = "SIT ON A STOOL",
		Id = "stool",
		Rarity = "DevOnly",
		KeyframeFileName = "SIT ON A STOOL.txt",
		MusicFileName = "SIT ON A STOOL.mp3",
		KeyframeAsset = "https://raw.githubusercontent.com/Jskfhggjxu/Regretdances/refs/heads/main/Dances/SIT%20ON%20A%20STOOL.txt",
		MusicAsset = "",
		MusicOnce = false,
		LoopMusicFileName = "",
		LoopMusicAsset = "",
		SkipMusic = 0,
		EndMusic = nil,
		LoopStart = 0.4667,
		AnimationSpeed = 1,
		Volume = 0.7,
		SourceFrames = 23,
		ParsedKeyframes = {},
		MaxTime = 0,
		SoundObj = nil,
		IsCrossfading = false,
	},
	{
		Name = "Stomping",
		Id = "stomp",
		Rarity = "DevOnly",
		KeyframeFileName = "Stomping.txt",
		MusicFileName = "Stomping.mp3",
		KeyframeAsset = "https://raw.githubusercontent.com/Jskfhggjxu/Regretdances/refs/heads/main/Dances/Stomping.txt",
		MusicAsset = "",
		MusicOnce = false,
		LoopMusicFileName = "",
		LoopMusicAsset = "",
		SkipMusic = 0,
		EndMusic = nil,
		LoopStart = 0,
		AnimationSpeed = 1,
		Volume = 0.7,
		SourceFrames = 7,
		ParsedKeyframes = {},
		MaxTime = 0,
		SoundObj = nil,
		IsCrossfading = false,
	},
	{
		Name = "The Cheese",
		Id = "cheese",
		Rarity = "DevOnly",
		KeyframeFileName = "The Cheese.txt",
		MusicFileName = "The Cheese.mp3",
		KeyframeAsset = "https://raw.githubusercontent.com/Jskfhggjxu/Regretdances/refs/heads/main/Dances/The%20Cheese.txt",
		MusicAsset = "",
		MusicOnce = false,
		LoopMusicFileName = "",
		LoopMusicAsset = "",
		SkipMusic = 0,
		EndMusic = nil,
		LoopStart = 4.3333,
		AnimationSpeed = 1,
		Volume = 0.7,
		SourceFrames = 280,
		ParsedKeyframes = {},
		MaxTime = 0,
		SoundObj = nil,
		IsCrossfading = false,
	},
	{
		Name = "The Elevator Shaker",
		Id = "shaker",
		Rarity = "DevOnly",
		KeyframeFileName = "The Elevator Shaker.txt",
		MusicFileName = "The Elevator Shaker.mp3",
		KeyframeAsset = "https://raw.githubusercontent.com/Jskfhggjxu/Regretdances/refs/heads/main/Dances/The%20Elevator%20Shaker.txt",
		MusicAsset = "https://raw.githubusercontent.com/Jskfhggjxu/Regretdances/refs/heads/main/Musics/The%20Elevator%20Shaker.mp3",
		MusicOnce = false,
		LoopMusicFileName = "",
		LoopMusicAsset = "",
		SkipMusic = 0,
		EndMusic = nil,
		LoopStart = 0,
		AnimationSpeed = 1,
		Volume = 0.7,
		SourceFrames = 17,
		ParsedKeyframes = {},
		MaxTime = 0,
		SoundObj = nil,
		IsCrossfading = false,
	},
	{
		Name = "The Gamer",
		Id = "gamer1",
		Rarity = "DevOnly",
		KeyframeFileName = "The Gamer.txt",
		MusicFileName = "The Gamer.mp3",
		KeyframeAsset = "https://raw.githubusercontent.com/Jskfhggjxu/Regretdances/refs/heads/main/Dances/The%20Gamer.txt",
		MusicAsset = "",
		MusicOnce = false,
		LoopMusicFileName = "",
		LoopMusicAsset = "",
		SkipMusic = 0,
		EndMusic = nil,
		LoopStart = 0,
		AnimationSpeed = 1,
		Volume = 0.7,
		SourceFrames = 198,
		ParsedKeyframes = {},
		MaxTime = 0,
		SoundObj = nil,
		IsCrossfading = false,
	},
	{
		Name = "The proper way to sit in a car",
		Id = "upsidedown",
		Rarity = "DevOnly",
		KeyframeFileName = "The proper way to sit in a car.txt",
		MusicFileName = "The proper way to sit in a car.mp3",
		KeyframeAsset = "https://raw.githubusercontent.com/Jskfhggjxu/Regretdances/refs/heads/main/Dances/The%20proper%20way%20to%20sit%20in%20a%20car.txt",
		MusicAsset = "",
		MusicOnce = false,
		LoopMusicFileName = "",
		LoopMusicAsset = "",
		SkipMusic = 0,
		EndMusic = nil,
		LoopStart = 4.3667,
		AnimationSpeed = 1,
		Volume = 0.7,
		SourceFrames = 263,
		ParsedKeyframes = {},
		MaxTime = 0,
		SoundObj = nil,
		IsCrossfading = false,
	},
	{
		Name = "The Reader",
		Id = "reader",
		Rarity = "DevOnly",
		KeyframeFileName = "The Reader.txt",
		MusicFileName = "The Reader.mp3",
		KeyframeAsset = "https://raw.githubusercontent.com/Jskfhggjxu/Regretdances/refs/heads/main/Dances/The%20Reader.txt",
		MusicAsset = "",
		MusicOnce = false,
		LoopMusicFileName = "",
		LoopMusicAsset = "",
		SkipMusic = 0,
		EndMusic = nil,
		LoopStart = 0,
		AnimationSpeed = 1,
		Volume = 0.7,
		SourceFrames = 229,
		ParsedKeyframes = {},
		MaxTime = 0,
		SoundObj = nil,
		IsCrossfading = false,
	},
	{
		Name = "The Wiper",
		Id = "wiper",
		Rarity = "DevOnly",
		KeyframeFileName = "The Wiper.txt",
		MusicFileName = "The Wiper.mp3",
		KeyframeAsset = "https://raw.githubusercontent.com/Jskfhggjxu/Regretdances/refs/heads/main/Dances/The%20Wiper.txt",
		MusicAsset = "",
		MusicOnce = false,
		LoopMusicFileName = "",
		LoopMusicAsset = "",
		SkipMusic = 0,
		EndMusic = nil,
		LoopStart = 0,
		AnimationSpeed = 1,
		Volume = 0.7,
		SourceFrames = 289,
		ParsedKeyframes = {},
		MaxTime = 0,
		SoundObj = nil,
		IsCrossfading = false,
	},
	{
		Name = "TopDonator",
		Id = "topdonator",
		Rarity = "DevOnly",
		KeyframeFileName = "TopDonator.txt",
		MusicFileName = "TopDonator.mp3",
		KeyframeAsset = "https://raw.githubusercontent.com/Jskfhggjxu/Regretdances/refs/heads/main/Dances/TopDonator.txt",
		MusicAsset = "",
		MusicOnce = false,
		LoopMusicFileName = "",
		LoopMusicAsset = "",
		SkipMusic = 0,
		EndMusic = nil,
		LoopStart = 0,
		AnimationSpeed = 1,
		Volume = 0.7,
		SourceFrames = 161,
		ParsedKeyframes = {},
		MaxTime = 0,
		SoundObj = nil,
		IsCrossfading = false,
	},
	{
		Name = "ZanyFrog",
		Id = "gamer2",
		Rarity = "DevOnly",
		KeyframeFileName = "ZanyFrog.txt",
		MusicFileName = "ZanyFrog.mp3",
		KeyframeAsset = "https://raw.githubusercontent.com/Jskfhggjxu/Regretdances/refs/heads/main/Dances/ZanyFrog.txt",
		MusicAsset = "",
		MusicOnce = false,
		LoopMusicFileName = "",
		LoopMusicAsset = "",
		SkipMusic = 0,
		EndMusic = nil,
		LoopStart = 0,
		AnimationSpeed = 1,
		Volume = 0.7,
		SourceFrames = 198,
		ParsedKeyframes = {},
		MaxTime = 0,
		SoundObj = nil,
		IsCrossfading = false,
	},
	{
		Name = "360",
		Id = "charlixcx",
		Rarity = "Epic",
		KeyframeFileName = "360.txt",
		MusicFileName = "360.mp3",
		KeyframeAsset = "https://raw.githubusercontent.com/Jskfhggjxu/Regretdances/refs/heads/main/Dances/360.txt",
		MusicAsset = "https://raw.githubusercontent.com/Jskfhggjxu/Regretdances/refs/heads/main/Musics/360.mp3",
		MusicOnce = false,
		LoopMusicFileName = "",
		LoopMusicAsset = "",
		SkipMusic = 0,
		EndMusic = nil,
		LoopStart = 0,
		AnimationSpeed = 1,
		Volume = 0.7,
		SourceFrames = 240,
		ParsedKeyframes = {},
		MaxTime = 0,
		SoundObj = nil,
		IsCrossfading = false,
	},
	{
		Name = "Blood Pop",
		Id = "bloodpop",
		Rarity = "Epic",
		KeyframeFileName = "Blood Pop.txt",
		MusicFileName = "Blood Pop.mp3",
		KeyframeAsset = "https://raw.githubusercontent.com/Jskfhggjxu/Regretdances/refs/heads/main/Dances/Blood%20Pop.txt",
		MusicAsset = "https://raw.githubusercontent.com/Jskfhggjxu/Regretdances/refs/heads/main/Musics/Blood%20Pop.mp3",
		MusicOnce = false,
		LoopMusicFileName = "",
		LoopMusicAsset = "",
		SkipMusic = 0,
		EndMusic = nil,
		LoopStart = 0,
		AnimationSpeed = 1,
		Volume = 0.7,
		SourceFrames = 113,
		ParsedKeyframes = {},
		MaxTime = 0,
		SoundObj = nil,
		IsCrossfading = false,
	},
	{
		Name = "Breakneck",
		Id = "breakneck",
		Rarity = "Epic",
		KeyframeFileName = "Breakneck.txt",
		MusicFileName = "Breakneck.mp3",
		KeyframeAsset = "https://raw.githubusercontent.com/Jskfhggjxu/Regretdances/refs/heads/main/Dances/Breakneck.txt",
		MusicAsset = "https://raw.githubusercontent.com/Jskfhggjxu/Regretdances/refs/heads/main/Musics/Breakneck.mp3",
		MusicOnce = false,
		LoopMusicFileName = "",
		LoopMusicAsset = "",
		SkipMusic = 0,
		EndMusic = nil,
		LoopStart = 0,
		AnimationSpeed = 1,
		Volume = 0.7,
		SourceFrames = 248,
		ParsedKeyframes = {},
		MaxTime = 0,
		SoundObj = nil,
		IsCrossfading = false,
	},
	{
		Name = "Caffeinated",
		Id = "caffeinated",
		Rarity = "Epic",
		KeyframeFileName = "Caffeinated.txt",
		MusicFileName = "Caffeinated.mp3",
		KeyframeAsset = "https://raw.githubusercontent.com/Jskfhggjxu/Regretdances/refs/heads/main/Dances/Caffeinated.txt",
		MusicAsset = "https://raw.githubusercontent.com/Jskfhggjxu/Regretdances/refs/heads/main/Musics/Caffeinated.mp3",
		MusicOnce = false,
		LoopMusicFileName = "",
		LoopMusicAsset = "",
		SkipMusic = 0,
		EndMusic = nil,
		LoopStart = 0,
		AnimationSpeed = 1,
		Volume = 0.7,
		SourceFrames = 286,
		ParsedKeyframes = {},
		MaxTime = 0,
		SoundObj = nil,
		IsCrossfading = false,
	},
	{
		Name = "Caramelldansen",
		Id = "caramelldansen",
		Rarity = "Epic",
		KeyframeFileName = "Caramelldansen.txt",
		MusicFileName = "Caramelldansen.mp3",
		KeyframeAsset = "https://raw.githubusercontent.com/Jskfhggjxu/Regretdances/refs/heads/main/Dances/Caramelldansen.txt",
		MusicAsset = "https://raw.githubusercontent.com/Jskfhggjxu/Regretdances/refs/heads/main/Musics/Caramelldansen.mp3",
		MusicOnce = false,
		LoopMusicFileName = "",
		LoopMusicAsset = "",
		SkipMusic = 0,
		EndMusic = nil,
		LoopStart = 0,
		AnimationSpeed = 1,
		Volume = 0.7,
		SourceFrames = 24,
		ParsedKeyframes = {},
		MaxTime = 0,
		SoundObj = nil,
		IsCrossfading = false,
	},
	{
		Name = "Company Jig",
		Id = "lethal",
		Rarity = "Epic",
		KeyframeFileName = "Company Jig.txt",
		MusicFileName = "Company Jig.mp3",
		KeyframeAsset = "https://raw.githubusercontent.com/Jskfhggjxu/Regretdances/refs/heads/main/Dances/Company%20Jig.txt",
		MusicAsset = "https://raw.githubusercontent.com/Jskfhggjxu/Regretdances/refs/heads/main/Musics/Company%20Jig.mp3",
		MusicOnce = false,
		LoopMusicFileName = "",
		LoopMusicAsset = "",
		SkipMusic = 0,
		EndMusic = nil,
		LoopStart = 0,
		AnimationSpeed = 1,
		Volume = 0.7,
		SourceFrames = 105,
		ParsedKeyframes = {},
		MaxTime = 0,
		SoundObj = nil,
		IsCrossfading = false,
	},
	{
		Name = "Crackdown",
		Id = "crackdown",
		Rarity = "Epic",
		KeyframeFileName = "Crackdown.txt",
		MusicFileName = "Crackdown.mp3",
		KeyframeAsset = "https://raw.githubusercontent.com/Jskfhggjxu/Regretdances/refs/heads/main/Dances/Crackdown.txt",
		MusicAsset = "https://raw.githubusercontent.com/Jskfhggjxu/Regretdances/refs/heads/main/Musics/Crackdown.mp3",
		MusicOnce = false,
		LoopMusicFileName = "",
		LoopMusicAsset = "",
		SkipMusic = 0,
		EndMusic = nil,
		LoopStart = 0,
		AnimationSpeed = 1,
		Volume = 0.7,
		SourceFrames = 200,
		ParsedKeyframes = {},
		MaxTime = 0,
		SoundObj = nil,
		IsCrossfading = false,
	},
	{
		Name = "Desirable",
		Id = "desirable",
		Rarity = "Epic",
		KeyframeFileName = "Desirable.txt",
		MusicFileName = "Desirable.mp3",
		KeyframeAsset = "https://raw.githubusercontent.com/Jskfhggjxu/Regretdances/refs/heads/main/Dances/Desirable.txt",
		MusicAsset = "https://raw.githubusercontent.com/Jskfhggjxu/Regretdances/refs/heads/main/Musics/Desirable.mp3",
		MusicOnce = false,
		LoopMusicFileName = "",
		LoopMusicAsset = "",
		SkipMusic = 0,
		EndMusic = nil,
		LoopStart = 0,
		AnimationSpeed = 1,
		Volume = 0.7,
		SourceFrames = 385,
		ParsedKeyframes = {},
		MaxTime = 0,
		SoundObj = nil,
		IsCrossfading = false,
	},
	{
		Name = "Feel The Groove",
		Id = "groove",
		Rarity = "Epic",
		KeyframeFileName = "Feel The Groove.txt",
		MusicFileName = "Feel The Groove.mp3",
		KeyframeAsset = "https://raw.githubusercontent.com/Jskfhggjxu/Regretdances/refs/heads/main/Dances/Feel%20The%20Groove.txt",
		MusicAsset = "",
		MusicOnce = false,
		LoopMusicFileName = "",
		LoopMusicAsset = "",
		SkipMusic = 0,
		EndMusic = nil,
		LoopStart = 0,
		AnimationSpeed = 1,
		Volume = 0.7,
		SourceFrames = 197,
		ParsedKeyframes = {},
		MaxTime = 0,
		SoundObj = nil,
		IsCrossfading = false,
	},
	{
		Name = "Few Thangs",
		Id = "few",
		Rarity = "Epic",
		KeyframeFileName = "Few Thangs.txt",
		MusicFileName = "Few Thangs.mp3",
		KeyframeAsset = "https://raw.githubusercontent.com/Jskfhggjxu/Regretdances/refs/heads/main/Dances/Few%20Thangs.txt",
		MusicAsset = "https://raw.githubusercontent.com/Jskfhggjxu/Regretdances/refs/heads/main/Musics/Few%20Thangs.mp3",
		MusicOnce = false,
		LoopMusicFileName = "",
		LoopMusicAsset = "",
		SkipMusic = 0,
		EndMusic = nil,
		LoopStart = 0,
		AnimationSpeed = 1,
		Volume = 0.7,
		SourceFrames = 381,
		ParsedKeyframes = {},
		MaxTime = 0,
		SoundObj = nil,
		IsCrossfading = false,
	},
	{
		Name = "Freak Out",
		Id = "freakout",
		Rarity = "Epic",
		KeyframeFileName = "Freak Out.txt",
		MusicFileName = "Freak Out.mp3",
		KeyframeAsset = "https://raw.githubusercontent.com/Jskfhggjxu/Regretdances/refs/heads/main/Dances/Freak%20Out.txt",
		MusicAsset = "https://raw.githubusercontent.com/Jskfhggjxu/Regretdances/refs/heads/main/Musics/Freak%20Out.mp3",
		MusicOnce = false,
		LoopMusicFileName = "",
		LoopMusicAsset = "",
		SkipMusic = 0,
		EndMusic = nil,
		LoopStart = 0,
		AnimationSpeed = 1,
		Volume = 0.7,
		SourceFrames = 13,
		ParsedKeyframes = {},
		MaxTime = 0,
		SoundObj = nil,
		IsCrossfading = false,
	},
	{
		Name = "Funky Unc",
		Id = "funkyunc",
		Rarity = "Epic",
		KeyframeFileName = "Funky Unc.txt",
		MusicFileName = "Funky Unc.mp3",
		KeyframeAsset = "https://raw.githubusercontent.com/Jskfhggjxu/Regretdances/refs/heads/main/Dances/Funky%20Unc.txt",
		MusicAsset = "",
		MusicOnce = false,
		LoopMusicFileName = "",
		LoopMusicAsset = "",
		SkipMusic = 0,
		EndMusic = nil,
		LoopStart = 0,
		AnimationSpeed = 1,
		Volume = 0.7,
		SourceFrames = 227,
		ParsedKeyframes = {},
		MaxTime = 0,
		SoundObj = nil,
		IsCrossfading = false,
	},
	{
		Name = "Girling",
		Id = "girling",
		Rarity = "Epic",
		KeyframeFileName = "Girling.txt",
		MusicFileName = "Girling.mp3",
		KeyframeAsset = "https://raw.githubusercontent.com/Jskfhggjxu/Regretdances/refs/heads/main/Dances/Girling.txt",
		MusicAsset = "https://raw.githubusercontent.com/Jskfhggjxu/Regretdances/refs/heads/main/Musics/Girling.mp3",
		MusicOnce = false,
		LoopMusicFileName = "",
		LoopMusicAsset = "",
		SkipMusic = 0,
		EndMusic = nil,
		LoopStart = 0,
		AnimationSpeed = 1,
		Volume = 0.7,
		SourceFrames = 249,
		ParsedKeyframes = {},
		MaxTime = 0,
		SoundObj = nil,
		IsCrossfading = false,
	},
	{
		Name = "Hot Topic",
		Id = "hottopic",
		Rarity = "Epic",
		KeyframeFileName = "Hot Topic.txt",
		MusicFileName = "Hot Topic.mp3",
		KeyframeAsset = "https://raw.githubusercontent.com/Jskfhggjxu/Regretdances/refs/heads/main/Dances/Hot%20Topic.txt",
		MusicAsset = "",
		MusicOnce = false,
		LoopMusicFileName = "",
		LoopMusicAsset = "",
		SkipMusic = 0,
		EndMusic = nil,
		LoopStart = 0,
		AnimationSpeed = 1,
		Volume = 0.7,
		SourceFrames = 860,
		ParsedKeyframes = {},
		MaxTime = 0,
		SoundObj = nil,
		IsCrossfading = false,
	},
	{
		Name = "Hot2Go",
		Id = "h2g",
		Rarity = "Epic",
		KeyframeFileName = "Hot2Go.txt",
		MusicFileName = "Hot2Go.mp3",
		KeyframeAsset = "https://raw.githubusercontent.com/Jskfhggjxu/Regretdances/refs/heads/main/Dances/Hot2Go.txt",
		MusicAsset = "https://raw.githubusercontent.com/Jskfhggjxu/Regretdances/refs/heads/main/Musics/Hot2Go.mp3",
		MusicOnce = false,
		LoopMusicFileName = "",
		LoopMusicAsset = "",
		SkipMusic = 0,
		EndMusic = nil,
		LoopStart = 0,
		AnimationSpeed = 1,
		Volume = 0.7,
		SourceFrames = 200,
		ParsedKeyframes = {},
		MaxTime = 0,
		SoundObj = nil,
		IsCrossfading = false,
	},
	{
		Name = "It's Complicated",
		Id = "complicated",
		Rarity = "Epic",
		KeyframeFileName = "Its Complicated.txt",
		MusicFileName = "Its Complicated.mp3",
		KeyframeAsset = "https://raw.githubusercontent.com/Jskfhggjxu/Regretdances/refs/heads/main/Dances/Its%20Complicated.txt",
		MusicAsset = "",
		MusicOnce = false,
		LoopMusicFileName = "",
		LoopMusicAsset = "",
		SkipMusic = 0,
		EndMusic = nil,
		LoopStart = 0,
		AnimationSpeed = 1,
		Volume = 0.7,
		SourceFrames = 224,
		ParsedKeyframes = {},
		MaxTime = 0,
		SoundObj = nil,
		IsCrossfading = false,
	},
	{
		Name = "Kwik Flip",
		Id = "kwikflip",
		Rarity = "Epic",
		KeyframeFileName = "Kwik Flip.txt",
		MusicFileName = "Kwik Flip.mp3",
		KeyframeAsset = "https://raw.githubusercontent.com/Jskfhggjxu/Regretdances/refs/heads/main/Dances/Kwik%20Flip.txt",
		MusicAsset = "https://raw.githubusercontent.com/Jskfhggjxu/Regretdances/refs/heads/main/Musics/Kwik%20Flip.mp3",
		MusicOnce = false,
		LoopMusicFileName = "",
		LoopMusicAsset = "",
		SkipMusic = 0,
		EndMusic = nil,
		LoopStart = 0,
		AnimationSpeed = 1,
		Volume = 0.7,
		SourceFrames = 47,
		ParsedKeyframes = {},
		MaxTime = 0,
		SoundObj = nil,
		IsCrossfading = false,
	},
	{
		Name = "Lagtrain",
		Id = "lagtrain",
		Rarity = "Epic",
		KeyframeFileName = "Lagtrain.txt",
		MusicFileName = "Lagtrain.mp3",
		KeyframeAsset = "https://raw.githubusercontent.com/Jskfhggjxu/Regretdances/refs/heads/main/Dances/Lagtrain.txt",
		MusicAsset = "https://raw.githubusercontent.com/Jskfhggjxu/Regretdances/refs/heads/main/Musics/Lagtrain.mp3",
		MusicOnce = false,
		LoopMusicFileName = "",
		LoopMusicAsset = "",
		SkipMusic = 0,
		EndMusic = nil,
		LoopStart = 0,
		AnimationSpeed = 1,
		Volume = 0.7,
		SourceFrames = 387,
		ParsedKeyframes = {},
		MaxTime = 0,
		SoundObj = nil,
		IsCrossfading = false,
	},
	{
		Name = "Lightly",
		Id = "lightly",
		Rarity = "Epic",
		KeyframeFileName = "Lightly.txt",
		MusicFileName = "Lightly.mp3",
		KeyframeAsset = "https://raw.githubusercontent.com/Jskfhggjxu/Regretdances/refs/heads/main/Dances/Lightly.txt",
		MusicAsset = "",
		MusicOnce = false,
		LoopMusicFileName = "",
		LoopMusicAsset = "",
		SkipMusic = 0,
		EndMusic = nil,
		LoopStart = 0,
		AnimationSpeed = 1,
		Volume = 0.7,
		SourceFrames = 334,
		ParsedKeyframes = {},
		MaxTime = 0,
		SoundObj = nil,
		IsCrossfading = false,
	},
	{
		Name = "Miss The Rage",
		Id = "miss",
		Rarity = "Epic",
		KeyframeFileName = "Miss The Rage.txt",
		MusicFileName = "Miss The Rage.mp3",
		KeyframeAsset = "https://raw.githubusercontent.com/Jskfhggjxu/Regretdances/refs/heads/main/Dances/Miss%20The%20Rage.txt",
		MusicAsset = "https://raw.githubusercontent.com/Jskfhggjxu/Regretdances/refs/heads/main/Musics/Miss%20The%20Rage.mp3",
		MusicOnce = false,
		LoopMusicFileName = "",
		LoopMusicAsset = "",
		SkipMusic = 0,
		EndMusic = nil,
		LoopStart = 0,
		AnimationSpeed = 1,
		Volume = 0.7,
		SourceFrames = 186,
		ParsedKeyframes = {},
		MaxTime = 0,
		SoundObj = nil,
		IsCrossfading = false,
	},
	{
		Name = "Nerdy",
		Id = "nerdy",
		Rarity = "Epic",
		KeyframeFileName = "Nerdy.txt",
		MusicFileName = "Nerdy.mp3",
		KeyframeAsset = "https://raw.githubusercontent.com/Jskfhggjxu/Regretdances/refs/heads/main/Dances/Nerdy.txt",
		MusicAsset = "https://raw.githubusercontent.com/Jskfhggjxu/Regretdances/refs/heads/main/Musics/Nerdy.mp3",
		MusicOnce = false,
		LoopMusicFileName = "",
		LoopMusicAsset = "",
		SkipMusic = 0,
		EndMusic = nil,
		LoopStart = 0,
		AnimationSpeed = 1,
		Volume = 0.7,
		SourceFrames = 201,
		ParsedKeyframes = {},
		MaxTime = 0,
		SoundObj = nil,
		IsCrossfading = false,
	},
	{
		Name = "No Hands",
		Id = "nohands",
		Rarity = "Epic",
		KeyframeFileName = "No Hands.txt",
		MusicFileName = "No Hands.mp3",
		KeyframeAsset = "https://raw.githubusercontent.com/Jskfhggjxu/Regretdances/refs/heads/main/Dances/No%20Hands.txt",
		MusicAsset = "https://raw.githubusercontent.com/Jskfhggjxu/Regretdances/refs/heads/main/Musics/No%20Hands.mp3",
		MusicOnce = false,
		LoopMusicFileName = "",
		LoopMusicAsset = "",
		SkipMusic = 0,
		EndMusic = nil,
		LoopStart = 0,
		AnimationSpeed = 1,
		Volume = 0.7,
		SourceFrames = 220,
		ParsedKeyframes = {},
		MaxTime = 0,
		SoundObj = nil,
		IsCrossfading = false,
	},
	{
		Name = "Onion",
		Id = "onion",
		Rarity = "Epic",
		KeyframeFileName = "Onion.txt",
		MusicFileName = "Onion.mp3",
		KeyframeAsset = "https://raw.githubusercontent.com/Jskfhggjxu/Regretdances/refs/heads/main/Dances/Onion.txt",
		MusicAsset = "https://raw.githubusercontent.com/Jskfhggjxu/Regretdances/refs/heads/main/Musics/Onion.mp3",
		MusicOnce = false,
		LoopMusicFileName = "",
		LoopMusicAsset = "",
		SkipMusic = 0,
		EndMusic = nil,
		LoopStart = 0,
		AnimationSpeed = 1,
		Volume = 0.7,
		SourceFrames = 22,
		ParsedKeyframes = {},
		MaxTime = 0,
		SoundObj = nil,
		IsCrossfading = false,
	},
	{
		Name = "Party!",
		Id = "party",
		Rarity = "Epic",
		KeyframeFileName = "Party.txt",
		MusicFileName = "Party.mp3",
		KeyframeAsset = "https://raw.githubusercontent.com/Jskfhggjxu/Regretdances/refs/heads/main/Dances/Party.txt",
		MusicAsset = "https://raw.githubusercontent.com/Jskfhggjxu/Regretdances/refs/heads/main/Musics/Party.mp3",
		MusicOnce = false,
		LoopMusicFileName = "",
		LoopMusicAsset = "",
		SkipMusic = 0,
		EndMusic = nil,
		LoopStart = 0,
		AnimationSpeed = 1,
		Volume = 0.7,
		SourceFrames = 69,
		ParsedKeyframes = {},
		MaxTime = 0,
		SoundObj = nil,
		IsCrossfading = false,
	},
	{
		Name = "Pump Up the Jam",
		Id = "pumpupthejam",
		Rarity = "Epic",
		KeyframeFileName = "Pump Up the Jam.txt",
		MusicFileName = "Pump Up the Jam.mp3",
		KeyframeAsset = "https://raw.githubusercontent.com/Jskfhggjxu/Regretdances/refs/heads/main/Dances/Pump%20Up%20the%20Jam.txt",
		MusicAsset = "https://raw.githubusercontent.com/Jskfhggjxu/Regretdances/refs/heads/main/Musics/Pump%20Up%20the%20Jam.mp3",
		MusicOnce = false,
		LoopMusicFileName = "",
		LoopMusicAsset = "",
		SkipMusic = 0,
		EndMusic = nil,
		LoopStart = 0,
		AnimationSpeed = 1,
		Volume = 0.7,
		SourceFrames = 228,
		ParsedKeyframes = {},
		MaxTime = 0,
		SoundObj = nil,
		IsCrossfading = false,
	},
	{
		Name = "Rain Check",
		Id = "rain",
		Rarity = "Epic",
		KeyframeFileName = "Rain Check.txt",
		MusicFileName = "Rain Check.mp3",
		KeyframeAsset = "https://raw.githubusercontent.com/Jskfhggjxu/Regretdances/refs/heads/main/Dances/Rain%20Check.txt",
		MusicAsset = "https://raw.githubusercontent.com/Jskfhggjxu/Regretdances/refs/heads/main/Musics/Rain%20Check.mp3",
		MusicOnce = false,
		LoopMusicFileName = "",
		LoopMusicAsset = "",
		SkipMusic = 0,
		EndMusic = nil,
		LoopStart = 0,
		AnimationSpeed = 1,
		Volume = 0.7,
		SourceFrames = 235,
		ParsedKeyframes = {},
		MaxTime = 0,
		SoundObj = nil,
		IsCrossfading = false,
	},
	{
		Name = "Rambunctious",
		Id = "rambunctious",
		Rarity = "Epic",
		KeyframeFileName = "Rambunctious.txt",
		MusicFileName = "Rambunctious.mp3",
		KeyframeAsset = "https://raw.githubusercontent.com/Jskfhggjxu/Regretdances/refs/heads/main/Dances/Rambunctious.txt",
		MusicAsset = "",
		MusicOnce = false,
		LoopMusicFileName = "",
		LoopMusicAsset = "",
		SkipMusic = 0,
		EndMusic = nil,
		LoopStart = 0,
		AnimationSpeed = 1,
		Volume = 0.7,
		SourceFrames = 111,
		ParsedKeyframes = {},
		MaxTime = 0,
		SoundObj = nil,
		IsCrossfading = false,
	},
	{
		Name = "Rushin' Around",
		Id = "rushin",
		Rarity = "Epic",
		KeyframeFileName = "Rushin Around.txt",
		MusicFileName = "Rushin Around.mp3",
		KeyframeAsset = "https://raw.githubusercontent.com/Jskfhggjxu/Regretdances/refs/heads/main/Dances/Rushin%20Around.txt",
		MusicAsset = "https://raw.githubusercontent.com/Jskfhggjxu/Regretdances/refs/heads/main/Musics/Rushin%20Around.mp3",
		MusicOnce = false,
		LoopMusicFileName = "",
		LoopMusicAsset = "",
		SkipMusic = 0,
		EndMusic = nil,
		LoopStart = 0,
		AnimationSpeed = 1,
		Volume = 0.7,
		SourceFrames = 227,
		ParsedKeyframes = {},
		MaxTime = 0,
		SoundObj = nil,
		IsCrossfading = false,
	},
	{
		Name = "S.I.M.P.",
		Id = "simp",
		Rarity = "Epic",
		KeyframeFileName = "SIMP.txt",
		MusicFileName = "SIMP.mp3",
		KeyframeAsset = "https://raw.githubusercontent.com/Jskfhggjxu/Regretdances/refs/heads/main/Dances/SIMP.txt",
		MusicAsset = "https://raw.githubusercontent.com/Jskfhggjxu/Regretdances/refs/heads/main/Musics/SIMP.mp3",
		MusicOnce = false,
		LoopMusicFileName = "",
		LoopMusicAsset = "",
		SkipMusic = 0,
		EndMusic = nil,
		LoopStart = 0,
		AnimationSpeed = 1,
		Volume = 0.7,
		SourceFrames = 634,
		ParsedKeyframes = {},
		MaxTime = 0,
		SoundObj = nil,
		IsCrossfading = false,
	},
	{
		Name = "Slide",
		Id = "slide",
		Rarity = "Epic",
		KeyframeFileName = "Slide.txt",
		MusicFileName = "Slide.mp3",
		KeyframeAsset = "https://raw.githubusercontent.com/Jskfhggjxu/Regretdances/refs/heads/main/Dances/Slide.txt",
		MusicAsset = "https://raw.githubusercontent.com/Jskfhggjxu/Regretdances/refs/heads/main/Musics/Slide.mp3",
		MusicOnce = false,
		LoopMusicFileName = "",
		LoopMusicAsset = "",
		SkipMusic = 0,
		EndMusic = nil,
		LoopStart = 0,
		AnimationSpeed = 1,
		Volume = 0.7,
		SourceFrames = 164,
		ParsedKeyframes = {},
		MaxTime = 0,
		SoundObj = nil,
		IsCrossfading = false,
	},
	{
		Name = "Slow Down",
		Id = "slowdown",
		Rarity = "Epic",
		KeyframeFileName = "Slow Down.txt",
		MusicFileName = "Slow Down.mp3",
		KeyframeAsset = "https://raw.githubusercontent.com/Jskfhggjxu/Regretdances/refs/heads/main/Dances/Slow%20Down.txt",
		MusicAsset = "",
		MusicOnce = false,
		LoopMusicFileName = "",
		LoopMusicAsset = "",
		SkipMusic = 0,
		EndMusic = nil,
		LoopStart = 0,
		AnimationSpeed = 1,
		Volume = 0.7,
		SourceFrames = 284,
		ParsedKeyframes = {},
		MaxTime = 0,
		SoundObj = nil,
		IsCrossfading = false,
	},
	{
		Name = "Stock Kitty",
		Id = "stockkitty",
		Rarity = "Epic",
		KeyframeFileName = "Stock Kitty.txt",
		MusicFileName = "Stock Kitty.mp3",
		KeyframeAsset = "https://raw.githubusercontent.com/Jskfhggjxu/Regretdances/refs/heads/main/Dances/Stock%20Kitty.txt",
		MusicAsset = "https://raw.githubusercontent.com/Jskfhggjxu/Regretdances/refs/heads/main/Musics/Stock%20Kitty.mp3",
		MusicOnce = false,
		LoopMusicFileName = "",
		LoopMusicAsset = "",
		SkipMusic = 0,
		EndMusic = nil,
		LoopStart = 0,
		AnimationSpeed = 1,
		Volume = 0.7,
		SourceFrames = 248,
		ParsedKeyframes = {},
		MaxTime = 0,
		SoundObj = nil,
		IsCrossfading = false,
	},
	{
		Name = "String Dance",
		Id = "partyhips",
		Rarity = "Epic",
		KeyframeFileName = "String Dance.txt",
		MusicFileName = "String Dance.mp3",
		KeyframeAsset = "https://raw.githubusercontent.com/Jskfhggjxu/Regretdances/refs/heads/main/Dances/String%20Dance.txt",
		MusicAsset = "https://raw.githubusercontent.com/Jskfhggjxu/Regretdances/refs/heads/main/Musics/String%20Dance.mp3",
		MusicOnce = false,
		LoopMusicFileName = "",
		LoopMusicAsset = "",
		SkipMusic = 0,
		EndMusic = nil,
		LoopStart = 0,
		AnimationSpeed = 1,
		Volume = 0.7,
		SourceFrames = 50,
		ParsedKeyframes = {},
		MaxTime = 0,
		SoundObj = nil,
		IsCrossfading = false,
	},
	{
		Name = "Subject 3",
		Id = "subject3",
		Rarity = "Epic",
		KeyframeFileName = "Subject 3.txt",
		MusicFileName = "Subject 3.mp3",
		KeyframeAsset = "https://raw.githubusercontent.com/Jskfhggjxu/Regretdances/refs/heads/main/Dances/Subject%203.txt",
		MusicAsset = "https://raw.githubusercontent.com/Jskfhggjxu/Regretdances/refs/heads/main/Musics/Subject%203.mp3",
		MusicOnce = false,
		LoopMusicFileName = "",
		LoopMusicAsset = "",
		SkipMusic = 0,
		EndMusic = nil,
		LoopStart = 0,
		AnimationSpeed = 1,
		Volume = 0.7,
		SourceFrames = 336,
		ParsedKeyframes = {},
		MaxTime = 0,
		SoundObj = nil,
		IsCrossfading = false,
	},
	{
		Name = "Swag Surfin'",
		Id = "swagsurfin",
		Rarity = "Epic",
		KeyframeFileName = "Swag Surfin.txt",
		MusicFileName = "Swag Surfin.mp3",
		KeyframeAsset = "https://raw.githubusercontent.com/Jskfhggjxu/Regretdances/refs/heads/main/Dances/Swag%20Surfin.txt",
		MusicAsset = "https://raw.githubusercontent.com/Jskfhggjxu/Regretdances/refs/heads/main/Musics/Swag%20Surfin.mp3",
		MusicOnce = false,
		LoopMusicFileName = "",
		LoopMusicAsset = "",
		SkipMusic = 0,
		EndMusic = nil,
		LoopStart = 0,
		AnimationSpeed = 1,
		Volume = 0.7,
		SourceFrames = 50,
		ParsedKeyframes = {},
		MaxTime = 0,
		SoundObj = nil,
		IsCrossfading = false,
	},
	{
		Name = "Taunt of Torment",
		Id = "torture",
		Rarity = "Epic",
		KeyframeFileName = "Taunt of Torment.txt",
		MusicFileName = "Taunt of Torment.mp3",
		KeyframeAsset = "https://raw.githubusercontent.com/Jskfhggjxu/Regretdances/refs/heads/main/Dances/Taunt%20of%20Torment.txt",
		MusicAsset = "https://raw.githubusercontent.com/Jskfhggjxu/Regretdances/refs/heads/main/Musics/Taunt%20of%20Torment.mp3",
		MusicOnce = false,
		LoopMusicFileName = "",
		LoopMusicAsset = "",
		SkipMusic = 0,
		EndMusic = nil,
		LoopStart = 0,
		AnimationSpeed = 1,
		Volume = 0.7,
		SourceFrames = 225,
		ParsedKeyframes = {},
		MaxTime = 0,
		SoundObj = nil,
		IsCrossfading = false,
	},
	{
		Name = "Who Is You?",
		Id = "whoisyou",
		Rarity = "Epic",
		KeyframeFileName = "Who Is You.txt",
		MusicFileName = "Who Is You.mp3",
		KeyframeAsset = "https://raw.githubusercontent.com/Jskfhggjxu/Regretdances/refs/heads/main/Dances/Who%20Is%20You.txt",
		MusicAsset = "https://raw.githubusercontent.com/Jskfhggjxu/Regretdances/refs/heads/main/Musics/Who%20Is%20You.mp3",
		MusicOnce = false,
		LoopMusicFileName = "",
		LoopMusicAsset = "",
		SkipMusic = 0,
		EndMusic = nil,
		LoopStart = 0,
		AnimationSpeed = 1,
		Volume = 0.7,
		SourceFrames = 114,
		ParsedKeyframes = {},
		MaxTime = 0,
		SoundObj = nil,
		IsCrossfading = false,
	},
	{
		Name = "Are You Happy?",
		Id = "inada",
		Rarity = "InternetSeries",
		KeyframeFileName = "Are You Happy.txt",
		MusicFileName = "Are You Happy.mp3",
		KeyframeAsset = "https://raw.githubusercontent.com/Jskfhggjxu/Regretdances/refs/heads/main/Dances/Are%20You%20Happy.txt",
		MusicAsset = "https://raw.githubusercontent.com/Jskfhggjxu/Regretdances/refs/heads/main/Musics/Are%20You%20Happy.mp3",
		MusicOnce = false,
		LoopMusicFileName = "",
		LoopMusicAsset = "",
		SkipMusic = 0,
		EndMusic = nil,
		LoopStart = 0,
		AnimationSpeed = 1,
		Volume = 0.7,
		SourceFrames = 23,
		ParsedKeyframes = {},
		MaxTime = 0,
		SoundObj = nil,
		IsCrossfading = false,
	},
	{
		Name = "Buri Hamachi",
		Id = "hamachi",
		Rarity = "InternetSeries",
		KeyframeFileName = "Buri Hamachi.txt",
		MusicFileName = "Buri Hamachi.mp3",
		KeyframeAsset = "https://raw.githubusercontent.com/Jskfhggjxu/Regretdances/refs/heads/main/Dances/Buri%20Hamachi.txt",
		MusicAsset = "https://raw.githubusercontent.com/Jskfhggjxu/Regretdances/refs/heads/main/Musics/Buri%20Hamachi.mp3",
		MusicOnce = false,
		LoopMusicFileName = "",
		LoopMusicAsset = "",
		SkipMusic = 0,
		EndMusic = nil,
		LoopStart = 0,
		AnimationSpeed = 1,
		Volume = 0.7,
		SourceFrames = 52,
		ParsedKeyframes = {},
		MaxTime = 0,
		SoundObj = nil,
		IsCrossfading = false,
	},
	{
		Name = "Chirumiru",
		Id = "chiru",
		Rarity = "InternetSeries",
		KeyframeFileName = "Chirumiru.txt",
		MusicFileName = "Chirumiru.mp3",
		KeyframeAsset = "https://raw.githubusercontent.com/Jskfhggjxu/Regretdances/refs/heads/main/Dances/Chirumiru.txt",
		MusicAsset = "https://raw.githubusercontent.com/Jskfhggjxu/Regretdances/refs/heads/main/Musics/Chirumiru.mp3",
		MusicOnce = false,
		LoopMusicFileName = "",
		LoopMusicAsset = "",
		SkipMusic = 0,
		EndMusic = nil,
		LoopStart = 0,
		AnimationSpeed = 1,
		Volume = 0.7,
		SourceFrames = 80,
		ParsedKeyframes = {},
		MaxTime = 0,
		SoundObj = nil,
		IsCrossfading = false,
	},
	{
		Name = "Colin's Animation",
		Id = "colin",
		Rarity = "InternetSeries",
		KeyframeFileName = "Colins Animation.txt",
		MusicFileName = "Colins Animation.mp3",
		KeyframeAsset = "https://raw.githubusercontent.com/Jskfhggjxu/Regretdances/refs/heads/main/Dances/Colins%20Animation.txt",
		MusicAsset = "https://raw.githubusercontent.com/Jskfhggjxu/Regretdances/refs/heads/main/Musics/Colins%20Animation.mp3",
		MusicOnce = false,
		LoopMusicFileName = "",
		LoopMusicAsset = "",
		SkipMusic = 0,
		EndMusic = nil,
		LoopStart = 0,
		AnimationSpeed = 1,
		Volume = 0.7,
		SourceFrames = 242,
		ParsedKeyframes = {},
		MaxTime = 0,
		SoundObj = nil,
		IsCrossfading = false,
	},
	{
		Name = "ITSUDEMO I LOVE YOU",
		Id = "itsudemo",
		Rarity = "InternetSeries",
		KeyframeFileName = "ITSUDEMO I LOVE YOU.txt",
		MusicFileName = "ITSUDEMO I LOVE YOU.mp3",
		KeyframeAsset = "https://raw.githubusercontent.com/Jskfhggjxu/Regretdances/refs/heads/main/Dances/ITSUDEMO%20I%20LOVE%20YOU.txt",
		MusicAsset = "https://raw.githubusercontent.com/Jskfhggjxu/Regretdances/refs/heads/main/Musics/ITSUDEMO%20I%20LOVE%20YOU.mp3",
		MusicOnce = false,
		LoopMusicFileName = "",
		LoopMusicAsset = "",
		SkipMusic = 0,
		EndMusic = nil,
		LoopStart = 0,
		AnimationSpeed = 1,
		Volume = 0.7,
		SourceFrames = 24,
		ParsedKeyframes = {},
		MaxTime = 0,
		SoundObj = nil,
		IsCrossfading = false,
	},
	{
		Name = "ITSUDEMO I LOVE YOU (alt.)",
		Id = "itsudemoV2",
		Rarity = "InternetSeries",
		KeyframeFileName = "ITSUDEMO I LOVE YOU alt.txt",
		MusicFileName = "ITSUDEMO I LOVE YOU alt.mp3",
		KeyframeAsset = "https://raw.githubusercontent.com/Jskfhggjxu/Regretdances/refs/heads/main/Dances/ITSUDEMO%20I%20LOVE%20YOU%20alt.txt",
		MusicAsset = "https://raw.githubusercontent.com/Jskfhggjxu/Regretdances/refs/heads/main/Musics/ITSUDEMO%20I%20LOVE%20YOU%20alt.mp3",
		MusicOnce = false,
		LoopMusicFileName = "",
		LoopMusicAsset = "",
		SkipMusic = 0,
		EndMusic = nil,
		LoopStart = 0,
		AnimationSpeed = 1,
		Volume = 0.7,
		SourceFrames = 26,
		ParsedKeyframes = {},
		MaxTime = 0,
		SoundObj = nil,
		IsCrossfading = false,
	},
	{
		Name = "Mocktail",
		Id = "mocktail",
		Rarity = "InternetSeries",
		KeyframeFileName = "Mocktail.txt",
		MusicFileName = "Mocktail.mp3",
		KeyframeAsset = "https://raw.githubusercontent.com/Jskfhggjxu/Regretdances/refs/heads/main/Dances/Mocktail.txt",
		MusicAsset = "https://raw.githubusercontent.com/Jskfhggjxu/Regretdances/refs/heads/main/Musics/Mocktail.mp3",
		MusicOnce = false,
		LoopMusicFileName = "",
		LoopMusicAsset = "",
		SkipMusic = 0,
		EndMusic = nil,
		LoopStart = 0,
		AnimationSpeed = 1,
		Volume = 0.7,
		SourceFrames = 22,
		ParsedKeyframes = {},
		MaxTime = 0,
		SoundObj = nil,
		IsCrossfading = false,
	},
	{
		Name = "Reflective Insanity",
		Id = "insanity",
		Rarity = "InternetSeries",
		KeyframeFileName = "Reflective Insanity.txt",
		MusicFileName = "Reflective Insanity.mp3",
		KeyframeAsset = "https://raw.githubusercontent.com/Jskfhggjxu/Regretdances/refs/heads/main/Dances/Reflective%20Insanity.txt",
		MusicAsset = "https://raw.githubusercontent.com/Jskfhggjxu/Regretdances/refs/heads/main/Musics/Reflective%20Insanity.mp3",
		MusicOnce = false,
		LoopMusicFileName = "",
		LoopMusicAsset = "",
		SkipMusic = 0,
		EndMusic = nil,
		LoopStart = 0,
		AnimationSpeed = 1,
		Volume = 0.7,
		SourceFrames = 743,
		ParsedKeyframes = {},
		MaxTime = 0,
		SoundObj = nil,
		IsCrossfading = false,
	},
	{
		Name = "Stamp On The Ground",
		Id = "stamp",
		Rarity = "InternetSeries",
		KeyframeFileName = "Stamp On The Ground.txt",
		MusicFileName = "Stamp On The Ground.mp3",
		KeyframeAsset = "https://raw.githubusercontent.com/Jskfhggjxu/Regretdances/refs/heads/main/Dances/Stamp%20On%20The%20Ground.txt",
		MusicAsset = "https://raw.githubusercontent.com/Jskfhggjxu/Regretdances/refs/heads/main/Musics/Stamp%20On%20The%20Ground.mp3",
		MusicOnce = false,
		LoopMusicFileName = "",
		LoopMusicAsset = "",
		SkipMusic = 0,
		EndMusic = nil,
		LoopStart = 0,
		AnimationSpeed = 1,
		Volume = 0.7,
		SourceFrames = 383,
		ParsedKeyframes = {},
		MaxTime = 0,
		SoundObj = nil,
		IsCrossfading = false,
	},
	{
		Name = "bhop",
		Id = "bhop",
		Rarity = "Legendary",
		KeyframeFileName = "bhop.txt",
		MusicFileName = "bhop.mp3",
		KeyframeAsset = "https://raw.githubusercontent.com/Jskfhggjxu/Regretdances/refs/heads/main/Dances/bhop.txt",
		MusicAsset = "https://raw.githubusercontent.com/Jskfhggjxu/Regretdances/refs/heads/main/Musics/bhop.mp3",
		MusicOnce = false,
		LoopMusicFileName = "",
		LoopMusicAsset = "",
		SkipMusic = 0,
		EndMusic = nil,
		LoopStart = 0,
		AnimationSpeed = 1,
		Volume = 0.7,
		SourceFrames = 20,
		ParsedKeyframes = {},
		MaxTime = 0,
		SoundObj = nil,
		IsCrossfading = false,
	},
	{
		Name = "big shoe lol",
		Id = "bigshoelmfao",
		Rarity = "Legendary",
		KeyframeFileName = "big shoe lol.txt",
		MusicFileName = "big shoe lol.mp3",
		KeyframeAsset = "https://raw.githubusercontent.com/Jskfhggjxu/Regretdances/refs/heads/main/Dances/big%20shoe%20lol.txt",
		MusicAsset = "https://raw.githubusercontent.com/Jskfhggjxu/Regretdances/refs/heads/main/Musics/big%20shoe%20lol.mp3",
		MusicOnce = false,
		LoopMusicFileName = "",
		LoopMusicAsset = "",
		SkipMusic = 0,
		EndMusic = nil,
		LoopStart = 0,
		AnimationSpeed = 1,
		Volume = 0.7,
		SourceFrames = 75,
		ParsedKeyframes = {},
		MaxTime = 0,
		SoundObj = nil,
		IsCrossfading = false,
	},
	{
		Name = "boppin'",
		Id = "boppin",
		Rarity = "Legendary",
		KeyframeFileName = "boppin.txt",
		MusicFileName = "boppin.mp3",
		KeyframeAsset = "https://raw.githubusercontent.com/Jskfhggjxu/Regretdances/refs/heads/main/Dances/boppin.txt",
		MusicAsset = "https://raw.githubusercontent.com/Jskfhggjxu/Regretdances/refs/heads/main/Musics/boppin.mp3",
		MusicOnce = false,
		LoopMusicFileName = "",
		LoopMusicAsset = "",
		SkipMusic = 0,
		EndMusic = nil,
		LoopStart = 0,
		AnimationSpeed = 1,
		Volume = 0.7,
		SourceFrames = 529,
		ParsedKeyframes = {},
		MaxTime = 0,
		SoundObj = nil,
		IsCrossfading = false,
	},
	{
		Name = "Cafeteria",
		Id = "mlpidk",
		Rarity = "Legendary",
		KeyframeFileName = "Cafeteria.txt",
		MusicFileName = "Cafeteria.mp3",
		KeyframeAsset = "https://raw.githubusercontent.com/Jskfhggjxu/Regretdances/refs/heads/main/Dances/Cafeteria.txt",
		MusicAsset = "https://raw.githubusercontent.com/Jskfhggjxu/Regretdances/refs/heads/main/Musics/Cafeteria.mp3",
		MusicOnce = false,
		LoopMusicFileName = "",
		LoopMusicAsset = "",
		SkipMusic = 0,
		EndMusic = nil,
		LoopStart = 0,
		AnimationSpeed = 1,
		Volume = 0.7,
		SourceFrames = 514,
		ParsedKeyframes = {},
		MaxTime = 0,
		SoundObj = nil,
		IsCrossfading = false,
	},
	{
		Name = "Criss Cross Applesauce",
		Id = "crisscross",
		Rarity = "Legendary",
		KeyframeFileName = "Criss Cross Applesauce.txt",
		MusicFileName = "Criss Cross Applesauce.mp3",
		KeyframeAsset = "https://raw.githubusercontent.com/Jskfhggjxu/Regretdances/refs/heads/main/Dances/Criss%20Cross%20Applesauce.txt",
		MusicAsset = "",
		MusicOnce = false,
		LoopMusicFileName = "",
		LoopMusicAsset = "",
		SkipMusic = 0,
		EndMusic = nil,
		LoopStart = 4.3333,
		AnimationSpeed = 1,
		Volume = 0.7,
		SourceFrames = 280,
		ParsedKeyframes = {},
		MaxTime = 0,
		SoundObj = nil,
		IsCrossfading = false,
	},
	{
		Name = "Electro Shuffle",
		Id = "shuffle",
		Rarity = "Legendary",
		KeyframeFileName = "Electro Shuffle.txt",
		MusicFileName = "Electro Shuffle.mp3",
		KeyframeAsset = "https://raw.githubusercontent.com/Jskfhggjxu/Regretdances/refs/heads/main/Dances/Electro%20Shuffle.txt",
		MusicAsset = "https://raw.githubusercontent.com/Jskfhggjxu/Regretdances/refs/heads/main/Musics/Electro%20Shuffle.mp3",
		MusicOnce = false,
		LoopMusicFileName = "",
		LoopMusicAsset = "",
		SkipMusic = 0,
		EndMusic = nil,
		LoopStart = 0,
		AnimationSpeed = 1,
		Volume = 0.7,
		SourceFrames = 252,
		ParsedKeyframes = {},
		MaxTime = 0,
		SoundObj = nil,
		IsCrossfading = false,
	},
	{
		Name = "Floss",
		Id = "floss",
		Rarity = "Legendary",
		KeyframeFileName = "Floss.txt",
		MusicFileName = "Floss.mp3",
		KeyframeAsset = "https://raw.githubusercontent.com/Jskfhggjxu/Regretdances/refs/heads/main/Dances/Floss.txt",
		MusicAsset = "https://raw.githubusercontent.com/Jskfhggjxu/Regretdances/refs/heads/main/Musics/Floss.mp3",
		MusicOnce = false,
		LoopMusicFileName = "",
		LoopMusicAsset = "",
		SkipMusic = 0,
		EndMusic = nil,
		LoopStart = 0,
		AnimationSpeed = 1,
		Volume = 0.7,
		SourceFrames = 49,
		ParsedKeyframes = {},
		MaxTime = 0,
		SoundObj = nil,
		IsCrossfading = false,
	},
	{
		Name = "Gangnam Style",
		Id = "oppa1",
		Rarity = "Legendary",
		KeyframeFileName = "Gangnam Style.txt",
		MusicFileName = "Gangnam Style.mp3",
		KeyframeAsset = "https://raw.githubusercontent.com/Jskfhggjxu/Regretdances/refs/heads/main/Dances/Gangnam%20Style.txt",
		MusicAsset = "https://raw.githubusercontent.com/Jskfhggjxu/Regretdances/refs/heads/main/Musics/Gangnam%20Style.mp3",
		MusicOnce = false,
		LoopMusicFileName = "",
		LoopMusicAsset = "",
		SkipMusic = 0,
		EndMusic = nil,
		LoopStart = 0,
		AnimationSpeed = 1,
		Volume = 0.7,
		SourceFrames = 92,
		ParsedKeyframes = {},
		MaxTime = 0,
		SoundObj = nil,
		IsCrossfading = false,
	},
	{
		Name = "Grounded",
		Id = "grounded",
		Rarity = "Legendary",
		KeyframeFileName = "Grounded.txt",
		MusicFileName = "Grounded.mp3",
		KeyframeAsset = "https://raw.githubusercontent.com/Jskfhggjxu/Regretdances/refs/heads/main/Dances/Grounded.txt",
		MusicAsset = "https://raw.githubusercontent.com/Jskfhggjxu/Regretdances/refs/heads/main/Musics/Grounded.mp3",
		MusicOnce = false,
		LoopMusicFileName = "",
		LoopMusicAsset = "",
		SkipMusic = 0,
		EndMusic = nil,
		LoopStart = 0,
		AnimationSpeed = 1,
		Volume = 0.7,
		SourceFrames = 175,
		ParsedKeyframes = {},
		MaxTime = 0,
		SoundObj = nil,
		IsCrossfading = false,
	},
	{
		Name = "Hakari",
		Id = "hakari",
		Rarity = "Legendary",
		KeyframeFileName = "Hakari.txt",
		MusicFileName = "Hakari.mp3",
		KeyframeAsset = "https://raw.githubusercontent.com/Jskfhggjxu/Regretdances/refs/heads/main/Dances/Hakari.txt",
		MusicAsset = "https://raw.githubusercontent.com/Jskfhggjxu/Regretdances/refs/heads/main/Musics/Hakari.mp3",
		MusicOnce = false,
		LoopMusicFileName = "",
		LoopMusicAsset = "",
		SkipMusic = 0,
		EndMusic = nil,
		LoopStart = 0,
		AnimationSpeed = 1,
		Volume = 0.7,
		SourceFrames = 25,
		ParsedKeyframes = {},
		MaxTime = 0,
		SoundObj = nil,
		IsCrossfading = false,
	},
	{
		Name = "I Miss The Quiet",
		Id = "terriblefate",
		Rarity = "Legendary",
		KeyframeFileName = "I Miss The Quiet.txt",
		MusicFileName = "I Miss The Quiet.mp3",
		KeyframeAsset = "https://raw.githubusercontent.com/Jskfhggjxu/Regretdances/refs/heads/main/Dances/I%20Miss%20The%20Quiet.txt",
		MusicAsset = "https://raw.githubusercontent.com/Jskfhggjxu/Regretdances/refs/heads/main/Musics/I%20Miss%20The%20Quiet.mp3",
		MusicOnce = false,
		LoopMusicFileName = "",
		LoopMusicAsset = "",
		SkipMusic = 0,
		EndMusic = nil,
		LoopStart = 0,
		AnimationSpeed = 1,
		Volume = 0.7,
		SourceFrames = 58,
		ParsedKeyframes = {},
		MaxTime = 0,
		SoundObj = nil,
		IsCrossfading = false,
	},
	{
		Name = "Il Yu Da Na",
		Id = "ilyudana",
		Rarity = "Legendary",
		KeyframeFileName = "Il Yu Da Na.txt",
		MusicFileName = "Il Yu Da Na.mp3",
		KeyframeAsset = "https://raw.githubusercontent.com/Jskfhggjxu/Regretdances/refs/heads/main/Dances/Il%20Yu%20Da%20Na.txt",
		MusicAsset = "https://raw.githubusercontent.com/Jskfhggjxu/Regretdances/refs/heads/main/Musics/Il%20Yu%20Da%20Na.mp3",
		MusicOnce = false,
		LoopMusicFileName = "",
		LoopMusicAsset = "",
		SkipMusic = 0,
		EndMusic = nil,
		LoopStart = 0,
		AnimationSpeed = 1,
		Volume = 0.7,
		SourceFrames = 202,
		ParsedKeyframes = {},
		MaxTime = 0,
		SoundObj = nil,
		IsCrossfading = false,
	},
	{
		Name = "JUGGLE",
		Id = "juggle",
		Rarity = "Legendary",
		KeyframeFileName = "JUGGLE.txt",
		MusicFileName = "JUGGLE.mp3",
		KeyframeAsset = "https://raw.githubusercontent.com/Jskfhggjxu/Regretdances/refs/heads/main/Dances/JUGGLE.txt",
		MusicAsset = "",
		MusicOnce = false,
		LoopMusicFileName = "",
		LoopMusicAsset = "",
		SkipMusic = 0,
		EndMusic = nil,
		LoopStart = 0.2667,
		AnimationSpeed = 1,
		Volume = 0.7,
		SourceFrames = 17,
		ParsedKeyframes = {},
		MaxTime = 0,
		SoundObj = nil,
		IsCrossfading = false,
	},
	{
		Name = "Lincolnshire",
		Id = "lincolnshire",
		Rarity = "Legendary",
		KeyframeFileName = "Lincolnshire.txt",
		MusicFileName = "Lincolnshire.mp3",
		KeyframeAsset = "https://raw.githubusercontent.com/Jskfhggjxu/Regretdances/refs/heads/main/Dances/Lincolnshire.txt",
		MusicAsset = "https://raw.githubusercontent.com/Jskfhggjxu/Regretdances/refs/heads/main/Musics/Lincolnshire.mp3",
		MusicOnce = false,
		LoopMusicFileName = "",
		LoopMusicAsset = "",
		SkipMusic = 0,
		EndMusic = nil,
		LoopStart = 0,
		AnimationSpeed = 1,
		Volume = 0.7,
		SourceFrames = 61,
		ParsedKeyframes = {},
		MaxTime = 0,
		SoundObj = nil,
		IsCrossfading = false,
	},
	{
		Name = "Looping The P",
		Id = "andiwouldlike",
		Rarity = "Legendary",
		KeyframeFileName = "Looping The P.txt",
		MusicFileName = "Looping The P.mp3",
		KeyframeAsset = "https://raw.githubusercontent.com/Jskfhggjxu/Regretdances/refs/heads/main/Dances/Looping%20The%20P.txt",
		MusicAsset = "https://raw.githubusercontent.com/Jskfhggjxu/Regretdances/refs/heads/main/Musics/Looping%20The%20P.mp3",
		MusicOnce = false,
		LoopMusicFileName = "",
		LoopMusicAsset = "",
		SkipMusic = 0,
		EndMusic = nil,
		LoopStart = 0,
		AnimationSpeed = 1,
		Volume = 0.7,
		SourceFrames = 368,
		ParsedKeyframes = {},
		MaxTime = 0,
		SoundObj = nil,
		IsCrossfading = false,
	},
	{
		Name = "Love Scenario",
		Id = "scenario",
		Rarity = "Legendary",
		KeyframeFileName = "Love Scenario.txt",
		MusicFileName = "Love Scenario.mp3",
		KeyframeAsset = "https://raw.githubusercontent.com/Jskfhggjxu/Regretdances/refs/heads/main/Dances/Love%20Scenario.txt",
		MusicAsset = "https://raw.githubusercontent.com/Jskfhggjxu/Regretdances/refs/heads/main/Musics/Love%20Scenario.mp3",
		MusicOnce = false,
		LoopMusicFileName = "",
		LoopMusicAsset = "",
		SkipMusic = 0,
		EndMusic = nil,
		LoopStart = 0,
		AnimationSpeed = 1,
		Volume = 0.7,
		SourceFrames = 244,
		ParsedKeyframes = {},
		MaxTime = 0,
		SoundObj = nil,
		IsCrossfading = false,
	},
	{
		Name = "Melbourne Shuffle",
		Id = "melbourne",
		Rarity = "Legendary",
		KeyframeFileName = "Melbourne Shuffle.txt",
		MusicFileName = "Melbourne Shuffle.mp3",
		KeyframeAsset = "https://raw.githubusercontent.com/Jskfhggjxu/Regretdances/refs/heads/main/Dances/Melbourne%20Shuffle.txt",
		MusicAsset = "https://raw.githubusercontent.com/Jskfhggjxu/Regretdances/refs/heads/main/Musics/Melbourne%20Shuffle.mp3",
		MusicOnce = false,
		LoopMusicFileName = "",
		LoopMusicAsset = "",
		SkipMusic = 0,
		EndMusic = nil,
		LoopStart = 0,
		AnimationSpeed = 1,
		Volume = 0.7,
		SourceFrames = 154,
		ParsedKeyframes = {},
		MaxTime = 0,
		SoundObj = nil,
		IsCrossfading = false,
	},
	{
		Name = "Metroman",
		Id = "metroman",
		Rarity = "Legendary",
		KeyframeFileName = "Metroman.txt",
		MusicFileName = "Metroman.mp3",
		KeyframeAsset = "https://raw.githubusercontent.com/Jskfhggjxu/Regretdances/refs/heads/main/Dances/Metroman.txt",
		MusicAsset = "https://raw.githubusercontent.com/Jskfhggjxu/Regretdances/refs/heads/main/Musics/Metroman.mp3",
		MusicOnce = false,
		LoopMusicFileName = "",
		LoopMusicAsset = "",
		SkipMusic = 0,
		EndMusic = nil,
		LoopStart = 4.9,
		AnimationSpeed = 1,
		Volume = 0.7,
		SourceFrames = 295,
		ParsedKeyframes = {},
		MaxTime = 0,
		SoundObj = nil,
		IsCrossfading = false,
	},
	{
		Name = "Monster",
		Id = "monster",
		Rarity = "Legendary",
		KeyframeFileName = "Monster.txt",
		MusicFileName = "Monster.mp3",
		KeyframeAsset = "https://raw.githubusercontent.com/Jskfhggjxu/Regretdances/refs/heads/main/Dances/Monster.txt",
		MusicAsset = "https://raw.githubusercontent.com/Jskfhggjxu/Regretdances/refs/heads/main/Musics/Monster.mp3",
		MusicOnce = false,
		LoopMusicFileName = "",
		LoopMusicAsset = "",
		SkipMusic = 0,
		EndMusic = nil,
		LoopStart = 0,
		AnimationSpeed = 1,
		Volume = 0.7,
		SourceFrames = 44,
		ParsedKeyframes = {},
		MaxTime = 0,
		SoundObj = nil,
		IsCrossfading = false,
	},
	{
		Name = "ORCHESTRATË",
		Id = "ORCHESTRATE",
		Rarity = "Legendary",
		KeyframeFileName = "ORCHESTRAT.txt",
		MusicFileName = "ORCHESTRAT.mp3",
		KeyframeAsset = "https://raw.githubusercontent.com/Jskfhggjxu/Regretdances/refs/heads/main/Dances/ORCHESTRAT.txt",
		MusicAsset = "https://raw.githubusercontent.com/Jskfhggjxu/Regretdances/refs/heads/main/Musics/ORCHESTRAT.mp3",
		MusicOnce = false,
		LoopMusicFileName = "",
		LoopMusicAsset = "",
		SkipMusic = 0,
		EndMusic = nil,
		LoopStart = 0,
		AnimationSpeed = 1,
		Volume = 0.7,
		SourceFrames = 197,
		ParsedKeyframes = {},
		MaxTime = 0,
		SoundObj = nil,
		IsCrossfading = false,
	},
	{
		Name = "Piano BBQ",
		Id = "bbqpiano",
		Rarity = "Legendary",
		KeyframeFileName = "Piano BBQ.txt",
		MusicFileName = "Piano BBQ.mp3",
		KeyframeAsset = "https://raw.githubusercontent.com/Jskfhggjxu/Regretdances/refs/heads/main/Dances/Piano%20BBQ.txt",
		MusicAsset = "",
		MusicOnce = false,
		LoopMusicFileName = "",
		LoopMusicAsset = "",
		SkipMusic = 0,
		EndMusic = nil,
		LoopStart = 0,
		AnimationSpeed = 1,
		Volume = 0.7,
		SourceFrames = 364,
		ParsedKeyframes = {},
		MaxTime = 0,
		SoundObj = nil,
		IsCrossfading = false,
	},
	{
		Name = "Pickle Transformation",
		Id = "picklerick",
		Rarity = "Legendary",
		KeyframeFileName = "Pickle Transformation.txt",
		MusicFileName = "Pickle Transformation.mp3",
		KeyframeAsset = "https://raw.githubusercontent.com/Jskfhggjxu/Regretdances/refs/heads/main/Dances/Pickle%20Transformation.txt",
		MusicAsset = "https://raw.githubusercontent.com/Jskfhggjxu/Regretdances/refs/heads/main/Musics/Pickle%20Transformation.mp3",
		MusicOnce = false,
		LoopMusicFileName = "",
		LoopMusicAsset = "",
		SkipMusic = 0,
		EndMusic = nil,
		LoopStart = 0,
		AnimationSpeed = 1,
		Volume = 0.7,
		SourceFrames = 192,
		ParsedKeyframes = {},
		MaxTime = 0,
		SoundObj = nil,
		IsCrossfading = false,
	},
	{
		Name = "PONPONポン",
		Id = "ponpon",
		Rarity = "Legendary",
		KeyframeFileName = "PONPON.txt",
		MusicFileName = "PONPON.mp3",
		KeyframeAsset = "https://raw.githubusercontent.com/Jskfhggjxu/Regretdances/refs/heads/main/Dances/PONPON.txt",
		MusicAsset = "https://raw.githubusercontent.com/Jskfhggjxu/Regretdances/refs/heads/main/Musics/PONPON.mp3",
		MusicOnce = false,
		LoopMusicFileName = "",
		LoopMusicAsset = "",
		SkipMusic = 0,
		EndMusic = nil,
		LoopStart = 0,
		AnimationSpeed = 1,
		Volume = 0.7,
		SourceFrames = 226,
		ParsedKeyframes = {},
		MaxTime = 0,
		SoundObj = nil,
		IsCrossfading = false,
	},
	{
		Name = "Prideful",
		Id = "prideflag",
		Rarity = "Legendary",
		KeyframeFileName = "Prideful.txt",
		MusicFileName = "Prideful.mp3",
		KeyframeAsset = "https://raw.githubusercontent.com/Jskfhggjxu/Regretdances/refs/heads/main/Dances/Prideful.txt",
		MusicAsset = "",
		MusicOnce = false,
		LoopMusicFileName = "",
		LoopMusicAsset = "",
		SkipMusic = 0,
		EndMusic = nil,
		LoopStart = 0,
		AnimationSpeed = 1,
		Volume = 0.7,
		SourceFrames = 37,
		ParsedKeyframes = {},
		MaxTime = 0,
		SoundObj = nil,
		IsCrossfading = false,
	},
	{
		Name = "Reaper's Showtime",
		Id = "reapersshowtime",
		Rarity = "Legendary",
		KeyframeFileName = "Reapers Showtime.txt",
		MusicFileName = "Reapers Showtime.mp3",
		KeyframeAsset = "https://raw.githubusercontent.com/Jskfhggjxu/Regretdances/refs/heads/main/Dances/Reapers%20Showtime.txt",
		MusicAsset = "https://raw.githubusercontent.com/Jskfhggjxu/Regretdances/refs/heads/main/Musics/Reapers%20Showtime.mp3",
		MusicOnce = false,
		LoopMusicFileName = "",
		LoopMusicAsset = "",
		SkipMusic = 0,
		EndMusic = nil,
		LoopStart = 0,
		AnimationSpeed = 1,
		Volume = 0.7,
		SourceFrames = 274,
		ParsedKeyframes = {},
		MaxTime = 0,
		SoundObj = nil,
		IsCrossfading = false,
	},
	{
		Name = "Saiyan Walk",
		Id = "saiyanwalk",
		Rarity = "Legendary",
		KeyframeFileName = "Saiyan Walk.txt",
		MusicFileName = "Saiyan Walk.mp3",
		KeyframeAsset = "https://raw.githubusercontent.com/Jskfhggjxu/Regretdances/refs/heads/main/Dances/Saiyan%20Walk.txt",
		MusicAsset = "https://raw.githubusercontent.com/Jskfhggjxu/Regretdances/refs/heads/main/Musics/Saiyan%20Walk.mp3",
		MusicOnce = false,
		LoopMusicFileName = "",
		LoopMusicAsset = "",
		SkipMusic = 0,
		EndMusic = nil,
		LoopStart = 0,
		AnimationSpeed = 1,
		Volume = 0.7,
		SourceFrames = 30,
		ParsedKeyframes = {},
		MaxTime = 0,
		SoundObj = nil,
		IsCrossfading = false,
	},
	{
		Name = "Shell Surf",
		Id = "shellsurf",
		Rarity = "Legendary",
		KeyframeFileName = "Shell Surf.txt",
		MusicFileName = "Shell Surf.mp3",
		KeyframeAsset = "https://raw.githubusercontent.com/Jskfhggjxu/Regretdances/refs/heads/main/Dances/Shell%20Surf.txt",
		MusicAsset = "https://raw.githubusercontent.com/Jskfhggjxu/Regretdances/refs/heads/main/Musics/Shell%20Surf.mp3",
		MusicOnce = false,
		LoopMusicFileName = "",
		LoopMusicAsset = "",
		SkipMusic = 0,
		EndMusic = nil,
		LoopStart = 0,
		AnimationSpeed = 1,
		Volume = 0.7,
		SourceFrames = 99,
		ParsedKeyframes = {},
		MaxTime = 0,
		SoundObj = nil,
		IsCrossfading = false,
	},
	{
		Name = "Sixty Seventh",
		Id = "sixseven",
		Rarity = "Legendary",
		KeyframeFileName = "Sixty Seventh.txt",
		MusicFileName = "Sixty Seventh.mp3",
		KeyframeAsset = "https://raw.githubusercontent.com/Jskfhggjxu/Regretdances/refs/heads/main/Dances/Sixty%20Seventh.txt",
		MusicAsset = "",
		MusicOnce = false,
		LoopMusicFileName = "",
		LoopMusicAsset = "",
		SkipMusic = 0,
		EndMusic = nil,
		LoopStart = 0,
		AnimationSpeed = 1,
		Volume = 0.7,
		SourceFrames = 9,
		ParsedKeyframes = {},
		MaxTime = 0,
		SoundObj = nil,
		IsCrossfading = false,
	},
	{
		Name = "Sizzlin'",
		Id = "sizzling",
		Rarity = "Legendary",
		KeyframeFileName = "Sizzlin.txt",
		MusicFileName = "Sizzlin.mp3",
		KeyframeAsset = "https://raw.githubusercontent.com/Jskfhggjxu/Regretdances/refs/heads/main/Dances/Sizzlin.txt",
		MusicAsset = "",
		MusicOnce = false,
		LoopMusicFileName = "",
		LoopMusicAsset = "",
		SkipMusic = 0,
		EndMusic = nil,
		LoopStart = 0,
		AnimationSpeed = 1,
		Volume = 0.7,
		SourceFrames = 417,
		ParsedKeyframes = {},
		MaxTime = 0,
		SoundObj = nil,
		IsCrossfading = false,
	},
	{
		Name = "Smile",
		Id = "smile",
		Rarity = "Legendary",
		KeyframeFileName = "Smile.txt",
		MusicFileName = "Smile.mp3",
		KeyframeAsset = "https://raw.githubusercontent.com/Jskfhggjxu/Regretdances/refs/heads/main/Dances/Smile.txt",
		MusicAsset = "https://raw.githubusercontent.com/Jskfhggjxu/Regretdances/refs/heads/main/Musics/Smile.mp3",
		MusicOnce = false,
		LoopMusicFileName = "",
		LoopMusicAsset = "",
		SkipMusic = 0,
		EndMusic = nil,
		LoopStart = 0,
		AnimationSpeed = 1,
		Volume = 0.7,
		SourceFrames = 302,
		ParsedKeyframes = {},
		MaxTime = 0,
		SoundObj = nil,
		IsCrossfading = false,
	},
	{
		Name = "Star Power",
		Id = "star",
		Rarity = "Legendary",
		KeyframeFileName = "Star Power.txt",
		MusicFileName = "Star Power.mp3",
		KeyframeAsset = "https://raw.githubusercontent.com/Jskfhggjxu/Regretdances/refs/heads/main/Dances/Star%20Power.txt",
		MusicAsset = "https://raw.githubusercontent.com/Jskfhggjxu/Regretdances/refs/heads/main/Musics/Star%20Power.mp3",
		MusicOnce = false,
		LoopMusicFileName = "",
		LoopMusicAsset = "",
		SkipMusic = 0,
		EndMusic = nil,
		LoopStart = 0,
		AnimationSpeed = 1,
		Volume = 0.7,
		SourceFrames = 240,
		ParsedKeyframes = {},
		MaxTime = 0,
		SoundObj = nil,
		IsCrossfading = false,
	},
	{
		Name = "Stuck",
		Id = "stuck",
		Rarity = "Legendary",
		KeyframeFileName = "Stuck.txt",
		MusicFileName = "Stuck.mp3",
		KeyframeAsset = "https://raw.githubusercontent.com/Jskfhggjxu/Regretdances/refs/heads/main/Dances/Stuck.txt",
		MusicAsset = "https://raw.githubusercontent.com/Jskfhggjxu/Regretdances/refs/heads/main/Musics/Stuck.mp3",
		MusicOnce = false,
		LoopMusicFileName = "",
		LoopMusicAsset = "",
		SkipMusic = 0,
		EndMusic = nil,
		LoopStart = 0,
		AnimationSpeed = 1,
		Volume = 0.7,
		SourceFrames = 344,
		ParsedKeyframes = {},
		MaxTime = 0,
		SoundObj = nil,
		IsCrossfading = false,
	},
	{
		Name = "Sturdiest",
		Id = "sturdiest",
		Rarity = "Legendary",
		KeyframeFileName = "Sturdiest.txt",
		MusicFileName = "Sturdiest.mp3",
		KeyframeAsset = "https://raw.githubusercontent.com/Jskfhggjxu/Regretdances/refs/heads/main/Dances/Sturdiest.txt",
		MusicAsset = "",
		MusicOnce = false,
		LoopMusicFileName = "",
		LoopMusicAsset = "",
		SkipMusic = 0,
		EndMusic = nil,
		LoopStart = 0,
		AnimationSpeed = 1,
		Volume = 0.7,
		SourceFrames = 332,
		ParsedKeyframes = {},
		MaxTime = 0,
		SoundObj = nil,
		IsCrossfading = false,
	},
	{
		Name = "The Enticer",
		Id = "enticer",
		Rarity = "Legendary",
		KeyframeFileName = "The Enticer.txt",
		MusicFileName = "The Enticer.mp3",
		KeyframeAsset = "https://raw.githubusercontent.com/Jskfhggjxu/Regretdances/refs/heads/main/Dances/The%20Enticer.txt",
		MusicAsset = "",
		MusicOnce = false,
		LoopMusicFileName = "",
		LoopMusicAsset = "",
		SkipMusic = 0,
		EndMusic = nil,
		LoopStart = 6.1333,
		AnimationSpeed = 1,
		Volume = 0.7,
		SourceFrames = 305,
		ParsedKeyframes = {},
		MaxTime = 0,
		SoundObj = nil,
		IsCrossfading = false,
	},
	{
		Name = "The Sweeper",
		Id = "sweeper",
		Rarity = "Legendary",
		KeyframeFileName = "The Sweeper.txt",
		MusicFileName = "The Sweeper.mp3",
		KeyframeAsset = "https://raw.githubusercontent.com/Jskfhggjxu/Regretdances/refs/heads/main/Dances/The%20Sweeper.txt",
		MusicAsset = "",
		MusicOnce = false,
		LoopMusicFileName = "",
		LoopMusicAsset = "",
		SkipMusic = 0,
		EndMusic = nil,
		LoopStart = 2.2667,
		AnimationSpeed = 1,
		Volume = 0.7,
		SourceFrames = 218,
		ParsedKeyframes = {},
		MaxTime = 0,
		SoundObj = nil,
		IsCrossfading = false,
	},
	{
		Name = "THERE'S TWO OF THEM!!??",
		Id = "squidwardyell",
		Rarity = "Legendary",
		KeyframeFileName = "THERES TWO OF THEM.txt",
		MusicFileName = "THERES TWO OF THEM.mp3",
		KeyframeAsset = "https://raw.githubusercontent.com/Jskfhggjxu/Regretdances/refs/heads/main/Dances/THERES%20TWO%20OF%20THEM.txt",
		MusicAsset = "https://raw.githubusercontent.com/Jskfhggjxu/Regretdances/refs/heads/main/Musics/THERES%20TWO%20OF%20THEM.mp3",
		MusicOnce = false,
		LoopMusicFileName = "",
		LoopMusicAsset = "",
		SkipMusic = 0,
		EndMusic = nil,
		LoopStart = 0,
		AnimationSpeed = 1,
		Volume = 0.7,
		SourceFrames = 1626,
		ParsedKeyframes = {},
		MaxTime = 0,
		SoundObj = nil,
		IsCrossfading = false,
	},
	{
		Name = "THERE'S TWO OF THEM!!?? (2)",
		Id = "squidwardyell2",
		Rarity = "Legendary",
		KeyframeFileName = "THERES TWO OF THEM 2.txt",
		MusicFileName = "THERES TWO OF THEM 2.mp3",
		KeyframeAsset = "https://raw.githubusercontent.com/Jskfhggjxu/Regretdances/refs/heads/main/Dances/THERES%20TWO%20OF%20THEM%202.txt",
		MusicAsset = "https://raw.githubusercontent.com/Jskfhggjxu/Regretdances/refs/heads/main/Musics/THERES%20TWO%20OF%20THEM%202.mp3",
		MusicOnce = false,
		LoopMusicFileName = "",
		LoopMusicAsset = "",
		SkipMusic = 0,
		EndMusic = nil,
		LoopStart = 0,
		AnimationSpeed = 1,
		Volume = 0.7,
		SourceFrames = 1626,
		ParsedKeyframes = {},
		MaxTime = 0,
		SoundObj = nil,
		IsCrossfading = false,
	},
	{
		Name = "Timeless",
		Id = "timeless",
		Rarity = "Legendary",
		KeyframeFileName = "Timeless.txt",
		MusicFileName = "Timeless.mp3",
		KeyframeAsset = "https://raw.githubusercontent.com/Jskfhggjxu/Regretdances/refs/heads/main/Dances/Timeless.txt",
		MusicAsset = "https://raw.githubusercontent.com/Jskfhggjxu/Regretdances/refs/heads/main/Musics/Timeless.mp3",
		MusicOnce = false,
		LoopMusicFileName = "",
		LoopMusicAsset = "",
		SkipMusic = 0,
		EndMusic = nil,
		LoopStart = 0,
		AnimationSpeed = 1,
		Volume = 0.7,
		SourceFrames = 30,
		ParsedKeyframes = {},
		MaxTime = 0,
		SoundObj = nil,
		IsCrossfading = false,
	},
	{
		Name = "To The Rhythm",
		Id = "ToTheRhythm",
		Rarity = "Legendary",
		KeyframeFileName = "To The Rhythm.txt",
		MusicFileName = "To The Rhythm.mp3",
		KeyframeAsset = "https://raw.githubusercontent.com/Jskfhggjxu/Regretdances/refs/heads/main/Dances/To%20The%20Rhythm.txt",
		MusicAsset = "https://raw.githubusercontent.com/Jskfhggjxu/Regretdances/refs/heads/main/Musics/To%20The%20Rhythm.mp3",
		MusicOnce = false,
		LoopMusicFileName = "",
		LoopMusicAsset = "",
		SkipMusic = 0,
		EndMusic = nil,
		LoopStart = 0,
		AnimationSpeed = 1,
		Volume = 0.7,
		SourceFrames = 230,
		ParsedKeyframes = {},
		MaxTime = 0,
		SoundObj = nil,
		IsCrossfading = false,
	},
	{
		Name = "Today's Sponsors",
		Id = "tennadance",
		Rarity = "Legendary",
		KeyframeFileName = "Todays Sponsors.txt",
		MusicFileName = "Todays Sponsors.mp3",
		KeyframeAsset = "https://raw.githubusercontent.com/Jskfhggjxu/Regretdances/refs/heads/main/Dances/Todays%20Sponsors.txt",
		MusicAsset = "https://raw.githubusercontent.com/Jskfhggjxu/Regretdances/refs/heads/main/Musics/Todays%20Sponsors.mp3",
		MusicOnce = false,
		LoopMusicFileName = "",
		LoopMusicAsset = "",
		SkipMusic = 0,
		EndMusic = nil,
		LoopStart = 0,
		AnimationSpeed = 1,
		Volume = 0.7,
		SourceFrames = 270,
		ParsedKeyframes = {},
		MaxTime = 0,
		SoundObj = nil,
		IsCrossfading = false,
	},
	{
		Name = "Tranquility",
		Id = "tranquility",
		Rarity = "Legendary",
		KeyframeFileName = "Tranquility.txt",
		MusicFileName = "Tranquility.mp3",
		KeyframeAsset = "https://raw.githubusercontent.com/Jskfhggjxu/Regretdances/refs/heads/main/Dances/Tranquility.txt",
		MusicAsset = "https://raw.githubusercontent.com/Jskfhggjxu/Regretdances/refs/heads/main/Musics/Tranquility.mp3",
		MusicOnce = false,
		LoopMusicFileName = "",
		LoopMusicAsset = "",
		SkipMusic = 0,
		EndMusic = nil,
		LoopStart = 0,
		AnimationSpeed = 1,
		Volume = 0.7,
		SourceFrames = 35,
		ParsedKeyframes = {},
		MaxTime = 0,
		SoundObj = nil,
		IsCrossfading = false,
	},
	{
		Name = "You Don't Know Me",
		Id = "dontknowme",
		Rarity = "Legendary",
		KeyframeFileName = "You Dont Know Me.txt",
		MusicFileName = "You Dont Know Me.mp3",
		KeyframeAsset = "https://raw.githubusercontent.com/Jskfhggjxu/Regretdances/refs/heads/main/Dances/You%20Dont%20Know%20Me.txt",
		MusicAsset = "https://raw.githubusercontent.com/Jskfhggjxu/Regretdances/refs/heads/main/Musics/You%20Dont%20Know%20Me.mp3",
		MusicOnce = false,
		LoopMusicFileName = "",
		LoopMusicAsset = "",
		SkipMusic = 0,
		EndMusic = nil,
		LoopStart = 0,
		AnimationSpeed = 1,
		Volume = 0.7,
		SourceFrames = 220,
		ParsedKeyframes = {},
		MaxTime = 0,
		SoundObj = nil,
		IsCrossfading = false,
	},
	{
		Name = "Back on '74",
		Id = "backon",
		Rarity = "Rare",
		KeyframeFileName = "Back on 74.txt",
		MusicFileName = "Back on 74.mp3",
		KeyframeAsset = "https://raw.githubusercontent.com/Jskfhggjxu/Regretdances/refs/heads/main/Dances/Back%20on%2074.txt",
		MusicAsset = "https://raw.githubusercontent.com/Jskfhggjxu/Regretdances/refs/heads/main/Musics/Back%20on%2074.mp3",
		MusicOnce = false,
		LoopMusicFileName = "",
		LoopMusicAsset = "",
		SkipMusic = 0,
		EndMusic = nil,
		LoopStart = 0,
		AnimationSpeed = 1,
		Volume = 0.7,
		SourceFrames = 196,
		ParsedKeyframes = {},
		MaxTime = 0,
		SoundObj = nil,
		IsCrossfading = false,
	},
	{
		Name = "Bad Girls",
		Id = "badgirls",
		Rarity = "Rare",
		KeyframeFileName = "Bad Girls.txt",
		MusicFileName = "Bad Girls.mp3",
		KeyframeAsset = "https://raw.githubusercontent.com/Jskfhggjxu/Regretdances/refs/heads/main/Dances/Bad%20Girls.txt",
		MusicAsset = "https://raw.githubusercontent.com/Jskfhggjxu/Regretdances/refs/heads/main/Musics/Bad%20Girls.mp3",
		MusicOnce = false,
		LoopMusicFileName = "",
		LoopMusicAsset = "",
		SkipMusic = 0,
		EndMusic = nil,
		LoopStart = 0,
		AnimationSpeed = 1,
		Volume = 0.7,
		SourceFrames = 219,
		ParsedKeyframes = {},
		MaxTime = 0,
		SoundObj = nil,
		IsCrossfading = false,
	},
	{
		Name = "Bill",
		Id = "bill",
		Rarity = "Rare",
		KeyframeFileName = "Bill.txt",
		MusicFileName = "Bill.mp3",
		KeyframeAsset = "https://raw.githubusercontent.com/Jskfhggjxu/Regretdances/refs/heads/main/Dances/Bill.txt",
		MusicAsset = "https://raw.githubusercontent.com/Jskfhggjxu/Regretdances/refs/heads/main/Musics/Bill.mp3",
		MusicOnce = false,
		LoopMusicFileName = "",
		LoopMusicAsset = "",
		SkipMusic = 0,
		EndMusic = nil,
		LoopStart = 0,
		AnimationSpeed = 1,
		Volume = 0.7,
		SourceFrames = 363,
		ParsedKeyframes = {},
		MaxTime = 0,
		SoundObj = nil,
		IsCrossfading = false,
	},
	{
		Name = "Catling Gun",
		Id = "catlinggun",
		Rarity = "Rare",
		KeyframeFileName = "Catling Gun.txt",
		MusicFileName = "Catling Gun.mp3",
		KeyframeAsset = "https://raw.githubusercontent.com/Jskfhggjxu/Regretdances/refs/heads/main/Dances/Catling%20Gun.txt",
		MusicAsset = "",
		MusicOnce = false,
		LoopMusicFileName = "",
		LoopMusicAsset = "",
		SkipMusic = 0,
		EndMusic = nil,
		LoopStart = 0,
		AnimationSpeed = 1,
		Volume = 0.7,
		SourceFrames = 178,
		ParsedKeyframes = {},
		MaxTime = 0,
		SoundObj = nil,
		IsCrossfading = false,
	},
	{
		Name = "Chronoshift",
		Id = "chronoshift",
		Rarity = "Rare",
		KeyframeFileName = "Chronoshift.txt",
		MusicFileName = "Chronoshift.mp3",
		KeyframeAsset = "https://raw.githubusercontent.com/Jskfhggjxu/Regretdances/refs/heads/main/Dances/Chronoshift.txt",
		MusicAsset = "https://raw.githubusercontent.com/Jskfhggjxu/Regretdances/refs/heads/main/Musics/Chronoshift.mp3",
		MusicOnce = false,
		LoopMusicFileName = "",
		LoopMusicAsset = "",
		SkipMusic = 0,
		EndMusic = nil,
		LoopStart = 0,
		AnimationSpeed = 1,
		Volume = 0.7,
		SourceFrames = 321,
		ParsedKeyframes = {},
		MaxTime = 0,
		SoundObj = nil,
		IsCrossfading = false,
	},
	{
		Name = "Crabby",
		Id = "crabby",
		Rarity = "Rare",
		KeyframeFileName = "Crabby.txt",
		MusicFileName = "Crabby.mp3",
		KeyframeAsset = "https://raw.githubusercontent.com/Jskfhggjxu/Regretdances/refs/heads/main/Dances/Crabby.txt",
		MusicAsset = "https://raw.githubusercontent.com/Jskfhggjxu/Regretdances/refs/heads/main/Musics/Crabby.mp3",
		MusicOnce = false,
		LoopMusicFileName = "",
		LoopMusicAsset = "",
		SkipMusic = 0,
		EndMusic = nil,
		LoopStart = 0,
		AnimationSpeed = 1,
		Volume = 0.7,
		SourceFrames = 230,
		ParsedKeyframes = {},
		MaxTime = 0,
		SoundObj = nil,
		IsCrossfading = false,
	},
	{
		Name = "Dynamic Shuffle",
		Id = "dynamic",
		Rarity = "Rare",
		KeyframeFileName = "Dynamic Shuffle.txt",
		MusicFileName = "Dynamic Shuffle.mp3",
		KeyframeAsset = "https://raw.githubusercontent.com/Jskfhggjxu/Regretdances/refs/heads/main/Dances/Dynamic%20Shuffle.txt",
		MusicAsset = "https://raw.githubusercontent.com/Jskfhggjxu/Regretdances/refs/heads/main/Musics/Dynamic%20Shuffle.mp3",
		MusicOnce = false,
		LoopMusicFileName = "",
		LoopMusicAsset = "",
		SkipMusic = 0,
		EndMusic = nil,
		LoopStart = 0,
		AnimationSpeed = 1,
		Volume = 0.7,
		SourceFrames = 225,
		ParsedKeyframes = {},
		MaxTime = 0,
		SoundObj = nil,
		IsCrossfading = false,
	},
	{
		Name = "Electro Swing",
		Id = "swing",
		Rarity = "Rare",
		KeyframeFileName = "Electro Swing.txt",
		MusicFileName = "Electro Swing.mp3",
		KeyframeAsset = "https://raw.githubusercontent.com/Jskfhggjxu/Regretdances/refs/heads/main/Dances/Electro%20Swing.txt",
		MusicAsset = "https://raw.githubusercontent.com/Jskfhggjxu/Regretdances/refs/heads/main/Musics/Electro%20Swing.mp3",
		MusicOnce = false,
		LoopMusicFileName = "",
		LoopMusicAsset = "",
		SkipMusic = 0,
		EndMusic = nil,
		LoopStart = 0,
		AnimationSpeed = 1,
		Volume = 0.7,
		SourceFrames = 236,
		ParsedKeyframes = {},
		MaxTime = 0,
		SoundObj = nil,
		IsCrossfading = false,
	},
	{
		Name = "Freestylin'",
		Id = "freestyle",
		Rarity = "Rare",
		KeyframeFileName = "Freestylin.txt",
		MusicFileName = "Freestylin.mp3",
		KeyframeAsset = "https://raw.githubusercontent.com/Jskfhggjxu/Regretdances/refs/heads/main/Dances/Freestylin.txt",
		MusicAsset = "https://raw.githubusercontent.com/Jskfhggjxu/Regretdances/refs/heads/main/Musics/Freestylin.mp3",
		MusicOnce = false,
		LoopMusicFileName = "",
		LoopMusicAsset = "",
		SkipMusic = 0,
		EndMusic = nil,
		LoopStart = 0,
		AnimationSpeed = 1,
		Volume = 0.7,
		SourceFrames = 187,
		ParsedKeyframes = {},
		MaxTime = 0,
		SoundObj = nil,
		IsCrossfading = false,
	},
	{
		Name = "Good Enough",
		Id = "goodenough",
		Rarity = "Rare",
		KeyframeFileName = "Good Enough.txt",
		MusicFileName = "Good Enough.mp3",
		KeyframeAsset = "https://raw.githubusercontent.com/Jskfhggjxu/Regretdances/refs/heads/main/Dances/Good%20Enough.txt",
		MusicAsset = "https://raw.githubusercontent.com/Jskfhggjxu/Regretdances/refs/heads/main/Musics/Good%20Enough.mp3",
		MusicOnce = false,
		LoopMusicFileName = "",
		LoopMusicAsset = "",
		SkipMusic = 0,
		EndMusic = nil,
		LoopStart = 0,
		AnimationSpeed = 1,
		Volume = 0.7,
		SourceFrames = 214,
		ParsedKeyframes = {},
		MaxTime = 0,
		SoundObj = nil,
		IsCrossfading = false,
	},
	{
		Name = "Like It's Hot",
		Id = "likeitshot",
		Rarity = "Rare",
		KeyframeFileName = "Like Its Hot.txt",
		MusicFileName = "Like Its Hot.mp3",
		KeyframeAsset = "https://raw.githubusercontent.com/Jskfhggjxu/Regretdances/refs/heads/main/Dances/Like%20Its%20Hot.txt",
		MusicAsset = "https://raw.githubusercontent.com/Jskfhggjxu/Regretdances/refs/heads/main/Musics/Like%20Its%20Hot.mp3",
		MusicOnce = false,
		LoopMusicFileName = "",
		LoopMusicAsset = "",
		SkipMusic = 0,
		EndMusic = nil,
		LoopStart = 0,
		AnimationSpeed = 1,
		Volume = 0.7,
		SourceFrames = 78,
		ParsedKeyframes = {},
		MaxTime = 0,
		SoundObj = nil,
		IsCrossfading = false,
	},
	{
		Name = "Lock It In",
		Id = "lockitin",
		Rarity = "Rare",
		KeyframeFileName = "Lock It In.txt",
		MusicFileName = "Lock It In.mp3",
		KeyframeAsset = "https://raw.githubusercontent.com/Jskfhggjxu/Regretdances/refs/heads/main/Dances/Lock%20It%20In.txt",
		MusicAsset = "https://raw.githubusercontent.com/Jskfhggjxu/Regretdances/refs/heads/main/Musics/Lock%20It%20In.mp3",
		MusicOnce = false,
		LoopMusicFileName = "",
		LoopMusicAsset = "",
		SkipMusic = 0,
		EndMusic = nil,
		LoopStart = 0,
		AnimationSpeed = 1,
		Volume = 0.7,
		SourceFrames = 61,
		ParsedKeyframes = {},
		MaxTime = 0,
		SoundObj = nil,
		IsCrossfading = false,
	},
	{
		Name = "Looping The Rooms",
		Id = "loopingrooms",
		Rarity = "Rare",
		KeyframeFileName = "Looping The Rooms.txt",
		MusicFileName = "Looping The Rooms.mp3",
		KeyframeAsset = "https://raw.githubusercontent.com/Jskfhggjxu/Regretdances/refs/heads/main/Dances/Looping%20The%20Rooms.txt",
		MusicAsset = "https://raw.githubusercontent.com/Jskfhggjxu/Regretdances/refs/heads/main/Musics/Looping%20The%20Rooms.mp3",
		MusicOnce = false,
		LoopMusicFileName = "",
		LoopMusicAsset = "",
		SkipMusic = 0,
		EndMusic = nil,
		LoopStart = 0,
		AnimationSpeed = 1,
		Volume = 0.7,
		SourceFrames = 710,
		ParsedKeyframes = {},
		MaxTime = 0,
		SoundObj = nil,
		IsCrossfading = false,
	},
	{
		Name = "Love Hate",
		Id = "lovehate",
		Rarity = "Rare",
		KeyframeFileName = "Love Hate.txt",
		MusicFileName = "Love Hate.mp3",
		KeyframeAsset = "https://raw.githubusercontent.com/Jskfhggjxu/Regretdances/refs/heads/main/Dances/Love%20Hate.txt",
		MusicAsset = "https://raw.githubusercontent.com/Jskfhggjxu/Regretdances/refs/heads/main/Musics/Love%20Hate.mp3",
		MusicOnce = false,
		LoopMusicFileName = "",
		LoopMusicAsset = "",
		SkipMusic = 0,
		EndMusic = nil,
		LoopStart = 0,
		AnimationSpeed = 1,
		Volume = 0.7,
		SourceFrames = 89,
		ParsedKeyframes = {},
		MaxTime = 0,
		SoundObj = nil,
		IsCrossfading = false,
	},
	{
		Name = "NPC",
		Id = "npc",
		Rarity = "Rare",
		KeyframeFileName = "NPC.txt",
		MusicFileName = "NPC.mp3",
		KeyframeAsset = "https://raw.githubusercontent.com/Jskfhggjxu/Regretdances/refs/heads/main/Dances/NPC.txt",
		MusicAsset = "https://raw.githubusercontent.com/Jskfhggjxu/Regretdances/refs/heads/main/Musics/NPC.mp3",
		MusicOnce = false,
		LoopMusicFileName = "",
		LoopMusicAsset = "",
		SkipMusic = 0,
		EndMusic = nil,
		LoopStart = 0,
		AnimationSpeed = 1,
		Volume = 0.7,
		SourceFrames = 31,
		ParsedKeyframes = {},
		MaxTime = 0,
		SoundObj = nil,
		IsCrossfading = false,
	},
	{
		Name = "Oblivion",
		Id = "oblivion",
		Rarity = "Rare",
		KeyframeFileName = "Oblivion.txt",
		MusicFileName = "Oblivion.mp3",
		KeyframeAsset = "https://raw.githubusercontent.com/Jskfhggjxu/Regretdances/refs/heads/main/Dances/Oblivion.txt",
		MusicAsset = "",
		MusicOnce = false,
		LoopMusicFileName = "",
		LoopMusicAsset = "",
		SkipMusic = 0,
		EndMusic = nil,
		LoopStart = 0,
		AnimationSpeed = 1,
		Volume = 0.7,
		SourceFrames = 184,
		ParsedKeyframes = {},
		MaxTime = 0,
		SoundObj = nil,
		IsCrossfading = false,
	},
	{
		Name = "Oldschool",
		Id = "oldschool",
		Rarity = "Rare",
		KeyframeFileName = "Oldschool.txt",
		MusicFileName = "Oldschool.mp3",
		KeyframeAsset = "https://raw.githubusercontent.com/Jskfhggjxu/Regretdances/refs/heads/main/Dances/Oldschool.txt",
		MusicAsset = "",
		MusicOnce = false,
		LoopMusicFileName = "",
		LoopMusicAsset = "",
		SkipMusic = 0,
		EndMusic = nil,
		LoopStart = 0,
		AnimationSpeed = 1,
		Volume = 0.7,
		SourceFrames = 115,
		ParsedKeyframes = {},
		MaxTime = 0,
		SoundObj = nil,
		IsCrossfading = false,
	},
	{
		Name = "Orange Justice",
		Id = "orangejustice",
		Rarity = "Rare",
		KeyframeFileName = "Orange Justice.txt",
		MusicFileName = "Orange Justice.mp3",
		KeyframeAsset = "https://raw.githubusercontent.com/Jskfhggjxu/Regretdances/refs/heads/main/Dances/Orange%20Justice.txt",
		MusicAsset = "https://raw.githubusercontent.com/Jskfhggjxu/Regretdances/refs/heads/main/Musics/Orange%20Justice.mp3",
		MusicOnce = false,
		LoopMusicFileName = "",
		LoopMusicAsset = "",
		SkipMusic = 0,
		EndMusic = nil,
		LoopStart = 0,
		AnimationSpeed = 1,
		Volume = 0.7,
		SourceFrames = 194,
		ParsedKeyframes = {},
		MaxTime = 0,
		SoundObj = nil,
		IsCrossfading = false,
	},
	{
		Name = "Plumber Canyon",
		Id = "mariocanyon",
		Rarity = "Rare",
		KeyframeFileName = "Plumber Canyon.txt",
		MusicFileName = "Plumber Canyon.mp3",
		KeyframeAsset = "https://raw.githubusercontent.com/Jskfhggjxu/Regretdances/refs/heads/main/Dances/Plumber%20Canyon.txt",
		MusicAsset = "https://raw.githubusercontent.com/Jskfhggjxu/Regretdances/refs/heads/main/Musics/Plumber%20Canyon.mp3",
		MusicOnce = false,
		LoopMusicFileName = "",
		LoopMusicAsset = "",
		SkipMusic = 0,
		EndMusic = nil,
		LoopStart = 0,
		AnimationSpeed = 1,
		Volume = 0.7,
		SourceFrames = 361,
		ParsedKeyframes = {},
		MaxTime = 0,
		SoundObj = nil,
		IsCrossfading = false,
	},
	{
		Name = "Pretend",
		Id = "pretend",
		Rarity = "Rare",
		KeyframeFileName = "Pretend.txt",
		MusicFileName = "Pretend.mp3",
		KeyframeAsset = "https://raw.githubusercontent.com/Jskfhggjxu/Regretdances/refs/heads/main/Dances/Pretend.txt",
		MusicAsset = "https://raw.githubusercontent.com/Jskfhggjxu/Regretdances/refs/heads/main/Musics/Pretend.mp3",
		MusicOnce = false,
		LoopMusicFileName = "",
		LoopMusicAsset = "",
		SkipMusic = 0,
		EndMusic = nil,
		LoopStart = 0,
		AnimationSpeed = 1,
		Volume = 0.7,
		SourceFrames = 438,
		ParsedKeyframes = {},
		MaxTime = 0,
		SoundObj = nil,
		IsCrossfading = false,
	},
	{
		Name = "Ridin' Solo",
		Id = "solo",
		Rarity = "Rare",
		KeyframeFileName = "Ridin Solo.txt",
		MusicFileName = "Ridin Solo.mp3",
		KeyframeAsset = "https://raw.githubusercontent.com/Jskfhggjxu/Regretdances/refs/heads/main/Dances/Ridin%20Solo.txt",
		MusicAsset = "https://raw.githubusercontent.com/Jskfhggjxu/Regretdances/refs/heads/main/Musics/Ridin%20Solo.mp3",
		MusicOnce = false,
		LoopMusicFileName = "",
		LoopMusicAsset = "",
		SkipMusic = 0,
		EndMusic = nil,
		LoopStart = 0,
		AnimationSpeed = 1,
		Volume = 0.7,
		SourceFrames = 308,
		ParsedKeyframes = {},
		MaxTime = 0,
		SoundObj = nil,
		IsCrossfading = false,
	},
	{
		Name = "Shake",
		Id = "shake",
		Rarity = "Rare",
		KeyframeFileName = "Shake.txt",
		MusicFileName = "Shake.mp3",
		KeyframeAsset = "https://raw.githubusercontent.com/Jskfhggjxu/Regretdances/refs/heads/main/Dances/Shake.txt",
		MusicAsset = "https://raw.githubusercontent.com/Jskfhggjxu/Regretdances/refs/heads/main/Musics/Shake.mp3",
		MusicOnce = false,
		LoopMusicFileName = "",
		LoopMusicAsset = "",
		SkipMusic = 0,
		EndMusic = nil,
		LoopStart = 0,
		AnimationSpeed = 1,
		Volume = 0.7,
		SourceFrames = 24,
		ParsedKeyframes = {},
		MaxTime = 0,
		SoundObj = nil,
		IsCrossfading = false,
	},
	{
		Name = "Slick",
		Id = "slick",
		Rarity = "Rare",
		KeyframeFileName = "Slick.txt",
		MusicFileName = "Slick.mp3",
		KeyframeAsset = "https://raw.githubusercontent.com/Jskfhggjxu/Regretdances/refs/heads/main/Dances/Slick.txt",
		MusicAsset = "https://raw.githubusercontent.com/Jskfhggjxu/Regretdances/refs/heads/main/Musics/Slick.mp3",
		MusicOnce = false,
		LoopMusicFileName = "",
		LoopMusicAsset = "",
		SkipMusic = 0,
		EndMusic = nil,
		LoopStart = 0,
		AnimationSpeed = 1,
		Volume = 0.7,
		SourceFrames = 424,
		ParsedKeyframes = {},
		MaxTime = 0,
		SoundObj = nil,
		IsCrossfading = false,
	},
	{
		Name = "Squat Kick",
		Id = "squat",
		Rarity = "Rare",
		KeyframeFileName = "Squat Kick.txt",
		MusicFileName = "Squat Kick.mp3",
		KeyframeAsset = "https://raw.githubusercontent.com/Jskfhggjxu/Regretdances/refs/heads/main/Dances/Squat%20Kick.txt",
		MusicAsset = "",
		MusicOnce = false,
		LoopMusicFileName = "",
		LoopMusicAsset = "",
		SkipMusic = 0,
		EndMusic = nil,
		LoopStart = 0,
		AnimationSpeed = 1,
		Volume = 0.7,
		SourceFrames = 419,
		ParsedKeyframes = {},
		MaxTime = 0,
		SoundObj = nil,
		IsCrossfading = false,
	},
	{
		Name = "Static",
		Id = "static",
		Rarity = "Rare",
		KeyframeFileName = "Static.txt",
		MusicFileName = "Static.mp3",
		KeyframeAsset = "https://raw.githubusercontent.com/Jskfhggjxu/Regretdances/refs/heads/main/Dances/Static.txt",
		MusicAsset = "https://raw.githubusercontent.com/Jskfhggjxu/Regretdances/refs/heads/main/Musics/Static.mp3",
		MusicOnce = false,
		LoopMusicFileName = "",
		LoopMusicAsset = "",
		SkipMusic = 0,
		EndMusic = nil,
		LoopStart = 0,
		AnimationSpeed = 1,
		Volume = 0.7,
		SourceFrames = 302,
		ParsedKeyframes = {},
		MaxTime = 0,
		SoundObj = nil,
		IsCrossfading = false,
	},
	{
		Name = "True Heart",
		Id = "trueheart",
		Rarity = "Rare",
		KeyframeFileName = "True Heart.txt",
		MusicFileName = "True Heart.mp3",
		KeyframeAsset = "https://raw.githubusercontent.com/Jskfhggjxu/Regretdances/refs/heads/main/Dances/True%20Heart.txt",
		MusicAsset = "https://raw.githubusercontent.com/Jskfhggjxu/Regretdances/refs/heads/main/Musics/True%20Heart.mp3",
		MusicOnce = false,
		LoopMusicFileName = "",
		LoopMusicAsset = "",
		SkipMusic = 0,
		EndMusic = nil,
		LoopStart = 0,
		AnimationSpeed = 1,
		Volume = 0.7,
		SourceFrames = 228,
		ParsedKeyframes = {},
		MaxTime = 0,
		SoundObj = nil,
		IsCrossfading = false,
	},
	{
		Name = "Turn Up",
		Id = "turnup",
		Rarity = "Rare",
		KeyframeFileName = "Turn Up.txt",
		MusicFileName = "Turn Up.mp3",
		KeyframeAsset = "https://raw.githubusercontent.com/Jskfhggjxu/Regretdances/refs/heads/main/Dances/Turn%20Up.txt",
		MusicAsset = "https://raw.githubusercontent.com/Jskfhggjxu/Regretdances/refs/heads/main/Musics/Turn%20Up.mp3",
		MusicOnce = false,
		LoopMusicFileName = "",
		LoopMusicAsset = "",
		SkipMusic = 0,
		EndMusic = nil,
		LoopStart = 0,
		AnimationSpeed = 1,
		Volume = 0.7,
		SourceFrames = 217,
		ParsedKeyframes = {},
		MaxTime = 0,
		SoundObj = nil,
		IsCrossfading = false,
	},
	{
		Name = "Victory Sway",
		Id = "sway",
		Rarity = "Rare",
		KeyframeFileName = "Victory Sway.txt",
		MusicFileName = "Victory Sway.mp3",
		KeyframeAsset = "https://raw.githubusercontent.com/Jskfhggjxu/Regretdances/refs/heads/main/Dances/Victory%20Sway.txt",
		MusicAsset = "https://raw.githubusercontent.com/Jskfhggjxu/Regretdances/refs/heads/main/Musics/Victory%20Sway.mp3",
		MusicOnce = false,
		LoopMusicFileName = "",
		LoopMusicAsset = "",
		SkipMusic = 0,
		EndMusic = nil,
		LoopStart = 0,
		AnimationSpeed = 1,
		Volume = 0.7,
		SourceFrames = 52,
		ParsedKeyframes = {},
		MaxTime = 0,
		SoundObj = nil,
		IsCrossfading = false,
	},
	{
		Name = "Vocalive",
		Id = "vocalive",
		Rarity = "Rare",
		KeyframeFileName = "Vocalive.txt",
		MusicFileName = "Vocalive.mp3",
		KeyframeAsset = "https://raw.githubusercontent.com/Jskfhggjxu/Regretdances/refs/heads/main/Dances/Vocalive.txt",
		MusicAsset = "https://raw.githubusercontent.com/Jskfhggjxu/Regretdances/refs/heads/main/Musics/Vocalive.mp3",
		MusicOnce = false,
		LoopMusicFileName = "",
		LoopMusicAsset = "",
		SkipMusic = 0,
		EndMusic = nil,
		LoopStart = 0,
		AnimationSpeed = 1,
		Volume = 0.7,
		SourceFrames = 226,
		ParsedKeyframes = {},
		MaxTime = 0,
		SoundObj = nil,
		IsCrossfading = false,
	},
	{
		Name = "Whatchu Gonna Do?",
		Id = "whatyougondo",
		Rarity = "Rare",
		KeyframeFileName = "Whatchu Gonna Do.txt",
		MusicFileName = "Whatchu Gonna Do.mp3",
		KeyframeAsset = "https://raw.githubusercontent.com/Jskfhggjxu/Regretdances/refs/heads/main/Dances/Whatchu%20Gonna%20Do.txt",
		MusicAsset = "https://raw.githubusercontent.com/Jskfhggjxu/Regretdances/refs/heads/main/Musics/Whatchu%20Gonna%20Do.mp3",
		MusicOnce = false,
		LoopMusicFileName = "",
		LoopMusicAsset = "",
		SkipMusic = 0,
		EndMusic = nil,
		LoopStart = 0,
		AnimationSpeed = 1,
		Volume = 0.7,
		SourceFrames = 458,
		ParsedKeyframes = {},
		MaxTime = 0,
		SoundObj = nil,
		IsCrossfading = false,
	},
	{
		Name = "Whisk",
		Id = "whisk",
		Rarity = "Rare",
		KeyframeFileName = "Whisk.txt",
		MusicFileName = "Whisk.mp3",
		KeyframeAsset = "https://raw.githubusercontent.com/Jskfhggjxu/Regretdances/refs/heads/main/Dances/Whisk.txt",
		MusicAsset = "https://raw.githubusercontent.com/Jskfhggjxu/Regretdances/refs/heads/main/Musics/Whisk.mp3",
		MusicOnce = false,
		LoopMusicFileName = "",
		LoopMusicAsset = "",
		SkipMusic = 0,
		EndMusic = nil,
		LoopStart = 0,
		AnimationSpeed = 1,
		Volume = 0.7,
		SourceFrames = 201,
		ParsedKeyframes = {},
		MaxTime = 0,
		SoundObj = nil,
		IsCrossfading = false,
	},
	{
		Name = "X-Naut Shuffle",
		Id = "xnaut",
		Rarity = "Rare",
		KeyframeFileName = "X-Naut Shuffle.txt",
		MusicFileName = "X-Naut Shuffle.mp3",
		KeyframeAsset = "https://raw.githubusercontent.com/Jskfhggjxu/Regretdances/refs/heads/main/Dances/X-Naut%20Shuffle.txt",
		MusicAsset = "https://raw.githubusercontent.com/Jskfhggjxu/Regretdances/refs/heads/main/Musics/X-Naut%20Shuffle.mp3",
		MusicOnce = true,
		LoopMusicFileName = "X-Naut Shuffle_loop.mp3",
		LoopMusicAsset = "https://raw.githubusercontent.com/Jskfhggjxu/Regretdances/refs/heads/main/Musics/X-Naut%20Shuffle_loop.mp3",
		SkipMusic = 0,
		EndMusic = nil,
		LoopStart = 1.7333,
		AnimationSpeed = 1,
		Volume = 0.7,
		SourceFrames = 79,
		ParsedKeyframes = {},
		MaxTime = 0,
		SoundObj = nil,
		IsCrossfading = false,
	},
	{
		Name = "#JacksonvilleFlorida",
		Id = "jacksonville",
		Rarity = "Uncommon",
		KeyframeFileName = "JacksonvilleFlorida.txt",
		MusicFileName = "JacksonvilleFlorida.mp3",
		KeyframeAsset = "https://raw.githubusercontent.com/Jskfhggjxu/Regretdances/refs/heads/main/Dances/JacksonvilleFlorida.txt",
		MusicAsset = "https://raw.githubusercontent.com/Jskfhggjxu/Regretdances/refs/heads/main/Musics/JacksonvilleFlorida.mp3",
		MusicOnce = false,
		LoopMusicFileName = "",
		LoopMusicAsset = "",
		SkipMusic = 0,
		EndMusic = nil,
		LoopStart = 0,
		AnimationSpeed = 1,
		Volume = 0.7,
		SourceFrames = 310,
		ParsedKeyframes = {},
		MaxTime = 0,
		SoundObj = nil,
		IsCrossfading = false,
	},
	{
		Name = "Anarchy Shuffle",
		Id = "anarchy",
		Rarity = "Uncommon",
		KeyframeFileName = "Anarchy Shuffle.txt",
		MusicFileName = "Anarchy Shuffle.mp3",
		KeyframeAsset = "https://raw.githubusercontent.com/Jskfhggjxu/Regretdances/refs/heads/main/Dances/Anarchy%20Shuffle.txt",
		MusicAsset = "https://raw.githubusercontent.com/Jskfhggjxu/Regretdances/refs/heads/main/Musics/Anarchy%20Shuffle.mp3",
		MusicOnce = false,
		LoopMusicFileName = "",
		LoopMusicAsset = "",
		SkipMusic = 0,
		EndMusic = nil,
		LoopStart = 0,
		AnimationSpeed = 1,
		Volume = 0.7,
		SourceFrames = 107,
		ParsedKeyframes = {},
		MaxTime = 0,
		SoundObj = nil,
		IsCrossfading = false,
	},
	{
		Name = "beat da kotonai",
		Id = "kotonai",
		Rarity = "Uncommon",
		KeyframeFileName = "beat da kotonai.txt",
		MusicFileName = "beat da kotonai.mp3",
		KeyframeAsset = "https://raw.githubusercontent.com/Jskfhggjxu/Regretdances/refs/heads/main/Dances/beat%20da%20kotonai.txt",
		MusicAsset = "https://raw.githubusercontent.com/Jskfhggjxu/Regretdances/refs/heads/main/Musics/beat%20da%20kotonai.mp3",
		MusicOnce = false,
		LoopMusicFileName = "",
		LoopMusicAsset = "",
		SkipMusic = 0,
		EndMusic = nil,
		LoopStart = 0,
		AnimationSpeed = 1,
		Volume = 0.7,
		SourceFrames = 222,
		ParsedKeyframes = {},
		MaxTime = 0,
		SoundObj = nil,
		IsCrossfading = false,
	},
	{
		Name = "Essential",
		Id = "essential",
		Rarity = "Uncommon",
		KeyframeFileName = "Essential.txt",
		MusicFileName = "Essential.mp3",
		KeyframeAsset = "https://raw.githubusercontent.com/Jskfhggjxu/Regretdances/refs/heads/main/Dances/Essential.txt",
		MusicAsset = "https://raw.githubusercontent.com/Jskfhggjxu/Regretdances/refs/heads/main/Musics/Essential.mp3",
		MusicOnce = false,
		LoopMusicFileName = "",
		LoopMusicAsset = "",
		SkipMusic = 0,
		EndMusic = nil,
		LoopStart = 0,
		AnimationSpeed = 1,
		Volume = 0.7,
		SourceFrames = 61,
		ParsedKeyframes = {},
		MaxTime = 0,
		SoundObj = nil,
		IsCrossfading = false,
	},
	{
		Name = "Firework",
		Id = "firework",
		Rarity = "Uncommon",
		KeyframeFileName = "Firework.txt",
		MusicFileName = "Firework.mp3",
		KeyframeAsset = "https://raw.githubusercontent.com/Jskfhggjxu/Regretdances/refs/heads/main/Dances/Firework.txt",
		MusicAsset = "https://raw.githubusercontent.com/Jskfhggjxu/Regretdances/refs/heads/main/Musics/Firework.mp3",
		MusicOnce = false,
		LoopMusicFileName = "",
		LoopMusicAsset = "",
		SkipMusic = 0,
		EndMusic = nil,
		LoopStart = 0,
		AnimationSpeed = 1,
		Volume = 0.7,
		SourceFrames = 230,
		ParsedKeyframes = {},
		MaxTime = 0,
		SoundObj = nil,
		IsCrossfading = false,
	},
	{
		Name = "Flightless Funk",
		Id = "penguin",
		Rarity = "Uncommon",
		KeyframeFileName = "Flightless Funk.txt",
		MusicFileName = "Flightless Funk.mp3",
		KeyframeAsset = "https://raw.githubusercontent.com/Jskfhggjxu/Regretdances/refs/heads/main/Dances/Flightless%20Funk.txt",
		MusicAsset = "https://raw.githubusercontent.com/Jskfhggjxu/Regretdances/refs/heads/main/Musics/Flightless%20Funk.mp3",
		MusicOnce = false,
		LoopMusicFileName = "",
		LoopMusicAsset = "",
		SkipMusic = 0,
		EndMusic = nil,
		LoopStart = 0,
		AnimationSpeed = 1,
		Volume = 0.7,
		SourceFrames = 209,
		ParsedKeyframes = {},
		MaxTime = 0,
		SoundObj = nil,
		IsCrossfading = false,
	},
	{
		Name = "Go Mufasa",
		Id = "mufasa",
		Rarity = "Uncommon",
		KeyframeFileName = "Go Mufasa.txt",
		MusicFileName = "Go Mufasa.mp3",
		KeyframeAsset = "https://raw.githubusercontent.com/Jskfhggjxu/Regretdances/refs/heads/main/Dances/Go%20Mufasa.txt",
		MusicAsset = "https://raw.githubusercontent.com/Jskfhggjxu/Regretdances/refs/heads/main/Musics/Go%20Mufasa.mp3",
		MusicOnce = false,
		LoopMusicFileName = "",
		LoopMusicAsset = "",
		SkipMusic = 0,
		EndMusic = nil,
		LoopStart = 0,
		AnimationSpeed = 1,
		Volume = 0.7,
		SourceFrames = 228,
		ParsedKeyframes = {},
		MaxTime = 0,
		SoundObj = nil,
		IsCrossfading = false,
	},
	{
		Name = "Hired",
		Id = "hired",
		Rarity = "Uncommon",
		KeyframeFileName = "Hired.txt",
		MusicFileName = "Hired.mp3",
		KeyframeAsset = "https://raw.githubusercontent.com/Jskfhggjxu/Regretdances/refs/heads/main/Dances/Hired.txt",
		MusicAsset = "https://raw.githubusercontent.com/Jskfhggjxu/Regretdances/refs/heads/main/Musics/Hired.mp3",
		MusicOnce = false,
		LoopMusicFileName = "",
		LoopMusicAsset = "",
		SkipMusic = 0,
		EndMusic = nil,
		LoopStart = 0,
		AnimationSpeed = 1,
		Volume = 0.7,
		SourceFrames = 291,
		ParsedKeyframes = {},
		MaxTime = 0,
		SoundObj = nil,
		IsCrossfading = false,
	},
	{
		Name = "LRLRLRGO!",
		Id = "lrlrlrgo",
		Rarity = "Uncommon",
		KeyframeFileName = "LRLRLRGO.txt",
		MusicFileName = "LRLRLRGO.mp3",
		KeyframeAsset = "https://raw.githubusercontent.com/Jskfhggjxu/Regretdances/refs/heads/main/Dances/LRLRLRGO.txt",
		MusicAsset = "",
		MusicOnce = false,
		LoopMusicFileName = "",
		LoopMusicAsset = "",
		SkipMusic = 0,
		EndMusic = nil,
		LoopStart = 0,
		AnimationSpeed = 1,
		Volume = 0.7,
		SourceFrames = 226,
		ParsedKeyframes = {},
		MaxTime = 0,
		SoundObj = nil,
		IsCrossfading = false,
	},
	{
		Name = "Work It Out",
		Id = "workitout",
		Rarity = "Uncommon",
		KeyframeFileName = "Work It Out.txt",
		MusicFileName = "Work It Out.mp3",
		KeyframeAsset = "https://raw.githubusercontent.com/Jskfhggjxu/Regretdances/refs/heads/main/Dances/Work%20It%20Out.txt",
		MusicAsset = "https://raw.githubusercontent.com/Jskfhggjxu/Regretdances/refs/heads/main/Musics/Work%20It%20Out.mp3",
		MusicOnce = false,
		LoopMusicFileName = "",
		LoopMusicAsset = "",
		SkipMusic = 0,
		EndMusic = nil,
		LoopStart = 0,
		AnimationSpeed = 1,
		Volume = 0.7,
		SourceFrames = 190,
		ParsedKeyframes = {},
		MaxTime = 0,
		SoundObj = nil,
		IsCrossfading = false,
	},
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
