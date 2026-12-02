CHAN_ATMO = CHAN_ATMO || 137
CHAN_REFLECTION = CHAN_REFLECTION || 138

sound.Add{
	name = "WeaponAtmosphereAssaultRifleInside",
	channel = CHAN_ATMO,
	level = 150,
	pitch = { 80, 110 },
	sound = "^Weapon/Atmosphere/AssaultRifleInside.wav"
}

sound.Add {
	name = "WeaponAtmosphereAssaultRifleOutside",
	channel = CHAN_ATMO,
	level = 150,
	pitch = { 80, 110 },
	sound = "^Weapon/Atmosphere/AssaultRifleOutside.wav"
}

sound.Add {
	name = "WeaponReflectionAssaultRifleInside",
	channel = CHAN_REFLECTION + 1,
	level = 150,
	pitch = { 90, 110 },
	sound = "^Weapon/Reflection/AssaultRifleInside.wav"
}

sound.Add{
	name = "WeaponReflectionAssaultRifleOutside",
	channel = CHAN_REFLECTION + 1,
	level = 150,
	pitch = { 90, 110 },
	sound = "^Weapon/Reflection/AssaultRifleOutside.wav"
}
