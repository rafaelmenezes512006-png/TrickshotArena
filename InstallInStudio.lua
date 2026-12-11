-- Execute este script no Command Bar do Roblox Studio em um place vazio.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")
local StarterPlayer = game:GetService("StarterPlayer")
local Workspace = game:GetService("Workspace")

local function folder(parent, name)
	local value = parent:FindFirstChild(name) or Instance.new("Folder")
	value.Name = name
	value.Parent = parent
	return value
end

-- 1. Remotes
local remotes = folder(ReplicatedStorage, "Remotes")
local remoteNames = {
	"QueueEvent",
	"QueueStatus",
	"FireWeapon",
	"SwitchWeapon",
	"DashEvent",
	"CombatFX",
	"HitFeedback",
	"AnnounceEvent",
	"CrateEvent",
}

for _, name in ipairs(remoteNames) do
	if not remotes:FindFirstChild(name) then
		local event = Instance.new("RemoteEvent")
		event.Name = name
		event.Parent = remotes
	end
end

-- 2. Modules
local modules = folder(ReplicatedStorage, "Modules")

local matchConfig = modules:FindFirstChild("MatchConfig") or Instance.new("ModuleScript")
matchConfig.Name = "MatchConfig"
matchConfig.Source = [[return {
	Mode = "1v1",
	MinimumPlayers = 2,
	MaximumPlayers = 2,
	RoundSeconds = 180,
	ArenaName = "Arena1",
	KillsToWin = 10,
	RespawnSeconds = 2.5,
	CrystalSpawnInterval = 12,
	MaxCrystals = 3,
}]]
matchConfig.Parent = modules

local weaponConfig = modules:FindFirstChild("WeaponConfig") or Instance.new("ModuleScript")
weaponConfig.Name = "WeaponConfig"
weaponConfig.Source = [[local WeaponConfig = {}

WeaponConfig.Weapons = {
	PulseRail = {
		Name = "Pistola Tática",
		Slot = 1,
		Type = "Beam",
		Damage = 38,
		HeadshotMult = 2.0,
		FireRate = 0.28,
		MaxBounces = 1,
		BounceDamageMult = 1.15,
		Range = 300,
		Pellets = 1,
		SpreadDeg = 0.6,
		ZoomFOV = 62,
		ImpulseSelf = 0,
		Color = Color3.fromRGB(255, 210, 130),
	},
	ScatterCannon = {
		Name = "Espingarda Tática",
		Slot = 2,
		Type = "Beam",
		Damage = 16,
		HeadshotMult = 1.6,
		FireRate = 0.78,
		MaxBounces = 1,
		BounceDamageMult = 1.1,
		Range = 100,
		Pellets = 7,
		SpreadDeg = 6.0,
		ZoomFOV = 75,
		ImpulseSelf = 32,
		Color = Color3.fromRGB(255, 175, 90),
	},
	RicochetDisc = {
		Name = "Granada",
		Slot = 3,
		Type = "Projectile",
		Damage = 85,
		HeadshotMult = 1.2,
		FireRate = 1.35,
		MaxBounces = 4,
		BounceDamageMult = 1.0,
		Speed = 95,
		Radius = 16,
		Lifetime = 2.2,
		ZoomFOV = 75,
		ImpulseSelf = 0,
		Color = Color3.fromRGB(95, 115, 80),
	},
	DashBlade = {
		Name = "Faca de Mão",
		Slot = 4,
		Type = "Melee",
		Damage = 55,
		HeadshotMult = 1.5,
		FireRate = 0.42,
		Range = 10,
		DashImpulse = 0,
		ZoomFOV = 75,
		Color = Color3.fromRGB(180, 188, 198),
	},
}

WeaponConfig.CrateCost = 200
WeaponConfig.KnifeSkins = {
	Normal = {
		Id = "Normal",
		Name = "Faca Tática",
		Spin = false,
		Color = Color3.fromRGB(170, 178, 188),
		Trail = false,
	},
	KarambitSpin = {
		Id = "KarambitSpin",
		Name = "Karambit Giratória",
		Spin = true,
		Color = Color3.fromRGB(45, 210, 255),
		Trail = true,
	},
	GoldTactical = {
		Id = "GoldTactical",
		Name = "Faca Dourada",
		Spin = true,
		Color = Color3.fromRGB(255, 200, 50),
		Trail = true,
	},
	ShadowDamascus = {
		Id = "ShadowDamascus",
		Name = "Damascus Sombria",
		Spin = true,
		Color = Color3.fromRGB(185, 80, 255),
		Trail = true,
	},
}

WeaponConfig.WeaponOrder = { "PulseRail", "ScatterCannon", "RicochetDisc", "DashBlade" }

WeaponConfig.Tiers = {
	{ Name = "Novice", MinStreak = 0, WalkSpeed = 18, JumpPower = 52, Color = Color3.fromRGB(200, 210, 225) },
	{ Name = "Sharpshooter", MinStreak = 2, WalkSpeed = 20, JumpPower = 55, Color = Color3.fromRGB(0, 220, 255) },
	{ Name = "Trickster", MinStreak = 4, WalkSpeed = 22, JumpPower = 58, Color = Color3.fromRGB(60, 255, 140) },
	{ Name = "Deadeye", MinStreak = 6, WalkSpeed = 24, JumpPower = 60, Color = Color3.fromRGB(255, 210, 40) },
	{ Name = "Phantom", MinStreak = 8, WalkSpeed = 26, JumpPower = 62, Color = Color3.fromRGB(185, 90, 255) },
	{ Name = "Apex", MinStreak = 10, WalkSpeed = 28, JumpPower = 65, Color = Color3.fromRGB(255, 75, 120) },
	{ Name = "Mythic", MinStreak = 13, WalkSpeed = 30, JumpPower = 68, Color = Color3.fromRGB(255, 245, 160) },
}

function WeaponConfig.GetTierForStreak(streak: number): (number, { [string]: any })
	local value = streak or 0
	local chosenIndex = 1
	local chosenTier = WeaponConfig.Tiers[1]

	for i, tier in ipairs(WeaponConfig.Tiers) do
		if value >= tier.MinStreak then
			chosenIndex = i
			chosenTier = tier
		end
	end

	return chosenIndex, chosenTier
end

return WeaponConfig]]
weaponConfig.Parent = modules

-- 3. Pastas de destino dos scripts (apenas garante que existem)
folder(StarterPlayer, "StarterPlayerScripts")
local _sss = ServerScriptService

-- 4. Arena e Lobby iniciais (caso ArenaBuilder ainda não tenha rodado)
local arena = Workspace:FindFirstChild("Arena1") or Instance.new("Model")
arena.Name = "Arena1"
arena.Parent = Workspace
local spawns = folder(arena, "Spawns")

local function spawnPart(name, position, color)
	local part = spawns:FindFirstChild(name) or Instance.new("Part")
	part.Name = name
	part.Anchored = true
	part.Size = Vector3.new(4, 1, 4)
	part.Position = position
	part.Color = color
	part.Parent = spawns
end

spawnPart("Spawn1", Vector3.new(-20, 2, 0), Color3.fromRGB(70, 130, 255))
spawnPart("Spawn2", Vector3.new(20, 2, 0), Color3.fromRGB(255, 80, 80))

local lobby = Workspace:FindFirstChild("Lobby") or Instance.new("Model")
lobby.Name = "Lobby"
lobby.Parent = Workspace
local floor = lobby:FindFirstChild("Floor") or Instance.new("Part")
floor.Name = "Floor"
floor.Anchored = true
floor.Size = Vector3.new(40, 1, 30)
floor.Position = Vector3.new(0, 0, 45)
floor.Color = Color3.fromRGB(45, 45, 55)
floor.Parent = lobby

print("==========================================================")
print("Trickshot Arena: Remotes e Modules criados com sucesso!")
print("")
print("Coloque os Scripts de Servidor em ServerScriptService:")
print("  1. Iluminacao (Script)")
print("  2. ArenaBuilder (Script)")
print("  3. MatchService (Script)")
print("  4. CombatService (Script)")
print("")
print("Coloque os LocalScripts em StarterPlayer > StarterPlayerScripts:")
print("  1. LobbyClient (LocalScript)")
print("  2. CombatClient (LocalScript)")
print("")
print("Verifique ReplicatedStorage > Modules > MatchConfig e WeaponConfig.")
print("Depois pressione Play!")
print("==========================================================")

