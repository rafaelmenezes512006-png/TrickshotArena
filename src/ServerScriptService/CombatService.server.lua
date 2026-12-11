local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Modules = ReplicatedStorage:WaitForChild("Modules")
local MatchConfig = require(Modules:WaitForChild("MatchConfig"))
local WeaponConfig = require(Modules:WaitForChild("WeaponConfig"))

local Remotes = ReplicatedStorage:WaitForChild("Remotes")
local FireWeapon = Remotes:WaitForChild("FireWeapon") :: RemoteEvent
local SwitchWeapon = Remotes:WaitForChild("SwitchWeapon") :: RemoteEvent
local DashEvent = Remotes:WaitForChild("DashEvent") :: RemoteEvent
local CombatFX = Remotes:WaitForChild("CombatFX") :: RemoteEvent
local HitFeedback = Remotes:WaitForChild("HitFeedback") :: RemoteEvent
local AnnounceEvent = Remotes:WaitForChild("AnnounceEvent") :: RemoteEvent
local CrateEvent = Remotes:WaitForChild("CrateEvent") :: RemoteEvent

local DASH_COOLDOWN = 1.6
local OVERCHARGE_DURATION = 8.0
local OVERCHARGE_FIRERATE_MULT = 0.7

local lastFireTime: { [Player]: number } = {}
local lastDashTime: { [Player]: number } = {}

type ActiveDisc = {
	Id: string,
	Owner: Player,
	WeaponKey: string,
	Position: Vector3,
	Velocity: Vector3,
	Damage: number,
	HeadshotMult: number,
	BounceDamageMult: number,
	BouncesUsed: number,
	MaxBounces: number,
	BonusBounceGranted: boolean,
	Radius: number,
	Scale: number,
	ExpireAt: number,
	Color: Color3,
	IsAirborne: boolean,
	IsSpin360: boolean,
	StartPosition: Vector3,
}

local activeDiscs: { ActiveDisc } = {}
local activeCrystals: { Model } = {}
local crystalIdCounter = 0

local CRYSTAL_SPOTS = {
	Vector3.new(0, 15.5, 0),
	Vector3.new(-52, 19.5, -52),
	Vector3.new(52, 19.5, 52),
	Vector3.new(-52, 19.5, 52),
	Vector3.new(52, 19.5, -52),
	Vector3.new(0, 4.5, -45),
	Vector3.new(0, 4.5, 45),
	Vector3.new(-45, 4.5, 0),
	Vector3.new(45, 4.5, 0),
}

local function getLeaderstat(player: Player, name: string): IntValue?
	local ls = player:FindFirstChild("leaderstats")
	if not ls then
		return nil
	end
	local stat = ls:FindFirstChild(name)
	if stat and stat:IsA("IntValue") then
		return stat
	end
	return nil
end

local function updatePlayerTier(player: Player)
	local streakStat = getLeaderstat(player, "Streak")
	if not streakStat then
		return
	end
	local oldTier = player:GetAttribute("Tier") or 1
	local newTier, tierData = WeaponConfig.GetTierForStreak(streakStat.Value)
	if newTier ~= oldTier then
		player:SetAttribute("Tier", newTier)
		if _G.TrickshotMatch and _G.TrickshotMatch.ApplyTierMovement then
			_G.TrickshotMatch.ApplyTierMovement(player)
		end
		if newTier > oldTier then
			AnnounceEvent:FireAllClients("TierUp", {
				Player = player.Name,
				Tier = newTier,
				TierName = tierData.Name,
				Color = tierData.Color,
			})
		end
	end
end

local function isPlayerAirborne(character: Model, root: BasePart): boolean
	local humanoid = character:FindFirstChildOfClass("Humanoid")
	if humanoid and humanoid:GetState() == Enum.HumanoidStateType.Freefall then
		return true
	end
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = { character }
	local result = workspace:Raycast(root.Position, Vector3.new(0, -4.5, 0), params)
	return result == nil
end

local function findCrystalFromPart(part: Instance?): Model?
	local cur = part
	while cur and cur ~= workspace do
		if cur:GetAttribute("BonusCrystal") then
			return cur :: Model
		end
		cur = cur.Parent
	end
	return nil
end

local function shatterCrystal(crystal: Model, attacker: Player)
	if not crystal or not crystal.Parent then
		return
	end
	local pos = crystal:GetPivot().Position
	crystal:Destroy()

	for i = #activeCrystals, 1, -1 do
		if activeCrystals[i] == crystal or not activeCrystals[i].Parent then
			table.remove(activeCrystals, i)
		end
	end

	local scoreStat = getLeaderstat(attacker, "Score")
	if scoreStat then
		scoreStat.Value += 100
	end
	local streakStat = getLeaderstat(attacker, "Streak")
	if streakStat then
		streakStat.Value += 1
		attacker:SetAttribute("Streak", streakStat.Value)
	end

	attacker:SetAttribute("OverchargedUntil", os.clock() + OVERCHARGE_DURATION)
	attacker:SetAttribute("Overcharged", true)
	updatePlayerTier(attacker)

	CombatFX:FireAllClients("CrystalShatter", {
		Position = pos,
		Player = attacker,
	})
	HitFeedback:FireClient(attacker, {
		Type = "Crystal",
		Score = 100,
		Overcharged = OVERCHARGE_DURATION,
		HitPos = pos,
	})
	AnnounceEvent:FireAllClients("Crystal", {
		PlayerName = attacker.Name,
		Bonus = "+100 Score | +1 Streak | OVERCHARGE!",
	})
end

local function applyDamageToTarget(
	attacker: Player,
	weaponName: string,
	targetModel: Model,
	hitPart: BasePart,
	hitPos: Vector3,
	damage: number,
	isHeadshot: boolean,
	bounces: number,
	isAirborne: boolean,
	isSpin360: boolean,
	totalDist: number
)
	local humanoid = targetModel:FindFirstChildOfClass("Humanoid")
	if not humanoid or humanoid.Health <= 0 then
		return false
	end

	local isDummy = targetModel:GetAttribute("TargetDummy") == true
	local targetPlayer = Players:GetPlayerFromCharacter(targetModel)

	if not isDummy then
		if not targetPlayer then
			return false
		end
		if _G.TrickshotMatch and _G.TrickshotMatch.CanDamage then
			if not _G.TrickshotMatch.CanDamage(attacker, targetPlayer) then
				return false
			end
		elseif attacker == targetPlayer then
			return false
		end
	end

	local tags: { string } = {}
	if isHeadshot then
		table.insert(tags, "Headshot")
	end
	if bounces >= 1 then
		table.insert(tags, "Bankshot")
	end
	if isAirborne then
		table.insert(tags, "Airborne")
	end
	if isSpin360 then
		table.insert(tags, "Spin360")
	end
	if totalDist >= 65 then
		table.insert(tags, "Longshot")
	end

	local finalDamage = math.max(1, math.round(damage))
	local wasAlive = humanoid.Health > 0
	humanoid:TakeDamage(finalDamage)
	local didKill = wasAlive and humanoid.Health <= 0

	local isTrickshot = bounces >= 1 or isAirborne or isSpin360 or totalDist >= 65

	if isDummy then
		local scoreStat = getLeaderstat(attacker, "Score")
		if scoreStat then
			scoreStat.Value += (didKill and 50 or 10) + (#tags * 15)
		end
		if didKill and isTrickshot then
			local trickStat = getLeaderstat(attacker, "Trickshots")
			if trickStat then
				trickStat.Value += 1
			end
		end
	elseif targetPlayer then
		local scoreStat = getLeaderstat(attacker, "Score")
		if scoreStat then
			local bonus = (didKill and 100 or 20) + (#tags * 35)
			scoreStat.Value += bonus
		end

		if didKill then
			local killsStat = getLeaderstat(attacker, "Kills")
			if killsStat then
				killsStat.Value += 1
			end
			local streakStat = getLeaderstat(attacker, "Streak")
			if streakStat then
				streakStat.Value += 1
				attacker:SetAttribute("Streak", streakStat.Value)
			end
			if isTrickshot then
				local trickStat = getLeaderstat(attacker, "Trickshots")
				if trickStat then
					trickStat.Value += 1
				end
			end

			local cashStat = getLeaderstat(attacker, "Cash")
			if cashStat then
				local cashBonus = (isHeadshot or bounces >= 1 or isSpin360) and 50 or 0
				cashStat.Value += 100 + cashBonus
			end

			local victimStreak = getLeaderstat(targetPlayer, "Streak")
			if victimStreak then
				victimStreak.Value = 0
			end
			targetPlayer:SetAttribute("Streak", 0)
			targetPlayer:SetAttribute("Tier", 1)

			updatePlayerTier(attacker)

			AnnounceEvent:FireAllClients("Kill", {
				Killer = attacker.Name,
				Victim = targetPlayer.Name,
				Weapon = weaponName,
				Tags = tags,
			})

			if _G.TrickshotMatch and _G.TrickshotMatch.RecordKill then
				_G.TrickshotMatch.RecordKill(attacker, targetPlayer)
			end
		end
	end

	HitFeedback:FireClient(attacker, {
		Damage = finalDamage,
		Headshot = isHeadshot,
		IsKill = didKill,
		Dummy = isDummy,
		Tags = tags,
		HitPos = hitPos,
	})

	return true
end

local function randomSpreadDirection(dir: Vector3, spreadDeg: number): Vector3
	if spreadDeg <= 0 then
		return dir.Unit
	end
	local spreadRad = math.rad(spreadDeg)
	local rx = (math.random() * 2 - 1) * spreadRad
	local ry = (math.random() * 2 - 1) * spreadRad
	local cf = CFrame.lookAt(Vector3.zero, dir) * CFrame.Angles(rx, ry, 0)
	return cf.LookVector.Unit
end

local function fireBeamWeapon(
	player: Player,
	character: Model,
	root: BasePart,
	weaponKey: string,
	weapon: { [string]: any },
	origin: Vector3,
	baseDir: Vector3,
	isAirborne: boolean,
	isSpin360: boolean
)
	if weapon.ImpulseSelf and weapon.ImpulseSelf > 0 then
		root.AssemblyLinearVelocity -= baseDir.Unit * weapon.ImpulseSelf
	end

	local pellets = weapon.Pellets or 1
	local allSegments = {}

	for _ = 1, pellets do
		local curOrigin = origin
		local curDir = randomSpreadDirection(baseDir, weapon.SpreadDeg or 0)
		local remainingRange = weapon.Range or 250
		local maxBounces = weapon.MaxBounces or 0
		local bouncesUsed = 0
		local bonusBounceGranted = false
		local totalDist = 0

		local params = RaycastParams.new()
		params.FilterType = Enum.RaycastFilterType.Exclude
		params.FilterDescendantsInstances = { character }

		for _ = 1, maxBounces + 2 do
			if remainingRange <= 0.1 then
				break
			end

			local result = workspace:Raycast(curOrigin, curDir * remainingRange, params)
			if not result then
				local endPos = curOrigin + curDir * remainingRange
				table.insert(allSegments, { Start = curOrigin, End = endPos, Bounce = bouncesUsed })
				break
			end

			local hitPos = result.Position
			local hitPart = result.Instance
			local segDist = (hitPos - curOrigin).Magnitude
			totalDist += segDist
			remainingRange -= segDist

			table.insert(allSegments, { Start = curOrigin, End = hitPos, Bounce = bouncesUsed })

			local crystal = findCrystalFromPart(hitPart)
			if crystal then
				shatterCrystal(crystal, player)
				break
			end

			local model = hitPart:FindFirstAncestorOfClass("Model")
			local humanoid = model and model:FindFirstChildOfClass("Humanoid")
			if model and humanoid then
				local isHeadshot = hitPart.Name == "Head"
				local mult = (weapon.BounceDamageMult or 1) ^ bouncesUsed
				local dmg = weapon.Damage * mult * (isHeadshot and (weapon.HeadshotMult or 1) or 1)
				local hitApplied = applyDamageToTarget(
					player,
					weapon.Name,
					model,
					hitPart,
					hitPos,
					dmg,
					isHeadshot,
					bouncesUsed,
					isAirborne,
					isSpin360,
					totalDist
				)
				if hitApplied then
					break
				end
			end

			if hitPart:GetAttribute("RicochetWall") == true and not bonusBounceGranted then
				maxBounces += 1
				bonusBounceGranted = true
			end

			if bouncesUsed < maxBounces then
				local normal = result.Normal
				curDir = (curDir - 2 * curDir:Dot(normal) * normal).Unit
				curOrigin = hitPos + normal * 0.08
				bouncesUsed += 1
			else
				break
			end
		end
	end

	CombatFX:FireAllClients("Beam", {
		Player = player,
		Weapon = weaponKey,
		Color = weapon.Color,
		Segments = allSegments,
	})
end

local function spawnDiscProjectile(
	player: Player,
	weaponKey: string,
	weapon: { [string]: any },
	origin: Vector3,
	dir: Vector3,
	isAirborne: boolean,
	isSpin360: boolean
)
	local disc: ActiveDisc = {
		Id = HttpService:GenerateGUID(false),
		Owner = player,
		WeaponKey = weaponKey,
		Position = origin + dir.Unit * 2,
		Velocity = dir.Unit * (weapon.Speed or 160),
		Damage = weapon.Damage,
		HeadshotMult = weapon.HeadshotMult or 1.5,
		BounceDamageMult = weapon.BounceDamageMult or 1.4,
		BouncesUsed = 0,
		MaxBounces = weapon.MaxBounces or 5,
		BonusBounceGranted = false,
		Radius = weapon.Radius or 1.8,
		Scale = 1,
		ExpireAt = os.clock() + (weapon.Lifetime or 3.2),
		Color = weapon.Color,
		IsAirborne = isAirborne,
		IsSpin360 = isSpin360,
		StartPosition = origin,
	}

	table.insert(activeDiscs, disc)
	CombatFX:FireAllClients("DiscSpawn", {
		Id = disc.Id,
		Player = player,
		Position = disc.Position,
		Velocity = disc.Velocity,
		Color = disc.Color,
		Radius = disc.Radius,
	})
end

local function performMeleeSlash(
	player: Player,
	character: Model,
	root: BasePart,
	weapon: { [string]: any },
	origin: Vector3,
	dir: Vector3,
	isAirborne: boolean,
	isSpin360: boolean
)
	if weapon.DashImpulse and weapon.DashImpulse > 0 then
		local flatDir = Vector3.new(dir.X, math.max(dir.Y, 0.12), dir.Z).Unit
		root.AssemblyLinearVelocity = flatDir * weapon.DashImpulse + Vector3.new(0, 12, 0)
	end

	local range = weapon.Range or 13
	CombatFX:FireAllClients("Slash", {
		Player = player,
		Origin = origin,
		Direction = dir.Unit,
		Range = range,
		Color = weapon.Color,
	})

	-- Check crystals in range
	for i = #activeCrystals, 1, -1 do
		local crystal = activeCrystals[i]
		if crystal and crystal.Parent then
			local cPos = crystal:GetPivot().Position
			if (cPos - root.Position).Magnitude <= range then
				shatterCrystal(crystal, player)
			end
		end
	end

	-- Check enemy players & lobby dummies in slash cone/radius
	local candidates: { Model } = {}
	for _, other in ipairs(Players:GetPlayers()) do
		if other ~= player and other.Character then
			table.insert(candidates, other.Character)
		end
	end
	local lobby = workspace:FindFirstChild("Lobby")
	if lobby then
		for _, child in ipairs(lobby:GetChildren()) do
			if child:IsA("Model") and child:GetAttribute("TargetDummy") then
				table.insert(candidates, child)
			end
		end
	end

	for _, targetModel in ipairs(candidates) do
		local tRoot = targetModel:FindFirstChild("HumanoidRootPart")
		local tHead = targetModel:FindFirstChild("Head")
		if tRoot and tRoot:IsA("BasePart") then
			local offset = tRoot.Position - root.Position
			local dist = offset.Magnitude
			if dist <= range and (dist < 2 or offset.Unit:Dot(dir.Unit) >= 0.15) then
				local isHead = tHead and tHead:IsA("BasePart") and dir.Y > 0.25
				local hitPart = (isHead and tHead or tRoot) :: BasePart
				local dmg = weapon.Damage * (isHead and (weapon.HeadshotMult or 1.5) or 1)
				applyDamageToTarget(
					player,
					weapon.Name,
					targetModel,
					hitPart,
					hitPart.Position,
					dmg,
					isHead == true,
					0,
					isAirborne,
					isSpin360,
					dist
				)
			end
		end
	end
end

SwitchWeapon.OnServerEvent:Connect(function(player: Player, weaponKey: any)
	if typeof(weaponKey) ~= "string" then
		return
	end
	if not WeaponConfig.Weapons[weaponKey] then
		return
	end
	player:SetAttribute("EquippedWeapon", weaponKey)
end)

local CRATE_SKIN_POOL = { "KarambitSpin", "GoldTactical", "ShadowDamascus" }

local function getOwnedSkins(player: Player): { string }
	local raw = player:GetAttribute("UnlockedKnifeSkins")
	if typeof(raw) ~= "string" or raw == "" then
		return { "Normal" }
	end
	local list: { string } = {}
	local seen: { [string]: boolean } = {}
	for part in string.gmatch(raw, "[^,]+") do
		local trimmed = string.gsub(part, "^%s*(.-)%s*$", "%1")
		if trimmed ~= "" and not seen[trimmed] then
			seen[trimmed] = true
			table.insert(list, trimmed)
		end
	end
	if not seen["Normal"] then
		table.insert(list, 1, "Normal")
	end
	return list
end

local function hasOwnedSkin(owned: { string }, skinId: string): boolean
	for _, id in ipairs(owned) do
		if id == skinId then
			return true
		end
	end
	return false
end

CrateEvent.OnServerEvent:Connect(function(player: Player, payload: any)
	local action = if typeof(payload) == "string" then payload elseif typeof(payload) == "table" then payload.Action else nil
	local cashStat = getLeaderstat(player, "Cash")
	local ownedList = getOwnedSkins(player)

	if action == "OpenCrate" then
		local cost = WeaponConfig.CrateCost or 200
		if not cashStat or cashStat.Value < cost then
			CrateEvent:FireClient(player, {
				Success = false,
				Message = string.format("Dinheiro insuficiente ($%d)", cost),
				Cash = cashStat and cashStat.Value or 0,
				EquippedSkin = player:GetAttribute("KnifeSkin") or "Normal",
				OwnedSkins = ownedList,
			})
			return
		end

		cashStat.Value -= cost
		local skinId = CRATE_SKIN_POOL[math.random(1, #CRATE_SKIN_POOL)]
		if not hasOwnedSkin(ownedList, skinId) then
			table.insert(ownedList, skinId)
			player:SetAttribute("UnlockedKnifeSkins", table.concat(ownedList, ","))
		end
		player:SetAttribute("KnifeSkin", skinId)

		CrateEvent:FireClient(player, {
			Success = true,
			UnlockedSkin = skinId,
			Cash = cashStat.Value,
			EquippedSkin = skinId,
			OwnedSkins = ownedList,
		})
	elseif action == "Equip" and typeof(payload) == "table" and typeof(payload.SkinId) == "string" then
		local skinId = payload.SkinId
		if WeaponConfig.KnifeSkins and WeaponConfig.KnifeSkins[skinId] and hasOwnedSkin(ownedList, skinId) then
			player:SetAttribute("KnifeSkin", skinId)
			CrateEvent:FireClient(player, {
				Success = true,
				Cash = cashStat and cashStat.Value or 0,
				EquippedSkin = skinId,
				OwnedSkins = ownedList,
			})
		else
			CrateEvent:FireClient(player, {
				Success = false,
				Message = "Skin não desbloqueada",
				Cash = cashStat and cashStat.Value or 0,
				EquippedSkin = player:GetAttribute("KnifeSkin") or "Normal",
				OwnedSkins = ownedList,
			})
		end
	end
end)

DashEvent.OnServerEvent:Connect(function(player: Player, moveDir: any)
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if not character or not root or not root:IsA("BasePart") or not humanoid or humanoid.Health <= 0 then
		return
	end

	local now = os.clock()
	if lastDashTime[player] and now - lastDashTime[player] < DASH_COOLDOWN then
		return
	end
	lastDashTime[player] = now

	local dir = root.CFrame.LookVector
	if typeof(moveDir) == "Vector3" and moveDir.Magnitude > 0.05 then
		local flat = Vector3.new(moveDir.X, 0, moveDir.Z)
		if flat.Magnitude > 0.05 then
			dir = flat.Unit
		end
	end

	root.AssemblyLinearVelocity = dir * 72 + Vector3.new(0, 14, 0)

	local weaponKey = player:GetAttribute("EquippedWeapon") or "PulseRail"
	local weapon = WeaponConfig.Weapons[weaponKey] or WeaponConfig.Weapons.PulseRail
	CombatFX:FireAllClients("Dash", {
		Player = player,
		Origin = root.Position,
		Direction = dir,
		Color = weapon.Color,
	})
end)

FireWeapon.OnServerEvent:Connect(function(player: Player, arg1: any, arg2: any, arg3: any, arg4: any)
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if not character or not root or not root:IsA("BasePart") or not humanoid or humanoid.Health <= 0 then
		return
	end

	local requestedWeaponId: string? = nil
	local origin: Vector3?
	local direction: Vector3?
	local spinDegrees = 0

	if typeof(arg1) == "table" then
		if typeof(arg1.WeaponId) == "string" then
			requestedWeaponId = arg1.WeaponId
		elseif typeof(arg1.Weapon) == "string" then
			requestedWeaponId = arg1.Weapon
		end
		origin = arg1.Origin
		direction = arg1.Direction
		spinDegrees = tonumber(arg1.SpinDegrees) or 0
	elseif typeof(arg1) == "Vector3" and typeof(arg2) == "Vector3" then
		origin = arg1
		direction = arg2
		spinDegrees = tonumber(arg3) or 0
	elseif (arg1 == nil or typeof(arg1) == "string") and typeof(arg2) == "Vector3" and typeof(arg3) == "Vector3" then
		requestedWeaponId = arg1
		origin = arg2
		direction = arg3
		spinDegrees = tonumber(arg4) or 0
	end

	if typeof(origin) ~= "Vector3" or typeof(direction) ~= "Vector3" or direction.Magnitude < 0.01 then
		return
	end

	local head = character:FindFirstChild("Head")
	local anchorPos = (head and head:IsA("BasePart")) and head.Position or root.Position
	if (origin - anchorPos).Magnitude > 18 then
		origin = anchorPos
	end

	local weaponKey: string
	if typeof(requestedWeaponId) == "string" and WeaponConfig.Weapons[requestedWeaponId] then
		weaponKey = requestedWeaponId
	else
		weaponKey = (player:GetAttribute("EquippedWeapon") :: string?) or "PulseRail"
	end
	local weapon = WeaponConfig.Weapons[weaponKey]
	if not weapon then
		weaponKey = "PulseRail"
		weapon = WeaponConfig.Weapons.PulseRail
	end

	local now = os.clock()
	local overcharged = now < (player:GetAttribute("OverchargedUntil") or 0)
	if not overcharged and player:GetAttribute("Overcharged") == true then
		player:SetAttribute("Overcharged", false)
	end
	local cooldown = weapon.FireRate * (overcharged and OVERCHARGE_FIRERATE_MULT or 1)
	if lastFireTime[player] and now - lastFireTime[player] < cooldown * 0.92 then
		return
	end
	lastFireTime[player] = now

	local isAirborne = isPlayerAirborne(character, root)
	local isSpin360 = math.abs(spinDegrees) >= 300

	if weapon.Type == "Beam" then
		fireBeamWeapon(player, character, root, weaponKey, weapon, origin, direction.Unit, isAirborne, isSpin360)
	elseif weapon.Type == "Projectile" then
		spawnDiscProjectile(player, weaponKey, weapon, origin, direction.Unit, isAirborne, isSpin360)
	elseif weapon.Type == "Melee" then
		performMeleeSlash(player, character, root, weapon, origin, direction.Unit, isAirborne, isSpin360)
	end
end)

-- Bonus Crystal spawner
local function spawnBonusCrystal()
	local arena = workspace:FindFirstChild(MatchConfig.ArenaName)
	if not arena then
		return
	end
	local folder = arena:FindFirstChild("Crystals")
	if not folder then
		folder = Instance.new("Folder")
		folder.Name = "Crystals"
		folder.Parent = arena
	end

	-- Prune destroyed crystals
	for i = #activeCrystals, 1, -1 do
		if not activeCrystals[i] or not activeCrystals[i].Parent then
			table.remove(activeCrystals, i)
		end
	end
	if #activeCrystals >= MatchConfig.MaxCrystals then
		return
	end

	-- Pick a spot not occupied
	local shuffled = table.clone(CRYSTAL_SPOTS)
	for i = #shuffled, 2, -1 do
		local j = math.random(1, i)
		shuffled[i], shuffled[j] = shuffled[j], shuffled[i]
	end

	local chosenPos: Vector3? = nil
	for _, spot in ipairs(shuffled) do
		local occupied = false
		for _, c in ipairs(activeCrystals) do
			if c.Parent and (c:GetPivot().Position - spot).Magnitude < 8 then
				occupied = true
				break
			end
		end
		if not occupied then
			chosenPos = spot
			break
		end
	end
	if not chosenPos then
		return
	end

	crystalIdCounter += 1
	local model = Instance.new("Model")
	model.Name = "BonusCrystal_" .. crystalIdCounter
	model:SetAttribute("BonusCrystal", true)
	model:SetAttribute("CrystalId", crystalIdCounter)

	local core = Instance.new("Part")
	core.Name = "CrystalCore"
	core.Anchored = true
	core.CanCollide = false
	core.Size = Vector3.new(2.8, 4.2, 2.8)
	core.CFrame = CFrame.new(chosenPos) * CFrame.Angles(math.rad(25), 0, math.rad(25))
	core.Color = Color3.fromRGB(0, 255, 210)
	core.Material = Enum.Material.Neon
	core.Parent = model

	local light = Instance.new("PointLight")
	light.Color = Color3.fromRGB(0, 255, 210)
	light.Range = 18
	light.Brightness = 2
	light.Parent = core

	model.PrimaryPart = core
	model.Parent = folder
	table.insert(activeCrystals, model)
end

task.spawn(function()
	while true do
		task.wait(MatchConfig.CrystalSpawnInterval)
		spawnBonusCrystal()
	end
end)

local function explodeGrenade(disc: ActiveDisc, explodePos: Vector3)
	CombatFX:FireAllClients("DiscExplode", {
		Id = disc.Id,
		Position = explodePos,
		Color = disc.Color,
		Radius = disc.Radius,
	})

	if not disc.Owner or not disc.Owner.Parent then
		return
	end

	local radius = disc.Radius > 0 and disc.Radius or 16
	local totalDist = (explodePos - disc.StartPosition).Magnitude

	-- Shatter nearby crystals
	for i = #activeCrystals, 1, -1 do
		local crystal = activeCrystals[i]
		if crystal and crystal.Parent then
			local cPos = crystal:GetPivot().Position
			if (cPos - explodePos).Magnitude <= radius then
				shatterCrystal(crystal, disc.Owner)
			end
		end
	end

	-- AoE splash damage with distance falloff to enemy players & lobby dummies
	local candidates: { Model } = {}
	for _, other in ipairs(Players:GetPlayers()) do
		if other ~= disc.Owner and other.Character then
			table.insert(candidates, other.Character)
		end
	end
	local lobby = workspace:FindFirstChild("Lobby")
	if lobby then
		for _, child in ipairs(lobby:GetChildren()) do
			if child:IsA("Model") and child:GetAttribute("TargetDummy") then
				table.insert(candidates, child)
			end
		end
	end

	for _, targetModel in ipairs(candidates) do
		local tRoot = targetModel:FindFirstChild("HumanoidRootPart") or targetModel.PrimaryPart
		if tRoot and tRoot:IsA("BasePart") then
			local dist = (tRoot.Position - explodePos).Magnitude
			if dist <= radius then
				local falloff = math.clamp(1 - (dist / radius) * 0.75, 0.25, 1)
				local dmg = disc.Damage * falloff
				applyDamageToTarget(
					disc.Owner,
					WeaponConfig.Weapons.RicochetDisc.Name,
					targetModel,
					tRoot,
					tRoot.Position,
					dmg,
					false,
					disc.BouncesUsed,
					disc.IsAirborne,
					disc.IsSpin360,
					totalDist
				)
			end
		end
	end
end

-- Heartbeat: rotate crystals + simulate bouncing grenades
RunService.Heartbeat:Connect(function(dt: number)
	local now = os.clock()

	-- Expire Overcharged attribute when OverchargedUntil elapses
	for _, player in ipairs(Players:GetPlayers()) do
		if player:GetAttribute("Overcharged") == true and now >= (player:GetAttribute("OverchargedUntil") or 0) then
			player:SetAttribute("Overcharged", false)
		end
	end

	-- Rotate crystals
	for _, crystal in ipairs(activeCrystals) do
		if crystal and crystal.Parent and crystal.PrimaryPart then
			local cf = crystal.PrimaryPart.CFrame
			crystal.PrimaryPart.CFrame = cf * CFrame.Angles(0, dt * 1.8, 0)
		end
	end

	-- Simulate grenades
	for i = #activeDiscs, 1, -1 do
		local disc = activeDiscs[i]
		if now >= disc.ExpireAt or not disc.Owner or not disc.Owner.Parent then
			explodeGrenade(disc, disc.Position)
			table.remove(activeDiscs, i)
			continue
		end

		disc.Velocity += Vector3.new(0, -55, 0) * dt
		local step = disc.Velocity * dt
		if step.Magnitude < 0.001 then
			continue
		end

		local params = RaycastParams.new()
		params.FilterType = Enum.RaycastFilterType.Exclude
		if disc.Owner.Character then
			params.FilterDescendantsInstances = { disc.Owner.Character }
		end

		local result = workspace:Raycast(disc.Position, step, params)
		if result then
			local hitPart = result.Instance
			local hitPos = result.Position

			local crystal = findCrystalFromPart(hitPart)
			if crystal then
				shatterCrystal(crystal, disc.Owner)
				explodeGrenade(disc, hitPos)
				table.remove(activeDiscs, i)
				continue
			end

			local model = hitPart:FindFirstAncestorOfClass("Model")
			local humanoid = model and model:FindFirstChildOfClass("Humanoid")
			if model and humanoid then
				local targetPlayer = Players:GetPlayerFromCharacter(model)
				local isDummy = model:GetAttribute("TargetDummy") == true
				local canHit = isDummy or (targetPlayer ~= nil and targetPlayer ~= disc.Owner and (not _G.TrickshotMatch or not _G.TrickshotMatch.CanDamage or _G.TrickshotMatch.CanDamage(disc.Owner, targetPlayer)))
				if canHit then
					explodeGrenade(disc, hitPos)
					table.remove(activeDiscs, i)
					continue
				end
			end

			if hitPart:GetAttribute("RicochetWall") == true and not disc.BonusBounceGranted then
				disc.MaxBounces += 1
				disc.BonusBounceGranted = true
			end

			if disc.BouncesUsed < disc.MaxBounces then
				local normal = result.Normal
				local reflected = disc.Velocity - 2 * disc.Velocity:Dot(normal) * normal
				disc.Velocity = reflected * 0.55
				disc.Position = hitPos + normal * 0.15
				disc.BouncesUsed += 1
				disc.Damage *= disc.BounceDamageMult
				CombatFX:FireAllClients("DiscBounce", {
					Id = disc.Id,
					Position = disc.Position,
					Velocity = disc.Velocity,
					Color = disc.Color,
					Scale = disc.Scale,
					Bounces = disc.BouncesUsed,
				})
			else
				disc.Position = hitPos + result.Normal * 0.15
				disc.Velocity = Vector3.zero
			end
		else
			disc.Position += step
		end
	end
end)

Players.PlayerRemoving:Connect(function(player)
	lastFireTime[player] = nil
	lastDashTime[player] = nil
end)
