local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage:WaitForChild("Modules"):WaitForChild("MatchConfig"))
local WeaponConfig = require(ReplicatedStorage:WaitForChild("Modules"):WaitForChild("WeaponConfig"))

local function ensureRemotes(): Folder
	local remotes = ReplicatedStorage:FindFirstChild("Remotes")
	if not remotes then
		remotes = Instance.new("Folder")
		remotes.Name = "Remotes"
		remotes.Parent = ReplicatedStorage
	end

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
			local re = Instance.new("RemoteEvent")
			re.Name = name
			re.Parent = remotes
		end
	end

	return remotes :: Folder
end

local Remotes = ensureRemotes()
Players.RespawnTime = Config.RespawnSeconds

local queue: { Player } = {}
local active = false
local matchId = 0
local matchPlayers: { [Player]: boolean } = {}
local matchKills: { [Player]: number } = {}

local function hasInQueue(player: Player): boolean
	for _, v in ipairs(queue) do
		if v == player then
			return true
		end
	end
	return false
end

local function removeFromQueue(player: Player)
	for i = #queue, 1, -1 do
		if queue[i] == player then
			table.remove(queue, i)
		end
	end
end

local function applyTierMovement(player: Player, character: Model?)
	local char = character or player.Character
	if not char then
		return
	end
	local humanoid = char:FindFirstChildOfClass("Humanoid")
	if not humanoid then
		return
	end
	local tierIdx = player:GetAttribute("Tier") or 1
	local tierData = WeaponConfig.Tiers[tierIdx] or WeaponConfig.Tiers[1]
	humanoid.UseJumpPower = true
	humanoid.WalkSpeed = tierData.WalkSpeed
	humanoid.JumpPower = tierData.JumpPower
end

local function getArenaSpawns(): { BasePart }
	local arena = workspace:FindFirstChild(Config.ArenaName)
	local spawns = arena and arena:FindFirstChild("Spawns")
	if not spawns then
		return {}
	end
	local list = {}
	for _, child in ipairs(spawns:GetChildren()) do
		if child:IsA("BasePart") then
			table.insert(list, child)
		end
	end
	return list
end

local function teleportToArenaSpawn(player: Player, preferredIndex: number?)
	local char = player.Character
	if not char then
		return
	end
	local spawnList = getArenaSpawns()
	if #spawnList == 0 then
		return
	end
	local idx = preferredIndex or math.random(1, #spawnList)
	local spawnPart = spawnList[((idx - 1) % #spawnList) + 1]
	char:PivotTo(spawnPart.CFrame + Vector3.new(0, 3.5, 0))
end

local function teleportToLobby(player: Player)
	if not player or not player.Parent then
		return
	end
	local lobby = workspace:FindFirstChild("Lobby")
	local spawnLoc = lobby and lobby:FindFirstChildOfClass("SpawnLocation")
	if player.Character and spawnLoc then
		local humanoid = player.Character:FindFirstChildOfClass("Humanoid")
		if humanoid and humanoid.Health > 0 then
			humanoid.Health = humanoid.MaxHealth
			player.Character:PivotTo(spawnLoc.CFrame + Vector3.new(0, 3.5, 0))
			return
		end
	end
	player:LoadCharacter()
end

local startMatch: () -> ()

local function buildMatchState(): { [string]: any }
	local participantIds: { [number]: boolean } = {}
	for p in pairs(matchPlayers) do
		participantIds[p.UserId] = true
	end
	return {
		InMatch = active,
		KillsToWin = Config.KillsToWin,
		Participants = participantIds,
	}
end

local function endMatch(winner: Player?, reason: string)
	if not active then
		return
	end
	active = false
	matchId += 1

	local participants = {}
	local scoresSummary = {}
	local topKills = 0
	for p in pairs(matchPlayers) do
		table.insert(participants, p)
		local kills = matchKills[p] or 0
		scoresSummary[p.Name] = kills
		if kills > topKills then
			topKills = kills
		end
	end
	if winner and scoresSummary[winner.Name] ~= nil then
		topKills = scoresSummary[winner.Name]
	end

	matchPlayers = {}
	matchKills = {}

	for _, p in ipairs(participants) do
		if p and p.Parent then
			p:SetAttribute("InMatch", false)
			teleportToLobby(p)
		end
	end

	Remotes.AnnounceEvent:FireAllClients("MatchEnd", {
		Winner = winner and winner.Name or nil,
		Reason = reason,
		Kills = topKills,
		Scores = scoresSummary,
	})

	Remotes.QueueStatus:FireAllClients(#queue, Config.MaximumPlayers, buildMatchState())
	task.delay(1.0, function()
		startMatch()
	end)
end

startMatch = function()
	if active or #queue < Config.MinimumPlayers then
		return
	end

	local playerA = table.remove(queue, 1)
	local playerB = table.remove(queue, 1)
	if not (playerA and playerA.Parent and playerB and playerB.Parent) then
		if playerA and playerA.Parent then
			table.insert(queue, 1, playerA)
		end
		if playerB and playerB.Parent then
			table.insert(queue, 1, playerB)
		end
		Remotes.QueueStatus:FireAllClients(#queue, Config.MaximumPlayers, buildMatchState())
		return
	end

	active = true
	matchId += 1
	local currentMatchId = matchId

	matchPlayers = {
		[playerA] = true,
		[playerB] = true,
	}
	matchKills = {
		[playerA] = 0,
		[playerB] = 0,
	}

	local players = { playerA, playerB }
	for i, p in ipairs(players) do
		p:SetAttribute("InMatch", true)
		p:SetAttribute("Tier", 1)
		p:SetAttribute("Streak", 0)
		p:SetAttribute("OverchargedUntil", 0)
		p:SetAttribute("Overcharged", false)
		local ls = p:FindFirstChild("leaderstats")
		if ls then
			local streak = ls:FindFirstChild("Streak") :: IntValue?
			if streak then
				streak.Value = 0
			end
		end

		if p.Character then
			local hum = p.Character:FindFirstChildOfClass("Humanoid")
			if hum and hum.Health > 0 then
				hum.Health = hum.MaxHealth
				applyTierMovement(p, p.Character)
				teleportToArenaSpawn(p, i)
			else
				p:LoadCharacter()
			end
		else
			p:LoadCharacter()
		end
	end

	local participantIds = {
		[playerA.UserId] = true,
		[playerB.UserId] = true,
	}

	local matchState = buildMatchState()
	matchState.TimeLeft = Config.RoundSeconds

	Remotes.QueueStatus:FireAllClients(#queue, Config.MaximumPlayers, matchState)
	Remotes.AnnounceEvent:FireAllClients("MatchStart", {
		Players = { playerA.Name, playerB.Name },
		Participants = participantIds,
		RoundSeconds = Config.RoundSeconds,
		KillsToWin = Config.KillsToWin,
	})

	task.delay(Config.RoundSeconds, function()
		if not active or matchId ~= currentMatchId then
			return
		end

		local killsA = matchKills[playerA] or 0
		local killsB = matchKills[playerB] or 0
		local winner: Player? = nil
		if killsA > killsB then
			winner = playerA
		elseif killsB > killsA then
			winner = playerB
		end

		endMatch(winner, "TimeUp")
	end)
end

-- Shared bridge for CombatService
_G.TrickshotMatch = {
	IsActive = function(): boolean
		return active
	end,
	IsInMatch = function(player: Player): boolean
		return active and matchPlayers[player] == true
	end,
	CanDamage = function(attacker: Player, victim: Player): boolean
		if attacker == victim then
			return false
		end
		if active and matchPlayers[attacker] and matchPlayers[victim] then
			return true
		end
		return false
	end,
	RecordKill = function(killer: Player, victim: Player)
		if not active then
			return
		end
		if not (matchPlayers[killer] and matchPlayers[victim]) or killer == victim then
			return
		end

		matchKills[killer] = (matchKills[killer] or 0) + 1
		if matchKills[killer] >= Config.KillsToWin then
			endMatch(killer, "KillsToWin")
		end
	end,
	ApplyTierMovement = applyTierMovement,
}

local function onPlayerAdded(player: Player)
	local leaderstats = Instance.new("Folder")
	leaderstats.Name = "leaderstats"
	leaderstats.Parent = player

	local kills = Instance.new("IntValue")
	kills.Name = "Kills"
	kills.Value = 0
	kills.Parent = leaderstats

	local trickshots = Instance.new("IntValue")
	trickshots.Name = "Trickshots"
	trickshots.Value = 0
	trickshots.Parent = leaderstats

	local streak = Instance.new("IntValue")
	streak.Name = "Streak"
	streak.Value = 0
	streak.Parent = leaderstats

	local score = Instance.new("IntValue")
	score.Name = "Score"
	score.Value = 0
	score.Parent = leaderstats

	local cash = Instance.new("IntValue")
	cash.Name = "Cash"
	cash.Value = 0
	cash.Parent = leaderstats

	player:SetAttribute("Tier", 1)
	player:SetAttribute("Streak", 0)
	player:SetAttribute("EquippedWeapon", "PulseRail")
	player:SetAttribute("OverchargedUntil", 0)
	player:SetAttribute("Overcharged", false)
	player:SetAttribute("InMatch", false)
	player:SetAttribute("KnifeSkin", "Normal")
	player:SetAttribute("UnlockedKnifeSkins", "Normal")

	player.CharacterAdded:Connect(function(character)
		local humanoid = character:WaitForChild("Humanoid", 5)
		if humanoid then
			applyTierMovement(player, character)
		end

		if active and matchPlayers[player] then
			task.wait()
			if character.Parent and active and matchPlayers[player] then
				teleportToArenaSpawn(player)
			end
		end
	end)
end

Players.PlayerAdded:Connect(onPlayerAdded)
for _, existing in ipairs(Players:GetPlayers()) do
	task.spawn(onPlayerAdded, existing)
end

Remotes.QueueEvent.OnServerEvent:Connect(function(player, action)
	if action == "Join" and not active and not matchPlayers[player] and #queue < Config.MaximumPlayers and not hasInQueue(player) then
		table.insert(queue, player)
	elseif action == "Leave" then
		removeFromQueue(player)
	end

	Remotes.QueueStatus:FireAllClients(#queue, Config.MaximumPlayers, buildMatchState())
	startMatch()
end)

Players.PlayerRemoving:Connect(function(player)
	removeFromQueue(player)
	if active and matchPlayers[player] then
		local opponent: Player? = nil
		for p in pairs(matchPlayers) do
			if p ~= player and p.Parent then
				opponent = p
				break
			end
		end
		endMatch(opponent, "OpponentLeft")
	end
	Remotes.QueueStatus:FireAllClients(#queue, Config.MaximumPlayers, buildMatchState())
end)
