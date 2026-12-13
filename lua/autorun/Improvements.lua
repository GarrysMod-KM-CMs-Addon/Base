DMG_RAYLEIGH = DMG_CLUB + DMG_SONIC + DMG_BLAST

if CLIENT then
	hook.Add( "OnEntityCreated", "Improvements", function( pEntity )
		pEntity.GAME_flCreationDate = CurTime()
	end )

	hook.Add( "EntityFireBullets", "GameImprovements", function( pShooter, Data )
		if Data.AmmoType != "" then
			Data.Damage = game.GetAmmoPlayerDamage( game.GetAmmoID( Data.AmmoType ) )
			Data.AmmoType = ""
		end
	
		local fOldCallback = Data.Callback || function() return { damage = true, effects = true } end
	
		local flDamage = Data.Damage
	
		if !Data.TracerName then Data.TracerName = "Bullet" end
	
		local bTracer = Data.Tracer > 0
	
		local pOwner = GetOwner( pShooter )
	
		local flForce = math.max( Data.Force, 1 )
		Data.Callback = function( atk, tr, dmg )
			local pTarget = tr.Entity
			local bTarget = IsValid( pTarget )
	
			local tCallbackResult = fOldCallback( atk, tr, dDamage ) || { damage = true, effects = true }
	
			if tCallbackResult.damage && bTarget then
				local f = pTarget.SetLastHitGroup
				if f then f( pTarget, tr.HitGroup ) end
			end
	
			local bEffects = tCallbackResult.effects
			if !bTracer || !bEffects then return { damage = false, effects = bEffects } end
		
			return { damage = false, effects = true }
		end
	
		return true
	end )
else
	local player_Iterator = player.Iterator
	function LocalPlayer()
		local t, f, i = player_Iterator()
		local _, p = t( f, i )
		return p
	end
end

// Adding this here so I won't have to write a huge table every time I need this
function IsBullshitNonSolidEntity( pEntity )
	if pEntity:GetClass() == "func_lod" then return true end
	if pEntity:GetCollisionGroup() == COLLISION_GROUP_WORLD then return true end
end

local ents_Create = ents.Create

function GetAnimationDonor()
	local pExistingDonor = g_pAnimationDonor
	if IsValid( pExistingDonor ) then return pExistingDonor end

	local pDonor = ents_Create "AnimationDonor"
	pDonor:Spawn()
	return pDonor
end

local CEntity = FindMetaTable "Entity"
local CEntity_GetTable = CEntity.GetTable

function ClearMeleeData( pEntity, EntityTable )
	EntityTable = EntityTable || CEntity_GetTable( pEntity )

	EntityTable.MELEE_flStart = nil
	EntityTable.MELEE_flHit = nil
	EntityTable.MELEE_flHitEnd = nil
	EntityTable.MELEE_flEnd = nil

	EntityTable.MELEE_flDamage = nil
	EntityTable.MELEE_flRadius = nil
	EntityTable.MELEE_vRadius = nil

	EntityTable.MELEE_bCharge = nil
end

// Not entity pointers because it is actually originally made for Actor Bullseyes
function CopyMeleeData( EntityTableTo, EntityTableFrom )
	if CurTime() > ( EntityTableFrom.MELEE_flEnd || 0 ) then return end

	EntityTableTo.MELEE_flStart = EntityTableFrom.MELEE_flStart
	EntityTableTo.MELEE_flHit = EntityTableFrom.MELEE_flHit
	EntityTableTo.MELEE_flHitEnd = EntityTableFrom.MELEE_flHitEnd
	EntityTableTo.MELEE_flEnd = EntityTableFrom.MELEE_flEnd

	EntityTableTo.MELEE_flDamage = EntityTableFrom.MELEE_flDamage
	EntityTableTo.MELEE_flRadius = EntityTableFrom.MELEE_flRadius
	EntityTableTo.MELEE_vRadius = EntityTableFrom.MELEE_vRadius

	EntityTableTo.MELEE_bCharge = EntityTableFrom.MELEE_bCharge
end

sound.Add {
	name = "Flesh.BulletImpact",
	sound = "ambient/_period.wav",
	level = 0
}

sound.Add {
	name = "RedBloodSplat",
	channel = CHAN_STATIC,
	sound = {
		"RedBloodSplat1.wav",
		"RedBloodSplat2.wav",
		"RedBloodSplat3.wav",
		"RedBloodSplat4.wav",
		"RedBloodSplat5.wav",
		"RedBloodSplat6.wav"
	},
	level = 85,
	pitch = { 75, 125 }
}

sound.Add {
	name = "RedBloodPlasma",
	channel = CHAN_STATIC,
	sound = { "ambient/fire/gascan_ignite1.wav", "ambient/fire/ignite.wav" },
	level = 95,
	pitch = { 160, 170 }
}

local Rand = math.Rand
local Decal = util.Decal

function RED_BLOOD_SPLATTER( self, pDamage )
	local bFallDamage = pDamage:IsDamageType( DMG_CRUSH )

	if bFallDamage && !self.bNoBoneCrunchSounds then
		if pDamage:GetDamage() > 30 then
			if pDamage:GetDamage() > 50 then
				self:EmitSound "BoneFleshyBreakQ"
				self:EmitSound "BoneFleshyCrackQ"
			else self:EmitSound "BoneFleshyBreak" end
		elseif pDamage:GetDamage() > 5 then
			if pDamage:GetDamageForce():Length() > 800 then
				self:EmitSound "BoneFleshyCrackQ"
				self:EmitSound "BoneFleshyCrackQ"
			else self:EmitSound "BoneFleshyCrack" end
		end
	end

	local bBullet = pDamage:IsBulletDamage()
	local bPlasma = pDamage:IsDamageType( DMG_PLASMA )
	if bBullet || bPlasma then self:EmitSound "RedBloodSplat" end
	if bPlasma then self:EmitSound "RedBloodPlasma" end

	local flBlood = self:GetNW2Float( "GAME_flBlood", 1 )
	// Do not do this. IRL bodies are messy and can almost never be fully drained.
	//	if flBlood <= 0 then return end

	local MyTable = CEntity_GetTable( self )

	local vForce = pDamage:GetDamageForce()
	local vDamage = pDamage:GetDamagePosition()
	local vNearest = self:NearestPoint( vDamage )

	if vForce == vector_origin then
		if vDamage != vector_origin then
			vForce = ( vNearest - vDamage ):GetNormalized()
		end
	end

	if bBullet && vDamage != vector_origin then
		local pEffectData = EffectData()
		pEffectData:SetOrigin( vNearest )
		pEffectData:SetNormal( -vForce )
		util.Effect( "RedBloodGSW", pEffectData )
	end

	local flHolyShitMultiplier, flMaxHealth, flSpread

	if bFallDamage then
		flSpread = .5
		flHolyShitMultiplier = 2 + flBlood
		flMaxHealth = ( self.GAME_flOldMaxHealth || self:GetMaxHealth() ) * .5
	else
		flSpread = 1 / 3
		flHolyShitMultiplier = .5 + flBlood * .5
		flMaxHealth = self.GAME_flOldMaxHealth || self:GetMaxHealth()
	end

	local flForce = math.Clamp( 2 * pDamage:GetDamage() / flMaxHealth, 1, 3 ) * 512
	vForce:Normalize()
	local vPosition = pDamage:GetDamagePosition()
	local aAim = vForce:Angle()

	local f = math.Clamp( 2 * pDamage:GetDamage() / flMaxHealth, 2 / 3, 4 ) * Rand( 1, 2 ) * flHolyShitMultiplier
	if f < 1 then
		if Rand( 0, 1 / f ) <= 1 then
			Decal( "Blood", vPosition, vPosition + ( aAim:Forward() + ( Rand( -.5, .5 ) + Rand( -.5, .5 ) ) * flSpread * aAim:Right() + ( Rand( -.5, .5 ) + Rand( -.5, .5 ) ) * flSpread * aAim:Up() ):GetNormalized() * flForce * Rand( .5, 1 ) ^ 1.5, self )
		end
	else
		for i = 0, f do
			Decal( "Blood", vPosition, vPosition + ( aAim:Forward() + ( Rand( -.5, .5 ) + Rand( -.5, .5 ) ) * flSpread * aAim:Right() + ( Rand( -.5, .5 ) + Rand( -.5, .5 ) ) * flSpread * aAim:Up() ):GetNormalized() * flForce * Rand( .5, 1 ) ^ 1.5, self )
		end
	end

	flForce = flForce * .5
	if f < 1 then
		if Rand( 0, 1 / f ) <= 1 then
			Decal( "Blood", vPosition, vPosition - ( aAim:Forward() + ( Rand( -.5, .5 ) + Rand( -.5, .5 ) ) * flSpread * aAim:Right() + ( Rand( -.5, .5 ) + Rand( -.5, .5 ) ) * flSpread * aAim:Up() ):GetNormalized() * flForce * Rand( .5, 1 ) ^ 1.5, self )
		end
	else
		for i = 0, f do
			Decal( "Blood", vPosition, vPosition - ( aAim:Forward() + ( Rand( -.5, .5 ) + Rand( -.5, .5 ) ) * flSpread * aAim:Right() + ( Rand( -.5, .5 ) + Rand( -.5, .5 ) ) * flSpread * aAim:Up() ):GetNormalized() * flForce * Rand( .5, 1 ) ^ 1.5, self )
		end
	end
end

local IsValid = IsValid
local insert = table.insert

function SimpleRelatedFilter( pEntity )
	local tFilter = { pEntity }
	local pVehicle = pEntity.GAME_pVehicle
	if IsValid( pVehicle ) then insert( tFilter, pVehicle ) end
	return tFilter
end

function SimpleRelatedFilterDouble( pEntity, pEnemy )
	local tFilter = { pEntity, pEnemy }
	local pVehicle = pEntity.GAME_pVehicle
	if IsValid( pVehicle ) then insert( tFilter, pVehicle ) end
	return tFilter
end

local SimpleRelatedFilter = SimpleRelatedFilter
local SimpleRelatedFilterDouble = SimpleRelatedFilterDouble

function SimpleRelatedFilterSingleDouble( pEntity, pOptional )
	return IsValid( pOptional ) && SimpleRelatedFilterDouble( pEntity, pOptional ) || SimpleRelatedFilter( pEntity )
end

function SimpleRelatedFilterTriple( pEntity, pBullseye, pEnemy )
	local tFilter = { pEntity, pEnemy, pBullseye }
	local pVehicle = pEntity.GAME_pVehicle
	if IsValid( pVehicle ) then insert( tFilter, pVehicle ) end
	return tFilter
end

local SimpleRelatedFilterTriple = SimpleRelatedFilterTriple

function SimpleRelatedFilterTripleDouble( self, pEnemy, pTrueEnemy )
	return pEnemy == pTrueEnemy && SimpleRelatedFilterDouble( self, pEnemy ) || SimpleRelatedFilterTriple( self, pEnemy, pTrueEnemy )
end

RunConsoleCommand( "sv_maxspeed", "999999" )
RunConsoleCommand( "sv_maxvelocity", "999999" )
RunConsoleCommand( "sv_stopspeed", "8" )

FRICTION_NORMAL = 4.5
ACCELERATION_NORMAL = 4.8

GRAVITY_NORMAL = 1200

HULL_HUMAN_MINS, HULL_HUMAN_MAXS = Vector( -16, -16, 0 ), Vector( 16, 16, 66 )
HULL_HUMAN_DUCK_MINS, HULL_HUMAN_DUCK_MAXS = Vector( -16, -16, 0 ), Vector( 16, 16, 40 )
HULL_HUMAN_DUCK_HIT_MINS, HULL_HUMAN_DUCK_HIT_MAXS = Vector( -16, -16, 0 ), Vector( 16, 16, 48 )

HUMAN_AIM_SPEED = 7

HUMAN_SPRINT_SPEED = 285
HUMAN_JOG_SPEED = 180
HUMAN_WALK_SPEED = 70

HUMAN_JUMP_HEIGHT = 56

UNIVERSAL_FOV = 45

// At the hip facing leftwards (rifles) or at the hand (pistols)
WEAPON_STANCE_PASSIVE = 0
// Aiming down sights
WEAPON_STANCE_AIMING = 1
// EVERYTHING but pistols/revolvers/etc at the hip
WEAPON_STANCE_HIP = 2
// EVERYTHING but pistols/revolvers/etc shouldered
WEAPON_STANCE_SHOULDER = 3

COVER_PEEK_NONE = 0
COVER_BLINDFIRE_UP = 1
COVER_BLINDFIRE_LEFT = 2
COVER_BLINDFIRE_RIGHT = 3
COVER_FIRE_LEFT = 4
COVER_FIRE_RIGHT = 5
COVER_FIRE_UP = 6

COVER_VARIANTS_NONE = 0
// Should be COVER_VARIANTS_UP, but this name just stuck with me from previous versions,
// and I like it too much to just abandon it in the older versions
COVER_VARIANTS_CENTER = 1
COVER_VARIANTS_BOTH = 1
COVER_VARIANTS_LEFT = 2
COVER_VARIANTS_RIGHT = 3

TRAVERSES_NONE = 0
TRAVERSES_WATER = 1
TRAVERSES_GROUND = 2
TRAVERSES_AIR = 4

local RealTime = RealTime
local FrameTime = FrameTime
local math_cos = math.cos
local CEntity_GetVelocity = CEntity.GetVelocity
local CEntity_GetNW2Bool = CEntity.GetNW2Bool
local CEntity_IsOnGround = CEntity.IsOnGround
local IN_WALK = IN_WALK
local IN_DUCK = IN_DUCK
local CPlayer_KeyDown = FindMetaTable( "Player" ).KeyDown
local SysTime = SysTime
local math_min = math.min
local physenv_GetLastSimulationTime = physenv.GetLastSimulationTime
local Vector = Vector
local math_deg = math.deg
local math_acos = math.acos
local hook_Run = hook.Run
local CEntity_LookupSequence = CEntity.LookupSequence
local CEntity_GetOwner = CEntity.GetOwner
local CEntity_GetPhysicsObject = CEntity.GetPhysicsObject
local CurTime = CurTime
local CEntity_SetVelocity = CEntity.SetVelocity
local math_Approach = math.Approach
local min = math.min

physenv.SetGravity( Vector( 0, 0, -514.83 ) )

hook.Add( "PlayerStepSoundTime", "Improvements", function( ply, EType, bWalk )
	if ply:GetNW2Bool "CTRL_bSprinting" then return 300 / ply:GetRunSpeed() * 260 end
	return 200 / ply:GetWalkSpeed() * 350
end )

function QuickSlide_Can( ply, t )
	if t == nil then t = CEntity_GetTable( ply ) end
	local flNextSlide = t.GAME_flNextSlide
	if flNextSlide && CurTime() <= flNextSlide then return end
	return !CEntity_GetNW2Bool( ply, "CTRL_bSliding" ) && !t.CTRL_bCantSlide && CEntity_IsOnGround( ply ) && GetVelocity( ply ):Length() >= ( ply:GetRunSpeed() * .9  )
end

function CalculateRecoilDampeningSpecial( pPlayer, PlyTable, pWeapon )
	local flMultiplier = 1

	if pPlayer.GetWalkSpeed then flMultiplier = flMultiplier * ( 1 + math.Clamp( ( GetVelocity( pPlayer ):Length() / pPlayer:GetWalkSpeed() ) ^ 2 * 1.25, 0, 1.25 ) ) end

	if pPlayer:IsOnGround() then
		local f = pPlayer.KeyDown
		if f && f( pPlayer, IN_ZOOM ) then flMultiplier = flMultiplier / 2 end
	else
		// Ditto
		local f = pPlayer.KeyDown
		if f && f( pPlayer, IN_ZOOM ) then
			flMultiplier = flMultiplier * 1.5
		else
			flMultiplier = flMultiplier * 2
		end
	end

	return flMultiplier
end

hook.Add( "StartCommand", "Improvements", function( ply, cmd )
	local ang = cmd:GetViewAngles()

	local PlyTable = CEntity_GetTable( ply )

	local flFrameTime = CurTime() - ( PlyTable.GAME_flLastStartCommandCall || CurTime() )
	PlyTable.GAME_flLastStartCommandCall = CurTime()

	local pActiveWeapon = ply:GetActiveWeapon()
	local flDelay, flRecoil = .1, 1
	local bAutomatic
	if IsValid( pActiveWeapon ) then
		local WeaponTable = CEntity_GetTable( pActiveWeapon )

		local tPrimary = WeaponTable.Primary
		if tPrimary then bAutomatic = tPrimary.Automatic end

		if WeaponTable.__WEAPON__ then
			if cmd:KeyDown( IN_ZOOM ) then
				if WeaponTable.bPreventIronsightReloads && CurTime() <= WeaponTable.flReloadTime then
					cmd:RemoveKey( IN_ZOOM )
				elseif WeaponTable.bPreventIronsightDraws && CurTime() <= WeaponTable.flDrawTime then
					cmd:RemoveKey( IN_ZOOM )
				end
			end

			flDelay = WeaponTable.Primary_flDelay || flDelay
			if flDelay then
				flDelay = min( flDelay, .2 )
				flRecoil = WeaponTable.flRecoil
			end
		end
	end

	local flDecaySpeedFrameTimed = flRecoil / flDelay ^ 2 * 3 * flFrameTime

	local flRecoilImpulseUp = math_Approach( PlyTable.GAME_flRecoilImpulseUp || 0, 0, flDecaySpeedFrameTimed )
	PlyTable.GAME_flRecoilImpulseUp = flRecoilImpulseUp

	local flRecoilImpulseRight = math_Approach( PlyTable.GAME_flRecoilImpulseRight || 0, 0, flDecaySpeedFrameTimed )
	PlyTable.GAME_flRecoilImpulseRight = flRecoilImpulseRight

	local f = CalculateRecoilDampeningSpecial( ply, PlyTable, pActiveWeapon )
	ang[ 1 ] = ang[ 1 ] - flRecoilImpulseUp * 2.5 * f * flFrameTime
	ang[ 2 ] = ang[ 2 ] - flRecoilImpulseRight * 2.5 * f * flFrameTime

	if cmd:KeyDown( IN_ZOOM ) || cmd:KeyDown( IN_ATTACK ) || cmd:KeyDown( IN_ATTACK2 ) then
		local flBreathe = RealTime() * .5
		local flForce = flFrameTime * .5
		ang[ 1 ] = ang[ 1 ] + math_cos( flBreathe ) * flForce
		ang[ 2 ] = ang[ 2 ] + math_cos( flBreathe * .5 ) * flForce
	end

	cmd:SetViewAngles( ang )

	if ply:GetNW2Bool "GAME_bControlling" then
		local pControlling = ply:GetNW2Entity "GAME_pControlling"
		if IsValid( pControlling ) then
			local pHands = ply:GetWeapon "Hands"
			if !IsValid( pHands ) then pHands = ply:GetWeapon "Swim" end
			if IsValid( pHands ) then cmd:SelectWeapon( pHands ) end

			if SERVER then
				local fControlOverridePlayerPosition = pControlling.ControlOverridePlayerPosition
				if fControlOverridePlayerPosition then
					ply:SetPos( fControlOverridePlayerPosition( pControlling, ply ) )
				else ply:SetPos( pControlling:GetPos() + pControlling:OBBCenter() ) end

				if cmd:KeyDown( IN_SPEED ) && cmd:KeyDown( IN_WALK ) && cmd:KeyDown( IN_JUMP ) then
					ACTOR_STOP_CONTROL( pControlling, ply )

					cmd:SetForwardMove( 0 )
					cmd:SetSideMove( 0 )
					cmd:ClearButtons()

					return
				end

				ply.CONTROL_flForwardMove = cmd:GetForwardMove()
				ply.CONTROL_flSideMove = cmd:GetSideMove()
				ply.CONTROL_iButtons = cmd:GetButtons()

				cmd:SetForwardMove( 0 )
				cmd:SetSideMove( 0 )
				cmd:ClearButtons()
			end
		else
			ACTOR_STOP_CONTROL_INVALID( ply )
		end
		return
	end

	if CLIENT && !IsValid( ply:GetNW2Entity "GAME_pVehicle" ) then
		if cmd:KeyDown( IN_SPEED ) then
			ply.GAME_bWantsToWalk = nil
			ply.GAME_bWalkPressed = nil 
		elseif cmd:KeyDown( IN_WALK ) then ply.GAME_bWalkPressed = true
		elseif ply.GAME_bWalkPressed then
			ply.GAME_bWantsToWalk = !ply.GAME_bWantsToWalk
			ply.GAME_bWalkPressed = nil 
		end
	
		if ply.GAME_bWantsToWalk then cmd:AddKey( IN_WALK ) end

		if ply:GetNW2Bool "CTRL_bSliding" then
			if cmd:KeyDown( IN_DUCK ) then ply.GAME_bDuckPressed = true
			elseif ply.GAME_bDuckPressed then
				ply.GAME_bWantsToDuck = !ply.GAME_bWantsToDuck
				ply.GAME_bDuckPressed = nil
			end

			if ply.GAME_bWantsToDuck then cmd:AddKey( IN_DUCK ) end
		else
			if cmd:KeyDown( IN_DUCK ) then
				ply.GAME_bDuckPressed = true
			elseif ply.GAME_bDuckPressed then
				ply.GAME_bWantsToDuck = !ply.GAME_bWantsToDuck
				ply.GAME_bDuckPressed = nil
			end

			if ply.GAME_bWantsToDuck then cmd:AddKey( IN_DUCK ) end

			//	local b = cmd:GetSideMove() != 0 && cmd:GetForwardMove() >= 0 || cmd:GetForwardMove() > 0
			//	local bVelocity = GetVelocity( ply ):LengthSqr() > 256
			//	local p = ply:GetActiveWeapon()
			//	if ( !IsValid( p ) || ( CurTime() <= ( p.flReloadTime || 0 ) || CurTime() > ( p.flReloadTime || 0 ) + 2 / 3 ) && ( CurTime() > p:GetNextPrimaryFire() + 1 / 3 && CurTime() > p:GetNextSecondaryFire() + 1 / 3 ) ) && !QuickSlide_Can( ply ) && bVelocity && cmd:KeyDown( IN_SPEED ) && b && !cmd:KeyDown( IN_ZOOM ) then
			//		cmd:RemoveKey( IN_DUCK )
			//		ply.GAME_bWantsToDuck = nil
			//		ply.GAME_bDuckPressed = nil
			//		ply.GAME_bWantsToWalk = nil
			//		ply.GAME_bWalkPressed = nil
			//	end
		end
	end

	if GameImprovements_StartCommand then GameImprovements_StartCommand( ply, cmd ) end

	if SERVER then CallPlayerClassHook( ply, "PostStartCommandServer", PlyTable, cmd, flFrameTime ) end
end )

local cDisableLevelOfDetail = CreateConVar(
	"bDisableLevelOfDetail",
	0,
	FCVAR_SERVER_CAN_EXECUTE + FCVAR_NEVER_AS_STRING + FCVAR_NOTIFY + FCVAR_ARCHIVE,
	"Disabled LoD. Not the same LoD that changes model vertices. The one which optimizes code.\n\nNOT RECOMMENDED!",
	0, 1
)

function LevelOfDetail( pContainer, Key, flMultiplier )
	if cDisableLevelOfDetail:GetBool() then pContainer[ sKey ] = 0 return true end
	local f = pContainer[ Key ]
	if f then
		if CurTime() <= f then return end
		pContainer[ Key ] = CurTime() + math_min( ( physenv_GetLastSimulationTime() * 7500 ) ^ 1.1 * ( flMultiplier || 1 ), 6 )
		return true
	else pContainer[ Key ] = CurTime() + math_min( ( physenv_GetLastSimulationTime() * 7500 ) ^ 1.1 * ( flMultiplier || 1 ), 6 ) end
end

physenv.SetPerformanceSettings {
	MaxVelocity = 999999,
	MaxAngularVelocity = 999999
}

function FairlyTranslateBleedingToHealth( flBleeding, flMaxHealth ) return flBleeding * flMaxHealth * 2 end
function FairlyTranslateHealthToBleeding( flHealth, flMaxHealth ) return flHealth / ( flMaxHealth * 2 ) end

if SERVER then
	__VEHICLE_TABLE__ = __VEHICLE_TABLE__ || {
		[ TRAVERSES_WATER ] = {},
		[ TRAVERSES_GROUND ] = {},
		[ TRAVERSES_AIR ] = {}
	}
else
	// TODO: Maybe add a server option to replace this with the sound duration of the source?
	ReadSpeed = CreateClientConVar(
		"ReadSpeed",
		10,
		true,
		true,
		"How fast can you read? In characters per second.",
		6
	)

	local ReadSpeed = ReadSpeed

	local table_concat = table.concat
	local tBuffer = { "<I>", "", "", "<I>" }
	local gui_AddCaption = gui.AddCaption
	local language_GetPhrase = language.GetPhrase
	local gsub = string.gsub
	local math_min = math.min
	local Format = Format
	local random = math.random
	local string_Explode = string.Explode
	
	local net_ReadColor = net.ReadColor
	local net_ReadString = net.ReadString
	local net_ReadFloat = net.ReadFloat

	net.Receive( "CaptionSound", function()
		local cColor = net_ReadColor( false )
		local sSound = net_ReadString()
		local flDuration = net_ReadFloat()

		sSound = "Caption_" .. sSound
		local sCaption = language_GetPhrase( sSound )
		if sCaption == sSound then return end

		sCaption = gsub( sCaption, "%[(.-)%]", function( sMatch )
			local tOptions = string_Explode( "/", sMatch )
			return tOptions[ random( #tOptions ) ]
		end )

		tBuffer[ 2 ] = Format( "<clr:%d,%d,%d>", cColor.r, cColor.g, cColor.b )
		tBuffer[ 3 ] = sCaption

		local sLength = #gsub( sCaption, "<.->", "" ) // For measuring actual length

		gui_AddCaption( table_concat( tBuffer ), math_min( flDuration, sLength / ReadSpeed:GetFloat() ) )
	end )
end

// TODO: Actually properly implement this - right now it's a simple hack for it to roughly work
function CalculateAngularVelocity( aTarget, aForward, vAngleVelocity, flTurnRate, flTurnAcceleration, flTurnDeceleration, flFrameTime )
	local function fForAxis( flTarget, flCurrent, flVelocity )
		return math.AngleDifference( flTarget, flCurrent ) - flVelocity
	end
	return Vector( fForAxis( aTarget[ 3 ], aForward[ 3 ], vAngleVelocity[ 1 ] ), fForAxis( aTarget[ 1 ], aForward[ 1 ], vAngleVelocity[ 2 ] ), fForAxis( aTarget[ 2 ], aForward[ 2 ], vAngleVelocity[ 3 ] ) ) * ( flFrameTime || FrameTime() )
end

// This should probably be reworked
function CalculateVelocity( vTarget, vPos, vCurrent, flSpeed, flAcceleration, flDeceleration /* UNUSED */, flFrameTime )
	local vDelta = vTarget - vPos
	local flDistance = vDelta:Length()
	if flDistance == 0 then return Vector() end
	local vDir = vDelta:GetNormalized()
	return vCurrent + vDir * math.Approach( vCurrent:Length(), math_min( flSpeed, ( flAcceleration * flDistance ) ^ .5 ), flAcceleration * ( flFrameTime || FrameTime() ) )
end

// Ditto
function CalculateAcceleration( vVelocity, vTarget, flAcceleration, flDeceleration /* UNUSED */, flFrameTime )
	local vDelta = vTarget - vVelocity
	local flDistance = vDelta:Length()
	if flDistance == 0 then return Vector() end
	return vDelta:GetNormalized() * math.min( flDistance, flAcceleration * ( flFrameTime || FrameTime() ) )
end

local hook = hook
local hook_Add = hook.Add
local hook_Remove = hook.Remove
function AddThinkToEntity( self, func )
	local n = EntityUniqueIdentifier( self )
	hook_Add( "Think", n, function()
		if !IsValid( self ) || func( self ) then hook_Remove( "Think", n ) end
	end )
end

// Taken from facepunch. Might wanna edit this sometime.
hook_Add( "HandlePlayerDrivingNew", "Base", function( ply, plyTable, pVehicle )
	if ( !pVehicle.HandleAnimation && pVehicle.GetVehicleClass ) then
		local c = pVehicle:GetVehicleClass()
		local t = list.Get( "Vehicles" )[ c ]
		if ( t && t.Members && t.Members.HandleAnimation ) then
			pVehicle.HandleAnimation = t.Members.HandleAnimation
		else
			pVehicle.HandleAnimation = true -- Prevent this if block from trying to assign HandleAnimation again.
		end
	end

	if ( isfunction( pVehicle.HandleAnimation ) ) then
		local seq = pVehicle:HandleAnimation( ply )
		if ( seq != nil ) then
			plyTable.CalcSeqOverride = seq
		end
	end

	if ( plyTable.CalcSeqOverride == -1 ) then -- pVehicle.HandleAnimation did not give us an animation
		local class = pVehicle:GetClass()
		if ( class == "prop_vehicle_jeep" ) then
			plyTable.CalcSeqOverride = ply:LookupSequence( "drive_jeep" )
		elseif ( class == "prop_vehicle_airboat" ) then
			plyTable.CalcSeqOverride = ply:LookupSequence( "drive_airboat" )
		elseif ( class == "prop_vehicle_prisoner_pod" && pVehicle:GetModel() == "models/vehicles/prisoner_pod_inner.mdl" ) then
			-- HACK!!
			plyTable.CalcSeqOverride = ply:LookupSequence( "drive_pd" )
		else
			plyTable.CalcSeqOverride = ply:LookupSequence( "sit_rollercoaster" )
		end
	end

	local use_anims = ( plyTable.CalcSeqOverride == ply:LookupSequence( "sit_rollercoaster" ) || plyTable.CalcSeqOverride == ply:LookupSequence( "sit" ) )
	if ( use_anims && ply:GetAllowWeaponsInVehicle() && IsValid( ply:GetActiveWeapon() ) ) then
		local holdtype = ply:GetActiveWeapon():GetHoldType()
		if ( holdtype == "smg" ) then holdtype = "smg1" end

		local seqid = ply:LookupSequence( "sit_" .. holdtype )
		if ( seqid != -1 ) then
			plyTable.CalcSeqOverride = seqid
		end
	end

	return true
end )

CEntity_OBBMinsInternal = CEntity_OBBMinsInternal || CEntity.OBBMins
CEntity_OBBMaxsInternal = CEntity_OBBMaxsInternal || CEntity.OBBMaxs

local CEntity_OBBMinsInternal = CEntity_OBBMinsInternal
local CEntity_OBBMaxsInternal = CEntity_OBBMaxsInternal

function CEntity:OBBMins()
	local v = CEntity_GetTable( self ).GAME_BoundMins
	if v then return v end
	return CEntity_OBBMinsInternal( self )
end
function CEntity:OBBMaxs()
	local v = CEntity_GetTable( self ).GAME_BoundMaxs
	if v then return v end
	return CEntity_OBBMaxsInternal( self )
end

hook_Add( "CalcMainActivity", "Improvements", function( ply, vel )
	local veh = ply.GAME_pVehicle || ply:GetNW2Entity "GAME_pVehicle"

	if IsValid( veh ) then
		local t = ply:GetTable()
		hook_Run( "HandlePlayerDrivingNew", ply, t, veh )
		return t.CalcIdeal, t.CalcSeqOverride
	end

	if CEntity_GetNW2Bool( ply, "CTRL_bSliding" ) then
		local f = ply.GAME_fSlidingActivity
		if f then return f( ply, vel ) end
		local a = ACT_MP_WALK
		ply.CalcIdeal = a
		local s = CEntity_LookupSequence( ply, CEntity_GetTable( ply ).CTRL_sSlidingSequence || "zombie_slump_idle_02" )
		ply.CalcSeqOverride = s
		return a, s
	end
end )

hook.Add( "PlayerFootstep", "Improvements", function( ply, vPos )
	local flSpeed = GetVelocity( ply ):Length()
	if ply:GetNW2Bool "CTRL_bSliding" || flSpeed <= ply:GetSlowWalkSpeed() * 1.1 then return true end

	local flForce = 1

	if flSpeed <= ply:GetWalkSpeed() * 1.1 then
		flForce = 1.5
	elseif flSpeed <= ply:GetRunSpeed() * 1.1 then
		flForce = 2
	end

	// Tip_Walking8: Different surfaces make different amounts of noise. The loudest is water, the exception being the ocean floor, walking on which makes almost no sound.
	if ply:WaterLevel() == 1 then
		local pEffectData = EffectData()
		pEffectData:SetOrigin( vPos )
		pEffectData:SetScale( flForce * 5 )
		util.Effect( "FootstepSplash", pEffectData )
	end
end )

function CalculateJumpPower( flHeight ) return ( 2 * GetConVarNumber "sv_gravity" * flHeight ) ^ .5 end

function SetHumanPlayer( ply )
	ply:SetNPCClass( CLASS_HUMAN )
	ply:SetHealth( 100 )
	ply:SetMaxHealth( 100 )
	ply:SetRunSpeed( HUMAN_SPRINT_SPEED )
	ply:SetWalkSpeed( HUMAN_JOG_SPEED )
	ply:SetSlowWalkSpeed( HUMAN_WALK_SPEED )
	ply:SetJumpPower( CalculateJumpPower( HUMAN_JUMP_HEIGHT ) )
	ply:SetDuckSpeed( .25 )
	ply:SetUnDuckSpeed( .25 )
	ply:SetCrouchedWalkSpeed( 1 )
	ply:SetViewOffset( Vector( 0, 0, 56 ) )
	ply:SetViewOffsetDucked( Vector( 0, 0, 28 ) )
	ply:SetHull( Vector( -16, -16, 0 ), Vector( 16, 16, 72 ) )
	ply:SetHullDuck( Vector( -16, -16, 0 ), Vector( 16, 16, 32 ) )
end

local player_manager_GetPlayerClass = player_manager.GetPlayerClass

hook.Add( "PlayerSpawn", "Improvements", function( ply )
	timer.Simple( 0, function()
		if !IsValid( ply ) then return end
		local sClass = player_manager_GetPlayerClass( ply )
		if sClass == "player_default" || sClass == "player_sandbox" then SetHumanPlayer( ply ) end
	end )
end )

hook.Add( "PlayerInitialSpawn", "Improvements", function( ply )
	timer.Simple( 0, function()
		if !IsValid( ply ) then return end
		local sClass = player_manager_GetPlayerClass( ply )
		if sClass == "player_default" || sClass == "player_sandbox" then SetHumanPlayer( ply ) end
	end )
end )

function GetOwner( self )
	local owner = CEntity_GetOwner( self )
	if IsValid( owner ) then return GetOwner( owner ) end
	return self
end

function GetVelocity( ent )
	local EntTable = CEntity_GetTable( ent )
	local v = EntTable.__VELOCITY__
	if v then return v end
	v = EntTable.GAME_pVehicle
	if IsValid( pVehicle ) && pVehicle != ent then return GetVelocity( v ) end
	if EntTable.__GetVelocity__ then return EntTable.__GetVelocity__( ent, EntTable ) end
	if ent:IsPlayer() || ent:IsNPC() then return CEntity_GetVelocity( ent ) else
		if SERVER && ent:IsNextBot() then
			local v = EntTable.loco:GetVelocity()
			if v == vector_origin && EntTable.GAME_vVelocity && CurTime() <= ( EntTable.GAME_flVelocityFixupTime || 0 ) then
				return Vector( EntTable.GAME_vVelocity )
			else
				EntTable.GAME_vVelocity = v
				EntTable.GAME_flVelocityFixupTime = CurTime() + .1
				return v
			end
		end
		local phys = CEntity_GetPhysicsObject( ent )
		if IsValid( phys ) then return phys:GetVelocity() end
	end
	return Vector()
end

function SetVelocity( ent, vVelocity )
	local EntTable = CEntity_GetTable( ent )
	local pVehicle = EntTable.GAME_pVehicle
	if IsValid( pVehicle ) && pVehicle != ent then SetVelocity( pVehicle, vVelocity ) return end
	if EntTable.__SetVelocity__ then EntTable.__SetVelocity__( ent, vVelocity, EntTable ) end
	if ent:IsPlayer() then
		CEntity_SetVelocity( ent, vVelocity - CEntity_GetVelocity( ent ) )
	elseif ent:IsNPC() then CEntity_SetVelocity( ent, vVelocity ) else
		if SERVER && ent:IsNextBot() then EntTable.loco:SetVelocity( vVelocity ) return end
		local phys = CEntity_GetPhysicsObject( ent )
		if IsValid( phys ) then phys:SetVelocity( vVelocity ) end
	end
end

function AddVelocity( ent, vVelocity )
	local EntTable = CEntity_GetTable( ent )
	local pVehicle = EntTable.GAME_pVehicle
	if IsValid( pVehicle ) && pVehicle != ent then AddVelocity( pVehicle, vVelocity ) return end
	if EntTable.__AddVelocity__ then EntTable._AddVelocity__( ent, vVelocity, EntTable ) end
	if ent:IsPlayer() then
		CEntity_SetVelocity( ent, vVelocity )
	elseif ent:IsNPC() then CEntity_SetVelocity( ent, CEntity_GetVelocity( ent ) + vVelocity ) else
		if SERVER && ent:IsNextBot() then
			local pLocomotion = EntTable.loco
			pLocomotion:SetVelocity( pLocomotion:GetVelocity() + vVelocity )
			return
		end
		local phys = CEntity_GetPhysicsObject( ent )
		if IsValid( phys ) then phys:AddVelocity( vVelocity ) end
	end
end

if CLIENT then
	g_pActiveGlowEntities = g_pActiveGlowEntities || {}

	hook.Add( "PostDrawTranslucentRenderables", "DrawShine", function( bDepth, bSkybox )
		if bSkybox then return end

		for pEntity, fFunction in pairs( g_pActiveGlowEntities ) do
			if !IsValid( pEntity ) then 
				g_pActiveGlowEntities[ pEntity ] = nil 
				continue 
			end

			if pEntity:IsDormant() then continue end

			fFunction( pEntity )
		end
	end )
end

local CPlayer = FindMetaTable "Player"

if SERVER then
	if !CLASS_HUMAN then Add_NPC_Class "CLASS_HUMAN" end

	function CPlayer:SetNPCClass( EClass ) self:SetNW2Int( "m_iPlayerClass", EClass ) end
end

function CPlayer:GetNPCClass() return self:GetNW2Int( "m_iPlayerClass", CLASS_HUMAN || -1 ) end
function CPlayer:Classify() return self:GetNW2Int( "m_iPlayerClass", CLASS_HUMAN || -1 ) end

/*
Optimized version, for classes that support it
Do not confuse with player_manager.GetPlayerClassTable
This avoids table.Copy overhead but only works with
classes that do

	self.Player:SetNW2String( "m_sClass", "CLASS" )
	self.Player.m_pClass = CLASS

in their Spawn function
*/

function GetPlayerClassTable( pPlayer )
	local sClass = player_manager_GetPlayerClass( pPlayer )
	if sClass != pPlayer:GetNW2String "m_sClass" then return end
	return pPlayer.m_pClass
end

function CallPlayerClassHook( pPlayer, sHook, ... )
	local sClass = player_manager_GetPlayerClass( pPlayer )
	if sClass != pPlayer:GetNW2String "m_sClass" then return end

	local fHook = pPlayer.m_pClass[ sHook ]
	if fHook then return fHook( pPlayer, ... ) end
end

// For blazing speed if you don't want thirty goddamn ifs
function CallHook( pPlayer, pClass, sHook, ... )
	local fHook = pClass[ sHook ]
	if fHook then return fHook( pPlayer, ... ) end
end

// "In Multiplayer this does not return the current map in the CLIENT realm before GM:Initialize."
if CLIENT then
	include "DirectorClient.lua"

	hook.Add( "Initialize", "Improvements", function()
		hook.Remove( "Initialize", "Improvements" )

		local sMap = game.GetMap()

		local sFile = "MapClient/" .. sMap .. ".lua"
		if file.Exists( sFile, "LUA" ) then include( sFile ) end

		sFile = "MapShared/" .. sMap .. ".lua"
		if file.Exists( sFile, "LUA" ) then include( sFile ) end
	end )
else
	include "DirectorClient/Send.lua"

	local sMap = game.GetMap()

	local sFile = "MapServer/" .. sMap .. ".lua"
	if file.Exists( sFile, "LUA" ) then
		include( sFile )
	end

	local sFile = "MapShared/" .. sMap .. ".lua"
	if file.Exists( sFile, "LUA" ) then
		AddCSLuaFile( sFile )
		include( sFile )
	end

	sFile = "MapClient/" .. sMap .. ".lua"
	if file.Exists( sFile, "LUA" ) then AddCSLuaFile( sFile ) end
end
