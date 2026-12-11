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
Lighting.ClockTime = 16.0
Lighting.GeographicLatitude = 35
Lighting.Brightness = 1.6
Lighting.Ambient = Color3.fromRGB(70, 75, 85)
Lighting.OutdoorAmbient = Color3.fromRGB(115, 125, 140)
Lighting.ColorShift_Top = Color3.fromRGB(255, 242, 224)
Lighting.ColorShift_Bottom = Color3.fromRGB(68, 74, 86)
Lighting.FogColor = Color3.fromRGB(198, 206, 214)
Lighting.FogStart = 220
Lighting.FogEnd = 1100
Lighting.GlobalShadows = true
Lighting.ShadowSoftness = 0.25
Lighting.ExposureCompensation = -0.15
Lighting.EnvironmentDiffuseScale = 0.85
Lighting.EnvironmentSpecularScale = 0.9

local sky = getOrCreate(Lighting, "Sky", "ArenaSky")
sky.SunAngularSize = 14
sky.MoonAngularSize = 8
sky.StarCount = 1500

local atmosphere = getOrCreate(Lighting, "Atmosphere", "ArenaAtmosphere")
atmosphere.Density = 0.26
atmosphere.Offset = 0.15
atmosphere.Color = Color3.fromRGB(195, 210, 225)
atmosphere.Decay = Color3.fromRGB(110, 125, 145)
atmosphere.Glare = 0.15
atmosphere.Haze = 1.4

local bloom = getOrCreate(Lighting, "BloomEffect", "ArenaBloom")
bloom.Enabled = true
bloom.Intensity = 0.22
bloom.Size = 18
bloom.Threshold = 1.25

local sunRays = getOrCreate(Lighting, "SunRaysEffect", "ArenaSunRays")
sunRays.Enabled = true
sunRays.Intensity = 0.08
sunRays.Spread = 0.45

local colorCorrection = getOrCreate(Lighting, "ColorCorrectionEffect", "ArenaColorCorrection")
colorCorrection.Enabled = true
colorCorrection.Brightness = 0
colorCorrection.Contrast = 0.12
colorCorrection.Saturation = 0.05
colorCorrection.TintColor = Color3.fromRGB(255, 250, 244)

local terrain = workspace:FindFirstChildOfClass("Terrain")
if terrain then
	local clouds = getOrCreate(terrain, "Clouds", "ArenaClouds")
	clouds.Enabled = true
	clouds.Cover = 0.45
	clouds.Density = 0.55
	clouds.Color = Color3.fromRGB(245, 245, 248)
end
