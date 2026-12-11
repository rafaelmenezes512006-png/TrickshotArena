local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local SoundService = game:GetService("SoundService")

local localPlayer = Players.LocalPlayer
local playerGui = localPlayer:WaitForChild("PlayerGui")
local remotes = ReplicatedStorage:WaitForChild("Remotes")

local queueEvent = remotes:WaitForChild("QueueEvent")
local queueStatus = remotes:WaitForChild("QueueStatus")
local announceEvent = remotes:WaitForChild("AnnounceEvent")

-- Remove legacy QueueGui if present 
local legacyGui = playerGui:FindFirstChild("QueueGui")
if legacyGui then
	legacyGui:Destroy()
end

-- Safe audio helper
local function playUiSound(soundId, volume, pitch)
	pcall(function()
		local sound = Instance.new("Sound")
		sound.SoundId = soundId
		sound.Volume = volume or 0.5
		sound.PlaybackSpeed = pitch or 1
		sound.Parent = SoundService
		sound:Play()
		sound.Ended:Connect(function()
			sound:Destroy()
		end)
		task.delay(4, function()
			if sound.Parent then
				sound:Destroy()
			end
		end)
	end)
end

-- ScreenGui
local screenGui = Instance.new("ScreenGui")
screenGui.Name = "ArenaHudGui"
screenGui.ResetOnSpawn = false
screenGui.IgnoreGuiInset = true
screenGui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
screenGui.Parent = playerGui

-- Helper for sleek rounded frames
local function addCorner(instance, radius)
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, radius or 10)
	corner.Parent = instance
	return corner
end

local function addStroke(instance, color, thickness, transparency)
	local stroke = Instance.new("UIStroke")
	stroke.Color = color or Color3.fromRGB(0, 220, 255)
	stroke.Thickness = thickness or 1.5
	stroke.Transparency = transparency or 0.35
	stroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	stroke.Parent = instance
	return stroke
end

-- ============================================================================
-- 1. TOP-CENTER MATCH / QUEUE BAR
-- ============================================================================
local topBar = Instance.new("Frame")
topBar.Name = "TopMatchBar"
topBar.AnchorPoint = Vector2.new(0.5, 0)
topBar.Position = UDim2.new(0.5, 0, 0, 14)
topBar.Size = UDim2.fromOffset(420, 52)
topBar.BackgroundColor3 = Color3.fromRGB(14, 18, 28)
topBar.BackgroundTransparency = 0.15
topBar.Parent = screenGui
addCorner(topBar, 12)
local topBarStroke = addStroke(topBar, Color3.fromRGB(0, 210, 255), 1.5, 0.25)

local topGradient = Instance.new("UIGradient")
topGradient.Color = ColorSequence.new({
	ColorSequenceKeypoint.new(0, Color3.fromRGB(22, 28, 44)),
	ColorSequenceKeypoint.new(1, Color3.fromRGB(10, 13, 22)),
})
topGradient.Rotation = 90
topGradient.Parent = topBar

local statusLabel = Instance.new("TextLabel")
statusLabel.Name = "StatusLabel"
statusLabel.BackgroundTransparency = 1
statusLabel.Position = UDim2.fromOffset(16, 0)
statusLabel.Size = UDim2.new(1, -156, 1, 0)
statusLabel.Font = Enum.Font.GothamBold
statusLabel.Text = "Queue: 0/2"
statusLabel.TextColor3 = Color3.fromRGB(235, 245, 255)
statusLabel.TextSize = 15
statusLabel.TextXAlignment = Enum.TextXAlignment.Left
statusLabel.Parent = topBar

local queueButton = Instance.new("TextButton")
queueButton.Name = "QueueButton"
queueButton.AnchorPoint = Vector2.new(1, 0.5)
queueButton.Position = UDim2.new(1, -8, 0.5, 0)
queueButton.Size = UDim2.fromOffset(128, 36)
queueButton.BackgroundColor3 = Color3.fromRGB(0, 175, 255)
queueButton.Font = Enum.Font.GothamBold
queueButton.Text = "JOIN QUEUE"
queueButton.TextColor3 = Color3.fromRGB(255, 255, 255)
queueButton.TextSize = 13
queueButton.AutoButtonColor = false
queueButton.Parent = topBar
addCorner(queueButton, 8)

local liveBadge = Instance.new("TextLabel")
liveBadge.Name = "LiveBadge"
liveBadge.AnchorPoint = Vector2.new(1, 0.5)
liveBadge.Position = UDim2.new(1, -10, 0.5, 0)
liveBadge.Size = UDim2.fromOffset(88, 28)
liveBadge.BackgroundColor3 = Color3.fromRGB(255, 65, 95)
liveBadge.Font = Enum.Font.GothamBlack
liveBadge.Text = "LIVE"
liveBadge.TextColor3 = Color3.fromRGB(255, 255, 255)
liveBadge.TextSize = 13
liveBadge.Visible = false
liveBadge.Parent = topBar
addCorner(liveBadge, 7)

-- State
local queued = false
local inMatch = false
local queueCount = 0
local queueMax = 2
local matchTimeLeft = 0
local matchKillsToWin = 10

local function formatTime(seconds)
	local s = math.max(0, math.floor(seconds))
	local mins = math.floor(s / 60)
	local secs = s % 60
	return string.format("%02d:%02d", mins, secs)
end

local function refreshTopBar()
	if inMatch then
		queueButton.Visible = false
		liveBadge.Visible = true
		topBarStroke.Color = Color3.fromRGB(255, 80, 110)
		statusLabel.Text = string.format("MATCH LIVE | %s | First to %d", formatTime(matchTimeLeft), matchKillsToWin)
		statusLabel.Size = UDim2.new(1, -110, 1, 0)
	else
		queueButton.Visible = true
		liveBadge.Visible = false
		topBarStroke.Color = queued and Color3.fromRGB(255, 185, 45) or Color3.fromRGB(0, 210, 255)
		statusLabel.Size = UDim2.new(1, -156, 1, 0)
		statusLabel.Text = string.format("Queue: %d/%d", queueCount, queueMax)

		local targetColor = queued and Color3.fromRGB(220, 70, 80) or Color3.fromRGB(0, 175, 255)
		queueButton.Text = queued and "[F] LEAVE QUEUE" or "[F] JOIN QUEUE"
		TweenService:Create(queueButton, TweenInfo.new(0.18, Enum.EasingStyle.Quad), {
			BackgroundColor3 = targetColor,
		}):Play()
	end
end

queueButton.MouseEnter:Connect(function()
	TweenService:Create(queueButton, TweenInfo.new(0.12), {
		Size = UDim2.fromOffset(132, 38),
	}):Play()
end)

queueButton.MouseLeave:Connect(function()
	TweenService:Create(queueButton, TweenInfo.new(0.12), {
		Size = UDim2.fromOffset(128, 36),
	}):Play()
end)

local function toggleQueue()
	if inMatch then
		return
	end
	queued = not queued
	playUiSound("rbxassetid://6895079853", 0.35, queued and 1.15 or 0.9)
	refreshTopBar()
	queueEvent:FireServer(queued and "Join" or "Leave")
end

queueButton.Activated:Connect(toggleQueue)

local UserInputService = game:GetService("UserInputService")
UserInputService.InputBegan:Connect(function(input, gameProcessed)
	if UserInputService:GetFocusedTextBox() then
		return
	end
	if gameProcessed and input.KeyCode ~= Enum.KeyCode.F then
		return
	end
	if input.KeyCode == Enum.KeyCode.F then
		toggleQueue()
	end
end)

local function isLocalParticipant(participants)
	if typeof(participants) ~= "table" then
		return false
	end
	local userId = localPlayer.UserId
	local userIdStr = tostring(userId)
	if participants[userId] == true or participants[userIdStr] == true then
		return true
	end
	for _, value in ipairs(participants) do
		if value == userId or tostring(value) == userIdStr then
			return true
		end
	end
	return false
end

queueStatus.OnClientEvent:Connect(function(arg1, arg2, arg3)
	if typeof(arg1) == "table" then
		queueCount = arg1.Count or arg1.QueueCount or 0
		queueMax = arg1.Max or arg1.MaxPlayers or 2
		local matchActive = (arg1.InMatch == true) or (arg1.Active == true)
		if arg1.Participants ~= nil then
			inMatch = matchActive and isLocalParticipant(arg1.Participants)
		else
			inMatch = matchActive
		end
		matchTimeLeft = arg1.TimeLeft or matchTimeLeft
		matchKillsToWin = arg1.KillsToWin or matchKillsToWin
		if arg1.Queued ~= nil then
			queued = arg1.Queued
		end
	else
		queueCount = tonumber(arg1) or 0
		queueMax = tonumber(arg2) or 2
		if typeof(arg3) == "table" then
			local matchActive = (arg3.InMatch == true) or (arg3.Active == true)
			if arg3.Participants ~= nil then
				inMatch = matchActive and isLocalParticipant(arg3.Participants)
			else
				inMatch = matchActive
			end
			matchTimeLeft = arg3.TimeLeft or matchTimeLeft
			matchKillsToWin = arg3.KillsToWin or matchKillsToWin
			if arg3.Queued ~= nil then
				queued = arg3.Queued
			end
		elseif typeof(arg3) == "boolean" then
			inMatch = arg3
		end
	end

	if inMatch then
		queued = false
	end
	refreshTopBar()
end)

-- Smooth client-side match timer tick
task.spawn(function()
	while true do
		task.wait(1)
		if inMatch and matchTimeLeft > 0 then
			matchTimeLeft = math.max(0, matchTimeLeft - 1)
			refreshTopBar()
		end
	end
end)

-- ============================================================================
-- 2. TOP-RIGHT KILLFEED / STYLE FEED
-- ============================================================================
local feedContainer = Instance.new("Frame")
feedContainer.Name = "KillfeedContainer"
feedContainer.AnchorPoint = Vector2.new(1, 0)
feedContainer.Position = UDim2.new(1, -16, 0, 14)
feedContainer.Size = UDim2.fromOffset(330, 260)
feedContainer.BackgroundTransparency = 1
feedContainer.Parent = screenGui

local feedLayout = Instance.new("UIListLayout")
feedLayout.SortOrder = Enum.SortOrder.LayoutOrder
feedLayout.HorizontalAlignment = Enum.HorizontalAlignment.Right
feedLayout.VerticalAlignment = Enum.VerticalAlignment.Top
feedLayout.Padding = UDim.new(0, 6)
feedLayout.Parent = feedContainer

local feedOrder = 0
local MAX_FEED_ITEMS = 5

local function pushFeedItem(titleText, accentColor, iconText)
	feedOrder -= 1 -- negative order puts newest at top

	local children = {}
	for _, child in ipairs(feedContainer:GetChildren()) do
		if child:IsA("Frame") then
			table.insert(children, child)
		end
	end
	if #children >= MAX_FEED_ITEMS then
		table.sort(children, function(a, b)
			return a.LayoutOrder < b.LayoutOrder
		end)
		local oldest = children[#children]
		if oldest then
			oldest:Destroy()
		end
	end

	local item = Instance.new("Frame")
	item.Name = "FeedItem"
	item.LayoutOrder = feedOrder
	item.Size = UDim2.fromOffset(320, 34)
	item.BackgroundColor3 = Color3.fromRGB(14, 18, 28)
	item.BackgroundTransparency = 0.15
	item.ClipsDescendants = true
	item.Parent = feedContainer
	addCorner(item, 8)
	local stroke = addStroke(item, accentColor, 1.25, 0.2)

	local accentBar = Instance.new("Frame")
	accentBar.Size = UDim2.new(0, 4, 1, 0)
	accentBar.BackgroundColor3 = accentColor
	accentBar.BorderSizePixel = 0
	accentBar.Parent = item

	local label = Instance.new("TextLabel")
	label.BackgroundTransparency = 1
	label.Position = UDim2.fromOffset(12, 0)
	label.Size = UDim2.new(1, -18, 1, 0)
	label.Font = Enum.Font.GothamSemibold
	label.Text = (iconText and (iconText .. " ") or "") .. titleText
	label.TextColor3 = Color3.fromRGB(240, 246, 255)
	label.TextSize = 13
	label.TextXAlignment = Enum.TextXAlignment.Left
	label.TextTruncate = Enum.TextTruncate.AtEnd
	label.Parent = item

	-- Pop-in animation
	item.Size = UDim2.fromOffset(260, 0)
	TweenService:Create(item, TweenInfo.new(0.2, Enum.EasingStyle.Back, Enum.EasingDirection.Out), {
		Size = UDim2.fromOffset(320, 34),
	}):Play()

	task.delay(4.2, function()
		if not item.Parent then
			return
		end
		local fade = TweenService:Create(item, TweenInfo.new(0.35, Enum.EasingStyle.Quad), {
			BackgroundTransparency = 1,
			Size = UDim2.fromOffset(320, 0),
		})
		TweenService:Create(label, TweenInfo.new(0.3), { TextTransparency = 1 }):Play()
		TweenService:Create(stroke, TweenInfo.new(0.3), { Transparency = 1 }):Play()
		TweenService:Create(accentBar, TweenInfo.new(0.3), { BackgroundTransparency = 1 }):Play()
		fade:Play()
		fade.Completed:Connect(function()
			if item.Parent then
				item:Destroy()
			end
		end)
	end)
end

-- ============================================================================
-- 3. CENTER-TOP TRICKSHOT / TIER-UP BANNER
-- ============================================================================
local bannerFrame = Instance.new("Frame")
bannerFrame.Name = "CenterBanner"
bannerFrame.AnchorPoint = Vector2.new(0.5, 0)
bannerFrame.Position = UDim2.new(0.5, 0, 0, 82)
bannerFrame.Size = UDim2.fromOffset(480, 74)
bannerFrame.BackgroundColor3 = Color3.fromRGB(16, 20, 34)
bannerFrame.BackgroundTransparency = 0.1
bannerFrame.Visible = false
bannerFrame.Parent = screenGui
addCorner(bannerFrame, 14)
local bannerStroke = addStroke(bannerFrame, Color3.fromRGB(255, 205, 60), 2, 0.1)

local bannerScale = Instance.new("UIScale")
bannerScale.Scale = 1
bannerScale.Parent = bannerFrame

local bannerTitle = Instance.new("TextLabel")
bannerTitle.Name = "BannerTitle"
bannerTitle.BackgroundTransparency = 1
bannerTitle.Position = UDim2.fromOffset(12, 8)
bannerTitle.Size = UDim2.new(1, -24, 0, 36)
bannerTitle.Font = Enum.Font.GothamBlack
bannerTitle.Text = "TIER UP: DEADEYE!"
bannerTitle.TextColor3 = Color3.fromRGB(255, 220, 75)
bannerTitle.TextSize = 24
bannerTitle.Parent = bannerFrame

local bannerSub = Instance.new("TextLabel")
bannerSub.Name = "BannerSub"
bannerSub.BackgroundTransparency = 1
bannerSub.Position = UDim2.fromOffset(12, 42)
bannerSub.Size = UDim2.new(1, -24, 0, 22)
bannerSub.Font = Enum.Font.GothamBold
bannerSub.Text = "Streak bonus active"
bannerSub.TextColor3 = Color3.fromRGB(220, 235, 255)
bannerSub.TextSize = 13
bannerSub.Parent = bannerFrame

local bannerToken = 0

local function showCenterBanner(title, subtitle, accentColor, duration)
	bannerToken += 1
	local myToken = bannerToken

	bannerTitle.Text = title
	bannerTitle.TextColor3 = accentColor
	bannerSub.Text = subtitle or ""
	bannerStroke.Color = accentColor

	bannerFrame.Visible = true
	bannerFrame.BackgroundTransparency = 0.12
	bannerTitle.TextTransparency = 0
	bannerSub.TextTransparency = 0
	bannerStroke.Transparency = 0.1
	bannerScale.Scale = 0.65

	TweenService:Create(bannerScale, TweenInfo.new(0.28, Enum.EasingStyle.Back, Enum.EasingDirection.Out), {
		Scale = 1,
	}):Play()

	task.delay(duration or 2.8, function()
		if bannerToken ~= myToken then
			return
		end
		local t1 = TweenService:Create(bannerFrame, TweenInfo.new(0.35), { BackgroundTransparency = 1 })
		TweenService:Create(bannerTitle, TweenInfo.new(0.35), { TextTransparency = 1 }):Play()
		TweenService:Create(bannerSub, TweenInfo.new(0.35), { TextTransparency = 1 }):Play()
		TweenService:Create(bannerStroke, TweenInfo.new(0.35), { Transparency = 1 }):Play()
		t1:Play()
		t1.Completed:Connect(function()
			if bannerToken == myToken then
				bannerFrame.Visible = false
			end
		end)
	end)
end

local WEAPON_DISPLAY_NAMES = {
	PulseRail = "Pistola Tática",
	ScatterCannon = "Espingarda Tática",
	RicochetDisc = "Granada",
	DashBlade = "Faca de Mão",
	["Pulse Railgun"] = "Pistola Tática",
	["Scatter Cannon"] = "Espingarda Tática",
	["Plasma Disc"] = "Granada",
	["Cyber Katana"] = "Faca de Mão",
}

-- ============================================================================
-- ANNOUNCE EVENT HANDLER
-- ============================================================================
announceEvent.OnClientEvent:Connect(function(eventType, data)
	local payload = typeof(data) == "table" and data or { Text = tostring(data or "") }

	if eventType == "Kill" then
		local killer = payload.Killer or payload.Attacker or "Player"
		local victim = payload.Victim or payload.Target or "Opponent"
		local rawWeapon = tostring(payload.Weapon or "")
		local weapon = WEAPON_DISPLAY_NAMES[rawWeapon] or rawWeapon
		local tags = payload.Tags
		local tagStr = ""
		if typeof(tags) == "table" and #tags > 0 then
			tagStr = " [" .. table.concat(tags, " + ") .. "]"
		end
		local weaponStr = weapon ~= "" and (" (" .. weapon .. ")") or ""
		pushFeedItem(string.format("%s -> %s%s%s", killer, victim, weaponStr, tagStr), Color3.fromRGB(255, 85, 105), "⚡")

	elseif eventType == "TierUp" then
		local playerName = payload.Player or payload.PlayerName or localPlayer.Name
		local tierName = string.upper(tostring(payload.TierName or payload.Tier or "TRICKSTER"))
		local isLocal = (playerName == localPlayer.Name) or (payload.UserId == localPlayer.UserId)

		pushFeedItem(string.format("%s reached TIER: %s!", playerName, tierName), Color3.fromRGB(255, 210, 60), "★")
		if isLocal or payload.Player == nil then
			showCenterBanner("TIER UP: " .. tierName .. "!", payload.Subtitle or "Trickshot multiplier increased!", Color3.fromRGB(255, 215, 65), 2.8)
			playUiSound("rbxassetid://4612375233", 0.55, 1.05)
		end

	elseif eventType == "MatchEnd" then
		inMatch = false
		queued = false
		refreshTopBar()

		local winner = payload.Winner or payload.WinnerName or payload.Text or "Match Complete"
		local kills = tonumber(payload.Kills) or 0
		local scoreText = payload.ScoreText or string.format("%d Kills", kills)
		pushFeedItem("MATCH WINNER: " .. tostring(winner), Color3.fromRGB(80, 255, 165), "🏆")
		showCenterBanner("WINNER: " .. string.upper(tostring(winner)) .. "!", scoreText, Color3.fromRGB(80, 255, 165), 4.0)
		playUiSound("rbxassetid://1843404009", 0.5, 1.0)

	elseif eventType == "Crystal" then
		local playerName = payload.Player or payload.PlayerName or "Player"
		local bonus = payload.Points or payload.Bonus or 100
		pushFeedItem(string.format("%s shattered Crystal (+%s)", playerName, tostring(bonus)), Color3.fromRGB(0, 240, 255), "◆")

	elseif eventType == "MatchStart" then
		if isLocalParticipant(payload.Participants) then
			inMatch = true
			queued = false
		else
			inMatch = false
		end
		matchTimeLeft = payload.RoundSeconds or payload.TimeLeft or 180
		matchKillsToWin = payload.KillsToWin or 10
		refreshTopBar()
		showCenterBanner("MATCH LIVE!", "Style kills & ricochets earn bonus points!", Color3.fromRGB(0, 225, 255), 2.2)
	end
end)

refreshTopBar()

