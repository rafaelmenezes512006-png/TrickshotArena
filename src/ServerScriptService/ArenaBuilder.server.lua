local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local COLOR_ASPHALT = Color3.fromRGB(44, 46, 50)
local COLOR_CONCRETE = Color3.fromRGB(92, 95, 98)
local COLOR_DARK_CONCRETE = Color3.fromRGB(58, 60, 64)
local COLOR_METAL = Color3.fromRGB(74, 78, 84)
local COLOR_CRATE_OLIVE = Color3.fromRGB(78, 86, 68)
local COLOR_CRATE_TAN = Color3.fromRGB(128, 114, 92)
local COLOR_ACCENT_BLUE = Color3.fromRGB(70, 175, 220)
local COLOR_ACCENT_AMBER = Color3.fromRGB(235, 165, 55)

local COLOR_WOOD = Color3.fromRGB(122, 92, 62)
local COLOR_WOOD_TRIM = Color3.fromRGB(78, 58, 38)

local function getCombatFX(): RemoteEvent?
	local remotes = ReplicatedStorage:FindFirstChild("Remotes")
	if remotes then
		local fx = remotes:FindFirstChild("CombatFX")
		if fx and fx:IsA("RemoteEvent") then
			return fx
		end
	end
	return nil
end

local function makePart(props: { [string]: any }): Part
	local part = Instance.new("Part")
	part.Anchored = true
	part.TopSurface = Enum.SurfaceType.Smooth
	part.BottomSurface = Enum.SurfaceType.Smooth
	for key, val in pairs(props) do
		(part :: any)[key] = val
	end
	return part
end

local function makeWedge(props: { [string]: any }): WedgePart
	local wedge = Instance.new("WedgePart")
	wedge.Anchored = true
	wedge.TopSurface = Enum.SurfaceType.Smooth
	wedge.BottomSurface = Enum.SurfaceType.Smooth
	for key, val in pairs(props) do
		(wedge :: any)[key] = val
	end
	return wedge
end

local function addPaintedStrip(parent: Instance, size: Vector3, cframe: CFrame, color: Color3, name: string?, material: Enum.Material?)
	local strip = makePart({
		Name = name or "TacticalStrip",
		Size = size,
		CFrame = cframe,
		Color = color,
		Material = material or Enum.Material.SmoothPlastic,
		CanCollide = false,
	})
	strip.Parent = parent
	return strip
end

local function addNeonTrim(parent: Instance, size: Vector3, cframe: CFrame, color: Color3, name: string?)
	local trim = makePart({
		Name = name or "AccentStrip",
		Size = size,
		CFrame = cframe,
		Color = color,
		Material = Enum.Material.Neon,
		CanCollide = false,
	})
	trim.Parent = parent
	return trim
end

local function createRicochetPanel(parent: Instance, cframe: CFrame, size: Vector3, accentColor: Color3, name: string)
	local panel = makePart({
		Name = name,
		Size = size,
		CFrame = cframe,
		Color = Color3.fromRGB(150, 170, 185),
		Material = Enum.Material.Glass,
		Transparency = 0.45,
		Reflectance = 0.3,
		CanCollide = true,
	})
	panel:SetAttribute("RicochetWall", true)
	panel.Parent = parent

	-- Subtle tactical accent strips so ricochet affordance stays clear
	local frameThickness = 0.25
	addNeonTrim(panel, Vector3.new(size.X + 0.15, frameThickness, size.Z + 0.15), cframe * CFrame.new(0, size.Y * 0.5, 0), accentColor, name .. "_Top")
	addNeonTrim(panel, Vector3.new(size.X + 0.15, frameThickness, size.Z + 0.15), cframe * CFrame.new(0, -size.Y * 0.5, 0), accentColor, name .. "_Bot")
	return panel
end

local function hookJumpPad(pad: Part, boostY: number, forwardBoost: number?)
	local debounce: { [Player]: number } = {}
	pad.Touched:Connect(function(hit)
		local character = hit.Parent
		if not character then
			return
		end
		local player = Players:GetPlayerFromCharacter(character)
		local root = character:FindFirstChild("HumanoidRootPart")
		local humanoid = character:FindFirstChildOfClass("Humanoid")
		if not root or not root:IsA("BasePart") or not humanoid or humanoid.Health <= 0 then
			return
		end

		local key = player or (character :: any)
		local now = os.clock()
		if debounce[key] and now - debounce[key] < 0.45 then
			return
		end
		debounce[key] = now

		local vel = root.AssemblyLinearVelocity
		local horiz = Vector3.new(vel.X, 0, vel.Z)
		if forwardBoost and forwardBoost > 0 and horiz.Magnitude > 1 then
			horiz = horiz.Unit * (horiz.Magnitude + forwardBoost)
		end
		root.AssemblyLinearVelocity = Vector3.new(horiz.X, boostY, horiz.Z)

		local fx = getCombatFX()
		if fx then
			fx:FireAllClients("JumpPad", {
				Position = pad.Position,
				Color = pad.Color,
			})
		end
	end)
end

local function createJumpPad(parent: Instance, position: Vector3, color: Color3, name: string, boostY: number)
	local base = makePart({
		Name = name .. "_Base",
		Size = Vector3.new(9, 0.6, 9),
		Position = position,
		Color = COLOR_METAL,
		Material = Enum.Material.DiamondPlate,
	})
	base.Parent = parent

	local pad = makePart({
		Name = name,
		Size = Vector3.new(6.5, 0.35, 6.5),
		Position = position + Vector3.new(0, 0.35, 0),
		Color = COLOR_DARK_CONCRETE,
		Material = Enum.Material.Metal,
		CanCollide = false,
	})
	pad:SetAttribute("JumpPad", true)
	pad.Parent = parent

	-- Subtle accent ring on JumpPad for clear affordance
	addNeonTrim(pad, Vector3.new(6.8, 0.14, 0.28), CFrame.new(position + Vector3.new(0, 0.52, 3.25)), color, name .. "_StripN")
	addNeonTrim(pad, Vector3.new(6.8, 0.14, 0.28), CFrame.new(position + Vector3.new(0, 0.52, -3.25)), color, name .. "_StripS")
	addNeonTrim(pad, Vector3.new(0.28, 0.14, 6.8), CFrame.new(position + Vector3.new(3.25, 0.52, 0)), color, name .. "_StripE")
	addNeonTrim(pad, Vector3.new(0.28, 0.14, 6.8), CFrame.new(position + Vector3.new(-3.25, 0.52, 0)), color, name .. "_StripW")

	hookJumpPad(pad, boostY, 12)
	return pad
end

local function createRamp(parent: Instance, startPos: Vector3, endPos: Vector3, width: number, color: Color3, name: string)
	local diff = endPos - startPos
	local length = diff.Magnitude
	local mid = (startPos + endPos) * 0.5
	local cf = CFrame.lookAt(mid, endPos)
	local ramp = makePart({
		Name = name,
		Size = Vector3.new(width, 1.2, length),
		CFrame = cf,
		Color = COLOR_METAL,
		Material = Enum.Material.DiamondPlate,
	})
	ramp.Parent = parent
	addPaintedStrip(ramp, Vector3.new(width, 0.2, 0.4), cf * CFrame.new(0, 0.62, -length * 0.48), color, name .. "_Edge")
	return ramp
end

local function createConcretePillar(parent: Instance, baseCenter: Vector3, height: number, width: number, name: string)
	local model = Instance.new("Model")
	model.Name = name
	model.Parent = parent

	local baseH = 0.8
	local capH = 0.8
	local chamferH = 0.7
	local chamferDepth = 0.65
	local plinthW = width + chamferDepth * 2

	local basePlinth = makePart({
		Name = "BasePlinth",
		Size = Vector3.new(plinthW, baseH, plinthW),
		Position = baseCenter + Vector3.new(0, baseH * 0.5, 0),
		Color = COLOR_DARK_CONCRETE,
		Material = Enum.Material.Concrete,
	})
	basePlinth.Parent = model

	local shaftH = math.max(1, height - baseH - capH)
	local shaft = makePart({
		Name = "Shaft",
		Size = Vector3.new(width, shaftH, width),
		Position = baseCenter + Vector3.new(0, baseH + shaftH * 0.5, 0),
		Color = COLOR_CONCRETE,
		Material = Enum.Material.Concrete,
	})
	shaft.Parent = model

	local collar = makePart({
		Name = "SteelCollar",
		Size = Vector3.new(width + 0.35, 0.45, width + 0.35),
		Position = baseCenter + Vector3.new(0, height - capH - chamferH - 0.25, 0),
		Color = COLOR_METAL,
		Material = Enum.Material.Metal,
	})
	collar.Parent = model

	local topCap = makePart({
		Name = "TopCap",
		Size = Vector3.new(plinthW, capH, plinthW),
		Position = baseCenter + Vector3.new(0, height - capH * 0.5, 0),
		Color = COLOR_DARK_CONCRETE,
		Material = Enum.Material.Concrete,
	})
	topCap.Parent = model

	local dirs = {
		Vector3.new(1, 0, 0),
		Vector3.new(-1, 0, 0),
		Vector3.new(0, 0, 1),
		Vector3.new(0, 0, -1),
	}
	for idx, dir in ipairs(dirs) do
		local dist = width * 0.5 + chamferDepth * 0.5
		local botPos = baseCenter + Vector3.new(0, baseH + chamferH * 0.5, 0) + dir * dist
		local botChamfer = makeWedge({
			Name = "BaseChamfer" .. idx,
			Size = Vector3.new(width, chamferH, chamferDepth),
			CFrame = CFrame.lookAt(botPos, botPos + dir),
			Color = COLOR_DARK_CONCRETE,
			Material = Enum.Material.Concrete,
			CanCollide = false,
		})
		botChamfer.Parent = model

		local topPos = baseCenter + Vector3.new(0, height - capH - chamferH * 0.5, 0) + dir * dist
		local topChamfer = makeWedge({
			Name = "CapChamfer" .. idx,
			Size = Vector3.new(width, chamferH, chamferDepth),
			CFrame = CFrame.lookAt(topPos, topPos + dir) * CFrame.Angles(0, 0, math.pi),
			Color = COLOR_DARK_CONCRETE,
			Material = Enum.Material.Concrete,
			CanCollide = false,
		})
		topChamfer.Parent = model
	end

	return model
end

local function createSteelBeam(parent: Instance, startPos: Vector3, endPos: Vector3, height: number, thickness: number, name: string)
	local model = Instance.new("Model")
	model.Name = name
	model.Parent = parent

	local diff = endPos - startPos
	local length = diff.Magnitude
	local mid = (startPos + endPos) * 0.5
	local cf = CFrame.lookAt(mid, endPos)
	local flangeH = math.max(0.2, height * 0.2)

	local web = makePart({
		Name = "Web",
		Size = Vector3.new(thickness * 0.45, height - flangeH * 2, length),
		CFrame = cf,
		Color = COLOR_METAL,
		Material = Enum.Material.Metal,
	})
	web.Parent = model

	local topFlange = makePart({
		Name = "TopFlange",
		Size = Vector3.new(thickness, flangeH, length),
		CFrame = cf * CFrame.new(0, (height - flangeH) * 0.5, 0),
		Color = COLOR_DARK_CONCRETE,
		Material = Enum.Material.Metal,
	})
	topFlange.Parent = model

	local botFlange = makePart({
		Name = "BotFlange",
		Size = Vector3.new(thickness, flangeH, length),
		CFrame = cf * CFrame.new(0, -(height - flangeH) * 0.5, 0),
		Color = COLOR_DARK_CONCRETE,
		Material = Enum.Material.Metal,
	})
	botFlange.Parent = model

	return model
end

local function createShippingCrate(parent: Instance, position: Vector3, size: Vector3, color: Color3, material: Enum.Material, yawDeg: number, name: string, trimColor: Color3?)
	local model = Instance.new("Model")
	model.Name = name
	model.Parent = parent

	local cf = CFrame.new(position) * CFrame.Angles(0, math.rad(yawDeg), 0)
	local body = makePart({
		Name = "Body",
		Size = size,
		CFrame = cf,
		Color = color,
		Material = material,
	})
	body.Parent = model

	local frameColor = trimColor or (if material == Enum.Material.WoodPlanks or material == Enum.Material.Wood then COLOR_WOOD_TRIM else COLOR_DARK_CONCRETE)
	local frameMat = if material == Enum.Material.WoodPlanks or material == Enum.Material.Wood then Enum.Material.Wood else Enum.Material.Metal
	local railT = 0.28

	-- Top & bottom perimeter trim rails
	for _, ySign in ipairs({ -1, 1 }) do
		local yOff = ySign * (size.Y * 0.5 - railT * 0.35)
		for _, zSign in ipairs({ -1, 1 }) do
			local railX = makePart({
				Name = "RailX",
				Size = Vector3.new(size.X + 0.12, railT, railT),
				CFrame = cf * CFrame.new(0, yOff, zSign * (size.Z * 0.5 - railT * 0.35)),
				Color = frameColor,
				Material = frameMat,
				CanCollide = false,
			})
			railX.Parent = model
		end
		for _, xSign in ipairs({ -1, 1 }) do
			local railZ = makePart({
				Name = "RailZ",
				Size = Vector3.new(railT, railT, size.Z + 0.12),
				CFrame = cf * CFrame.new(xSign * (size.X * 0.5 - railT * 0.35), yOff, 0),
				Color = frameColor,
				Material = frameMat,
				CanCollide = false,
			})
			railZ.Parent = model
		end
	end

	-- 4 vertical corner posts
	for _, xSign in ipairs({ -1, 1 }) do
		for _, zSign in ipairs({ -1, 1 }) do
			local post = makePart({
				Name = "CornerPost",
				Size = Vector3.new(railT, size.Y + 0.08, railT),
				CFrame = cf * CFrame.new(xSign * (size.X * 0.5 - railT * 0.35), 0, zSign * (size.Z * 0.5 - railT * 0.35)),
				Color = frameColor,
				Material = frameMat,
				CanCollide = false,
			})
			post.Parent = model
		end
	end

	-- Subtle tactical stencil stripe
	addPaintedStrip(model, Vector3.new(size.X + 0.06, 0.22, size.Z + 0.06), cf * CFrame.new(0, size.Y * 0.15, 0), COLOR_ACCENT_AMBER, name .. "_Stencil", Enum.Material.SmoothPlastic)

	return model
end

local function createConcreteBarrier(parent: Instance, baseCenter: Vector3, length: number, height: number, yawDeg: number, name: string)
	local model = Instance.new("Model")
	model.Name = name
	model.Parent = parent

	local cf = CFrame.new(baseCenter) * CFrame.Angles(0, math.rad(yawDeg), 0)
	local baseH = height * 0.24
	local baseDepth = 2.6
	local coreDepth = 1.15
	local slopeDepth = (baseDepth - coreDepth) * 0.5
	local slopeH = height * 0.56

	local base = makePart({
		Name = "Base",
		Size = Vector3.new(length, baseH, baseDepth),
		CFrame = cf * CFrame.new(0, baseH * 0.5, 0),
		Color = COLOR_DARK_CONCRETE,
		Material = Enum.Material.Concrete,
	})
	base.Parent = model

	local core = makePart({
		Name = "Core",
		Size = Vector3.new(length, height - baseH, coreDepth),
		CFrame = cf * CFrame.new(0, baseH + (height - baseH) * 0.5, 0),
		Color = COLOR_CONCRETE,
		Material = Enum.Material.Concrete,
	})
	core.Parent = model

	local frontSlope = makeWedge({
		Name = "FrontSlope",
		Size = Vector3.new(length, slopeH, slopeDepth),
		CFrame = cf * CFrame.new(0, baseH + slopeH * 0.5, -(coreDepth * 0.5 + slopeDepth * 0.5)),
		Color = COLOR_CONCRETE,
		Material = Enum.Material.Concrete,
	})
	frontSlope.Parent = model

	local backSlope = makeWedge({
		Name = "BackSlope",
		Size = Vector3.new(length, slopeH, slopeDepth),
		CFrame = cf * CFrame.new(0, baseH + slopeH * 0.5, coreDepth * 0.5 + slopeDepth * 0.5) * CFrame.Angles(0, math.pi, 0),
		Color = COLOR_CONCRETE,
		Material = Enum.Material.Concrete,
	})
	backSlope.Parent = model

	-- Top tactical hazard stripe
	addPaintedStrip(model, Vector3.new(length + 0.04, 0.14, coreDepth + 0.04), cf * CFrame.new(0, height - 0.2, 0), COLOR_ACCENT_AMBER, name .. "_Stripe", Enum.Material.SmoothPlastic)

	return model
end

local function buildArena1()
	local arena = workspace:FindFirstChild("Arena1")
	if arena and arena:GetAttribute("ArenaBuilt") then
		return
	end
	if not arena then
		arena = Instance.new("Folder")
		arena.Name = "Arena1"
		arena.Parent = workspace
	end

	-- Main floor (150x2x150) at (0,0,0) - dark tactical asphalt
	local floor = makePart({
		Name = "ArenaFloor",
		Size = Vector3.new(150, 2, 150),
		Position = Vector3.new(0, 0, 0),
		Color = COLOR_ASPHALT,
		Material = Enum.Material.Asphalt,
	})
	floor.Parent = arena

	-- Painted tactical floor border & court lines
	addPaintedStrip(arena, Vector3.new(150, 0.12, 1.5), CFrame.new(0, 1.04, 74.25), COLOR_ACCENT_AMBER, "BorderN")
	addPaintedStrip(arena, Vector3.new(150, 0.12, 1.5), CFrame.new(0, 1.04, -74.25), COLOR_ACCENT_AMBER, "BorderS")
	addPaintedStrip(arena, Vector3.new(1.5, 0.12, 150), CFrame.new(74.25, 1.04, 0), COLOR_ACCENT_AMBER, "BorderE")
	addPaintedStrip(arena, Vector3.new(1.5, 0.12, 150), CFrame.new(-74.25, 1.04, 0), COLOR_ACCENT_AMBER, "BorderW")

	addPaintedStrip(arena, Vector3.new(146, 0.06, 0.4), CFrame.new(0, 1.03, 0), Color3.fromRGB(165, 168, 172), "CenterLineX")
	addPaintedStrip(arena, Vector3.new(0.4, 0.06, 146), CFrame.new(0, 1.03, 0), Color3.fromRGB(165, 168, 172), "CenterLineZ")

	-- Perimeter walls (height 32) - tactical concrete
	local wallHeight = 32
	local wallConfigs = {
		{ Name = "WallNorth", Size = Vector3.new(154, wallHeight, 2), Pos = Vector3.new(0, wallHeight * 0.5, -76) },
		{ Name = "WallSouth", Size = Vector3.new(154, wallHeight, 2), Pos = Vector3.new(0, wallHeight * 0.5, 76) },
		{ Name = "WallEast", Size = Vector3.new(2, wallHeight, 154), Pos = Vector3.new(76, wallHeight * 0.5, 0) },
		{ Name = "WallWest", Size = Vector3.new(2, wallHeight, 154), Pos = Vector3.new(-76, wallHeight * 0.5, 0) },
	}
	for _, w in ipairs(wallConfigs) do
		local wall = makePart({
			Name = w.Name,
			Size = w.Size,
			Position = w.Pos,
			Color = COLOR_CONCRETE,
			Material = Enum.Material.Concrete,
		})
		wall.Parent = arena
		addPaintedStrip(wall, Vector3.new(w.Size.X, 0.6, w.Size.Z), CFrame.new(w.Pos + Vector3.new(0, wallHeight * 0.5 + 0.3, 0)), COLOR_DARK_CONCRETE, w.Name .. "_Crown", Enum.Material.Metal)
	end

	-- Angled RicochetWall panels at 4 corners and 4 mid-sides
	local cornerOffset = 66
	local cornerAngles = {
		{ Pos = Vector3.new(-cornerOffset, 15, -cornerOffset), Yaw = math.rad(45), Color = COLOR_ACCENT_BLUE },
		{ Pos = Vector3.new(cornerOffset, 15, -cornerOffset), Yaw = math.rad(-45), Color = COLOR_ACCENT_AMBER },
		{ Pos = Vector3.new(-cornerOffset, 15, cornerOffset), Yaw = math.rad(-45), Color = COLOR_ACCENT_AMBER },
		{ Pos = Vector3.new(cornerOffset, 15, cornerOffset), Yaw = math.rad(45), Color = COLOR_ACCENT_BLUE },
	}
	for i, c in ipairs(cornerAngles) do
		local cf = CFrame.new(c.Pos) * CFrame.Angles(0, c.Yaw, 0)
		createRicochetPanel(arena, cf, Vector3.new(24, 26, 1.2), c.Color, "RicochetCorner" .. i)
	end

	local midPanels = {
		{ Pos = Vector3.new(0, 14, -71), Rot = CFrame.Angles(math.rad(14), 0, 0), Color = COLOR_ACCENT_AMBER },
		{ Pos = Vector3.new(0, 14, 71), Rot = CFrame.Angles(math.rad(-14), 0, 0), Color = COLOR_ACCENT_AMBER },
		{ Pos = Vector3.new(-71, 14, 0), Rot = CFrame.Angles(0, math.rad(90), 0) * CFrame.Angles(math.rad(14), 0, 0), Color = COLOR_ACCENT_BLUE },
		{ Pos = Vector3.new(71, 14, 0), Rot = CFrame.Angles(0, math.rad(-90), 0) * CFrame.Angles(math.rad(14), 0, 0), Color = COLOR_ACCENT_BLUE },
	}
	for i, m in ipairs(midPanels) do
		createRicochetPanel(arena, CFrame.new(m.Pos) * m.Rot, Vector3.new(28, 20, 1.2), m.Color, "RicochetMid" .. i)
	end

	-- 4 Corner Sniper Towers (elevated platforms at y=16) with ramps & steel support columns
	local towerPositions = {
		{ Pos = Vector3.new(-52, 16, -52), RampStart = Vector3.new(-30, 1, -52), RampEnd = Vector3.new(-42, 16, -52), SignX = -1, SignZ = -1 },
		{ Pos = Vector3.new(52, 16, -52), RampStart = Vector3.new(30, 1, -52), RampEnd = Vector3.new(42, 16, -52), SignX = 1, SignZ = -1 },
		{ Pos = Vector3.new(-52, 16, 52), RampStart = Vector3.new(-30, 1, 52), RampEnd = Vector3.new(-42, 16, 52), SignX = -1, SignZ = 1 },
		{ Pos = Vector3.new(52, 16, 52), RampStart = Vector3.new(30, 1, 52), RampEnd = Vector3.new(42, 16, 52), SignX = 1, SignZ = 1 },
	}
	for i, t in ipairs(towerPositions) do
		local plat = makePart({
			Name = "SniperTower" .. i,
			Size = Vector3.new(20, 2, 20),
			Position = t.Pos,
			Color = COLOR_METAL,
			Material = Enum.Material.Metal,
		})
		plat.Parent = arena
		addPaintedStrip(plat, Vector3.new(20.4, 0.3, 20.4), CFrame.new(t.Pos + Vector3.new(0, 0.9, 0)), COLOR_DARK_CONCRETE, "TowerTrim" .. i, Enum.Material.Metal)
		createRamp(arena, t.RampStart, t.RampEnd, 7, COLOR_ACCENT_AMBER, "TowerRamp" .. i)

		-- Architectural concrete support pillars & steel cross-beams under each tower
		local innerX = t.Pos.X - t.SignX * 8
		local outerX = t.Pos.X + t.SignX * 8
		local innerZ = t.Pos.Z - t.SignZ * 8
		local outerZ = t.Pos.Z + t.SignZ * 8
		createConcretePillar(arena, Vector3.new(innerX, 1, innerZ), 14, 2.2, "TowerPillarInner" .. i)
		createConcretePillar(arena, Vector3.new(outerX, 1, innerZ), 14, 2.2, "TowerPillarSideX" .. i)
		createConcretePillar(arena, Vector3.new(innerX, 1, outerZ), 14, 2.2, "TowerPillarSideZ" .. i)
		createSteelBeam(arena, Vector3.new(innerX, 14.3, innerZ), Vector3.new(outerX, 14.3, innerZ), 1.4, 1.0, "TowerBeamX" .. i)
		createSteelBeam(arena, Vector3.new(innerX, 14.3, innerZ), Vector3.new(innerX, 14.3, outerZ), 1.4, 1.0, "TowerBeamZ" .. i)
	end

	-- Perimeter architectural concrete pillars & overhead industrial steel beams
	local wallPillarOffsets = { -36, 0, 36 }
	for idx, offset in ipairs(wallPillarOffsets) do
		createConcretePillar(arena, Vector3.new(offset, 1, -72.5), 30, 3.0, "WallPillarN" .. idx)
		createConcretePillar(arena, Vector3.new(offset, 1, 72.5), 30, 3.0, "WallPillarS" .. idx)
		createConcretePillar(arena, Vector3.new(-72.5, 1, offset), 30, 3.0, "WallPillarW" .. idx)
		createConcretePillar(arena, Vector3.new(72.5, 1, offset), 30, 3.0, "WallPillarE" .. idx)
	end
	createSteelBeam(arena, Vector3.new(-72.5, 29.8, -36), Vector3.new(72.5, 29.8, -36), 1.8, 1.2, "OverheadBeamN")
	createSteelBeam(arena, Vector3.new(-72.5, 29.8, 36), Vector3.new(72.5, 29.8, 36), 1.8, 1.2, "OverheadBeamS")
	createSteelBeam(arena, Vector3.new(-36, 29.8, -72.5), Vector3.new(-36, 29.8, 72.5), 1.8, 1.2, "OverheadBeamW")
	createSteelBeam(arena, Vector3.new(36, 29.8, -72.5), Vector3.new(36, 29.8, 72.5), 1.8, 1.2, "OverheadBeamE")

	-- Central elevated bridge/platform (y=12) + ramps & supporting pillars/beams
	local centerPlat = makePart({
		Name = "CenterBridge",
		Size = Vector3.new(34, 2, 18),
		Position = Vector3.new(0, 12, 0),
		Color = COLOR_METAL,
		Material = Enum.Material.Metal,
	})
	centerPlat.Parent = arena
	addPaintedStrip(centerPlat, Vector3.new(34.4, 0.3, 18.4), CFrame.new(0, 12.9, 0), COLOR_DARK_CONCRETE, "CenterBridgeTrim", Enum.Material.Metal)
	createRamp(arena, Vector3.new(-36, 1, 0), Vector3.new(-17, 12, 0), 8, COLOR_ACCENT_AMBER, "CenterRampW")
	createRamp(arena, Vector3.new(36, 1, 0), Vector3.new(17, 12, 0), 8, COLOR_ACCENT_AMBER, "CenterRampE")

	for _, xSign in ipairs({ -1, 1 }) do
		for _, zSign in ipairs({ -1, 1 }) do
			createConcretePillar(arena, Vector3.new(xSign * 14, 1, zSign * 7), 10, 2.2, "CenterPillar_" .. xSign .. "_" .. zSign)
		end
		createSteelBeam(arena, Vector3.new(xSign * 14, 10.3, -7), Vector3.new(xSign * 14, 10.3, 7), 1.4, 1.0, "CenterBeamZ_" .. xSign)
	end
	createSteelBeam(arena, Vector3.new(-14, 10.3, -7), Vector3.new(14, 10.3, -7), 1.4, 1.0, "CenterBeamN")
	createSteelBeam(arena, Vector3.new(-14, 10.3, 7), Vector3.new(14, 10.3, 7), 1.4, 1.0, "CenterBeamS")

	-- Tactical wooden/metal shipping-crate covers with trim & realistic concrete barriers
	createShippingCrate(arena, Vector3.new(-22, 4, -20), Vector3.new(6, 6, 6), COLOR_WOOD, Enum.Material.WoodPlanks, 10, "CrateNW")
	createShippingCrate(arena, Vector3.new(22, 4, -20), Vector3.new(6, 6, 6), COLOR_CRATE_TAN, Enum.Material.CorrugatedMetal, -15, "CrateNE")
	createShippingCrate(arena, Vector3.new(-22, 4, 20), Vector3.new(6, 6, 6), COLOR_CRATE_TAN, Enum.Material.CorrugatedMetal, -10, "CrateSW")
	createShippingCrate(arena, Vector3.new(22, 4, 20), Vector3.new(6, 6, 6), COLOR_WOOD, Enum.Material.WoodPlanks, 15, "CrateSE")
	createShippingCrate(arena, Vector3.new(-46, 3.5, 0), Vector3.new(3.5, 5, 10), COLOR_CRATE_OLIVE, Enum.Material.CorrugatedMetal, 0, "ContainerW")
	createShippingCrate(arena, Vector3.new(46, 3.5, 0), Vector3.new(3.5, 5, 10), COLOR_CRATE_OLIVE, Enum.Material.CorrugatedMetal, 0, "ContainerE")

	createConcreteBarrier(arena, Vector3.new(0, 1, -34), 12, 4.2, 0, "BarrierN")
	createConcreteBarrier(arena, Vector3.new(0, 1, 34), 12, 4.2, 0, "BarrierS")
	createConcreteBarrier(arena, Vector3.new(-24, 1, -40), 9, 4.0, 20, "BarrierNW")
	createConcreteBarrier(arena, Vector3.new(24, 1, -40), 9, 4.0, -20, "BarrierNE")
	createConcreteBarrier(arena, Vector3.new(-24, 1, 40), 9, 4.0, -20, "BarrierSW")
	createConcreteBarrier(arena, Vector3.new(24, 1, 40), 9, 4.0, 20, "BarrierSE")

	-- 4 JumpPads launching players upward
	local jumpPads = {
		{ Pos = Vector3.new(-32, 1.3, -24), Color = COLOR_ACCENT_BLUE },
		{ Pos = Vector3.new(32, 1.3, -24), Color = COLOR_ACCENT_BLUE },
		{ Pos = Vector3.new(-32, 1.3, 24), Color = COLOR_ACCENT_BLUE },
		{ Pos = Vector3.new(32, 1.3, 24), Color = COLOR_ACCENT_BLUE },
	}
	for i, jp in ipairs(jumpPads) do
		createJumpPad(arena, jp.Pos, jp.Color, "JumpPad" .. i, 78)
	end

	-- Spawns folder (6 spawns at varied positions/heights)
	local spawns = arena:FindFirstChild("Spawns")
	if not spawns then
		spawns = Instance.new("Folder")
		spawns.Name = "Spawns"
		spawns.Parent = arena
	end

	if #spawns:GetChildren() == 0 then
		local spawnPoints = {
			{ Name = "Spawn1", CFrame = CFrame.new(-52, 19, -52) * CFrame.Angles(0, math.rad(-135), 0) },
			{ Name = "Spawn2", CFrame = CFrame.new(52, 19, 52) * CFrame.Angles(0, math.rad(45), 0) },
			{ Name = "Spawn3", CFrame = CFrame.new(-52, 19, 52) * CFrame.Angles(0, math.rad(-45), 0) },
			{ Name = "Spawn4", CFrame = CFrame.new(52, 19, -52) * CFrame.Angles(0, math.rad(135), 0) },
			{ Name = "Spawn5", CFrame = CFrame.new(0, 4, -56) },
			{ Name = "Spawn6", CFrame = CFrame.new(0, 15, 0) },
		}
		for _, sp in ipairs(spawnPoints) do
			local spawnPart = makePart({
				Name = sp.Name,
				Size = Vector3.new(5, 0.5, 5),
				CFrame = sp.CFrame,
				Color = COLOR_ACCENT_BLUE,
				Material = Enum.Material.SmoothPlastic,
				Transparency = 0.7,
				CanCollide = false,
			})
			spawnPart.Parent = spawns
		end
	end

	arena:SetAttribute("ArenaBuilt", true)
end

local function createPracticeTarget(parent: Instance, position: Vector3, index: number, color: Color3?, customName: string?)
	local spawnCFrame = CFrame.new(position)
	local dummyColor = color or Color3.fromRGB(165, 68, 68)
	local dummyName = customName or ("PracticeTarget" .. index)

	local model = Instance.new("Model")
	model.Name = dummyName
	model:SetAttribute("TargetDummy", true)

	local torso = makePart({
		Name = "Torso",
		Size = Vector3.new(2.4, 2.8, 1.2),
		Position = spawnCFrame.Position + Vector3.new(0, 3.0, 0),
		Color = dummyColor,
		Material = Enum.Material.Metal,
	})
	torso.Parent = model

	local root = makePart({
		Name = "HumanoidRootPart",
		Size = Vector3.new(2.4, 2.8, 1.2),
		Position = torso.Position,
		Transparency = 1,
		CanCollide = false,
	})
	root.Parent = model

	local head = makePart({
		Name = "Head",
		Size = Vector3.new(1.5, 1.5, 1.5),
		Shape = Enum.PartType.Ball,
		Position = spawnCFrame.Position + Vector3.new(0, 5.2, 0),
		Color = Color3.fromRGB(220, 175, 70),
		Material = Enum.Material.SmoothPlastic,
	})
	head.Parent = model

	local pedestal = makePart({
		Name = "Pedestal",
		Size = Vector3.new(3.2, 1.4, 3.2),
		Position = spawnCFrame.Position + Vector3.new(0, 0.9, 0),
		Color = COLOR_METAL,
		Material = Enum.Material.Metal,
	})
	pedestal.Parent = model

	local humanoid = Instance.new("Humanoid")
	humanoid.MaxHealth = 100
	humanoid.Health = 100
	humanoid.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
	humanoid.Parent = model

	model.PrimaryPart = root
	model.Parent = parent

	-- Auto-respawn dummy by destroying and recreating a fresh model after 2.5s
	humanoid.Died:Connect(function()
		torso.Transparency = 0.8
		head.Transparency = 0.8
		torso.CanCollide = false
		head.CanCollide = false
		task.delay(2.5, function()
			local targetParent = model.Parent
			if model.Parent then
				model:Destroy()
			end
			if targetParent and targetParent.Parent then
				createPracticeTarget(targetParent, spawnCFrame.Position, index, dummyColor, dummyName)
			end
		end)
	end)

	return model
end

local function buildLobby()
	local lobby = workspace:FindFirstChild("Lobby")
	if lobby and lobby:GetAttribute("ArenaBuilt") then
		return
	end
	if not lobby then
		lobby = Instance.new("Folder")
		lobby.Name = "Lobby"
		lobby.Parent = workspace
	end

	-- Floor at (0, 0, 120) sized (60, 1, 50)
	local floor = makePart({
		Name = "LobbyFloor",
		Size = Vector3.new(60, 1, 50),
		Position = Vector3.new(0, 0, 120),
		Color = COLOR_ASPHALT,
		Material = Enum.Material.Concrete,
	})
	floor.Parent = lobby

	addPaintedStrip(lobby, Vector3.new(60, 0.12, 1), CFrame.new(0, 0.54, 95.5), COLOR_ACCENT_AMBER, "LobbyTrimN")
	addPaintedStrip(lobby, Vector3.new(60, 0.12, 1), CFrame.new(0, 0.54, 144.5), COLOR_ACCENT_AMBER, "LobbyTrimS")
	addPaintedStrip(lobby, Vector3.new(1, 0.12, 50), CFrame.new(-29.5, 0.54, 120), COLOR_ACCENT_AMBER, "LobbyTrimW")
	addPaintedStrip(lobby, Vector3.new(1, 0.12, 50), CFrame.new(29.5, 0.54, 120), COLOR_ACCENT_AMBER, "LobbyTrimE")

	-- SpawnLocation in Lobby
	local spawnLoc = lobby:FindFirstChildOfClass("SpawnLocation")
	if not spawnLoc then
		spawnLoc = Instance.new("SpawnLocation")
		spawnLoc.Name = "LobbySpawn"
		spawnLoc.Anchored = true
		spawnLoc.Size = Vector3.new(8, 1, 8)
		spawnLoc.Position = Vector3.new(0, 0.6, 132)
		spawnLoc.Color = COLOR_METAL
		spawnLoc.Material = Enum.Material.Metal
		spawnLoc.Transparency = 0.2
		spawnLoc.Neutral = true
		spawnLoc.Enabled = true
		spawnLoc.Duration = 0
		spawnLoc.Parent = lobby
	end

	-- Ricochet practice wall behind targets
	createRicochetPanel(lobby, CFrame.new(0, 7, 96.5), Vector3.new(28, 12, 1), COLOR_ACCENT_AMBER, "LobbyRicochetPanel")

	-- Architectural concrete pillars, overhead steel beams, firing-line barriers & tactical crates
	createConcretePillar(lobby, Vector3.new(-27, 0.5, 98), 14, 2.6, "LobbyPillarNW")
	createConcretePillar(lobby, Vector3.new(27, 0.5, 98), 14, 2.6, "LobbyPillarNE")
	createConcretePillar(lobby, Vector3.new(-27, 0.5, 142), 14, 2.6, "LobbyPillarSW")
	createConcretePillar(lobby, Vector3.new(27, 0.5, 142), 14, 2.6, "LobbyPillarSE")

	createSteelBeam(lobby, Vector3.new(-27, 13.8, 98), Vector3.new(27, 13.8, 98), 1.4, 1.0, "LobbyBeamN")
	createSteelBeam(lobby, Vector3.new(-27, 13.8, 142), Vector3.new(27, 13.8, 142), 1.4, 1.0, "LobbyBeamS")
	createSteelBeam(lobby, Vector3.new(-27, 13.8, 98), Vector3.new(-27, 13.8, 142), 1.4, 1.0, "LobbyBeamW")
	createSteelBeam(lobby, Vector3.new(27, 13.8, 98), Vector3.new(27, 13.8, 142), 1.4, 1.0, "LobbyBeamE")

	createConcreteBarrier(lobby, Vector3.new(-11, 0.5, 114), 8, 3.6, 0, "LobbyBarrierW")
	createConcreteBarrier(lobby, Vector3.new(11, 0.5, 114), 8, 3.6, 0, "LobbyBarrierE")
	createShippingCrate(lobby, Vector3.new(-23, 3.0, 120), Vector3.new(5, 5, 5), COLOR_WOOD, Enum.Material.WoodPlanks, 12, "LobbyCrateW")
	createShippingCrate(lobby, Vector3.new(23, 3.0, 120), Vector3.new(5, 5, 5), COLOR_CRATE_OLIVE, Enum.Material.CorrugatedMetal, -12, "LobbyCrateE")

	-- 3 glowing Practice Targets
	local targetPositions = {
		Vector3.new(-16, 0.5, 104),
		Vector3.new(0, 0.5, 104),
		Vector3.new(16, 0.5, 104),
	}
	for i, pos in ipairs(targetPositions) do
		createPracticeTarget(lobby, pos, i)
	end

	lobby:SetAttribute("ArenaBuilt", true)
end

buildArena1()
buildLobby()
