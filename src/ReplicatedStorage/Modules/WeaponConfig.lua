local WeaponConfig = {}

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

return WeaponConfig
