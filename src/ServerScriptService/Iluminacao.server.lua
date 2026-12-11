local Lighting = game:GetService("Lighting")

local function getOrCreate(parent: Instance, className: string, name: string)
	local existing = parent:FindFirstChild(name)
	if existing and existing:IsA(className) then
		return existing
	end
	if existing then
		existing:Destroy()
	end
	local inst = Instance.new(className)
	inst.Name = name
	inst.Parent = parent
	return inst
end

-- Realistic tactical afternoon lighting
Lighting.ClockTime = 15.5
Lighting.GeographicLatitude = 35
Lighting.Brightness = 2.6
Lighting.Ambient = Color3.fromRGB(72, 76, 84)
Lighting.OutdoorAmbient = Color3.fromRGB(128, 134, 144)
Lighting.ColorShift_Top = Color3.fromRGB(255, 242, 224)
Lighting.ColorShift_Bottom = Color3.fromRGB(68, 74, 86)
Lighting.FogColor = Color3.fromRGB(198, 206, 214)
Lighting.FogStart = 220
Lighting.FogEnd = 1100
Lighting.GlobalShadows = true
Lighting.ShadowSoftness = 0.2
Lighting.ExposureCompensation = 0.05
Lighting.EnvironmentDiffuseScale = 0.75
Lighting.EnvironmentSpecularScale = 0.65

local atmosphere = getOrCreate(Lighting, "Atmosphere", "ArenaAtmosphere")
atmosphere.Density = 0.28
atmosphere.Offset = 0.1
atmosphere.Color = Color3.fromRGB(205, 214, 224)
atmosphere.Decay = Color3.fromRGB(130, 140, 155)
atmosphere.Glare = 0.2
atmosphere.Haze = 1.1

local bloom = getOrCreate(Lighting, "BloomEffect", "ArenaBloom")
bloom.Enabled = true
bloom.Intensity = 0.35
bloom.Size = 20
bloom.Threshold = 1.2

local sunRays = getOrCreate(Lighting, "SunRaysEffect", "ArenaSunRays")
sunRays.Enabled = true
sunRays.Intensity = 0.12
sunRays.Spread = 0.55

local colorCorrection = getOrCreate(Lighting, "ColorCorrectionEffect", "ArenaColorCorrection")
colorCorrection.Enabled = true
colorCorrection.Brightness = 0.01
colorCorrection.Contrast = 0.12
colorCorrection.Saturation = 0.05
colorCorrection.TintColor = Color3.fromRGB(255, 250, 244)

local terrain = workspace:FindFirstChildOfClass("Terrain")
if terrain then
	local clouds = getOrCreate(terrain, "Clouds", "ArenaClouds")
	clouds.Enabled = true
	clouds.Cover = 0.45
	clouds.Density = 0.35
	clouds.Color = Color3.fromRGB(245, 245, 248)
end
