local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local SoundService = game:GetService("SoundService")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local localPlayer = Players.LocalPlayer
local playerGui = localPlayer:WaitForChild("PlayerGui")
local camera = Workspace.CurrentCamera

local cursorUnlocked = false

local function applyCursorState()
	if cursorUnlocked then
		UserInputService.MouseIconEnabled = true
		UserInputService.MouseBehavior = Enum.MouseBehavior.Default
		localPlayer.CameraMode = Enum.CameraMode.Classic
	else
		UserInputService.MouseIconEnabled = false
		UserInputService.MouseBehavior = Enum.MouseBehavior.LockCenter
		localPlayer.CameraMode = Enum.CameraMode.LockFirstPerson
	end
end

localPlayer.CameraMode = Enum.CameraMode.LockFirstPerson
localPlayer.CameraMinZoomDistance = 0.5
localPlayer.CameraMaxZoomDistance = 0.5
UserInputService.MouseIconEnabled = false
UserInputService.MouseBehavior = Enum.MouseBehavior.LockCenter
localPlayer.CharacterAdded:Connect(function()
	applyCursorState()
end)

local remotes = ReplicatedStorage:WaitForChild("Remotes")
local fireWeaponEvent = remotes:WaitForChild("FireWeapon")
local switchWeaponEvent = remotes:WaitForChild("SwitchWeapon")
local dashEvent = remotes:WaitForChild("DashEvent")
local combatFXEvent = remotes:WaitForChild("CombatFX")
local hitFeedbackEvent = remotes:WaitForChild("HitFeedback")
local announceEvent = remotes:WaitForChild("AnnounceEvent")
local crateEvent = remotes:FindFirstChild("CrateEvent")

-- ============================================================================
-- WEAPON CONFIG LOADING (with safe defaults)
-- ============================================================================
local DEFAULT_WEAPONS = {
	PulseRail = {
		Id = "PulseRail",
		Name = "Pistola Tática",
		Slot = 1,
		FireRate = 0.85,
		Color = Color3.fromRGB(255, 200, 110),
		Recoil = 2.4,
		FovPunch = 4.5,
		Bloom = 10,
	},
	ScatterCannon = {
		Id = "ScatterCannon",
		Name = "Espingarda Tática",
		Slot = 2,
		FireRate = 0.72,
		Color = Color3.fromRGB(255, 165, 80),
		Recoil = 3.2,
		FovPunch = 6.0,
		Bloom = 16,
	},
	RicochetDisc = {
		Id = "RicochetDisc",
		Name = "Granada",
		Slot = 3,
		FireRate = 0.8,
		Color = Color3.fromRGB(110, 145, 85),
		Recoil = 1.6,
		FovPunch = 3.5,
		Bloom = 9,
	},
	DashBlade = {
		Id = "DashBlade",
		Name = "Faca de Mão",
		Slot = 4,
		FireRate = 0.45,
		Color = Color3.fromRGB(215, 225, 235),
		Recoil = 1.2,
		FovPunch = 4.0,
		Bloom = 6,
	},
}

local REALISTIC_NAMES = {
	PulseRail = "Pistola Tática",
	ScatterCannon = "Espingarda Tática",
	RicochetDisc = "Granada",
	DashBlade = "Faca de Mão",
}

local WEAPON_ORDER = { "PulseRail", "ScatterCannon", "RicochetDisc", "DashBlade" }
local weaponDefs = {}

local function loadWeaponConfig()
	local modulesFolder = ReplicatedStorage:FindFirstChild("Modules")
	local configModule = modulesFolder and modulesFolder:FindFirstChild("WeaponConfig")
	local loaded = nil
	if configModule and configModule:IsA("ModuleScript") then
		local ok, result = pcall(require, configModule)
		if ok and typeof(result) == "table" then
			loaded = result
		end
	end

	if loaded and typeof(loaded.WeaponOrder) == "table" and #loaded.WeaponOrder > 0 then
		WEAPON_ORDER = loaded.WeaponOrder
	end

	local weaponsTable = (loaded and typeof(loaded.Weapons) == "table" and loaded.Weapons) or loaded

	for index, id in ipairs(WEAPON_ORDER) do
		local base = DEFAULT_WEAPONS[id] or {}
		local override = weaponsTable and (weaponsTable[id] or weaponsTable[index])
		local fireRate = (override and (override.FireRate or override.Cooldown)) or base.FireRate or 0.85
		weaponDefs[id] = {
			Id = id,
			Name = REALISTIC_NAMES[id] or (override and (override.Name or override.DisplayName)) or base.Name or id,
			Slot = (override and override.Slot) or base.Slot or index,
			FireRate = fireRate,
			Cooldown = fireRate,
			Color = base.Color or (override and (override.Color or override.BeamColor)) or Color3.fromRGB(255, 200, 110),
			Recoil = (override and override.Recoil) or base.Recoil or 1.5,
			FovPunch = (override and override.FovPunch) or base.FovPunch or 4.0,
			Bloom = (override and override.Bloom) or base.Bloom or 8,
		}
	end
end

loadWeaponConfig()

-- ============================================================================
-- AUDIO ENGINE (Safe pcall playback)
-- ============================================================================
local SOUND_IDS = {
	PulseRail = "rbxassetid://168143115", -- Tactical pistol gunshot
	ScatterCannon = "rbxassetid://168143115", -- Heavy shotgun blast (lower pitch)
	RicochetDisc = "rbxassetid://12222058", -- Grenade pin / throw
	DiscBounce = "rbxassetid://130785805", -- Metallic clink on bounce
	DiscExplode = "rbxassetid://138186576", -- Heavy realistic explosion
	DashBlade = "rbxassetid://12222216", -- Clean knife slash
	Ricochet = "rbxassetid://130785805",
	HitBody = "rbxassetid://160432334",
	HitHeadshot = "rbxassetid://1837829565",
	Dash = "rbxassetid://12222200",
	DoubleJump = "rbxassetid://12222200",
	JumpPad = "rbxassetid://130833677",
	CrystalShatter = "rbxassetid://130785805",
	TierUp = "rbxassetid://4612375233",
	CrateOpen = "rbxassetid://4612375233",
}

local function playSound(key, volume, pitch, parentInstance)
	local soundId = SOUND_IDS[key]
	if not soundId then
		return
	end
	pcall(function()
		local sound = Instance.new("Sound")
		sound.SoundId = soundId
		sound.Volume = volume or 0.45
		sound.PlaybackSpeed = pitch or 1
		sound.Parent = parentInstance or SoundService
		sound:Play()
		sound.Ended:Connect(function()
			sound:Destroy()
		end)
		task.delay(3.5, function()
			if sound.Parent then
				sound:Destroy()
			end
		end)
	end)
end

-- ============================================================================
-- STATE
-- ============================================================================
local currentWeaponId = "PulseRail"
local weaponLastFired = {}
local isAdsZooming = false
local baseFov = 75
local adsFov = 42
local fovPunchOffset = 0

local DASH_COOLDOWN = 1.6
local lastDashTime = -10
local doubleJumpAvailable = true

local currentTierName = "ROOKIE"
local currentStreak = 0

-- Camera juice state
local recoilPitch = 0
local recoilYaw = 0
local shakeIntensity = 0
local crosshairBloom = 0

-- 360° Spin tracker (accumulated yaw delta over last 0.75s)
local SPIN_WINDOW = 0.75
local yawSamples = {}
local lastCameraYaw = nil

local function getCameraYaw()
	if not camera then
		return 0
	end
	local look = camera.CFrame.LookVector
	return math.atan2(-look.X, -look.Z)
end

local function normalizeAngleDelta(delta)
	while delta > math.pi do
		delta -= math.pi * 2
	end
	while delta < -math.pi do
		delta += math.pi * 2
	end
	return delta
end

local function getAccumulatedSpinDegrees(now)
	local totalRad = 0
	for i = #yawSamples, 1, -1 do
		local sample = yawSamples[i]
		if now - sample.t > SPIN_WINDOW then
			table.remove(yawSamples, i)
		else
			totalRad += math.abs(sample.d)
		end
	end
	return math.floor(math.deg(totalRad) + 0.5)
end

-- ============================================================================
-- UI HELPERS & COMBAT HUD
-- ============================================================================
local existingHud = playerGui:FindFirstChild("CombatHudGui")
if existingHud then
	existingHud:Destroy()
end

local hudGui = Instance.new("ScreenGui")
hudGui.Name = "CombatHudGui"
hudGui.ResetOnSpawn = false
hudGui.IgnoreGuiInset = true
hudGui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
hudGui.Parent = playerGui

local function addCorner(inst, radius)
	local c = Instance.new("UICorner")
	c.CornerRadius = UDim.new(0, radius or 8)
	c.Parent = inst
	return c
end

local function addStroke(inst, color, thickness, transparency)
	local s = Instance.new("UIStroke")
	s.Color = color or Color3.fromRGB(0, 225, 255)
	s.Thickness = thickness or 1.5
	s.Transparency = transparency or 0.3
	s.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	s.Parent = inst
	return s
end

-- Modal overlay for Alt cursor unlock (allows dragging cursor & clicking UI freely)
local modalOverlay = Instance.new("TextButton")
modalOverlay.Name = "ModalCursorOverlay"
modalOverlay.Size = UDim2.fromScale(1, 1)
modalOverlay.BackgroundTransparency = 1
modalOverlay.Text = ""
modalOverlay.Modal = true
modalOverlay.Visible = false
modalOverlay.ZIndex = 0
modalOverlay.AutoButtonColor = false
modalOverlay.Parent = hudGui

-- Bottom-left tactical HUD controls: Cash, Knife Crate button, Alt Cursor hint
local leftUtilityFrame = Instance.new("Frame")
leftUtilityFrame.Name = "LeftUtilityHUD"
leftUtilityFrame.AnchorPoint = Vector2.new(0, 1)
leftUtilityFrame.Position = UDim2.new(0, 18, 1, -18)
leftUtilityFrame.Size = UDim2.fromOffset(270, 96)
leftUtilityFrame.BackgroundTransparency = 1
leftUtilityFrame.Parent = hudGui

local leftLayout = Instance.new("UIListLayout")
leftLayout.SortOrder = Enum.SortOrder.LayoutOrder
leftLayout.VerticalAlignment = Enum.VerticalAlignment.Bottom
leftLayout.Padding = UDim.new(0, 6)
leftLayout.Parent = leftUtilityFrame

local cashPill = Instance.new("Frame")
cashPill.LayoutOrder = 1
cashPill.Size = UDim2.fromOffset(250, 28)
cashPill.BackgroundColor3 = Color3.fromRGB(14, 18, 28)
cashPill.BackgroundTransparency = 0.18
cashPill.Parent = leftUtilityFrame
addCorner(cashPill, 7)
addStroke(cashPill, Color3.fromRGB(85, 220, 130), 1.2, 0.3)

local cashLabel = Instance.new("TextLabel")
cashLabel.BackgroundTransparency = 1
cashLabel.Position = UDim2.fromOffset(10, 0)
cashLabel.Size = UDim2.new(1, -20, 1, 0)
cashLabel.Font = Enum.Font.GothamBlack
cashLabel.Text = "CASH: $0"
cashLabel.TextColor3 = Color3.fromRGB(115, 255, 160)
cashLabel.TextSize = 13
cashLabel.TextXAlignment = Enum.TextXAlignment.Left
cashLabel.Parent = cashPill

local crateToggleBtn = Instance.new("TextButton")
crateToggleBtn.LayoutOrder = 2
crateToggleBtn.Size = UDim2.fromOffset(250, 32)
crateToggleBtn.BackgroundColor3 = Color3.fromRGB(24, 30, 46)
crateToggleBtn.BackgroundTransparency = 0.1
crateToggleBtn.AutoButtonColor = false
crateToggleBtn.Font = Enum.Font.GothamBold
crateToggleBtn.Text = "[B] Caixas de Facas ($200)"
crateToggleBtn.TextColor3 = Color3.fromRGB(255, 215, 95)
crateToggleBtn.TextSize = 13
crateToggleBtn.Parent = leftUtilityFrame
addCorner(crateToggleBtn, 8)
addStroke(crateToggleBtn, Color3.fromRGB(255, 195, 65), 1.4, 0.2)

local altHintPill = Instance.new("Frame")
altHintPill.LayoutOrder = 3
altHintPill.Size = UDim2.fromOffset(250, 24)
altHintPill.BackgroundColor3 = Color3.fromRGB(12, 16, 24)
altHintPill.BackgroundTransparency = 0.25
altHintPill.Parent = leftUtilityFrame
addCorner(altHintPill, 6)
local altHintStroke = addStroke(altHintPill, Color3.fromRGB(120, 145, 175), 1, 0.45)

local altHintLabel = Instance.new("TextLabel")
altHintLabel.BackgroundTransparency = 1
altHintLabel.Size = UDim2.fromScale(1, 1)
altHintLabel.Font = Enum.Font.GothamSemibold
altHintLabel.Text = "[ALT] Liberar/Travar Mouse"
altHintLabel.TextColor3 = Color3.fromRGB(205, 220, 238)
altHintLabel.TextSize = 11
altHintLabel.Parent = altHintPill

local function setCursorUnlocked(unlocked)
	cursorUnlocked = unlocked
	modalOverlay.Visible = unlocked
	if unlocked then
		isAdsZooming = false
		altHintStroke.Color = Color3.fromRGB(0, 225, 255)
		altHintLabel.Text = "[ALT] Mouse Liberado (Travar)"
		altHintLabel.TextColor3 = Color3.fromRGB(120, 245, 255)
	else
		altHintStroke.Color = Color3.fromRGB(120, 145, 175)
		altHintLabel.Text = "[ALT] Liberar/Travar Mouse"
		altHintLabel.TextColor3 = Color3.fromRGB(205, 220, 238)
	end
	applyCursorState()
end

-- ============================================================================
-- KNIFE CRATE / SKIN SHOP UI ([B])
-- ============================================================================
local KNIFE_SKINS = {
	{ Id = "Normal", Name = "Faca Padrão", Color = Color3.fromRGB(185, 195, 205), Desc = "Aço tático clássico (Estática)" },
	{ Id = "KarambitSpin", Name = "Karambit Spin", Color = Color3.fromRGB(0, 220, 255), Desc = "Lâmina curva giratória ciano" },
	{ Id = "GoldTactical", Name = "Gold Tactical", Color = Color3.fromRGB(255, 200, 60), Desc = "Ouro tático giratório" },
	{ Id = "ShadowDamascus", Name = "Shadow Damascus", Color = Color3.fromRGB(165, 85, 255), Desc = "Damasco sombrio giratório" },
}

local unlockedSkins = {
	Normal = true,
}

local function getPlayerCash()
	local attrCash = localPlayer:GetAttribute("Cash")
	if attrCash ~= nil then
		return tonumber(attrCash) or 0
	end
	local ls = localPlayer:FindFirstChild("leaderstats")
	local cashStat = ls and ls:FindFirstChild("Cash")
	if cashStat then
		return tonumber(cashStat.Value) or 0
	end
	return 0
end

local function refreshUnlockedFromAttribute()
	local raw = localPlayer:GetAttribute("UnlockedSkins")
	if typeof(raw) == "string" and raw ~= "" then
		for token in string.gmatch(raw, "[^,]+") do
			local trimmed = token:match("^%s*(.-)%s*$")
			if trimmed ~= "" then
				unlockedSkins[trimmed] = true
			end
		end
	end
end
refreshUnlockedFromAttribute()

local cratePanel = Instance.new("Frame")
cratePanel.Name = "KnifeCratePanel"
cratePanel.AnchorPoint = Vector2.new(0.5, 0.5)
cratePanel.Position = UDim2.fromScale(0.5, 0.5)
cratePanel.Size = UDim2.fromOffset(420, 390)
cratePanel.BackgroundColor3 = Color3.fromRGB(14, 18, 28)
cratePanel.BackgroundTransparency = 0.05
cratePanel.Visible = false
cratePanel.ZIndex = 20
cratePanel.Parent = hudGui
addCorner(cratePanel, 12)
addStroke(cratePanel, Color3.fromRGB(255, 195, 65), 1.8, 0.15)

local crateHeader = Instance.new("TextLabel")
crateHeader.BackgroundTransparency = 1
crateHeader.Position = UDim2.fromOffset(18, 12)
crateHeader.Size = UDim2.new(1, -70, 0, 28)
crateHeader.Font = Enum.Font.GothamBlack
crateHeader.Text = "CAIXA DE FACAS ($200)"
crateHeader.TextColor3 = Color3.fromRGB(255, 215, 95)
crateHeader.TextSize = 18
crateHeader.TextXAlignment = Enum.TextXAlignment.Left
crateHeader.ZIndex = 21
crateHeader.Parent = cratePanel

local crateCloseBtn = Instance.new("TextButton")
crateCloseBtn.AnchorPoint = Vector2.new(1, 0)
crateCloseBtn.Position = UDim2.new(1, -12, 0, 12)
crateCloseBtn.Size = UDim2.fromOffset(28, 28)
crateCloseBtn.BackgroundColor3 = Color3.fromRGB(190, 55, 70)
crateCloseBtn.Font = Enum.Font.GothamBold
crateCloseBtn.Text = "X"
crateCloseBtn.TextColor3 = Color3.fromRGB(255, 255, 255)
crateCloseBtn.TextSize = 14
crateCloseBtn.ZIndex = 21
crateCloseBtn.Parent = cratePanel
addCorner(crateCloseBtn, 6)

local crateCashLabel = Instance.new("TextLabel")
crateCashLabel.BackgroundTransparency = 1
crateCashLabel.Position = UDim2.fromOffset(18, 42)
crateCashLabel.Size = UDim2.new(1, -36, 0, 20)
crateCashLabel.Font = Enum.Font.GothamBold
crateCashLabel.Text = "Seu Cash: $0"
crateCashLabel.TextColor3 = Color3.fromRGB(115, 255, 160)
crateCashLabel.TextSize = 13
crateCashLabel.TextXAlignment = Enum.TextXAlignment.Left
crateCashLabel.ZIndex = 21
crateCashLabel.Parent = cratePanel

local openCrateBtn = Instance.new("TextButton")
openCrateBtn.Position = UDim2.fromOffset(18, 68)
openCrateBtn.Size = UDim2.new(1, -36, 0, 42)
openCrateBtn.BackgroundColor3 = Color3.fromRGB(235, 165, 35)
openCrateBtn.Font = Enum.Font.GothamBlack
openCrateBtn.Text = "COMPRAR & ABRIR CAIXA ($200)"
openCrateBtn.TextColor3 = Color3.fromRGB(16, 20, 28)
openCrateBtn.TextSize = 14
openCrateBtn.ZIndex = 21
openCrateBtn.Parent = cratePanel
addCorner(openCrateBtn, 8)

local crateStatusLabel = Instance.new("TextLabel")
crateStatusLabel.BackgroundTransparency = 1
crateStatusLabel.Position = UDim2.fromOffset(18, 114)
crateStatusLabel.Size = UDim2.new(1, -36, 0, 20)
crateStatusLabel.Font = Enum.Font.GothamSemibold
crateStatusLabel.Text = "Desbloqueie facas giratórias exclusivas!"
crateStatusLabel.TextColor3 = Color3.fromRGB(200, 215, 235)
crateStatusLabel.TextSize = 12
crateStatusLabel.ZIndex = 21
crateStatusLabel.Parent = cratePanel

local skinListFrame = Instance.new("Frame")
skinListFrame.Position = UDim2.fromOffset(18, 140)
skinListFrame.Size = UDim2.new(1, -36, 1, -154)
skinListFrame.BackgroundTransparency = 1
skinListFrame.ZIndex = 21
skinListFrame.Parent = cratePanel

local skinListLayout = Instance.new("UIListLayout")
skinListLayout.SortOrder = Enum.SortOrder.LayoutOrder
skinListLayout.Padding = UDim.new(0, 8)
skinListLayout.Parent = skinListFrame

local skinButtons = {}

local function refreshCrateUI()
	local cash = getPlayerCash()
	cashLabel.Text = string.format("CASH: $%d", cash)
	crateCashLabel.Text = string.format("Seu Cash: $%d", cash)

	local equipped = tostring(localPlayer:GetAttribute("KnifeSkin") or "Normal")
	for _, skin in ipairs(KNIFE_SKINS) do
		local entry = skinButtons[skin.Id]
		if entry then
			local isUnlocked = unlockedSkins[skin.Id] == true
			local isEquipped = (equipped == skin.Id)
			if isEquipped then
				entry.ActionBtn.Text = "EQUIPADO"
				entry.ActionBtn.BackgroundColor3 = Color3.fromRGB(55, 195, 120)
				entry.Stroke.Color = skin.Color
				entry.Stroke.Transparency = 0.05
			elseif isUnlocked then
				entry.ActionBtn.Text = "EQUIPAR"
				entry.ActionBtn.BackgroundColor3 = Color3.fromRGB(0, 155, 235)
				entry.Stroke.Color = Color3.fromRGB(80, 100, 130)
				entry.Stroke.Transparency = 0.35
			else
				entry.ActionBtn.Text = "BLOQUEADA"
				entry.ActionBtn.BackgroundColor3 = Color3.fromRGB(45, 50, 62)
				entry.Stroke.Color = Color3.fromRGB(50, 58, 72)
				entry.Stroke.Transparency = 0.55
			end
		end
	end
end

for idx, skin in ipairs(KNIFE_SKINS) do
	local row = Instance.new("Frame")
	row.LayoutOrder = idx
	row.Size = UDim2.new(1, 0, 0, 52)
	row.BackgroundColor3 = Color3.fromRGB(20, 26, 40)
	row.ZIndex = 21
	row.Parent = skinListFrame
	addCorner(row, 8)
	local rowStroke = addStroke(row, skin.Color, 1.3, 0.35)

	local swatch = Instance.new("Frame")
	swatch.Position = UDim2.fromOffset(10, 11)
	swatch.Size = UDim2.fromOffset(30, 30)
	swatch.BackgroundColor3 = skin.Color
	swatch.ZIndex = 22
	swatch.Parent = row
	addCorner(swatch, 6)

	local title = Instance.new("TextLabel")
	title.BackgroundTransparency = 1
	title.Position = UDim2.fromOffset(50, 6)
	title.Size = UDim2.new(1, -155, 0, 20)
	title.Font = Enum.Font.GothamBold
	title.Text = skin.Name
	title.TextColor3 = Color3.fromRGB(240, 246, 255)
	title.TextSize = 13
	title.TextXAlignment = Enum.TextXAlignment.Left
	title.ZIndex = 22
	title.Parent = row

	local desc = Instance.new("TextLabel")
	desc.BackgroundTransparency = 1
	desc.Position = UDim2.fromOffset(50, 26)
	desc.Size = UDim2.new(1, -155, 0, 18)
	desc.Font = Enum.Font.Gotham
	desc.Text = skin.Desc
	desc.TextColor3 = Color3.fromRGB(165, 180, 205)
	desc.TextSize = 11
	desc.TextXAlignment = Enum.TextXAlignment.Left
	desc.ZIndex = 22
	desc.Parent = row

	local actionBtn = Instance.new("TextButton")
	actionBtn.AnchorPoint = Vector2.new(1, 0.5)
	actionBtn.Position = UDim2.new(1, -10, 0.5, 0)
	actionBtn.Size = UDim2.fromOffset(92, 32)
	actionBtn.BackgroundColor3 = Color3.fromRGB(45, 50, 62)
	actionBtn.Font = Enum.Font.GothamBold
	actionBtn.Text = "BLOQUEADA"
	actionBtn.TextColor3 = Color3.fromRGB(255, 255, 255)
	actionBtn.TextSize = 11
	actionBtn.ZIndex = 22
	actionBtn.Parent = row
	addCorner(actionBtn, 6)

	actionBtn.Activated:Connect(function()
		if not unlockedSkins[skin.Id] then
			return
		end
		if crateEvent then
			crateEvent:FireServer({ Action = "Equip", SkinId = skin.Id })
		end
	end)

	skinButtons[skin.Id] = {
		Row = row,
		Stroke = rowStroke,
		ActionBtn = actionBtn,
	}
end

local function toggleCratePanel(forceState)
	local nextState = (forceState ~= nil) and forceState or (not cratePanel.Visible)
	cratePanel.Visible = nextState
	if nextState then
		refreshCrateUI()
		setCursorUnlocked(true)
	else
		setCursorUnlocked(false)
	end
end

crateToggleBtn.Activated:Connect(function()
	toggleCratePanel()
end)

crateCloseBtn.Activated:Connect(function()
	toggleCratePanel(false)
end)

openCrateBtn.Activated:Connect(function()
	if not crateEvent then
		crateStatusLabel.Text = "Sistema de caixas indisponível no momento."
		crateStatusLabel.TextColor3 = Color3.fromRGB(255, 110, 110)
		return
	end
	crateEvent:FireServer("OpenCrate")
end)

local function bindCrateRemote(remote)
	if not remote or not remote:IsA("RemoteEvent") then
		return
	end
	crateEvent = remote
	remote.OnClientEvent:Connect(function(payload)
		if typeof(payload) == "table" then
			if typeof(payload.UnlockedSkins) == "table" then
				for k, v in pairs(payload.UnlockedSkins) do
					if typeof(k) == "string" and v == true then
						unlockedSkins[k] = true
					elseif typeof(v) == "string" then
						unlockedSkins[v] = true
					end
				end
			end
			if payload.SkinId or payload.UnlockedSkin then
				local skinId = tostring(payload.SkinId or payload.UnlockedSkin)
				unlockedSkins[skinId] = true
				crateStatusLabel.Text = "Desbloqueado: " .. skinId .. "!"
				crateStatusLabel.TextColor3 = Color3.fromRGB(115, 255, 160)
				playSound("CrateOpen", 0.55, 1.05)
			elseif payload.Message or payload.Error then
				crateStatusLabel.Text = tostring(payload.Message or payload.Error)
				crateStatusLabel.TextColor3 = payload.Error and Color3.fromRGB(255, 110, 110) or Color3.fromRGB(255, 220, 95)
			end
		elseif typeof(payload) == "string" then
			crateStatusLabel.Text = payload
			crateStatusLabel.TextColor3 = Color3.fromRGB(255, 220, 95)
		end
		refreshCrateUI()
	end)
end

if crateEvent then
	bindCrateRemote(crateEvent)
else
	remotes.ChildAdded:Connect(function(child)
		if child.Name == "CrateEvent" and child:IsA("RemoteEvent") then
			bindCrateRemote(child)
		end
	end)
end

localPlayer:GetAttributeChangedSignal("Cash"):Connect(refreshCrateUI)
localPlayer:GetAttributeChangedSignal("UnlockedSkins"):Connect(function()
	refreshUnlockedFromAttribute()
	refreshCrateUI()
end)
localPlayer:GetAttributeChangedSignal("KnifeSkin"):Connect(refreshCrateUI)
refreshCrateUI()

-- 1. DYNAMIC CROSSHAIR & HITMARKER
local crosshairContainer = Instance.new("Frame")
crosshairContainer.Name = "Crosshair"
crosshairContainer.AnchorPoint = Vector2.new(0.5, 0.5)
crosshairContainer.Position = UDim2.fromScale(0.5, 0.5)
crosshairContainer.Size = UDim2.fromOffset(80, 80)
crosshairContainer.BackgroundTransparency = 1
crosshairContainer.Parent = hudGui

local centerDot = Instance.new("Frame")
centerDot.AnchorPoint = Vector2.new(0.5, 0.5)
centerDot.Position = UDim2.fromScale(0.5, 0.5)
centerDot.Size = UDim2.fromOffset(4, 4)
centerDot.BackgroundColor3 = Color3.fromRGB(255, 255, 255)
centerDot.BorderSizePixel = 0
centerDot.Parent = crosshairContainer
addCorner(centerDot, 4)

local function makeTick(name, size)
	local tick = Instance.new("Frame")
	tick.Name = name
	tick.AnchorPoint = Vector2.new(0.5, 0.5)
	tick.Size = size
	tick.BackgroundColor3 = Color3.fromRGB(230, 245, 255)
	tick.BorderSizePixel = 0
	tick.Parent = crosshairContainer
	addStroke(tick, Color3.fromRGB(0, 0, 0), 1, 0.45)
	return tick
end

local tickTop = makeTick("Top", UDim2.fromOffset(2, 9))
local tickBottom = makeTick("Bottom", UDim2.fromOffset(2, 9))
local tickLeft = makeTick("Left", UDim2.fromOffset(9, 2))
local tickRight = makeTick("Right", UDim2.fromOffset(9, 2))

-- Hitmarker X
local hitmarkerFrame = Instance.new("Frame")
hitmarkerFrame.Name = "Hitmarker"
hitmarkerFrame.AnchorPoint = Vector2.new(0.5, 0.5)
hitmarkerFrame.Position = UDim2.fromScale(0.5, 0.5)
hitmarkerFrame.Size = UDim2.fromOffset(36, 36)
hitmarkerFrame.BackgroundTransparency = 1
hitmarkerFrame.Visible = false
hitmarkerFrame.Parent = hudGui

local hitmarkerScale = Instance.new("UIScale")
hitmarkerScale.Scale = 1
hitmarkerScale.Parent = hitmarkerFrame

local hitLines = {}
local lineOffsets = {
	{ pos = UDim2.fromScale(0.28, 0.28), rot = 45 },
	{ pos = UDim2.fromScale(0.72, 0.28), rot = -45 },
	{ pos = UDim2.fromScale(0.28, 0.72), rot = -45 },
	{ pos = UDim2.fromScale(0.72, 0.72), rot = 45 },
}
for _, info in ipairs(lineOffsets) do
	local line = Instance.new("Frame")
	line.AnchorPoint = Vector2.new(0.5, 0.5)
	line.Position = info.pos
	line.Rotation = info.rot
	line.Size = UDim2.fromOffset(12, 3)
	line.BackgroundColor3 = Color3.fromRGB(255, 255, 255)
	line.BorderSizePixel = 0
	line.Parent = hitmarkerFrame
	table.insert(hitLines, line)
end

-- Floating Style Tags container below crosshair
local styleTagContainer = Instance.new("Frame")
styleTagContainer.Name = "StyleTags"
styleTagContainer.AnchorPoint = Vector2.new(0.5, 0)
styleTagContainer.Position = UDim2.new(0.5, 0, 0.5, 34)
styleTagContainer.Size = UDim2.fromOffset(280, 140)
styleTagContainer.BackgroundTransparency = 1
styleTagContainer.Parent = hudGui

local styleTagLayout = Instance.new("UIListLayout")
styleTagLayout.SortOrder = Enum.SortOrder.LayoutOrder
styleTagLayout.HorizontalAlignment = Enum.HorizontalAlignment.Center
styleTagLayout.Padding = UDim.new(0, 2)
styleTagLayout.Parent = styleTagContainer

local styleTagOrder = 0
local function pushStyleTag(text, color)
	styleTagOrder += 1
	local lbl = Instance.new("TextLabel")
	lbl.LayoutOrder = styleTagOrder
	lbl.Size = UDim2.fromOffset(260, 22)
	lbl.BackgroundTransparency = 1
	lbl.Font = Enum.Font.GothamBlack
	lbl.Text = text
	lbl.TextColor3 = color or Color3.fromRGB(255, 225, 75)
	lbl.TextSize = 16
	lbl.TextStrokeTransparency = 0.25
	lbl.TextStrokeColor3 = Color3.fromRGB(0, 0, 0)
	lbl.Parent = styleTagContainer

	task.delay(1.35, function()
		if not lbl.Parent then
			return
		end
		local t = TweenService:Create(lbl, TweenInfo.new(0.3), {
			TextTransparency = 1,
			TextStrokeTransparency = 1,
		})
		t:Play()
		t.Completed:Connect(function()
			if lbl.Parent then
				lbl:Destroy()
			end
		end)
	end)
end

local hitmarkerToken = 0
local function triggerHitmarker(isHeadshotOrKill, tags, points)
	hitmarkerToken += 1
	local token = hitmarkerToken

	local color = isHeadshotOrKill and Color3.fromRGB(255, 200, 50) or Color3.fromRGB(255, 255, 255)
	for _, line in ipairs(hitLines) do
		line.BackgroundColor3 = color
		line.BackgroundTransparency = 0
	end

	hitmarkerFrame.Visible = true
	hitmarkerScale.Scale = isHeadshotOrKill and 1.45 or 1.15
	TweenService:Create(hitmarkerScale, TweenInfo.new(0.18, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
		Scale = 0.85,
	}):Play()

	task.delay(0.2, function()
		if hitmarkerToken ~= token then
			return
		end
		for _, line in ipairs(hitLines) do
			TweenService:Create(line, TweenInfo.new(0.15), { BackgroundTransparency = 1 }):Play()
		end
		task.delay(0.16, function()
			if hitmarkerToken == token then
				hitmarkerFrame.Visible = false
			end
		end)
	end)

	if typeof(tags) == "table" then
		for _, tag in ipairs(tags) do
			local upper = string.upper(tostring(tag))
			local tagColor = Color3.fromRGB(255, 225, 75)
			if string.find(upper, "HEADSHOT") then
				tagColor = Color3.fromRGB(255, 75, 95)
			elseif string.find(upper, "BANKSHOT") then
				tagColor = Color3.fromRGB(0, 235, 255)
			elseif string.find(upper, "360") or string.find(upper, "SPIN") then
				tagColor = Color3.fromRGB(210, 120, 255)
			end
			pushStyleTag(upper, tagColor)
		end
	end

	if points and tonumber(points) and tonumber(points) > 0 then
		pushStyleTag("+" .. tostring(points), Color3.fromRGB(95, 255, 165))
	end
end

-- 2. TIER BADGE + STREAK COUNTER + DASH PILL (above hotbar)
local statusStrip = Instance.new("Frame")
statusStrip.Name = "TierAndDashStrip"
statusStrip.AnchorPoint = Vector2.new(0.5, 1)
statusStrip.Position = UDim2.new(0.5, 0, 1, -104)
statusStrip.Size = UDim2.fromOffset(540, 32)
statusStrip.BackgroundTransparency = 1
statusStrip.Parent = hudGui

local tierBadge = Instance.new("Frame")
tierBadge.Size = UDim2.fromOffset(310, 30)
tierBadge.Position = UDim2.fromOffset(0, 0)
tierBadge.BackgroundColor3 = Color3.fromRGB(14, 18, 28)
tierBadge.BackgroundTransparency = 0.15
tierBadge.Parent = statusStrip
addCorner(tierBadge, 8)
local tierStroke = addStroke(tierBadge, Color3.fromRGB(255, 200, 60), 1.3, 0.25)

local tierLabel = Instance.new("TextLabel")
tierLabel.BackgroundTransparency = 1
tierLabel.Size = UDim2.fromScale(1, 1)
tierLabel.Font = Enum.Font.GothamBlack
tierLabel.Text = "TIER: ROOKIE  |  STREAK: 0"
tierLabel.TextColor3 = Color3.fromRGB(255, 225, 110)
tierLabel.TextSize = 13
tierLabel.Parent = tierBadge

local dashBadge = Instance.new("Frame")
dashBadge.AnchorPoint = Vector2.new(1, 0)
dashBadge.Position = UDim2.new(1, 0, 0, 0)
dashBadge.Size = UDim2.fromOffset(215, 30)
dashBadge.BackgroundColor3 = Color3.fromRGB(14, 18, 28)
dashBadge.BackgroundTransparency = 0.15
dashBadge.ClipsDescendants = true
dashBadge.Parent = statusStrip
addCorner(dashBadge, 8)
local dashStroke = addStroke(dashBadge, Color3.fromRGB(0, 225, 255), 1.3, 0.25)

local dashFill = Instance.new("Frame")
dashFill.Size = UDim2.fromScale(1, 1)
dashFill.BackgroundColor3 = Color3.fromRGB(0, 195, 255)
dashFill.BackgroundTransparency = 0.72
dashFill.BorderSizePixel = 0
dashFill.Parent = dashBadge

local dashLabel = Instance.new("TextLabel")
dashLabel.BackgroundTransparency = 1
dashLabel.Size = UDim2.fromScale(1, 1)
dashLabel.Font = Enum.Font.GothamBold
dashLabel.Text = "[SHIFT / E] DASH READY"
dashLabel.TextColor3 = Color3.fromRGB(220, 248, 255)
dashLabel.TextSize = 12
dashLabel.Parent = dashBadge

local function refreshTierDisplay()
	tierLabel.Text = string.format("TIER: %s  |  STREAK: %d", string.upper(tostring(currentTierName)), currentStreak)
end

-- 3. WEAPON HOTBAR (bottom-center)
local hotbarFrame = Instance.new("Frame")
hotbarFrame.Name = "WeaponHotbar"
hotbarFrame.AnchorPoint = Vector2.new(0.5, 1)
hotbarFrame.Position = UDim2.new(0.5, 0, 1, -18)
hotbarFrame.Size = UDim2.fromOffset(540, 78)
hotbarFrame.BackgroundTransparency = 1
hotbarFrame.Parent = hudGui

local hotbarLayout = Instance.new("UIListLayout")
hotbarLayout.FillDirection = Enum.FillDirection.Horizontal
hotbarLayout.HorizontalAlignment = Enum.HorizontalAlignment.Center
hotbarLayout.VerticalAlignment = Enum.VerticalAlignment.Bottom
hotbarLayout.SortOrder = Enum.SortOrder.LayoutOrder
hotbarLayout.Padding = UDim.new(0, 10)
hotbarLayout.Parent = hotbarFrame

local weaponCards = {}
local rebuildViewmodel

local function selectWeapon(weaponId, notifyServer)
	if not weaponDefs[weaponId] then
		return
	end
	currentWeaponId = weaponId
	if weaponId ~= "PulseRail" then
		isAdsZooming = false
	end

	for id, card in pairs(weaponCards) do
		local isSelected = (id == weaponId)
		local def = weaponDefs[id]
		TweenService:Create(card.Frame, TweenInfo.new(0.15, Enum.EasingStyle.Quad), {
			Size = isSelected and UDim2.fromOffset(132, 74) or UDim2.fromOffset(124, 66),
			BackgroundColor3 = isSelected and Color3.fromRGB(24, 32, 50) or Color3.fromRGB(14, 18, 28),
		}):Play()
		card.Stroke.Color = isSelected and def.Color or Color3.fromRGB(70, 85, 110)
		card.Stroke.Thickness = isSelected and 2.2 or 1.2
		card.Stroke.Transparency = isSelected and 0.05 or 0.45
	end

	if rebuildViewmodel then
		rebuildViewmodel()
	end

	if notifyServer then
		switchWeaponEvent:FireServer(weaponId)
	end
end

for index, id in ipairs(WEAPON_ORDER) do
	local def = weaponDefs[id]

	local card = Instance.new("TextButton")
	card.Name = id .. "Card"
	card.LayoutOrder = index
	card.Size = UDim2.fromOffset(124, 66)
	card.BackgroundColor3 = Color3.fromRGB(14, 18, 28)
	card.BackgroundTransparency = 0.12
	card.AutoButtonColor = false
	card.Text = ""
	card.ClipsDescendants = true
	card.Parent = hotbarFrame
	addCorner(card, 10)
	local stroke = addStroke(card, def.Color, 1.2, 0.45)

	local cooldownSweep = Instance.new("Frame")
	cooldownSweep.Name = "CooldownSweep"
	cooldownSweep.AnchorPoint = Vector2.new(0, 1)
	cooldownSweep.Position = UDim2.fromScale(0, 1)
	cooldownSweep.Size = UDim2.fromScale(1, 0)
	cooldownSweep.BackgroundColor3 = def.Color
	cooldownSweep.BackgroundTransparency = 0.75
	cooldownSweep.BorderSizePixel = 0
	cooldownSweep.Parent = card

	local slotBadge = Instance.new("TextLabel")
	slotBadge.BackgroundColor3 = def.Color
	slotBadge.BackgroundTransparency = 0.2
	slotBadge.Position = UDim2.fromOffset(8, 8)
	slotBadge.Size = UDim2.fromOffset(20, 20)
	slotBadge.Font = Enum.Font.GothamBlack
	slotBadge.Text = tostring(index)
	slotBadge.TextColor3 = Color3.fromRGB(10, 14, 20)
	slotBadge.TextSize = 12
	slotBadge.Parent = card
	addCorner(slotBadge, 5)

	local nameLabel = Instance.new("TextLabel")
	nameLabel.BackgroundTransparency = 1
	nameLabel.Position = UDim2.fromOffset(8, 34)
	nameLabel.Size = UDim2.new(1, -16, 0, 26)
	nameLabel.Font = Enum.Font.GothamBold
	nameLabel.Text = def.Name
	nameLabel.TextColor3 = Color3.fromRGB(235, 245, 255)
	nameLabel.TextSize = 12
	nameLabel.TextWrapped = true
	nameLabel.TextXAlignment = Enum.TextXAlignment.Left
	nameLabel.Parent = card

	card.Activated:Connect(function()
		selectWeapon(id, true)
	end)

	weaponCards[id] = {
		Frame = card,
		Stroke = stroke,
		CooldownSweep = cooldownSweep,
	}
end

selectWeapon("PulseRail", false)

-- ============================================================================
-- 3D VISUAL EFFECTS (LOCAL SPECTACLE)
-- ============================================================================
local fxFolder = Workspace:FindFirstChild("ClientCombatFX")
if not fxFolder then
	fxFolder = Instance.new("Folder")
	fxFolder.Name = "ClientCombatFX"
	fxFolder.Parent = Workspace
end

local function spawnShockwaveRing(position, color, maxRadius, duration)
	local ring = Instance.new("Part")
	ring.Name = "ShockwaveRing"
	ring.Anchored = true
	ring.CanCollide = false
	ring.CanQuery = false
	ring.CanTouch = false
	ring.Shape = Enum.PartType.Cylinder
	ring.Material = Enum.Material.Neon
	ring.Color = color or Color3.fromRGB(0, 235, 255)
	ring.Transparency = 0.2
	ring.Size = Vector3.new(0.2, 1.5, 1.5)
	ring.CFrame = CFrame.new(position) * CFrame.Angles(0, 0, math.rad(90))
	ring.Parent = fxFolder

	local d = duration or 0.28
	local r = maxRadius or 8
	local tween = TweenService:Create(ring, TweenInfo.new(d, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
		Size = Vector3.new(0.08, r, r),
		Transparency = 1,
	})
	tween:Play()
	tween.Completed:Connect(function()
		if ring.Parent then
			ring:Destroy()
		end
	end)
end

local function spawnSparkBurst(position, color, count)
	local anchor = Instance.new("Part")
	anchor.Anchored = true
	anchor.CanCollide = false
	anchor.CanQuery = false
	anchor.CanTouch = false
	anchor.Transparency = 1
	anchor.Size = Vector3.new(0.2, 0.2, 0.2)
	anchor.Position = position
	anchor.Parent = fxFolder

	local emitter = Instance.new("ParticleEmitter")
	emitter.Color = ColorSequence.new(color or Color3.fromRGB(255, 195, 100), Color3.fromRGB(255, 245, 200))
	emitter.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.22),
		NumberSequenceKeypoint.new(1, 0),
	})
	emitter.Lifetime = NumberRange.new(0.12, 0.26)
	emitter.Speed = NumberRange.new(12, 28)
	emitter.SpreadAngle = Vector2.new(180, 180)
	emitter.LightEmission = 0.85
	emitter.Rate = 0
	emitter.Parent = anchor
	emitter:Emit(count or 12)

	task.delay(0.45, function()
		if anchor.Parent then
			anchor:Destroy()
		end
	end)
end

local function spawnBulletImpact(position, isBounced)
	local anchor = Instance.new("Part")
	anchor.Anchored = true
	anchor.CanCollide = false
	anchor.CanQuery = false
	anchor.CanTouch = false
	anchor.Transparency = 1
	anchor.Size = Vector3.new(0.2, 0.2, 0.2)
	anchor.Position = position
	anchor.Parent = fxFolder

	local sparks = Instance.new("ParticleEmitter")
	sparks.Color = ColorSequence.new(Color3.fromRGB(255, 215, 120), Color3.fromRGB(255, 130, 40))
	sparks.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.14),
		NumberSequenceKeypoint.new(1, 0),
	})
	sparks.Lifetime = NumberRange.new(0.1, 0.22)
	sparks.Speed = NumberRange.new(14, 30)
	sparks.SpreadAngle = Vector2.new(85, 85)
	sparks.Acceleration = Vector3.new(0, -35, 0)
	sparks.LightEmission = 0.9
	sparks.Rate = 0
	sparks.Parent = anchor
	sparks:Emit(isBounced and 10 or 7)

	local dust = Instance.new("ParticleEmitter")
	dust.Color = ColorSequence.new(Color3.fromRGB(165, 160, 150), Color3.fromRGB(95, 95, 95))
	dust.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.4),
		NumberSequenceKeypoint.new(1, 1.3),
	})
	dust.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.45),
		NumberSequenceKeypoint.new(1, 1),
	})
	dust.Lifetime = NumberRange.new(0.25, 0.45)
	dust.Speed = NumberRange.new(3, 8)
	dust.SpreadAngle = Vector2.new(120, 120)
	dust.Rate = 0
	dust.Parent = anchor
	dust:Emit(5)

	task.delay(0.55, function()
		if anchor.Parent then
			anchor:Destroy()
		end
	end)
end

local function spawnGrenadeExplosion(position)
	-- Expanding fireball sphere
	local fireball = Instance.new("Part")
	fireball.Name = "GrenadeFireball"
	fireball.Anchored = true
	fireball.CanCollide = false
	fireball.CanQuery = false
	fireball.CanTouch = false
	fireball.Shape = Enum.PartType.Ball
	fireball.Material = Enum.Material.Neon
	fireball.Color = Color3.fromRGB(255, 130, 35)
	fireball.Transparency = 0.15
	fireball.Size = Vector3.new(2, 2, 2)
	fireball.Position = position
	fireball.Parent = fxFolder

	local flash = Instance.new("PointLight")
	flash.Color = Color3.fromRGB(255, 155, 55)
	flash.Range = 28
	flash.Brightness = 5
	flash.Parent = fireball

	TweenService:Create(fireball, TweenInfo.new(0.32, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
		Size = Vector3.new(14, 14, 14),
		Transparency = 1,
	}):Play()
	TweenService:Create(flash, TweenInfo.new(0.35), { Brightness = 0 }):Play()

	-- Fire, smoke & debris particle burst
	local anchor = Instance.new("Part")
	anchor.Anchored = true
	anchor.CanCollide = false
	anchor.CanQuery = false
	anchor.CanTouch = false
	anchor.Transparency = 1
	anchor.Size = Vector3.new(0.2, 0.2, 0.2)
	anchor.Position = position
	anchor.Parent = fxFolder

	local fire = Instance.new("ParticleEmitter")
	fire.Color = ColorSequence.new({
		ColorSequenceKeypoint.new(0, Color3.fromRGB(255, 235, 140)),
		ColorSequenceKeypoint.new(0.45, Color3.fromRGB(255, 115, 25)),
		ColorSequenceKeypoint.new(1, Color3.fromRGB(80, 30, 15)),
	})
	fire.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 1.8),
		NumberSequenceKeypoint.new(0.5, 3.2),
		NumberSequenceKeypoint.new(1, 0.2),
	})
	fire.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.1),
		NumberSequenceKeypoint.new(1, 1),
	})
	fire.Lifetime = NumberRange.new(0.28, 0.55)
	fire.Speed = NumberRange.new(12, 34)
	fire.SpreadAngle = Vector2.new(180, 180)
	fire.LightEmission = 0.9
	fire.Rate = 0
	fire.Parent = anchor
	fire:Emit(28)

	local smoke = Instance.new("ParticleEmitter")
	smoke.Color = ColorSequence.new(Color3.fromRGB(70, 70, 72), Color3.fromRGB(35, 35, 38))
	smoke.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 2.2),
		NumberSequenceKeypoint.new(1, 6.5),
	})
	smoke.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.25),
		NumberSequenceKeypoint.new(1, 1),
	})
	smoke.Lifetime = NumberRange.new(0.7, 1.35)
	smoke.Speed = NumberRange.new(6, 20)
	smoke.SpreadAngle = Vector2.new(180, 180)
	smoke.Drag = 2.5
	smoke.Rate = 0
	smoke.Parent = anchor
	smoke:Emit(22)

	local debris = Instance.new("ParticleEmitter")
	debris.Color = ColorSequence.new(Color3.fromRGB(45, 42, 38), Color3.fromRGB(255, 165, 65))
	debris.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.28),
		NumberSequenceKeypoint.new(1, 0.05),
	})
	debris.Lifetime = NumberRange.new(0.35, 0.75)
	debris.Speed = NumberRange.new(25, 58)
	debris.SpreadAngle = Vector2.new(180, 180)
	debris.Acceleration = Vector3.new(0, -65, 0)
	debris.LightEmission = 0.4
	debris.Rate = 0
	debris.Parent = anchor
	debris:Emit(24)

	spawnShockwaveRing(position, Color3.fromRGB(255, 160, 65), 16, 0.32)

	task.delay(0.4, function()
		if fireball.Parent then
			fireball:Destroy()
		end
	end)
	task.delay(1.5, function()
		if anchor.Parent then
			anchor:Destroy()
		end
	end)
end

local function spawnBeamSegment(startPos, endPos, _color, thickness)
	local dist = (endPos - startPos).Magnitude
	if dist < 0.05 then
		return
	end
	local beam = Instance.new("Part")
	beam.Name = "BulletTracer"
	beam.Anchored = true
	beam.CanCollide = false
	beam.CanQuery = false
	beam.CanTouch = false
	beam.Material = Enum.Material.Neon
	beam.Color = Color3.fromRGB(255, 220, 145)
	beam.Transparency = 0.15
	local w = math.min(thickness or 0.055, 0.08)
	beam.Size = Vector3.new(w, w, dist)
	beam.CFrame = CFrame.lookAt(startPos, endPos) * CFrame.new(0, 0, -dist / 2)
	beam.Parent = fxFolder

	local tween = TweenService:Create(beam, TweenInfo.new(0.11, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
		Size = Vector3.new(0.015, 0.015, dist),
		Transparency = 1,
	})
	tween:Play()
	tween.Completed:Connect(function()
		if beam.Parent then
			beam:Destroy()
		end
	end)
end

local function spawnFloatingDamage(position, damage, isHeadshot, labelText)
	if not position then
		return
	end
	local anchor = Instance.new("Part")
	anchor.Anchored = true
	anchor.CanCollide = false
	anchor.CanQuery = false
	anchor.CanTouch = false
	anchor.Transparency = 1
	anchor.Size = Vector3.new(0.1, 0.1, 0.1)
	anchor.Position = position + Vector3.new(0, 1.5, 0)
	anchor.Parent = fxFolder

	local billboard = Instance.new("BillboardGui")
	billboard.Size = UDim2.fromOffset(160, 44)
	billboard.AlwaysOnTop = true
	billboard.MaxDistance = 260
	billboard.Parent = anchor

	local textLabel = Instance.new("TextLabel")
	textLabel.BackgroundTransparency = 1
	textLabel.Size = UDim2.fromScale(1, 1)
	textLabel.Font = Enum.Font.GothamBlack
	local suffix = isHeadshot and " HEADSHOT!" or (labelText and (" " .. labelText) or "")
	textLabel.Text = string.format("-%d%s", math.floor(tonumber(damage) or 0), suffix)
	textLabel.TextColor3 = isHeadshot and Color3.fromRGB(255, 210, 60) or Color3.fromRGB(255, 255, 255)
	textLabel.TextSize = isHeadshot and 22 or 18
	textLabel.TextStrokeTransparency = 0.2
	textLabel.TextStrokeColor3 = Color3.fromRGB(0, 0, 0)
	textLabel.Parent = billboard

	TweenService:Create(anchor, TweenInfo.new(0.85, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
		Position = anchor.Position + Vector3.new(0, 4.2, 0),
	}):Play()
	local fade = TweenService:Create(textLabel, TweenInfo.new(0.85, Enum.EasingStyle.Quad, Enum.EasingDirection.In), {
		TextTransparency = 1,
		TextStrokeTransparency = 1,
	})
	fade:Play()
	fade.Completed:Connect(function()
		if anchor.Parent then
			anchor:Destroy()
		end
	end)
end

-- Active Grenades tracked client-side
local activeDiscs = {}

local function spawnClientDisc(discId, position, velocity, _color)
	if activeDiscs[discId] and activeDiscs[discId].Part then
		activeDiscs[discId].Part:Destroy()
	end

	local grenade = Instance.new("Part")
	grenade.Name = "ClientGrenade"
	grenade.Anchored = true
	grenade.CanCollide = false
	grenade.CanQuery = false
	grenade.CanTouch = false
	grenade.Shape = Enum.PartType.Ball
	grenade.Material = Enum.Material.Metal
	grenade.Color = Color3.fromRGB(72, 88, 56) -- Olive-drab frag grenade
	grenade.Size = Vector3.new(1.15, 1.35, 1.15)
	grenade.CFrame = CFrame.new(position)
	grenade.Parent = fxFolder

	local fuseCap = Instance.new("Part")
	fuseCap.Anchored = true
	fuseCap.CanCollide = false
	fuseCap.CanQuery = false
	fuseCap.CanTouch = false
	fuseCap.Material = Enum.Material.Metal
	fuseCap.Color = Color3.fromRGB(160, 165, 170)
	fuseCap.Size = Vector3.new(0.45, 0.4, 0.45)
	fuseCap.CFrame = grenade.CFrame * CFrame.new(0, 0.72, 0)
	fuseCap.Parent = grenade

	local a0 = Instance.new("Attachment")
	a0.Position = Vector3.new(0, 0, -0.35)
	a0.Parent = grenade
	local a1 = Instance.new("Attachment")
	a1.Position = Vector3.new(0, 0, 0.35)
	a1.Parent = grenade

	local trail = Instance.new("Trail")
	trail.Attachment0 = a0
	trail.Attachment1 = a1
	trail.Color = ColorSequence.new(Color3.fromRGB(190, 190, 190), Color3.fromRGB(110, 110, 110))
	trail.Transparency = NumberSequence.new(0.45, 1)
	trail.Lifetime = 0.25
	trail.Parent = grenade

	activeDiscs[discId] = {
		Part = grenade,
		FuseCap = fuseCap,
		Position = position,
		Velocity = velocity or Vector3.zero,
		Color = grenade.Color,
		Spin = 0,
	}
end

-- ============================================================================
-- FIRST-PERSON 3D VIEWMODEL SYSTEM
-- ============================================================================
local viewmodelModel = nil
local viewmodelOffsets = {} -- { { Part = BasePart, Offset = CFrame, IsBlade = bool, IsMuzzle = bool } }
local viewmodelMuzzle = nil
local muzzleFlashUntil = 0

local vmRecoilZ = 0
local vmRecoilPitch = 0
local vmSlashProgress = 0 -- >0 during knife slash
local vmKnifeSpinAngle = 0
local vmWalkPhase = 0
local vmSwayX = 0
local vmSwayY = 0
local vmLastPitch = nil

local SKIN_STYLES = {
	Normal = {
		BladeColor = Color3.fromRGB(195, 205, 215),
		HandleColor = Color3.fromRGB(32, 34, 38),
		Material = Enum.Material.Metal,
		Reflectance = 0.25,
		GlowColor = nil,
		Spins = false,
	},
	KarambitSpin = {
		BladeColor = Color3.fromRGB(35, 190, 235),
		HandleColor = Color3.fromRGB(22, 26, 36),
		Material = Enum.Material.Metal,
		Reflectance = 0.35,
		GlowColor = Color3.fromRGB(0, 225, 255),
		Spins = true,
	},
	GoldTactical = {
		BladeColor = Color3.fromRGB(245, 195, 55),
		HandleColor = Color3.fromRGB(28, 24, 20),
		Material = Enum.Material.Metal,
		Reflectance = 0.45,
		GlowColor = Color3.fromRGB(255, 210, 75),
		Spins = true,
	},
	ShadowDamascus = {
		BladeColor = Color3.fromRGB(115, 55, 190),
		HandleColor = Color3.fromRGB(18, 16, 24),
		Material = Enum.Material.Metal,
		Reflectance = 0.3,
		GlowColor = Color3.fromRGB(165, 85, 255),
		Spins = true,
	},
}

local function makeVmPart(name, size, color, material, offsetCf, shape, partClass)
	local p = Instance.new(partClass or "Part")
	p.Name = name
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.CastShadow = false
	p.Size = size
	p.Color = color
	p.Material = material or Enum.Material.SmoothPlastic
	if shape and p:IsA("Part") then
		p.Shape = shape
	end
	p.Parent = viewmodelModel
	table.insert(viewmodelOffsets, {
		Part = p,
		Offset = offsetCf,
	})
	return p
end

local function makeVmWedge(name, size, color, material, offsetCf)
	return makeVmPart(name, size, color, material, offsetCf, nil, "WedgePart")
end

rebuildViewmodel = function()
	if viewmodelModel then
		viewmodelModel:Destroy()
		viewmodelModel = nil
	end
	viewmodelOffsets = {}
	viewmodelMuzzle = nil

	if not camera then
		return
	end

	viewmodelModel = Instance.new("Model")
	viewmodelModel.Name = "WeaponViewmodel"
	viewmodelModel.Parent = camera

	if currentWeaponId == "PulseRail" then
		-- Pistola Tática: ergonomic angled grip, trigger guard, rail frame, chamfered slide, cylinder barrel, tritium sights
		local gripCf = CFrame.new(0, -0.23, 0.28) * CFrame.Angles(math.rad(-16), 0, 0)
		makeVmPart("GripCore", Vector3.new(0.16, 0.40, 0.20), Color3.fromRGB(30, 32, 36), Enum.Material.Slate, gripCf)
		makeVmWedge("GripBackstrap", Vector3.new(0.14, 0.36, 0.08), Color3.fromRGB(26, 28, 32), Enum.Material.Slate, gripCf * CFrame.new(0, -0.01, 0.12) * CFrame.Angles(0, math.rad(180), 0))
		makeVmPart("MagBaseplate", Vector3.new(0.18, 0.04, 0.24), Color3.fromRGB(20, 22, 26), Enum.Material.Metal, gripCf * CFrame.new(0, -0.21, 0.01))

		-- Trigger guard & trigger
		makeVmPart("TriggerGuardBottom", Vector3.new(0.05, 0.03, 0.22), Color3.fromRGB(36, 38, 44), Enum.Material.SmoothPlastic, CFrame.new(0, -0.14, 0.06))
		makeVmPart("TriggerGuardFront", Vector3.new(0.05, 0.12, 0.03), Color3.fromRGB(36, 38, 44), Enum.Material.SmoothPlastic, CFrame.new(0, -0.08, -0.04) * CFrame.Angles(math.rad(18), 0, 0))
		makeVmPart("Trigger", Vector3.new(0.03, 0.09, 0.03), Color3.fromRGB(145, 150, 160), Enum.Material.Metal, CFrame.new(0, -0.07, 0.07) * CFrame.Angles(math.rad(-22), 0, 0))

		-- Metallic frame & underbarrel tactical rail
		makeVmPart("Frame", Vector3.new(0.18, 0.09, 0.72), Color3.fromRGB(44, 48, 56), Enum.Material.Metal, CFrame.new(0, -0.01, 0.02))
		makeVmPart("TacRailBase", Vector3.new(0.12, 0.035, 0.26), Color3.fromRGB(32, 35, 42), Enum.Material.Metal, CFrame.new(0, -0.065, -0.20))
		for i = 0, 2 do
			makeVmPart("TacRailNotch" .. i, Vector3.new(0.13, 0.015, 0.03), Color3.fromRGB(22, 24, 28), Enum.Material.Metal, CFrame.new(0, -0.082, -0.12 - i * 0.07))
		end

		-- Chamfered slide, ejection port & rear serrations
		makeVmPart("SlideMain", Vector3.new(0.19, 0.12, 0.76), Color3.fromRGB(68, 74, 84), Enum.Material.Metal, CFrame.new(0, 0.09, 0.01))
		makeVmWedge("SlideChamferL", Vector3.new(0.04, 0.04, 0.74), Color3.fromRGB(78, 84, 96), Enum.Material.Metal, CFrame.new(-0.075, 0.17, 0.01) * CFrame.Angles(0, 0, math.rad(90)))
		makeVmWedge("SlideChamferR", Vector3.new(0.04, 0.04, 0.74), Color3.fromRGB(78, 84, 96), Enum.Material.Metal, CFrame.new(0.075, 0.17, 0.01) * CFrame.Angles(0, 0, math.rad(-90)))
		makeVmPart("SlideTop", Vector3.new(0.11, 0.04, 0.74), Color3.fromRGB(62, 68, 78), Enum.Material.Metal, CFrame.new(0, 0.17, 0.01))
		makeVmPart("EjectionPort", Vector3.new(0.025, 0.06, 0.18), Color3.fromRGB(26, 28, 32), Enum.Material.Metal, CFrame.new(0.09, 0.11, -0.04))
		for i = 0, 4 do
			makeVmPart("Serration" .. i, Vector3.new(0.202, 0.09, 0.018), Color3.fromRGB(45, 50, 58), Enum.Material.Metal, CFrame.new(0, 0.09, 0.22 + i * 0.034))
		end

		-- Cylindrical barrel extending slightly + recoil guide rod
		makeVmPart("Barrel", Vector3.new(0.26, 0.085, 0.085), Color3.fromRGB(30, 32, 36), Enum.Material.Metal, CFrame.new(0, 0.09, -0.34) * CFrame.Angles(0, math.rad(90), 0), Enum.PartType.Cylinder)
		makeVmPart("BarrelBore", Vector3.new(0.02, 0.055, 0.055), Color3.fromRGB(10, 10, 12), Enum.Material.SmoothPlastic, CFrame.new(0, 0.09, -0.465) * CFrame.Angles(0, math.rad(90), 0), Enum.PartType.Cylinder)
		makeVmPart("GuideRod", Vector3.new(0.10, 0.045, 0.045), Color3.fromRGB(140, 145, 155), Enum.Material.Metal, CFrame.new(0, 0.01, -0.36) * CFrame.Angles(0, math.rad(90), 0), Enum.PartType.Cylinder)

		-- Glowing tritium front & rear iron sights
		makeVmPart("FrontSightPost", Vector3.new(0.028, 0.042, 0.045), Color3.fromRGB(30, 32, 36), Enum.Material.Metal, CFrame.new(0, 0.205, -0.32))
		makeVmPart("FrontTritium", Vector3.new(0.02, 0.02, 0.02), Color3.fromRGB(90, 255, 140), Enum.Material.Neon, CFrame.new(0, 0.212, -0.305))
		makeVmPart("RearSightL", Vector3.new(0.035, 0.04, 0.045), Color3.fromRGB(30, 32, 36), Enum.Material.Metal, CFrame.new(-0.045, 0.205, 0.33))
		makeVmPart("RearSightR", Vector3.new(0.035, 0.04, 0.045), Color3.fromRGB(30, 32, 36), Enum.Material.Metal, CFrame.new(0.045, 0.205, 0.33))
		makeVmPart("RearTritiumL", Vector3.new(0.018, 0.018, 0.018), Color3.fromRGB(90, 255, 140), Enum.Material.Neon, CFrame.new(-0.045, 0.21, 0.35))
		makeVmPart("RearTritiumR", Vector3.new(0.018, 0.018, 0.018), Color3.fromRGB(90, 255, 140), Enum.Material.Neon, CFrame.new(0.045, 0.21, 0.35))

		local muzzle = makeVmPart("MuzzleFlash", Vector3.new(0.32, 0.32, 0.22), Color3.fromRGB(255, 200, 95), Enum.Material.Neon, CFrame.new(0, 0.09, -0.60))
		muzzle.Transparency = 1
		viewmodelMuzzle = muzzle

	elseif currentWeaponId == "ScatterCannon" then
		-- Espingarda Tática: sculpted stock & angled grip, receiver, cylinder barrel & mag tube, ribbed pump, bead sight, shell holder
		makeVmPart("StockBody", Vector3.new(0.16, 0.22, 0.58), Color3.fromRGB(34, 36, 40), Enum.Material.Slate, CFrame.new(0, -0.09, 0.62) * CFrame.Angles(math.rad(-6), 0, 0))
		makeVmWedge("StockComb", Vector3.new(0.14, 0.10, 0.44), Color3.fromRGB(38, 40, 45), Enum.Material.Slate, CFrame.new(0, 0.05, 0.62) * CFrame.Angles(math.rad(-6), 0, 0))
		makeVmPart("Buttpad", Vector3.new(0.17, 0.25, 0.05), Color3.fromRGB(20, 22, 24), Enum.Material.SmoothPlastic, CFrame.new(0, -0.11, 0.91) * CFrame.Angles(math.rad(-6), 0, 0))

		local gripCf = CFrame.new(0, -0.17, 0.34) * CFrame.Angles(math.rad(-22), 0, 0)
		makeVmPart("Grip", Vector3.new(0.14, 0.28, 0.16), Color3.fromRGB(30, 32, 36), Enum.Material.Slate, gripCf)
		makeVmWedge("GripContour", Vector3.new(0.12, 0.24, 0.06), Color3.fromRGB(26, 28, 32), Enum.Material.Slate, gripCf * CFrame.new(0, 0, 0.09) * CFrame.Angles(0, math.rad(180), 0))
		makeVmPart("TriggerGuard", Vector3.new(0.04, 0.09, 0.16), Color3.fromRGB(38, 40, 46), Enum.Material.Metal, CFrame.new(0, -0.10, 0.18))

		-- Receiver with chamfered top & ejection port
		makeVmPart("Receiver", Vector3.new(0.21, 0.20, 0.68), Color3.fromRGB(52, 56, 64), Enum.Material.Metal, CFrame.new(0, 0.02, 0.04))
		makeVmWedge("ReceiverBevelL", Vector3.new(0.04, 0.04, 0.66), Color3.fromRGB(62, 66, 74), Enum.Material.Metal, CFrame.new(-0.085, 0.13, 0.04) * CFrame.Angles(0, 0, math.rad(90)))
		makeVmWedge("ReceiverBevelR", Vector3.new(0.04, 0.04, 0.66), Color3.fromRGB(62, 66, 74), Enum.Material.Metal, CFrame.new(0.085, 0.13, 0.04) * CFrame.Angles(0, 0, math.rad(-90)))
		makeVmPart("EjectionPort", Vector3.new(0.02, 0.07, 0.24), Color3.fromRGB(24, 26, 30), Enum.Material.Metal, CFrame.new(0.10, 0.04, -0.02))

		-- Side shell-holder accent (4 shells on left side of receiver)
		makeVmPart("ShellHolderPlate", Vector3.new(0.03, 0.11, 0.34), Color3.fromRGB(24, 26, 30), Enum.Material.SmoothPlastic, CFrame.new(-0.115, 0.02, 0.06))
		for i = 0, 3 do
			local shellZ = -0.06 + i * 0.08
			makeVmPart("ShellBody" .. i, Vector3.new(0.11, 0.045, 0.045), Color3.fromRGB(165, 36, 36), Enum.Material.SmoothPlastic, CFrame.new(-0.135, 0.025, shellZ) * CFrame.Angles(0, 0, math.rad(90)), Enum.PartType.Cylinder)
			makeVmPart("ShellBrass" .. i, Vector3.new(0.03, 0.048, 0.048), Color3.fromRGB(215, 175, 70), Enum.Material.Metal, CFrame.new(-0.135, -0.03, shellZ) * CFrame.Angles(0, 0, math.rad(90)), Enum.PartType.Cylinder)
		end

		-- Cylindrical main barrel + cylindrical underbarrel tube magazine + clamp
		makeVmPart("Barrel", Vector3.new(1.36, 0.105, 0.105), Color3.fromRGB(36, 38, 44), Enum.Material.Metal, CFrame.new(0, 0.08, -0.94) * CFrame.Angles(0, math.rad(90), 0), Enum.PartType.Cylinder)
		makeVmPart("BarrelBore", Vector3.new(0.02, 0.07, 0.07), Color3.fromRGB(10, 10, 12), Enum.Material.SmoothPlastic, CFrame.new(0, 0.08, -1.615) * CFrame.Angles(0, math.rad(90), 0), Enum.PartType.Cylinder)
		makeVmPart("MagTube", Vector3.new(1.10, 0.088, 0.088), Color3.fromRGB(48, 52, 58), Enum.Material.Metal, CFrame.new(0, -0.02, -0.82) * CFrame.Angles(0, math.rad(90), 0), Enum.PartType.Cylinder)
		makeVmPart("BarrelClamp", Vector3.new(0.11, 0.18, 0.06), Color3.fromRGB(30, 32, 36), Enum.Material.Metal, CFrame.new(0, 0.03, -1.32))

		-- Ribbed pump-action forend
		makeVmPart("PumpBody", Vector3.new(0.46, 0.14, 0.14), Color3.fromRGB(28, 30, 34), Enum.Material.Slate, CFrame.new(0, -0.03, -0.66) * CFrame.Angles(0, math.rad(90), 0), Enum.PartType.Cylinder)
		for i = 0, 5 do
			makeVmPart("PumpRib" .. i, Vector3.new(0.024, 0.155, 0.155), Color3.fromRGB(20, 22, 26), Enum.Material.SmoothPlastic, CFrame.new(0, -0.03, -0.49 - i * 0.068) * CFrame.Angles(0, math.rad(90), 0), Enum.PartType.Cylinder)
		end

		-- Iron sight bead
		makeVmPart("FrontSightBase", Vector3.new(0.04, 0.03, 0.06), Color3.fromRGB(36, 38, 44), Enum.Material.Metal, CFrame.new(0, 0.14, -1.55))
		makeVmPart("FrontSightBead", Vector3.new(0.028, 0.028, 0.028), Color3.fromRGB(255, 195, 70), Enum.Material.Neon, CFrame.new(0, 0.165, -1.56), Enum.PartType.Ball)

		local muzzle = makeVmPart("MuzzleFlash", Vector3.new(0.45, 0.45, 0.28), Color3.fromRGB(255, 185, 80), Enum.Material.Neon, CFrame.new(0, 0.08, -1.68))
		muzzle.Transparency = 1
		viewmodelMuzzle = muzzle

	elseif currentWeaponId == "RicochetDisc" then
		-- Granada: cylindrical + rounded ball caps, segmented grip bands, fuse neck, curved spoon lever, metallic pull-ring
		local olive = Color3.fromRGB(70, 88, 54)
		local darkOlive = Color3.fromRGB(48, 62, 38)
		makeVmPart("BodyCenter", Vector3.new(0.22, 0.34, 0.34), olive, Enum.Material.Metal, CFrame.new(0, 0, 0) * CFrame.Angles(0, 0, math.rad(90)), Enum.PartType.Cylinder)
		makeVmPart("BodyCapTop", Vector3.new(0.34, 0.24, 0.34), olive, Enum.Material.Metal, CFrame.new(0, 0.10, 0), Enum.PartType.Ball)
		makeVmPart("BodyCapBot", Vector3.new(0.34, 0.24, 0.34), olive, Enum.Material.Metal, CFrame.new(0, -0.10, 0), Enum.PartType.Ball)

		-- Segmented grip bands
		for i = -1, 1 do
			makeVmPart("GripBand" .. i, Vector3.new(0.032, 0.355, 0.355), darkOlive, Enum.Material.Slate, CFrame.new(0, i * 0.075, 0) * CFrame.Angles(0, 0, math.rad(90)), Enum.PartType.Cylinder)
		end

		-- Top fuse neck & striker head
		makeVmPart("FuseNeck", Vector3.new(0.12, 0.14, 0.14), Color3.fromRGB(165, 170, 178), Enum.Material.Metal, CFrame.new(0, 0.24, 0) * CFrame.Angles(0, 0, math.rad(90)), Enum.PartType.Cylinder)
		makeVmPart("FuseHead", Vector3.new(0.16, 0.07, 0.12), Color3.fromRGB(145, 150, 158), Enum.Material.Metal, CFrame.new(0.02, 0.31, 0))

		-- Curved spoon lever
		makeVmPart("SpoonTop", Vector3.new(0.11, 0.028, 0.08), Color3.fromRGB(130, 136, 144), Enum.Material.Metal, CFrame.new(0.11, 0.30, 0) * CFrame.Angles(0, 0, math.rad(-22)))
		makeVmPart("SpoonMid", Vector3.new(0.028, 0.18, 0.08), Color3.fromRGB(130, 136, 144), Enum.Material.Metal, CFrame.new(0.18, 0.18, 0) * CFrame.Angles(0, 0, math.rad(-10)))
		makeVmPart("SpoonTip", Vector3.new(0.028, 0.16, 0.075), Color3.fromRGB(120, 126, 134), Enum.Material.Metal, CFrame.new(0.19, 0.02, 0) * CFrame.Angles(0, 0, math.rad(8)))

		-- Metallic pull-ring (4-segment ring loop + safety pin)
		makeVmPart("SafetyPin", Vector3.new(0.09, 0.02, 0.02), Color3.fromRGB(205, 210, 218), Enum.Material.Metal, CFrame.new(-0.06, 0.28, 0) * CFrame.Angles(0, 0, math.rad(90)), Enum.PartType.Cylinder)
		local ringCenter = CFrame.new(-0.14, 0.26, 0) * CFrame.Angles(0, math.rad(15), math.rad(20))
		local ringColor = Color3.fromRGB(215, 220, 228)
		for i = 0, 7 do
			local a = (i / 8) * math.pi * 2
			local r = 0.055
			makeVmPart("PullRing" .. i, Vector3.new(0.048, 0.018, 0.018), ringColor, Enum.Material.Metal, ringCenter * CFrame.new(math.cos(a) * r, math.sin(a) * r, 0) * CFrame.Angles(0, 0, a + math.pi * 0.5))
		end

	elseif currentWeaponId == "DashBlade" then
		-- Faca de Mão: ergonomic contoured handle with finger grooves, crossguard, tapered WedgePart blade + karambit ring for crate skins
		local skinId = tostring(localPlayer:GetAttribute("KnifeSkin") or "Normal")
		local style = SKIN_STYLES[skinId] or SKIN_STYLES.Normal

		-- Contoured handle with finger grooves
		makeVmPart("HandleCore", Vector3.new(0.10, 0.12, 0.42), style.HandleColor, Enum.Material.SmoothPlastic, CFrame.new(0, -0.01, 0.28))
		for i = 0, 3 do
			makeVmPart("GripGroove" .. i, Vector3.new(0.115, 0.135, 0.032), Color3.fromRGB(16, 18, 22), Enum.Material.Slate, CFrame.new(0, -0.015, 0.16 + i * 0.08))
		end
		makeVmPart("Pommel", Vector3.new(0.11, 0.13, 0.06), Color3.fromRGB(54, 58, 66), Enum.Material.Metal, CFrame.new(0, -0.01, 0.51))

		-- Metallic crossguard / bolster
		makeVmPart("Guard", Vector3.new(0.18, 0.20, 0.05), Color3.fromRGB(64, 68, 76), Enum.Material.Metal, CFrame.new(0, 0, 0.05))
		makeVmWedge("GuardChamferTop", Vector3.new(0.16, 0.05, 0.05), Color3.fromRGB(76, 80, 90), Enum.Material.Metal, CFrame.new(0, 0.12, 0.05))

		-- Tapered blade: main body + bevel spine + WedgePart tip
		local blade = makeVmPart("Blade", Vector3.new(0.036, 0.15, 0.58), style.BladeColor, style.Material, CFrame.new(0, 0.01, -0.26))
		blade.Reflectance = style.Reflectance
		local bladeTip = makeVmWedge("BladeTip", Vector3.new(0.034, 0.15, 0.24), style.BladeColor, style.Material, CFrame.new(0, 0.01, -0.67))
		bladeTip.Reflectance = style.Reflectance
		local bladeSpine = makeVmWedge("BladeSpine", Vector3.new(0.022, 0.04, 0.58), Color3.fromRGB(140, 146, 156), Enum.Material.Metal, CFrame.new(0, 0.10, -0.26) * CFrame.Angles(0, math.rad(180), 0))
		bladeSpine.Reflectance = style.Reflectance

		if style.GlowColor then
			local edge = makeVmPart("BladeEdge", Vector3.new(0.042, 0.032, 0.58), style.GlowColor, Enum.Material.Neon, CFrame.new(0, -0.06, -0.26))
			edge.Transparency = 0.2
			local tipEdge = makeVmWedge("BladeTipEdge", Vector3.new(0.04, 0.032, 0.22), style.GlowColor, Enum.Material.Neon, CFrame.new(0, -0.055, -0.66))
			tipEdge.Transparency = 0.2
			local light = Instance.new("PointLight")
			light.Color = style.GlowColor
			light.Range = 5
			light.Brightness = 1.4
			light.Parent = blade
		end

		-- Curved karambit ring at pommel for KarambitSpin / GoldTactical / ShadowDamascus
		if skinId == "KarambitSpin" or skinId == "GoldTactical" or skinId == "ShadowDamascus" then
			local ringCenter = CFrame.new(0, -0.02, 0.61)
			local ringColor = style.GlowColor or Color3.fromRGB(200, 205, 215)
			for i = 0, 7 do
				local a = (i / 8) * math.pi * 2
				local r = 0.075
				local seg = makeVmPart("KarambitRing" .. i, Vector3.new(0.035, 0.024, 0.062), ringColor, Enum.Material.Metal, ringCenter * CFrame.new(0, math.sin(a) * r, math.cos(a) * r) * CFrame.Angles(-a, 0, 0))
				seg.Reflectance = style.Reflectance
			end
		end
	end
end

rebuildViewmodel()
localPlayer:GetAttributeChangedSignal("KnifeSkin"):Connect(function()
	if currentWeaponId == "DashBlade" then
		rebuildViewmodel()
	end
end)

-- ============================================================================
-- COMBAT ACTIONS (FIRE, DASH, DOUBLE JUMP, SWITCH)
-- ============================================================================
local function tryFire()
	if cursorUnlocked then
		return
	end

	local character = localPlayer.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if not humanoid or humanoid.Health <= 0 then
		return
	end

	local def = weaponDefs[currentWeaponId]
	local cooldown = def.FireRate or def.Cooldown or 0.85
	if localPlayer:GetAttribute("Overcharged") == true then
		cooldown *= 0.7
	end
	local now = os.clock()
	local last = weaponLastFired[currentWeaponId] or -10
	if now - last < cooldown then
		return
	end
	weaponLastFired[currentWeaponId] = now

	-- Cooldown sweep UI
	local card = weaponCards[currentWeaponId]
	if card then
		card.CooldownSweep.Size = UDim2.fromScale(1, 1)
		TweenService:Create(card.CooldownSweep, TweenInfo.new(cooldown, Enum.EasingStyle.Linear), {
			Size = UDim2.fromScale(1, 0),
		}):Play()
	end

	-- Calculate camera ray & style metadata
	local origin = camera.CFrame.Position
	local direction = camera.CFrame.LookVector
	local spinDegrees = getAccumulatedSpinDegrees(now)

	-- Local juice: recoil, crosshair bloom, viewmodel kick/slash, audio
	recoilPitch += def.Recoil * 0.45 * (isAdsZooming and 0.6 or 1.0)
	recoilYaw += (math.random() - 0.5) * def.Recoil * 0.25
	shakeIntensity = math.min(shakeIntensity + def.Recoil * 0.12, 1.0)
	crosshairBloom = math.min(crosshairBloom + def.Bloom, 24)

	if currentWeaponId == "DashBlade" then
		vmSlashProgress = 1.0
	else
		vmRecoilZ = math.min(vmRecoilZ + (currentWeaponId == "ScatterCannon" and 0.36 or 0.22), 0.45)
		vmRecoilPitch = math.min(vmRecoilPitch + (currentWeaponId == "ScatterCannon" and 16 or 10), 22)
		if viewmodelMuzzle then
			muzzleFlashUntil = now + 0.055
		end
	end

	local pitch = 0.96 + math.random() * 0.08
	if currentWeaponId == "ScatterCannon" then
		pitch = 0.72 + math.random() * 0.06
	end
	playSound(currentWeaponId, 0.48, pitch)

	fireWeaponEvent:FireServer(currentWeaponId, origin, direction, spinDegrees)
end

local function tryAirDash()
	local now = os.clock()
	if now - lastDashTime < DASH_COOLDOWN then
		return
	end

	local character = localPlayer.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if not root or not humanoid or humanoid.Health <= 0 then
		return
	end

	lastDashTime = now

	local moveDir = humanoid.MoveDirection
	if moveDir.Magnitude < 0.1 then
		local camLook = camera.CFrame.LookVector
		moveDir = Vector3.new(camLook.X, 0, camLook.Z).Unit
	else
		moveDir = moveDir.Unit
	end

	-- Local velocity burst + FOV punch
	local currentVel = root.AssemblyLinearVelocity
	root.AssemblyLinearVelocity = Vector3.new(moveDir.X * 82, math.max(currentVel.Y, 16), moveDir.Z * 82)
	fovPunchOffset = math.min(fovPunchOffset + 9, 14)
	shakeIntensity = math.min(shakeIntensity + 0.35, 1.5)
	playSound("Dash", 0.5, 1.15)
	spawnShockwaveRing(root.Position, Color3.fromRGB(0, 235, 255), 7, 0.25)

	dashEvent:FireServer(moveDir)
end

-- Double Jump Hook
UserInputService.JumpRequest:Connect(function()
	local character = localPlayer.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	local root = character and character:FindFirstChild("HumanoidRootPart")
	if not humanoid or not root or humanoid.Health <= 0 then
		return
	end

	if humanoid:GetState() == Enum.HumanoidStateType.Freefall and doubleJumpAvailable then
		doubleJumpAvailable = false
		local vel = root.AssemblyLinearVelocity
		root.AssemblyLinearVelocity = Vector3.new(vel.X, math.max(humanoid.JumpPower * 1.15, 58), vel.Z)
		humanoid:ChangeState(Enum.HumanoidStateType.Jumping)
		spawnShockwaveRing(root.Position - Vector3.new(0, 2.5, 0), Color3.fromRGB(110, 245, 255), 6.5, 0.24)
		playSound("DoubleJump", 0.4, 1.3)
	end
end)

local function bindCharacter(character)
	doubleJumpAvailable = true
	local humanoid = character:WaitForChild("Humanoid", 5)
	if humanoid then
		humanoid.StateChanged:Connect(function(_, newState)
			if newState == Enum.HumanoidStateType.Landed or newState == Enum.HumanoidStateType.Running then
				doubleJumpAvailable = true
			end
		end)
	end
end

if localPlayer.Character then
	bindCharacter(localPlayer.Character)
end
localPlayer.CharacterAdded:Connect(bindCharacter)

-- Input Listeners
UserInputService.InputBegan:Connect(function(input, gameProcessed)
	if UserInputService:GetFocusedTextBox() then
		return
	end

	if input.KeyCode == Enum.KeyCode.LeftAlt or input.KeyCode == Enum.KeyCode.RightAlt then
		if cratePanel.Visible then
			cratePanel.Visible = false
		end
		setCursorUnlocked(not cursorUnlocked)
		return
	end

	if gameProcessed then
		return
	end

	if input.KeyCode == Enum.KeyCode.B then
		toggleCratePanel()
		return
	end

	if input.UserInputType == Enum.UserInputType.MouseButton1 then
		if not cursorUnlocked then
			tryFire()
		end
	elseif input.UserInputType == Enum.UserInputType.MouseButton2 then
		if not cursorUnlocked and currentWeaponId == "PulseRail" then
			isAdsZooming = true
		end
	elseif input.KeyCode == Enum.KeyCode.One then
		selectWeapon(WEAPON_ORDER[1] or "PulseRail", true)
	elseif input.KeyCode == Enum.KeyCode.Two then
		selectWeapon(WEAPON_ORDER[2] or "ScatterCannon", true)
	elseif input.KeyCode == Enum.KeyCode.Three then
		selectWeapon(WEAPON_ORDER[3] or "RicochetDisc", true)
	elseif input.KeyCode == Enum.KeyCode.Four then
		selectWeapon(WEAPON_ORDER[4] or "DashBlade", true)
	elseif input.KeyCode == Enum.KeyCode.LeftShift or input.KeyCode == Enum.KeyCode.E then
		tryAirDash()
	end
end)

UserInputService.InputEnded:Connect(function(input)
	if input.UserInputType == Enum.UserInputType.MouseButton2 then
		isAdsZooming = false
	end
end)

-- ============================================================================
-- SERVER REMOTE LISTENERS
-- ============================================================================
combatFXEvent.OnClientEvent:Connect(function(fxType, data)
	local payload = typeof(data) == "table" and data or {}

	if fxType == "Beam" then
		local color = payload.Color or Color3.fromRGB(255, 220, 145)
		local segments = payload.Segments
		if typeof(segments) == "table" and #segments > 0 then
			for _, seg in ipairs(segments) do
				local segOrigin = seg.Origin
				local segHitPos = seg.HitPos
				if segOrigin and segHitPos then
					spawnBeamSegment(segOrigin, segHitPos, color, payload.Thickness)
					spawnBulletImpact(segHitPos, seg.Bounced)
					if seg.Bounced then
						playSound("Ricochet", 0.28, 1.18)
					end
				end
			end
		elseif typeof(payload.Points) == "table" and #payload.Points >= 2 then
			local points = payload.Points
			for i = 1, #points - 1 do
				spawnBeamSegment(points[i], points[i + 1], color, payload.Thickness)
				if i > 1 then
					spawnBulletImpact(points[i], true)
					playSound("Ricochet", 0.28, 1.18)
				end
			end
			spawnBulletImpact(points[#points], false)
		elseif payload.StartPos and payload.EndPos then
			spawnBeamSegment(payload.StartPos, payload.EndPos, color, payload.Thickness)
			spawnBulletImpact(payload.EndPos, false)
		end

		if payload.Damage and payload.HitPos then
			spawnFloatingDamage(payload.HitPos, payload.Damage, payload.Headshot, payload.Label)
		end

	elseif fxType == "DiscSpawn" then
		local id = payload.Id or payload.DiscId or tostring(os.clock())
		if payload.Position then
			spawnClientDisc(id, payload.Position, payload.Velocity, payload.Color)
		end

	elseif fxType == "DiscBounce" then
		local id = payload.Id or payload.DiscId
		local disc = id ~= nil and activeDiscs[id] or nil
		if disc then
			if payload.Position then
				disc.Position = payload.Position
			end
			if payload.Velocity then
				disc.Velocity = payload.Velocity
			end
		end
		if payload.Position then
			spawnSparkBurst(payload.Position, Color3.fromRGB(220, 210, 180), 8)
			playSound("DiscBounce", 0.38, 1.35 + math.random() * 0.1)
		end

	elseif fxType == "DiscExplode" then
		local id = payload.Id or payload.DiscId
		local disc = id ~= nil and activeDiscs[id] or nil
		local pos = payload.Position or (disc and disc.Position)
		if disc then
			if disc.Part then
				disc.Part:Destroy()
			end
			activeDiscs[id] = nil
		end
		if pos then
			spawnGrenadeExplosion(pos)
			playSound("DiscExplode", 0.72, 0.95 + math.random() * 0.1)
		end
		if payload.Damage and payload.HitPos then
			spawnFloatingDamage(payload.HitPos, payload.Damage, payload.Headshot, payload.Label)
		end

	elseif fxType == "Dash" then
		local pos = payload.Origin or payload.Position
		if pos then
			spawnShockwaveRing(pos, Color3.fromRGB(0, 225, 255), 7, 0.25)
			spawnSparkBurst(pos, Color3.fromRGB(0, 225, 255), 10)
		end

	elseif fxType == "Slash" then
		local pos = payload.Origin or payload.Position
		local dir = payload.Direction or Vector3.new(0, 0, -1)
		if pos then
			local arc = Instance.new("Part")
			arc.Anchored = true
			arc.CanCollide = false
			arc.CanQuery = false
			arc.CanTouch = false
			arc.Material = Enum.Material.Neon
			arc.Color = payload.Color or Color3.fromRGB(255, 65, 125)
			arc.Size = Vector3.new(6.5, 0.25, 2.2)
			arc.CFrame = CFrame.lookAt(pos + dir * 3, pos + dir * 6) * CFrame.Angles(0, 0, math.rad(math.random(-25, 25)))
			arc.Parent = fxFolder

			local t = TweenService:Create(arc, TweenInfo.new(0.18, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
				Size = Vector3.new(8.5, 0.05, 3.2),
				Transparency = 1,
			})
			t:Play()
			t.Completed:Connect(function()
				if arc.Parent then
					arc:Destroy()
				end
			end)
		end
		if payload.Damage and payload.HitPos then
			spawnFloatingDamage(payload.HitPos, payload.Damage, payload.Headshot, payload.Label)
		end

	elseif fxType == "CrystalShatter" then
		local pos = payload.Position
		if pos then
			spawnSparkBurst(pos, payload.Color or Color3.fromRGB(0, 255, 215), 26)
			spawnShockwaveRing(pos, payload.Color or Color3.fromRGB(0, 255, 215), 12, 0.35)
			playSound("CrystalShatter", 0.55, 1.1)
		end

	elseif fxType == "JumpPad" then
		local pos = payload.Position
		if pos then
			spawnShockwaveRing(pos, Color3.fromRGB(0, 245, 255), 11, 0.32)
			spawnSparkBurst(pos, Color3.fromRGB(0, 245, 255), 16)
		end
		if payload.Player == localPlayer or payload.UserId == localPlayer.UserId or pos == nil then
			fovPunchOffset = math.min(fovPunchOffset + 10, 15)
			playSound("JumpPad", 0.5, 1.2)
			doubleJumpAvailable = true
		end
	end
end)

hitFeedbackEvent.OnClientEvent:Connect(function(data)
	local payload = typeof(data) == "table" and data or {}
	local isKill = (payload.IsKill == true) or (payload.Killed == true) or (payload.Kill == true)
	local isHeadshot = (payload.Headshot == true) or isKill
	triggerHitmarker(isHeadshot, payload.Tags, payload.Points)

	if payload.TierName then
		currentTierName = payload.TierName
	end
	if payload.Streak ~= nil then
		currentStreak = tonumber(payload.Streak) or currentStreak
	end
	refreshTierDisplay()

	local hitPos = payload.HitPos or payload.Position
	if payload.Damage and hitPos then
		spawnFloatingDamage(hitPos, payload.Damage, payload.Headshot, isKill and "ELIM!" or nil)
	end

	playSound(isHeadshot and "HitHeadshot" or "HitBody", 0.55, isHeadshot and 1.1 or 1.0)
end)

announceEvent.OnClientEvent:Connect(function(eventType, data)
	if eventType == "TierUp" and typeof(data) == "table" then
		if data.Player == localPlayer.Name or data.UserId == localPlayer.UserId or data.Player == nil then
			if data.TierName then
				currentTierName = data.TierName
			end
			if data.Streak ~= nil then
				currentStreak = tonumber(data.Streak) or currentStreak
			end
			refreshTierDisplay()
		end
	end
end)

localPlayer:GetAttributeChangedSignal("Tier"):Connect(function()
	local val = localPlayer:GetAttribute("Tier")
	if val then
		currentTierName = tostring(val)
		refreshTierDisplay()
	end
end)

localPlayer:GetAttributeChangedSignal("Streak"):Connect(function()
	local val = localPlayer:GetAttribute("Streak")
	if val ~= nil then
		currentStreak = tonumber(val) or 0
		refreshTierDisplay()
	end
end)

-- ============================================================================
-- RENDER STEPPED: CURSOR LOCK, CAMERA JUICE, VIEWMODEL, CROSSHAIR & GRENADES
-- ============================================================================
RunService:BindToRenderStep("TrickshotCombatCamera", Enum.RenderPriority.Camera.Value + 1, function(dt)
	camera = Workspace.CurrentCamera
	if not camera then
		return
	end

	-- Enforce cursor lock/unlock state each frame
	applyCursorState()

	local now = os.clock()

	-- Track camera yaw delta for 360° spin detection
	local yaw = getCameraYaw()
	local yawDelta = 0
	if lastCameraYaw ~= nil then
		yawDelta = normalizeAngleDelta(yaw - lastCameraYaw)
		table.insert(yawSamples, { t = now, d = yawDelta })
	end
	lastCameraYaw = yaw
	for i = #yawSamples, 1, -1 do
		if now - yawSamples[i].t > SPIN_WINDOW then
			table.remove(yawSamples, i)
		end
	end

	local camLook = camera.CFrame.LookVector
	local camPitch = math.asin(math.clamp(camLook.Y, -1, 1))
	local pitchDelta = 0
	if vmLastPitch ~= nil then
		pitchDelta = camPitch - vmLastPitch
	end
	vmLastPitch = camPitch

	-- Smooth recoil & shake decay
	local decay = math.exp(-12 * dt)
	recoilPitch *= decay
	recoilYaw *= decay
	shakeIntensity *= math.exp(-14 * dt)
	fovPunchOffset *= math.exp(-10 * dt)
	crosshairBloom *= math.exp(-11 * dt)

	if math.abs(recoilPitch) > 0.001 or math.abs(recoilYaw) > 0.001 or shakeIntensity > 0.005 then
		local shakeX = (math.random() - 0.5) * shakeIntensity
		local shakeY = (math.random() - 0.5) * shakeIntensity
		camera.CFrame = camera.CFrame * CFrame.Angles(math.rad(recoilPitch + shakeY), math.rad(recoilYaw + shakeX), 0)
	end

	-- FOV lerp (ADS + punch)
	local targetFov = (isAdsZooming and currentWeaponId == "PulseRail") and adsFov or baseFov
	camera.FieldOfView = camera.FieldOfView + ((targetFov + fovPunchOffset) - camera.FieldOfView) * math.clamp(dt * 14, 0, 1)

	-- Crosshair spread based on movement + bloom + ADS
	local speedSpread = 0
	local horizSpeed = 0
	local char = localPlayer.Character
	local root = char and char:FindFirstChild("HumanoidRootPart")
	local humanoid = char and char:FindFirstChildOfClass("Humanoid")
	if root then
		local vel = root.AssemblyLinearVelocity
		speedSpread = math.min(vel.Magnitude * 0.22, 12)
		horizSpeed = Vector3.new(vel.X, 0, vel.Z).Magnitude
	end
	local spread = (isAdsZooming and 4 or 11) + speedSpread + crosshairBloom
	tickTop.Position = UDim2.new(0.5, 0, 0.5, -spread)
	tickBottom.Position = UDim2.new(0.5, 0, 0.5, spread)
	tickLeft.Position = UDim2.new(0.5, -spread, 0.5, 0)
	tickRight.Position = UDim2.new(0.5, spread, 0.5, 0)
	crosshairContainer.Visible = not cursorUnlocked

	-- Update First-Person 3D Viewmodel
	if viewmodelModel and viewmodelModel.Parent == camera and humanoid and humanoid.Health > 0 then
		-- Walk bob
		if horizSpeed > 1.5 then
			vmWalkPhase += dt * math.clamp(horizSpeed * 0.48, 6, 14)
		else
			vmWalkPhase += dt * 1.4 -- subtle idle breathing
		end
		local bobAmp = horizSpeed > 1.5 and 0.045 or 0.006
		local bobX = math.cos(vmWalkPhase * 0.5) * bobAmp
		local bobY = math.abs(math.sin(vmWalkPhase)) * -bobAmp

		-- Weapon sway
		local targetSwayX = math.clamp(-yawDelta * 2.2, -0.09, 0.09)
		local targetSwayY = math.clamp(-pitchDelta * 2.2, -0.09, 0.09)
		vmSwayX += (targetSwayX - vmSwayX) * math.clamp(dt * 12, 0, 1)
		vmSwayY += (targetSwayY - vmSwayY) * math.clamp(dt * 12, 0, 1)

		-- Recoil & slash decay
		vmRecoilZ *= math.exp(-14 * dt)
		vmRecoilPitch *= math.exp(-14 * dt)
		if vmSlashProgress > 0 then
			vmSlashProgress = math.max(0, vmSlashProgress - dt * 4.5)
		end

		-- Base weapon placement in camera space
		local baseOffset
		if currentWeaponId == "PulseRail" then
			if isAdsZooming then
				baseOffset = CFrame.new(0.0, -0.44, -1.15)
			else
				baseOffset = CFrame.new(0.68, -0.56, -1.25)
			end
		elseif currentWeaponId == "ScatterCannon" then
			baseOffset = CFrame.new(0.66, -0.58, -1.35)
		elseif currentWeaponId == "RicochetDisc" then
			baseOffset = CFrame.new(0.64, -0.58, -1.18)
		else -- DashBlade
			baseOffset = CFrame.new(0.66, -0.52, -1.2)
		end

		local slashCf = CFrame.new()
		if currentWeaponId == "DashBlade" and vmSlashProgress > 0 then
			local t = 1 - vmSlashProgress
			local windupAngle = CFrame.Angles(math.rad(-25), math.rad(55), math.rad(-65))
			local cutAngle = CFrame.Angles(math.rad(-45), math.rad(-50), math.rad(35))
			local windupPos = Vector3.new(0.22, 0.22, -0.15)
			local cutPos = Vector3.new(-0.56, -0.26, -0.45)

			if t < 0.22 then
				local alpha = math.sin((t / 0.22) * (math.pi * 0.5))
				slashCf = CFrame.new(Vector3.zero:Lerp(windupPos, alpha)) * CFrame.new():Lerp(windupAngle, alpha)
			elseif t < 0.65 then
				local alpha = 1 - math.pow(1 - (t - 0.22) / 0.43, 2.2)
				slashCf = CFrame.new(windupPos:Lerp(cutPos, alpha)) * windupAngle:Lerp(cutAngle, alpha)
			else
				local alpha = (t - 0.65) / 0.35
				slashCf = CFrame.new(cutPos:Lerp(Vector3.zero, alpha)) * cutAngle:Lerp(CFrame.new(), alpha)
			end
		end

		-- Knife skin spin: Normal stays steady/still; crate skins spin smoothly!
		local spinCf = CFrame.new()
		if currentWeaponId == "DashBlade" then
			local skinId = tostring(localPlayer:GetAttribute("KnifeSkin") or "Normal")
			local style = SKIN_STYLES[skinId]
			if style and style.Spins then
				vmKnifeSpinAngle = (vmKnifeSpinAngle + dt * 4.2) % (math.pi * 2)
				spinCf = CFrame.Angles(0, 0, vmKnifeSpinAngle)
			else
				vmKnifeSpinAngle = 0
			end
		end

		local recoilCf = CFrame.new(0, 0, vmRecoilZ) * CFrame.Angles(math.rad(vmRecoilPitch), 0, 0)
		local swayBobCf = CFrame.new(bobX + vmSwayX, bobY + vmSwayY, 0)
		local rootCf = camera.CFrame * baseOffset * swayBobCf * recoilCf * slashCf * spinCf

		if viewmodelMuzzle then
			viewmodelMuzzle.Transparency = (now < muzzleFlashUntil) and 0.1 or 1
		end

		for _, entry in ipairs(viewmodelOffsets) do
			if entry.Part and entry.Part.Parent then
				entry.Part.CFrame = rootCf * entry.Offset
			end
		end
	elseif viewmodelModel and (not humanoid or humanoid.Health <= 0) then
		for _, entry in ipairs(viewmodelOffsets) do
			if entry.Part and entry.Part.Parent then
				entry.Part.CFrame = CFrame.new(0, -5000, 0)
			end
		end
	end

	-- Dash cooldown UI update
	local dashElapsed = now - lastDashTime
	if dashElapsed >= DASH_COOLDOWN then
		dashFill.Size = UDim2.fromScale(1, 1)
		dashStroke.Color = Color3.fromRGB(0, 225, 255)
		dashLabel.Text = "[SHIFT / E] DASH READY"
	else
		local ratio = math.clamp(dashElapsed / DASH_COOLDOWN, 0, 1)
		dashFill.Size = UDim2.fromScale(ratio, 1)
		dashStroke.Color = Color3.fromRGB(110, 130, 160)
		dashLabel.Text = string.format("DASH %.1fs", DASH_COOLDOWN - dashElapsed)
	end

	-- Client grenade spin & extrapolation
	for id, disc in pairs(activeDiscs) do
		if disc.Part and disc.Part.Parent then
			disc.Position = disc.Position + disc.Velocity * dt
			disc.Spin += dt * 10
			local gCf = CFrame.new(disc.Position) * CFrame.Angles(disc.Spin, disc.Spin * 0.6, 0)
			disc.Part.CFrame = gCf
			if disc.FuseCap and disc.FuseCap.Parent then
				disc.FuseCap.CFrame = gCf * CFrame.new(0, 0.72, 0)
			end
		else
			activeDiscs[id] = nil
		end
	end
end)
