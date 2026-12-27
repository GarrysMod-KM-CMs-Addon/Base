AddCSLuaFile "WeaponReverb.lua"
include "WeaponReverb.lua"

local vSpread = Vector()
local pBullet = { Spread = vSpread }
local EffectData = EffectData

local CEntity = FindMetaTable "Entity"
local CEntity_FireBullets = CEntity.FireBullets
local CEntity_EmitSound = CEntity.EmitSound

local math_sin = math.sin
local math_cos = math.cos
local math_sqrt = math.sqrt
local math_min = math.min
local math_max = math.max
local Rand = math.Rand

local util_TraceLine = util.TraceLine
local MASK_SHOT = MASK_SHOT

local Vector = Vector

local CVector = FindMetaTable "Vector"
local CVector_Set = CVector.Set
local CVector_Add = CVector.Add
local CVector_Mul = CVector.Mul
local CVector_Distance = CVector.Distance

local vTraceEnd = Vector()
local trReverb = {
	endpos = vTraceEnd,
	mask = MASK_SHOT
}

local REVERB_SAMPLES = 24
local REVERB_MAX_DIST = 4096
local REVERB_SKY_DIST = 8192
local GOLDEN_ANGLE = math.pi * ( 3 - math_sqrt( 5 ) )

// Precompute unit sphere directions once at load time (zero runtime trig)
local tSampleDirs = {}
for i = 0, REVERB_SAMPLES - 1 do
	local flY = 1 - ( i / ( REVERB_SAMPLES - 1 ) ) * 2
	local flRadius = math_sqrt( 1 - flY * flY )
	local flTheta = GOLDEN_ANGLE * i

	tSampleDirs[ i + 1 ] = Vector(
		math_cos( flTheta ) * flRadius,
		math_sin( flTheta ) * flRadius,
		flY
	)
end

// Sphere volume constant: (4/3) * pi
local SPHERE_VOLUME_FACTOR = ( 4 / 3 ) * math.pi

function WeaponReverbIsOutside( vShoot, flRoomScale )
	trReverb.start = vShoot

	local flDistSum = 0
	local flPasses = 0

	for i = 1, REVERB_SAMPLES do
		CVector_Set( vTraceEnd, tSampleDirs[ i ] )
		CVector_Mul( vTraceEnd, REVERB_MAX_DIST )
		CVector_Add( vTraceEnd, vShoot )

		local tr = util_TraceLine( trReverb )

		local flDist
		if tr.HitSky then
			flDist = REVERB_SKY_DIST
		elseif !tr.Hit then
			flDist = REVERB_MAX_DIST
		else
			flDist = math_min( CVector_Distance( vShoot, tr.HitPos ), REVERB_MAX_DIST )
		end

		local flNorm = math_min( flDist / REVERB_MAX_DIST, 1 )
		local flClaustrophobia = 1 - flNorm

		flPasses = flPasses + .25 + ( flClaustrophobia * flClaustrophobia * flClaustrophobia * 4.5 )
		flDistSum = flDistSum + flDist
	end

	local flAvgRadius = flDistSum / flPasses
	local flEstimatedVolume = ( flAvgRadius * flAvgRadius * flAvgRadius ) * SPHERE_VOLUME_FACTOR

	//	print( flEstimatedVolume, flRoomScale, flEstimatedVolume >= flRoomScale )

	return flEstimatedVolume >= flRoomScale
end

local net_Start = net.Start
local net_WriteFloat = net.WriteFloat
local net_WriteVector = net.WriteVector
local net_WriteUInt = net.WriteUInt
local net_Broadcast = net.Broadcast

local ents_Create = ents.Create
local Clamp = math.Clamp

function FireWeapon( pEntity, sTemplate, TEMPLATE )
	local tWeaponData = pEntity.WEAPON_DATA_INTERNAL
	if !tWeaponData then
		tWeaponData = {}
		pEntity.WEAPON_DATA_INTERNAL = tWeaponData
	end

	local tData = tWeaponData[ sTemplate ]
	if !tData then
		tData = {}
		tWeaponData[ sTemplate ] = tData
	end

	if CurTime() <= ( tData.flNext || 0 ) then return end

	local flDelay = TEMPLATE.Delay()
	tData.flNext = CurTime() + flDelay

	if TEMPLATE.Condition && !TEMPLATE.Condition( pEntity ) then return end

	local dShoot = TEMPLATE.BarrelDirection( pEntity )
	local vShoot = TEMPLATE.BarrelVector( pEntity )

	if !TEMPLATE.MuzzleFlashCondition || TEMPLATE.MuzzleFlashCondition() then
		local pEffectData = EffectData()

		pEffectData:SetEntity( pEntity )
		pEffectData:SetMaterialIndex( 0 )
	
		pEffectData:SetOrigin( vShoot )
		pEffectData:SetStart( vShoot )
		pEffectData:SetNormal( dShoot )
		pEffectData:SetAngles( dShoot:Angle() )
		pEffectData:SetMagnitude( 1 / Clamp( flDelay, .05, .1 ) )

		util.Effect( TEMPLATE.MuzzleFlash && TEMPLATE.MuzzleFlash() || "MuzzleFlashGeneric", pEffectData )
	end

	local fEffects = TEMPLATE.Effects
	if fEffects then fEffects( pEntity, vShoot ) end

	local sProjectile = TEMPLATE.Projectile && TEMPLATE.Projectile()
	if sProjectile then
		local aShoot = dShoot:Angle()
		dShoot = ( aShoot:Forward() + ( Rand( -.5, .5 ) + Rand( -.5, .5 ) ) * ( TEMPLATE.SpreadX && TEMPLATE.SpreadX() || 0 ) * aShoot:Right() + ( Rand( -.5, .5 ) + Rand( -.5, .5 ) ) * ( TEMPLATE.SpreadY && TEMPLATE.SpreadY() || 0 ) * aShoot:Up() ):GetNormalized()
		aShoot = dShoot:Angle()

		local pProjectile = ents_Create( sProjectile )
		pProjectile:SetPos( vShoot )
		pProjectile:SetAngles( aShoot )
		pProjectile:SetOwner( pEntity )
		pProjectile:Spawn()

		// FUTURE: This is supposed to be LAUNCH speed... but... what projectiles don't launch with it? xD
		local flLaunchSpeed = pProjectile.ROCKET_flSpeed
		if flLaunchSpeed then
			local pPhys = pProjectile:GetPhysicsObject()
			if IsValid( pPhys ) then pPhys:SetVelocity( pProjectile:GetForward() * flLaunchSpeed ) end
		end

		local tColor = TEMPLATE.LightColor && TEMPLATE.LightColor()
		if tColor && tColor != true then
			net_Start "EphemeralLight"
				net_WriteFloat( tColor[ 4 ] / 255 * ViolentAssRandomInternal() ) // Brightness
				net_WriteFloat( ( TEMPLATE.LightRadius && TEMPLATE.LightRadius() || 384 ) * ViolentAssRandomInternal() ) // Size
				local f = flDelay * ViolentAssRandomInternal()
				net_WriteFloat( f ) // Existence length
				net_WriteFloat( f ) // Fade time
				net_WriteVector( vShoot ) // Position
				net_WriteUInt( tColor[ 1 ], 8 ) net_WriteUInt( tColor[ 2 ], 8 ) net_WriteUInt( tColor[ 3 ], 8 ) // R, G, B
			net_Broadcast()
		end
	else
		vSpread[ 1 ] = TEMPLATE.SpreadX && TEMPLATE.SpreadX() || 0
		vSpread[ 2 ] = TEMPLATE.SpreadY && TEMPLATE.SpreadY() || 0

		pBullet.Attacker = pEntity
		pBullet.Src = vShoot
		pBullet.Dir = dShoot
		// FUTURE: Support this for projectiles? But... why would anyone gaf?
		// And if we're launching multiple, we'll prolly just make spreadshot API, no?
		pBullet.Num = TEMPLATE.Num && TEMPLATE.Num() || 1
		pBullet.Damage = TEMPLATE.Damage && TEMPLATE.Damage() || 0

		if TEMPLATE.LightColor then pEntity.GAME_pFireBulletsOverrideLightColor = TEMPLATE.LightColor() end

		CEntity_FireBullets( pEntity, pBullet )
	end

	local sSound = TEMPLATE.Sound && TEMPLATE.Sound()
	local sAuto = TEMPLATE.SoundAuto && TEMPLATE.SoundAuto()
	local flRoomScale = TEMPLATE.ReverbRoomScale && TEMPLATE.ReverbRoomScale()

	if sSound && sAuto then
		pEntity.SOUND_JOBS = flRoomScale && { "WeaponRecordReverb", "WeaponRecord" } || { "WeaponRecord" }
		if sSound then CEntity_EmitSound( pEntity, sSound ) end

		pEntity.SOUND_JOBS = { "WeaponAuto" }
		if sAuto then CEntity_EmitSound( pEntity, sAuto ) end

	elseif sAuto then
		if flRoomScale then pEntity.SOUND_JOBS = { "WeaponRecordReverb" } end
		CEntity_EmitSound( pEntity, sAuto )

	elseif sSound then
		if flRoomScale then pEntity.SOUND_JOBS = { "WeaponRecordReverb" } end
		CEntity_EmitSound( pEntity, sSound )
	end

	if flRoomScale then
		if WeaponReverbIsOutside( vShoot, flRoomScale ) then
			pEntity.SOUND_JOBS = { "WeaponReverb" }
			pEntity.SOUND_SET_flVolume = TEMPLATE.ReverbAtmosphereOutsideVolume && TEMPLATE.ReverbAtmosphereOutsideVolume() || .5
			CEntity_EmitSound( pEntity, TEMPLATE.ReverbAtmosphereOutside() )
			pEntity.SOUND_JOBS = { "WeaponReverbFree" }
			pEntity.SOUND_SET_flVolume = TEMPLATE.ReverbReflectionOutsideVolume && TEMPLATE.ReverbReflectionOutsideVolume() || .5
			CEntity_EmitSound( pEntity, TEMPLATE.ReverbReflectionOutside() )
		else
			pEntity.SOUND_JOBS = { "WeaponReverb" }
			pEntity.SOUND_SET_flVolume = TEMPLATE.ReverbAtmosphereInsideVolume && TEMPLATE.ReverbAtmosphereInsideVolume() || .5
			CEntity_EmitSound( pEntity, TEMPLATE.ReverbAtmosphereInside() )
			pEntity.SOUND_JOBS = { "WeaponReverbFree" }
			pEntity.SOUND_SET_flVolume = TEMPLATE.ReverbReflectionInsideVolume && TEMPLATE.ReverbReflectionInsideVolume() || .5
			CEntity_EmitSound( pEntity, TEMPLATE.ReverbReflectionInside() )
		end
	end
end
