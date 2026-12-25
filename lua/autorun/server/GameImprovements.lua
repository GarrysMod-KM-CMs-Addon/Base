local math_Clamp = math.Clamp
local band = bit.band
local util_TraceLine = util.TraceLine
local util_ScreenShake = util.ScreenShake
local util_DistanceToLine = util.DistanceToLine
local min = math.min
local max = math.max
local IsValid = IsValid
local Rand = math.Rand
local random = math.random
local net_Start = net.Start
local net_WriteFloat = net.WriteFloat
local net_WriteVector = net.WriteVector
local net_WriteUInt = net.WriteUInt
local net_Broadcast = net.Broadcast
local net_WriteColor = net.WriteColor
local net_WriteString = net.WriteString
local net_Send = net.Send
local CEntity = FindMetaTable "Entity"
local CEntity_IsOnFire = CEntity.IsOnFire
local CEntity_Ignite = CEntity.Ignite
local CEntity_WaterLevel = CEntity.WaterLevel
local CEntity_Extinguish = CEntity.Extinguish
local ents_Iterator = ents.Iterator
local util_Decal = util.Decal
local coroutine_resume = coroutine.resume
local coroutine_status = coroutine.status
local physenv_GetLastSimulationTime = physenv.GetLastSimulationTime
local engine_TickInterval = engine.TickInterval
local CEntity_IsOnGround = CEntity.IsOnGround
local CEntity_Remove = CEntity.Remove
local CPlayer = FindMetaTable "Player"
local CPlayer_GetRunSpeed = CPlayer.GetRunSpeed
local CPlayer_Give = CPlayer.Give
local ents_Create = ents.Create
local util_TraceHull = util.TraceHull
local CEntity_GetVelocity = CEntity.GetVelocity
local CEntity_GetNW2Bool = CEntity.GetNW2Bool
local CEntity_GetTable = CEntity.GetTable
local CPlayer_KeyDown = CPlayer.KeyDown
local CEntity_SetNW2Bool = CEntity.SetNW2Bool
local CEntity_SetNW2Float = CEntity.SetNW2Float
local CEntity_GetNW2Float = CEntity.GetNW2Float
local SoundDuration = SoundDuration
local Format = Format
local player_Iterator = player.Iterator
local table_insert = table.insert
local table_IsEmpty = table.IsEmpty
local char = string.char
local concat = table.concat
local CEntity_GetClass = CEntity.GetClass
local CEntity_EntIndex = CEntity.EntIndex
local ents_FindAlongRay = ents.FindAlongRay
local game_GetAmmoPlayerDamage = game.GetAmmoPlayerDamage
local game_GetAmmoID = game.GetAmmoID
local math_Remap = math.Remap
local tonumber = tonumber
local lower = string.lower
local Vector = Vector

hook.Add( "PlayerSay", "GameImprovements", function( pPlayer, sText, bTeam )
	if bTeam then return "" end

	local pVehicle = pPlayer:GetNW2Entity "GAME_pVehicle"

	if IsValid( pVehicle ) then
		local sLower = sText:lower()

		if sLower == "!help" then
			pPlayer:SendLua [[chat.AddText(Color(255,255,255),"!view to look around")]]
			return ""
		elseif sLower == "!view" then
			local pSeats = pVehicle.pSeats
			local pSeat = pSeats[ pVehicle.pUserToSeat[ pPlayer ] ]

			pPlayer:SendLua( [[chat.AddText(Color(255,255,255),language.GetPhrase"]] .. pSeat.sName .. [[In")]] )

			local pTaken, iTaken = {}, 0
			local pEmpty, iEmpty = {}, 0

			local pSeatBinds = pVehicle.pSeatBinds
			for _, sBind in ipairs( pSeat.pBinds ) do
				local pOtherSeat = pSeats[ pSeatBinds[ sBind ] ]
				local pUser = pOtherSeat.pUser
				if IsValid( pUser ) then
					iTaken = iTaken + 1
					pTaken[ pOtherSeat.sName .. "Name" ] = { sBind, pUser }
				else
					iEmpty = iEmpty + 1
					pEmpty[ pOtherSeat.sName .. "Name" ] = sBind
				end
			end

			if iEmpty > 0 then
				pPlayer:SendLua [[chat.AddText()]]
				for sName, sBind in pairs( pEmpty ) do pPlayer:SendLua( [[chat.AddText(Color(0,255,0),language.GetPhrase"]] .. sName .. [["," (!]] .. sBind .. [[) - empty")]] ) end
			end

			if iTaken > 0 then
				pPlayer:SendLua [[chat.AddText()]]
				for sName, pData in pairs( pTaken ) do pPlayer:SendLua( [[chat.AddText(Color(255,0,0),language.GetPhrase"]] .. sName .. [["," (!]] .. pData[ 1 ] .. [[) - taken by ",language.GetPhrase]] .. NameOf( pData[ 2 ] ):format "%q" .. [[)]] ) end
			end

			pVehicle:AdditionalView( pPlayer )

			return ""
		end

		if sLower:byte() == 33 then // using byte comparison because I can't be a normal, sensible fucking person (it's sliiightly faster (probably (I think)))
			local sCommand = sLower:sub( 2 )
			local sSeat = pVehicle.pSeatBinds[ sCommand ]
			if sSeat then
				local pSeat = pVehicle.pSeats[ sSeat ]
				if pSeat then
					if IsValid( pSeat.pUser ) then
						// Are they stupid? /j/j
						// You're already there, silly!
						if pSeat.pUser != pPlayer then pPlayer:SendLua [[chat.AddText(Color(255,0,0),language.GetPhrase"ThatSeatIsAlreadyOccupied")]] end
						return ""
					end
					pVehicle:SwitchSeats( pPlayer, sSeat )
					return ""
				end
			else
				local pSeat = pVehicle.pSeats[ pVehicle.pUserToSeat[ pPlayer ] ]

				local pCommands = pSeat.pCommands
				if pCommands then
					local pCommand = pCommands[ sCommand ]
					if pCommand then
						pCommand.Perform( pVehicle, pPlayer )
						return ""
					end
				end

				local pExits = pSeat.pExits
				if pExits then
					local pExit = pExits[ sCommand ]
					if pExit then
						local vExit = Vector( pExit.vExit )
						vExit:Rotate( pVehicle:GetAngles() )
						vExit:Add( pVehicle:GetPos() )

						// TODO: Second check from seat to exit!
						if util_TraceHull( {
							start = vExit,
							endpos = vExit,
							mins = pPlayer:OBBMins(),
							maxs = pPlayer:OBBMaxs(),
							mask = MASK_SOLID
						} ).Hit then
							pPlayer:SendLua( [[chat.AddText(Color(255,0,0),language.GetPhrase"TheExitIsBlocked")]] )
							return ""
						else
							pSeat.pUser = nil
							pVehicle.pUserToSeat[ pPlayer ] = nil
							pPlayer.GAME_pVehicle = nil
							pPlayer:SetNW2Entity "GAME_pVehicle"
							pPlayer:SetNW2String "GAME_sSeat"
							pPlayer:SetParent()
							pPlayer:SetPos( vExit )
							return ""
						end
					end
				end
			end
		end
	end
end )

concommand.Add( "+drop", function() end )
concommand.Add( "-drop", function( ply )
	local pWeapon = ply:GetActiveWeapon()

	if !IsValid( pWeapon ) || pWeapon.__DO_NOT_DROP__ then return end

	if pWeapon.Holster then
		pWeapon:Holster()
		pWeapon:CallOnClient "Holster"
	end

	ply:DropWeapon()
end )

include "autorun/Improvements.lua"

RunConsoleCommand( "sv_accelerate", ACCELERATION_NORMAL )
RunConsoleCommand( "sv_friction", FRICTION_NORMAL )

RunConsoleCommand( "sv_gravity", GRAVITY_NORMAL )

local CAP_WEAPON_RANGE_ATTACK1 = CAP_WEAPON_RANGE_ATTACK1
local CAP_WEAPON_RANGE_ATTACK2 = CAP_WEAPON_RANGE_ATTACK2

local CAP_INNATE_RANGE_ATTACK1 = CAP_INNATE_RANGE_ATTACK1
local CAP_INNATE_RANGE_ATTACK2 = CAP_INNATE_RANGE_ATTACK2

function InRangeAttack( ent )
	if ent.IN_RANGE_ATTACK then return true end
	if ent.IN_NOT_RANGE_ATTACK then return end

	if ent.CapabilitiesGet then
		local ECapabilities = ent:CapabilitiesGet()
		if band( ECapabilities, CAP_WEAPON_RANGE_ATTACK1 ) != 0 ||
		band( ECapabilities, CAP_WEAPON_RANGE_ATTACK2 ) != 0 ||
		band( ECapabilities, CAP_INNATE_RANGE_ATTACK1 ) != 0 ||
		band( ECapabilities, CAP_INNATE_RANGE_ATTACK2 ) != 0 then return true end
	end

	local fGetActiveWeapon = ent.GetActiveWeapon
	if !fGetActiveWeapon then return end

	local pWeapon = fGetActiveWeapon( ent )
	if !IsValid( pWeapon ) then return end

	if !pWeapon.GetCapabilities then return end

	local ECapabilities = pWeapon:GetCapabilities()
	if band( ECapabilities, CAP_WEAPON_RANGE_ATTACK1 ) != 0 ||
	band( ECapabilities, CAP_WEAPON_RANGE_ATTACK2 ) != 0 ||
	band( ECapabilities, CAP_INNATE_RANGE_ATTACK1 ) != 0 ||
	band( ECapabilities, CAP_INNATE_RANGE_ATTACK2 ) != 0 then return true end
end

function HasRangeAttack( ent )
	if ent.HAS_RANGE_ATTACK then return true end
	if ent.HAS_NOT_RANGE_ATTACK then return end

	if ent.CapabilitiesGet then
		local ECapabilities = ent:CapabilitiesGet()
		if band( ECapabilities, CAP_WEAPON_RANGE_ATTACK1 ) != 0 ||
		band( ECapabilities, CAP_WEAPON_RANGE_ATTACK2 ) != 0 ||
		band( ECapabilities, CAP_INNATE_RANGE_ATTACK1 ) != 0 ||
		band( ECapabilities, CAP_INNATE_RANGE_ATTACK2 ) != 0 then return true end
	end

	if ent.tWeapons then
		for wep in pairs( ent.tWeapons ) do
			if !wep.GetCapabilities then continue end
			local ECapabilities = wep:GetCapabilities()
			if band( ECapabilities, CAP_WEAPON_RANGE_ATTACK1 ) != 0 ||
			band( ECapabilities, CAP_WEAPON_RANGE_ATTACK2 ) != 0 ||
			band( ECapabilities, CAP_INNATE_RANGE_ATTACK1 ) != 0 ||
			band( ECapabilities, CAP_INNATE_RANGE_ATTACK2 ) != 0 then return true end
		end

	elseif ent.GetWeapons then
		for _, wep in ipairs( ent:GetWeapons() ) do
			if !wep.GetCapabilities then continue end
			local ECapabilities = wep:GetCapabilities()
			if band( ECapabilities, CAP_WEAPON_RANGE_ATTACK1 ) != 0 ||
			band( ECapabilities, CAP_WEAPON_RANGE_ATTACK2 ) != 0 ||
			band( ECapabilities, CAP_INNATE_RANGE_ATTACK1 ) != 0 ||
			band( ECapabilities, CAP_INNATE_RANGE_ATTACK2 ) != 0 then return true end
		end
	end
end

hook.Add( "OnNPCKilled", "GameImprovements", function( pEntity, pAttacker )
	if IsValid( pAttacker ) then
		local fAddFrags = pAttacker.AddFrags
		if fAddFrags then fAddFrags( pAttacker, max( 1, math.ceil( pEntity:GetMaxHealth() / 100 ) ) ) end
	end
end )

local CAP_WEAPON_MELEE_ATTACK1 = CAP_WEAPON_MELEE_ATTACK1
local CAP_WEAPON_MELEE_ATTACK2 = CAP_WEAPON_MELEE_ATTACK2

local CAP_INNATE_MELEE_ATTACK1 = CAP_INNATE_MELEE_ATTACK1
local CAP_INNATE_MELEE_ATTACK2 = CAP_INNATE_MELEE_ATTACK2

function HasMeleeAttack( ent )
	if ent.HAS_MELEE_ATTACK || IsValid( ent.GAME_pVehicle ) then return true end
	if ent.HAS_NOT_MELEE_ATTACK then return end

	if ent.CapabilitiesGet then
		local ECapabilities = ent:CapabilitiesGet()
		if band( ECapabilities, CAP_WEAPON_MELEE_ATTACK1 ) != 0 ||
		band( ECapabilities, CAP_WEAPON_MELEE_ATTACK2 ) != 0 ||
		band( ECapabilities, CAP_INNATE_MELEE_ATTACK1 ) != 0 ||
		band( ECapabilities, CAP_INNATE_MELEE_ATTACK2 ) != 0 then return true end
	end

	if ent.tWeapons then
		for wep in pairs( ent.tWeapons ) do
			if !wep.GetCapabilities then continue end
			local ECapabilities = wep:GetCapabilities()
			if band( ECapabilities, CAP_WEAPON_MELEE_ATTACK1 ) != 0 ||
			band( ECapabilities, CAP_WEAPON_MELEE_ATTACK2 ) != 0 ||
			band( ECapabilities, CAP_INNATE_MELEE_ATTACK1 ) != 0 ||
			band( ECapabilities, CAP_INNATE_MELEE_ATTACK2 ) != 0 then return true end
		end

	elseif ent.GetWeapons then
		for _, wep in ipairs( ent:GetWeapons() ) do
			if !wep.GetCapabilities then continue end
			local ECapabilities = wep:GetCapabilities()
			if band( ECapabilities, CAP_WEAPON_MELEE_ATTACK1 ) != 0 ||
			band( ECapabilities, CAP_WEAPON_MELEE_ATTACK2 ) != 0 ||
			band( ECapabilities, CAP_INNATE_MELEE_ATTACK1 ) != 0 ||
			band( ECapabilities, CAP_INNATE_MELEE_ATTACK2 ) != 0 then return true end
		end
	end
end

function EntityUniqueIdentifier( ent )
	if ent.__UNIQUE_IDENTIFIER__ then return ent.__UNIQUE_IDENTIFIER__ end

	local sIdentifier = ""
	for _ = 1, 16 do
		local i = random( 1, 3 )
		if i == 1 then sIdentifier = sIdentifier .. char( random( 65, 90 ) )
		elseif i == 2 then sIdentifier = sIdentifier .. char( random( 97, 122 ) )
		else sIdentifier = sIdentifier .. random( 0, 9 ) end
	end

	ent.__UNIQUE_IDENTIFIER__ = CEntity_GetClass( ent ) .. "_" .. CEntity_EntIndex( ent ) .. "_" .. sIdentifier
	return ent.__UNIQUE_IDENTIFIER__
end

local tIgnoreRangeAttackDisp = { [ D_NU ] = true, [ D_LI ] = true }

RANGE_ATTACK_SUPPRESSION_BOUND_SIZE = 512

SUPPRESSION_MIN_BOUND = Vector( -RANGE_ATTACK_SUPPRESSION_BOUND_SIZE, -RANGE_ATTACK_SUPPRESSION_BOUND_SIZE, -RANGE_ATTACK_SUPPRESSION_BOUND_SIZE )
SUPPRESSION_MAX_BOUND = Vector( RANGE_ATTACK_SUPPRESSION_BOUND_SIZE, RANGE_ATTACK_SUPPRESSION_BOUND_SIZE, RANGE_ATTACK_SUPPRESSION_BOUND_SIZE )

local SUPPRESSION_MIN_BOUND = SUPPRESSION_MIN_BOUND
local SUPPRESSION_MAX_BOUND = SUPPRESSION_MAX_BOUND

function DispatchRangeAttack( Owner, vStart, vEnd, flDamage )
	for _, ent in ipairs( ents_FindAlongRay( vStart, vEnd, SUPPRESSION_MIN_BOUND, SUPPRESSION_MAX_BOUND ) ) do
		if ent == Owner || Owner.Disposition && Owner:Disposition( ent ) == D_LI || ent.Disposition && ent:Disposition( Owner ) == D_LI then continue end
	
		local vCenter = ent:GetPos() + ent:OBBCenter()

		local _, v = util_DistanceToLine( vStart, vEnd, vCenter )

		if util_TraceLine( {
			start = v,
			endpos = vCenter,
			mask = MASK_SHOT_HULL,
			filter = SimpleRelatedFilter( ent )
		} ).Hit then continue end

		if ent:IsPlayer() then
			net_Start( "GiveMeMahTerrorBlur", false )
				net_WriteFloat( math.Remap( flDamage, 30, 150, 100, 160 ) )
			net_Send( ent )
		end

		local f = ent.GAME_OnRangeAttacked
		if f == nil then ent.GAME_flSuppression = ( ent.GAME_flSuppression || 0 ) + flDamage else f( ent, Owner, vStart, vEnd, flDamage ) end
	end

	local aAngle = ( vEnd - vStart ):Angle()
	for pActor in pairs( __ACTOR_LIST__ ) do
		if pActor == Owner || Owner.Disposition && tIgnoreRangeAttackDisp[ Owner:Disposition( pActor ) ] || tIgnoreRangeAttackDisp[ pActor:Disposition( Owner ) ] then continue end
		local _, v = util_DistanceToLine( vStart, vEnd, pActor:EyePos() )
		if pActor:CanSee( v ) && pActor:WillAttackFirst( Owner ) then
			if !IsValid( pActor.Enemy ) && table.IsEmpty( pActor.tEnemies ) && table.IsEmpty( pActor.tBullseyes ) then
				timer.Simple( Rand( 0, 1 ), function()
					if !IsValid( pActor ) then return end
					pActor:DLG_Startle( Owner )
				end )
				pActor.Enemy = pActor:SetupBullseye( Owner, vStart, aAngle, nil, true )
			else pActor:SetupBullseye( Owner, vStart, aAngle, nil, true ) end
		end
	end
end

// Known bug: doesn't drop the current weapon for some reason :(
local function fDropWeaponsOnDeath( pPlayer )
	for _, pWeapon in ipairs( pPlayer:GetWeapons() ) do pPlayer:DropWeapon( pWeapon, nil, vector_origin ) end

	// TODO: Actually spawn the items they've picked up, 'cuz as is,
	// twenty grenades can just turn into one
	pPlayer.GAME_tItemCounts = {}
end

hook.Add( "PlayerDeath", "GameImprovements", function( ply, _, at )
	fDropWeaponsOnDeath( ply )
	if IsValid( ply.GAME_pFlashlight ) then ply.GAME_pFlashlight:Remove() end
end )

hook.Add( "PlayerDeathSilent", "GameImprovements", function( ply )
	fDropWeaponsOnDeath( ply )
	if IsValid( ply.GAME_pFlashlight ) then ply.GAME_pFlashlight:Remove() end
end )
hook.Add( "PlayerDeathSound", "GameImprovements", function() return true end )

hook.Add( "PlayerSwitchFlashlight", "GameImprovements", function( ply )
	if !ply:Alive() || IsValid( ply:GetNW2Entity "GAME_pControlling" ) || IsValid( ply:GetNW2Entity "GAME_pVehicle" ) then
		if IsValid( ply.GAME_pFlashlight ) then
			ply:EmitSound "FlashlightOff"
			ply.GAME_pFlashlight:Remove()
		end

		return false
	end

	if IsValid( ply.GAME_pFlashlight ) then
		ply:EmitSound "FlashlightOff"
		ply.GAME_pFlashlight:Remove()
	else
		local pFlashlight = ents.Create "Luminary"
		pFlashlight:SetPos( ply:GetShootPos() + ply:GetAimVector() * 32 )
		pFlashlight:SetAngles( ply:EyeAngles() )
		pFlashlight:SetOwner( ply )
		pFlashlight:SetParent( ply )
		pFlashlight:SetKeyValue( "lightfov", "30" )
		pFlashlight:SetKeyValue( "lightcolor", "255 255 255 3072" )
		pFlashlight:SetKeyValue( "NearZ", "1" )
		pFlashlight:SetKeyValue( "FarZ", "3072" )
		pFlashlight:Input( "SpotlightTexture", nil, nil, "effects/flashlight001" )
		pFlashlight:Spawn()
		ply:EmitSound "FlashlightOn"
		ply.GAME_pFlashlight = pFlashlight
	end

	return false
end )

hook.Add( "OnEntityCreated", "GameImprovements", function( pEntity )
	if IsValid( pEntity ) then
		timer.Simple( .01, function()
			if !IsValid( pEntity ) then return end

			if pEntity:IsWeapon() then pEntity.GAME_bWeaponPickedUpOnce = true end
		end )
	end
end )

hook.Add( "PlayerCanPickupWeapon", "GameImprovements", function( ply, wep )
	if !wep.GAME_bWeaponPickedUpOnce then
		local w = ply:GetWeapon( wep:GetClass() )
		if IsValid( w ) && !w.__GRENADE__ then ply:DropWeapon( w ) end
		wep.GAME_bWeaponPickedUpOnce = true
		return true
	end
	if !ply:KeyDown( IN_USE ) then return false end
	local tr = util_TraceLine {
		start = ply:EyePos(),
		endpos = ply:EyePos() + ply:GetAimVector() * 999999,
		filter = ply
	}
	if tr.Entity != wep then return false end
	local c = wep:GetClass()
	local w = ply:GetWeapon( c )
	if w.__GRENADE__ then return true end
	ply:DropObject()
	wep:ForcePlayerDrop()
	// Make them switch to the gun because they CONSCIOUSLY picked it up,
	// not just randomly got it from the floor and accidentally self stunlocked in the deploy animation
	ply.GAME_sRestoreGun = c
	if IsValid( w ) then ply:DropWeapon( w ) end
end )

hook.Add( "PlayerCanPickupItem", "GameImprovements", function( ply, item )
	if !ply:KeyDown( IN_USE ) then return false end
	local tr = util_TraceLine {
		start = ply:EyePos(),
		endpos = ply:EyePos() + ply:GetAimVector() * 999999,
		filter = ply
	}
	return tr.Entity == item
end )

MAX_BLEEDING_PER_HIT = .1

hook.Add( "PlayerHurt", "GameImprovements", function( ply, pAttacker, flHealth, flDamage )
	ply:SetNW2Float( "GAME_flBleeding", min( ply.GAME_flMaxBleedingPerHit || MAX_BLEEDING_PER_HIT, ply:GetNW2Float( "GAME_flBleeding", 0 ) +
	flDamage / ( max( ply:Health(), ply:GetMaxHealth() ) * 112 ) ) )
end )

local cvGravity = GetConVar "sv_gravity"

hook.Add( "GetFallDamage", "GameImprovements", function( ply, flSpeed )
	local flSafeSpeed = ply:GetJumpPower() * 2
	if flSpeed <= flSafeSpeed then return 0 end
	local flExcessMeters = ( ( flSpeed ^ 2 ) - ( flSafeSpeed ^ 2 ) ) / ( 2 * math.max( cvGravity:GetFloat(), 1 ) ) * .0254
	return flExcessMeters * 9.8
end )

hook.Add( "CreateEntityRagdoll", "GameImprovements", function( pOwner, pRagdoll )
	local f = pOwner.PreCreateRagdoll
	if f then f( pOwner, pRagdoll ) end

	local f = pOwner.OnBulletImpact
	if f then pRagdoll.OnBulletImpact = f end

	local f = pOwner.BloodSplatter
	if f then pRagdoll.BloodSplatter = f end

	pRagdoll.GAME_flBoundingRadiusAtDeath = pOwner:BoundingRadius()

	pRagdoll.GAME_ERagdollBloodColor = pOwner:GetBloodColor()

	local f = pOwner.OnCreateRagdoll
	if f then f( pOwner, pRagdoll ) end

	if !pOwner.__ACTOR__ then return end

	pRagdoll:SetNW2Float( "GAME_flBleeding", pOwner:GetNW2Float( "GAME_flBleeding", 0 ) )
	local f = math.max( pOwner:Health(), pOwner:GetMaxHealth() )
	if f <= 0 then f = 100 end
	pRagdoll.GAME_flOldMaxHealth = f
end )

TRACER_COLOR = {
	Bullet = { 255, 24, 0, 1024 },
	AR2Tracer = { 48, 255, 255, 1024 },
	HelicopterTracer = { 48, 255, 255, 1536 }
}

local TRACER_COLOR = TRACER_COLOR

TRACER_SIZE = { Bullet = 2 }
local TRACER_SIZE = TRACER_SIZE

hook.Add( "ScalePlayerDamage", "GameImprovements", function( ply, EHitGroup, dDamage )
	if EHitGroup == HITGROUP_HEAD then dDamage:ScaleDamage( ply.GAME_flHeadshotDamageMultiplier || 4 ) return false end
end )

local cImmersiveMode = CreateConVar(
	"ImmersiveMode",
	0,
	FCVAR_NEVER_AS_STRING + FCVAR_NOTIFY + FCVAR_CHEAT,
	"",
	0, 1
)

local cSGT = CreateConVar(
	"SGT",
	0,
	FCVAR_NEVER_AS_STRING + FCVAR_NOTIFY + FCVAR_CHEAT,
	"Allow Scummy Game Things (SGT)?",
	0, 1
)

function ViolentAssRandomInternal() return 1 - .75 * random() * random() * random() * random() end

hook.Add( "EntityFireBullets", "GameImprovements", function( pShooter, Data )
	if Data.AmmoType != "" then
		Data.Damage = game_GetAmmoPlayerDamage( game_GetAmmoID( Data.AmmoType ) )
		Data.AmmoType = ""
	end

	local fOldCallback = Data.Callback || function() return { damage = true, effects = true } end

	local flDamage = Data.Damage

	local tColor

	if !Data.TracerName then Data.TracerName = "Bullet" end

	local bTracer = Data.Tracer > 0

	if bTracer then tColor = TRACER_COLOR[ Data.TracerName || "Bullet" ] || TRACER_COLOR.Bullet end
	if Data.HullSize == 0 then Data.HullSize = TRACER_SIZE[ Data.TracerName || "Bullet" ] || TRACER_SIZE.Bullet end

	local pOwner = GetOwner( pShooter )

	local bMuzzleFlash = true
	if pShooter.GAME_bNoMuzzleFlash || pShooter.GAME_bPermanentNoMuzzleFlash then
		bMuzzleFlash = nil
		pShooter.GAME_bNoMuzzleFlash = nil
	end

	if cSGT:GetBool() && pOwner.__ACTOR__ then
		local vSpread = Data.Spread

		local f = math_Clamp( math_Remap( vSpread[ 1 ], 0, .1, 2, 1 ), 1, 2 )
		vSpread[ 1 ] = vSpread[ 1 ] * f
		vSpread[ 2 ] = vSpread[ 2 ] * f

		Data.Damage = Data.Damage * .1
	end

	local flMuzzleFlashTime = math_Clamp( ( pShooter.Primary_flDelay || .1 ) * ( .5 + ( random() * random() ) ^ 1.5 * 1.5 ), 0, 1 / 3 )
	local flForce = max( Data.Force, 1 )
	Data.Callback = function( atk, tr, dmg )
		DispatchRangeAttack( atk, tr.StartPos, tr.HitPos, flDamage )

		local pTarget = tr.Entity
		local bTarget = IsValid( pTarget )

		local dDamage = DamageInfo()
		dDamage:SetAttacker( pOwner )
		// Not setting the inflictor prevents WALK and STEP movetype knockback
		//	dDamage:SetInflictor( pShooter )
		dDamage:SetDamage( dmg:GetDamage() )
		dDamage:SetDamageType( DMG_BULLET )
		dDamage:SetDamagePosition( tr.HitPos )
		dDamage:SetDamageForce( ( tr.HitPos - tr.StartPos ):GetNormalized() * flForce )

		local tCallbackResult = fOldCallback( atk, tr, dDamage ) || { damage = true, effects = true }

		if tCallbackResult.damage && bTarget then
			local f = pTarget.SetLastHitGroup
			if f then f( pTarget, tr.HitGroup ) end
			pTarget:TakeDamageInfo( dDamage )
		end

		local bEffects = tCallbackResult.effects
		if !bTracer || !bEffects then return { damage = false, effects = bEffects } end

		local fOnBulletImpact = pTarget.OnBulletImpact
		if fOnBulletImpact then fOnBulletImpact( pTarget, dDamage ) end

		if bMuzzleFlash then
			net_Start "EphemeralLight"
				net_WriteFloat( tColor[ 4 ] / 255 * ViolentAssRandomInternal() ) // Brightness
				net_WriteFloat( 384 * ViolentAssRandomInternal() ) // Size
				local f = flMuzzleFlashTime * ViolentAssRandomInternal()
				net_WriteFloat( f ) // Existence length
				net_WriteFloat( f ) // Fade time
				net_WriteVector( tr.StartPos + ( tr.HitPos - tr.StartPos ):GetNormalized() * 32 ) // Position
				net_WriteUInt( tColor[ 1 ], 8 ) net_WriteUInt( tColor[ 2 ], 8 ) net_WriteUInt( tColor[ 3 ], 8 ) // R, G, B
			net_Broadcast()
		end

		return { damage = false, effects = true }
	end

	return true
end )

local cvPersistAll = CreateConVar( "bPersistAll", 1, FCVAR_NEVER_AS_STRING + FCVAR_NOTIFY + FCVAR_ARCHIVE, "Everything persists", 0, 1 )
local cvPersist = GetConVar "sbox_persist"

hook.Add( "PhysgunPickup", "GameImprovements", function() return true end )

hook.Add( "EntityTakeDamage", "GameImprovements", function( pEntity, pDamage )
	// Bloodloss only works on players for now, so see PlayerHurt for bloodloss code

	if pEntity:GetNW2Bool "GAME_bControlling" then pDamage:ScaleDamage( 0 ) return end

	local pVehicle = pEntity.GAME_pVehicle
	if IsValid( pVehicle ) && !pVehicle:AllowPassengerDamage( pEntity, pDamage ) then pDamage:ScaleDamage( 0 ) return end

	if pDamage:GetDamageForce() == vector_origin then pDamage:SetDamageForce( Vector( 0, 0, 1 ) ) end

	local pInflictor = pDamage:GetInflictor()
	if IsValid( pInflictor ) then
		local f = pInflictor.GAME_OnHurtSomething
		if f && f( pInflictor, pEntity, pDamage ) then return true end
		if pInflictor.GetEnemy && IsValid( pInflictor:GetEnemy() ) && pDamage:GetDamage() >= 1 then pInflictor.GAME_bHurtEnemy = true end
	end

	local at = pDamage:GetAttacker()
	if IsValid( at ) then
		local f = at.GAME_OnHurtSomething
		if f && f( at, pEntity, pDamage ) then return true end
		if at.GetEnemy && IsValid( at:GetEnemy() ) && pDamage:GetDamage() >= 1 then at.GAME_bHurtEnemy = true end
	end

	if pEntity:IsPlayer() then
		AddVelocity( pEntity, pDamage:GetDamageForce() / pEntity:GetPhysicsObject():GetMass() )
		CallPlayerClassHook( pEntity, "OnTakeDamage", pDamage )
		RED_BLOOD_SPLATTER( pEntity, pDamage )

		// This only exists because fuck Source Engine hardcoding damage FX
		// Never do that guys
		// Write future proof code
		// Please
		if pDamage:IsDamageType( DMG_PLASMA ) then
			pDamage:SetDamageType( DMG_ENERGYBEAM )
		end
	elseif pEntity:GetClass() == "prop_ragdoll" && pEntity.GAME_flOldMaxHealth then
		pEntity:SetNW2Float( "GAME_flBleeding", min( pEntity.GAME_flMaxBleedingPerHit || MAX_BLEEDING_PER_HIT, pEntity:GetNW2Float( "GAME_flBleeding", 0 ) +
		pDamage:GetDamage() / ( pEntity.GAME_flOldMaxHealth * 112 ) ) )
	end

	local fBloodSplatter = pEntity.BloodSplatter
	if fBloodSplatter then fBloodSplatter( pEntity, pDamage ) end

	if pEntity.__WEAPON__ then
		local flHealth = pEntity:Health() - pDamage:GetDamage()
		pEntity:SetHealth( flHealth )
		if flHealth <= 0 then pEntity:Remove() end
	end
end )

function PhysicsCollide( ent, Data )
	local pOther = Data.HitEntity
	if CEntity_IsOnFire( ent ) || CEntity_IsOnFire( pOther ) then
		CEntity_Ignite( ent, 10 )
		CEntity_Ignite( pOther, 10 )
	end
end

local PhysicsCollide = PhysicsCollide

local cActorQueueCallsPerTick = CreateConVar(
	"ActorQueueCallsPerTick",
	1,
	FCVAR_SERVER_CAN_EXECUTE + FCVAR_NEVER_AS_STRING + FCVAR_NOTIFY + FCVAR_ARCHIVE,
	"Complex calculations (such as finding nearest cover) are enqueued in a Circular Doubly Linked List. This is how much things are updated from it per tick. Bigger is more laggy but Actors are faster. Smaller is less laggy but Actors are slower.",
	1
)

local cActorQueuePathCallsPerTick = CreateConVar(
	"ActorQueuePathCallsPerTick",
	3,
	FCVAR_SERVER_CAN_EXECUTE + FCVAR_NEVER_AS_STRING + FCVAR_NOTIFY + FCVAR_ARCHIVE,
	"Pathing is enqueued in a Circular Doubly Linked List. This is how much things are updated from it per tick. Bigger is more laggy but Actors are faster. Smaller is less laggy but Actors are slower.",
	1
)

local ACTOR_QUEUE_CURRENT = nil
local ACTOR_QUEUE_PATH_CURRENT = nil

ENTITY_BY_CLASS = ENTITY_BY_CLASS || {}

local ENTITY_BY_CLASS = ENTITY_BY_CLASS

ENTITY_BY_CLASS.prop_ragdoll = function( pEntity )
	local flBlood = pEntity:GetNW2Float( "GAME_flBlood", 1 )
	local f = pEntity:GetNW2Float( "GAME_flBleeding", 0 )

	if flBlood > 0 && f > 0 && f > .0016 then
		local flTimeLeft = pEntity.GAME_flBleedTimeLeft || 0
		if flTimeLeft <= 0 then
			local v = pEntity:GetPos()
			v:Add( pEntity:OBBCenter() )
			for i = 1, random( 2 ) do util_Decal( "Blood", v, v + VectorRand():GetNormalized() * ( pEntity.GAME_flBoundingRadiusAtDeath || pEntity:BoundingRadius() ) * 3 * ( math.random() ^ .4 ), pEntity ) end
			pEntity.GAME_flBleedTimeLeft = 1
		else pEntity.GAME_flBleedTimeLeft = flTimeLeft - f * 448 * Rand( .9, 1.1 ) * FrameTime() end
	end

	// We cannot regenerate blood if we're dead!
	//	flBlood = math.Clamp( flBlood + ( f > 0 && ( .0016 - f ) || .016 ) * FrameTime(), 0, 1 )
	flBlood = math.Clamp( flBlood - 1.5 * f * FrameTime(), 0, 1 )
	pEntity:SetNW2Float( "GAME_flBlood", flBlood )
end

ENTITY_BY_CLASS.env_tonemap_controller = function( pEntity )
	if pEntity != g_pTonemapControllerInternal then
		if IsValid( g_pTonemapControllerInternal ) then
			pEntity:Remove()
		else g_pTonemapControllerInternal = pEntity end
	end
end

local PHYSENV_PERFORMANCE_SETTINGS = {
	MaxVelocity = 999999,
	MaxAngularVelocity = 999999,

	LookAheadTimeObjectsVsWorld = 2,
	LookAheadTimeObjectsVsObject = 1,

	MaxCollisionChecksPerTimestep = 100000,
	MaxCollisionsPerObjectPerTimestep = 25,

	MinFrictionMass = .01,
	MaxFrictionMass = 99999
}

local METERS_PER_UNIT = 254e-4

local LAT_RAD = ( 48 + 27 / 60 + 53 / 3600 ) * ( math.pi / 180 )
local G_LOCAL_MS2 = ( 9.7803253359 * ( 1 + 0.00193185265241 * ( math.sin( LAT_RAD ) ^ 2 ) ) ) / math.sqrt( 1 - 0.00669437999014 * ( math.sin( LAT_RAD ) ^ 2 ) )

local AIR_DENSITY_KGM3 = ( 101325 * ( ( 78084e-6 * 28.0134 + 20946e-5 * 31.9988 + 934e-5 * 39.948 + 42e-5 * 44.0095 ) / 1000 ) ) / ( ( 6.02214076e23 * 1.380649e-23 ) * ( 273.15 + 15 ) )
local GRAV = Vector( 0, 0, -(G_LOCAL_MS2 / METERS_PER_UNIT ) )

local physenv_SetPerformanceSettings = physenv.SetPerformanceSettings
local physenv_SetGravity = physenv.SetGravity
local physenv_SetAirDensity = physenv.SetAirDensity

hook.Add( "Think", "GameImprovements", function()
	physenv_SetPerformanceSettings( PHYSENV_PERFORMANCE_SETTINGS )
	physenv_SetGravity( GRAV )
	physenv_SetAirDensity( AIR_DENSITY_KGM3 )

	RunConsoleCommand( "ai_serverragdolls", "1" )

	SetGlobal2Bool( "g_bImmersiveMode", cImmersiveMode:GetBool() )

	if ACTOR_QUEUE_LAST then
		if !ACTOR_QUEUE_CURRENT then ACTOR_QUEUE_CURRENT = ACTOR_QUEUE_LAST.pNext end

		local iCalls = 0
		local flActorQueueCallsPerTick = cActorQueueCallsPerTick:GetInt()

		while iCalls < flActorQueueCallsPerTick && ACTOR_QUEUE_LAST != nil do
			local pNode = ACTOR_QUEUE_CURRENT
			local pNext = pNode.pNext
			local coThread = pNode.coThread
			local bNoErrors, bResult = coroutine_resume( coThread )
			if bResult == true || coroutine_status( coThread ) == "dead" then
				if !bNoErrors then ErrorNoHaltWithStack( bResult ) end
				if pNode.pNext == pNode then
					ACTOR_QUEUE_LAST = nil
					ACTOR_QUEUE_CURRENT = nil
				else
					pNode.pPrev.pNext = pNode.pNext
					pNode.pNext.pPrev = pNode.pPrev
					if pNode == ACTOR_QUEUE_LAST then ACTOR_QUEUE_LAST = pNode.pPrev end
					ACTOR_QUEUE_CURRENT = pNext
				end
			else
				// DO NOT.
				//	ACTOR_QUEUE_CURRENT = pNext
				if bResult != false then iCalls = iCalls + 1 end
			end
			if !ACTOR_QUEUE_LAST then break end
		end
	else ACTOR_QUEUE_CURRENT = nil end

	if ACTOR_QUEUE_PATH_LAST then
		if !ACTOR_QUEUE_PATH_CURRENT then ACTOR_QUEUE_PATH_CURRENT = ACTOR_QUEUE_PATH_LAST.pNext end

		local iCalls = 0
		local flActorQueueCallsPerTick = cActorQueuePathCallsPerTick:GetInt()

		while iCalls < flActorQueueCallsPerTick && ACTOR_QUEUE_PATH_LAST != nil do
			local pNode = ACTOR_QUEUE_PATH_CURRENT
			local pNext = pNode.pNext
			local coThread = pNode.coThread
			local bNoErrors, bResult = coroutine_resume( coThread )
			if bResult == true || coroutine_status( coThread ) == "dead" then
				if !bNoErrors then ErrorNoHaltWithStack( bResult ) end
				if pNode.pNext == pNode then
					ACTOR_QUEUE_PATH_LAST = nil
					ACTOR_QUEUE_PATH_CURRENT = nil
				else
					pNode.pPrev.pNext = pNode.pNext
					pNode.pNext.pPrev = pNode.pPrev
					if pNode == ACTOR_QUEUE_PATH_LAST then ACTOR_QUEUE_PATH_LAST = pNode.pPrev end
					ACTOR_QUEUE_PATH_CURRENT = pNext
				end
			else
				// DO NOT.
				//	ACTOR_QUEUE_PATH_CURRENT = pNext
				if bResult != false then iCalls = iCalls + 1 end
			end
			if !ACTOR_QUEUE_PATH_LAST then break end
		end
	else ACTOR_QUEUE_PATH_CURRENT = nil end

	local pTonemapController = g_pTonemapControllerInternal
	if IsValid( pTonemapController ) then
		pTonemapController:Fire( "SetTonemapRate", 1.5 )

		pTonemapController:Fire( "SetBloomScale", 1 )

		pTonemapController:Fire( "SetAutoExposureMin", .8 )
		pTonemapController:Fire( "SetAutoExposureMax", 2 )
	end

	local bPersist = cvPersistAll:GetBool() && cvPersist:GetString() != ""

	for _, pEntity in ents_Iterator() do
		local sClass = CEntity_GetClass( pEntity )
	
		local fFunction = ENTITY_BY_CLASS[ sClass ]
		if fFunction then fFunction( pEntity ) end
	
		local EntityTable = CEntity_GetTable( pEntity )
	
		if EntityTable.__ACTOR__ then
			local pEnemy = EntityTable.Enemy
			if IsValid( pEnemy ) then
				local pEnemy, pTrueEnemy = EntityTable.SetupEnemy( pEntity, pEnemy )
				if pTrueEnemy:Health() <= 0 || !pEntity:Visible( pTrueEnemy ) then EntityTable.GAME_bHurtEnemy = nil end
			else EntityTable.GAME_bHurtEnemy = nil end
		else
			local fGetEnemy = pEntity.GetEnemy
			if fGetEnemy then
				local pEnemy = fGetEnemy( pEntity )
				if !IsValid( pEnemy ) || pEnemy:Health() <= 0 || !pEntity:Visible( pEnemy ) then EntityTable.GAME_bHurtEnemy = nil end
			end
		end

		local fThink = EntityTable.GAME_Think
		if fThink then fThink( pEntity, EntityTable ) end
	
		if !EntityTable.GAME_bPhysCollideHook then
			pEntity:AddCallback( "PhysicsCollide", function( ... ) PhysicsCollide( ... ) end )
			EntityTable.GAME_bPhysCollideHook = true
		end
	
		// TODO: Custom fire system
		CEntity_Extinguish( pEntity )
	
		if bPersist && pEntity:MapCreationID() == -1 && !pEntity:IsPlayer() && ( !pEntity:IsWeapon() || pEntity:IsWeapon() && ( !IsValid( pEntity:GetOwner() ) || IsValid( pEntity:GetOwner() ) && !pEntity:GetOwner():IsPlayer() ) ) then
			pEntity:SetPersistent( true )
		end
	end
end )

COVER_BOUND_SIZE = 2

local function BloodlossStuff( ply, cmd )
	local flBlood = ply:GetNW2Float( "GAME_flBlood", 1 )
	if flBlood <= .8 then cmd:RemoveKey( IN_SPEED ) end
	if flBlood <= .6 then cmd:AddKey( IN_WALK ) end
	if flBlood <= .4 then cmd:AddKey( IN_DUCK ) end // Crawling (no proper animation, but that's what I'm trying to simulate)
end

function GameImprovements_StartCommand( ply, cmd )
	if !ply:Alive() then return end

	local PlyTable = CEntity_GetTable( ply )

	PlyTable.m_iOriginalButtons = cmd:GetButtons()

	local pVehicle = PlyTable.GAME_pVehicle
	if IsValid( pVehicle ) then
		if !PlyTable.GAME_sRestoreGun then
			local pWeapon = ply:GetActiveWeapon()
			if IsValid( pWeapon ) then PlyTable.GAME_sRestoreGun = CEntity_GetClass( pWeapon ) end
		end

		local pSeat = pVehicle.pSeats[ pVehicle.pUserToSeat[ ply ] ]

		local fPlayerControls = pSeat.PlayerControls
		if fPlayerControls then fPlayerControls( pVehicle, ply, cmd ) end

		local fPassengerIsVisible = pSeat.PassengerIsVisible
		if fPassengerIsVisible then ply:SetNoDraw( !fPassengerIsVisible( pVehicle, ply ) ) end

		cmd:AddKey( IN_DUCK )

		local pHands = ply:GetWeapon "Hands"
		if !IsValid( pHands ) then pHands = ply:Give "Hands" end
		if IsValid( pHands ) then cmd:SelectWeapon( pHands ) end

		local pSwim = ply:GetWeapon "Swim"
		if IsValid( pSwim ) then pSwim:Remove() end
		return
	end

	ply:SetNoDraw( IsValid( ply:GetNW2Entity "GAME_pControlling" ) )

	BloodlossStuff( ply, cmd )

	ply:SetLadderClimbSpeed( ply:IsSprinting() && ply:GetRunSpeed() || ply:IsWalking() && ply:GetSlowWalkSpeed() || ply:GetWalkSpeed() )

	if ply:Crouching() && !cmd:KeyDown( IN_SPEED ) then cmd:AddKey( IN_WALK ) end

	local bGround = CEntity_IsOnGround( ply )
	if CEntity_WaterLevel( ply ) >= 1 then
		if CEntity_WaterLevel( ply ) >= 3 then
			if !PlyTable.GAME_sRestoreGun then
				local pWeapon = ply:GetActiveWeapon()
				if IsValid( pWeapon ) then PlyTable.GAME_sRestoreGun = CEntity_GetClass( pWeapon ) end
			end
	
			if bGround then
				local pSwim = ply:GetWeapon "Swim"
				if IsValid( pSwim ) then pSwim:Remove() end
	
				local pHands = ply:GetWeapon "Hands"
				if !IsValid( pHands ) then pHands = ply:Give "Hands" end
				if IsValid( pHands ) then cmd:SelectWeapon( pHands ) end
			else
				local pHands = ply:GetWeapon "Hands"
				if IsValid( pHands ) then pHands:Remove() end
	
				local pSwim = ply:GetWeapon "Swim"
				if !IsValid( pSwim ) then pSwim = ply:Give "Swim" end
				if IsValid( pSwim ) then cmd:SelectWeapon( pSwim ) end
			end

			ply:SetNW2Bool( "CTRL_bSliding", false )
			return
		end

		if bGround then
			local pSwim = ply:GetWeapon "Swim"
			if IsValid( pSwim ) then pSwim:Remove() end

			local pHands = ply:GetWeapon "Hands"
			if !IsValid( pHands ) then pHands = ply:Give "Hands" end

			if IsValid( pHands ) && !IsValid( ply:GetActiveWeapon() ) then cmd:SelectWeapon( pHands ) end
		else
			local pHands = ply:GetWeapon "Hands"
			if IsValid( pHands ) then pHands:Remove() end

			local pSwim = ply:GetWeapon "Swim"
			if !IsValid( pSwim ) then pSwim = ply:Give "Swim" end

			if IsValid( pSwim ) && !IsValid( ply:GetActiveWeapon() ) then cmd:SelectWeapon( pSwim ) end

			if ply:GetActiveWeapon() != ply:GetWeapon "Swim" then
				if CurTime() > ( ply.GAME_flSwim || 0 ) then
					local pViewModel = ply:GetViewModel()
					local bSprinting = ply:KeyDown( IN_FORWARD ) && ply:KeyDown( IN_SPEED ) && !ply:Crouching()
					pViewModel:SetPlaybackRate( bSprinting && 2 || 1 )

					if bSprinting then
						timer.Simple( .15, function() if IsValid( ply ) then ply:EmitSound "SwimWade" end end )
					elseif ply:KeyDown( IN_MOVELEFT ) then
						timer.Simple( .33, function() if IsValid( ply ) then ply:EmitSound "SwimWade" end end )
						timer.Simple( .8, function() if IsValid( ply ) then ply:EmitSound "SwimWade" end end )
					elseif ply:KeyDown( IN_MOVERIGHT ) then
						timer.Simple( .33, function() if IsValid( ply ) then ply:EmitSound "SwimWade" end end )
						timer.Simple( .8, function() if IsValid( ply ) then ply:EmitSound "SwimWade" end end )
					elseif ply:KeyDown( IN_FORWARD ) then
						timer.Simple( .3, function() if IsValid( ply ) then ply:EmitSound "SwimWade" end end )
					elseif ply:KeyDown( IN_BACK ) then
						timer.Simple( .20, function() if IsValid( ply ) then ply:EmitSound "SwimWade" end end )
					end

					if bSprinting then
						ply.GAME_flSwim = CurTime() + 1
					else ply.GAME_flSwim = CurTime() + 1.5 end
				end
			end
		end
	else
		local pHands = ply:GetWeapon "Hands"
		if !IsValid( pHands ) then pHands = ply:Give "Hands" end

		if IsValid( pHands ) && !IsValid( ply:GetActiveWeapon() ) then cmd:SelectWeapon( pHands ) end

		local pSwim = ply:GetWeapon "Swim"
		if IsValid( pSwim ) then pSwim:Remove() end
	end

	local sRestoreGun = PlyTable.GAME_sRestoreGun
	if sRestoreGun then
		local pWeapon = ply:GetWeapon( sRestoreGun )
		if IsValid( pWeapon ) then cmd:SelectWeapon( pWeapon ) end
		PlyTable.GAME_sRestoreGun = nil
	end

	if ply:GetNW2Bool "CTRL_bSliding" then cmd:RemoveKey( IN_ATTACK ) cmd:RemoveKey( IN_ATTACK2 ) end

	if !ply.GAME_bSprinting && cmd:KeyDown( IN_ZOOM ) then cmd:RemoveKey( IN_SPEED ) end

	local bAllDirectionalSprint = PlyTable.CTRL_bAllDirectionalSprint || ply:Crouching()
	if bAllDirectionalSprint then
		ply:SetNW2Bool( "CTRL_bSprinting", false )
		ply:SetCrouchedWalkSpeed( 1 )
	else
		local bCrouchingAndNotSliding = ply:Crouching() && !ply:GetNW2Bool "CTRL_bSliding"

		if bCrouchingAndNotSliding || !( cmd:KeyDown( IN_FORWARD ) || cmd:KeyDown( IN_BACK ) || cmd:KeyDown( IN_MOVELEFT ) || cmd:KeyDown( IN_MOVERIGHT ) ) then cmd:RemoveKey( IN_SPEED ) end

		if cmd:KeyDown( IN_SPEED ) then
			ply.GAME_bSprinting = true
			local pWeapon = ply:GetActiveWeapon()
			if cmd:GetForwardMove() < 0 || cmd:GetForwardMove() <= 0 && cmd:GetSideMove() == 0 || IsValid( pWeapon ) && ( ( CurTime() <= ( pWeapon.flReloadTime || 0 ) || CurTime() > ( pWeapon.flReloadTime || 0 ) + 2 / 3 ) && ( CurTime() <= pWeapon:GetNextPrimaryFire() + 1 / 3 || CurTime() <= pWeapon:GetNextSecondaryFire() + 1 / 3 ) ) then
				cmd:RemoveKey( IN_SPEED )
				ply:SetNW2Bool( "CTRL_bSprinting", false )
			else
				cmd:SetForwardMove( CPlayer_GetRunSpeed( ply ) )
				cmd:SetSideMove( math_Clamp( cmd:GetSideMove(), -cmd:GetForwardMove(), cmd:GetForwardMove() ) )

				local bSprinting = ply:GetVelocity():LengthSqr() > 256

				ply:SetNW2Bool( "CTRL_bSprinting", bSprinting )

				cmd:RemoveKey( IN_ATTACK )
				cmd:RemoveKey( IN_ATTACK2 )
				cmd:RemoveKey( IN_ZOOM )
			end
		else
			ply:SetNW2Bool( "CTRL_bSprinting", false )
			ply.GAME_bSprinting = nil
		end
	end

	if cmd:KeyDown( IN_ZOOM ) then cmd:AddKey( IN_WALK ) end

	local s = PlyTable.GAME_sCoverState
	if s then
		if s == "DUCK" then
			if cmd:KeyDown( IN_ZOOM ) then
				PlyTable.GAME_flPeekFireTime = nil
			elseif cmd:KeyDown( IN_ATTACK ) || cmd:KeyDown( IN_ATTACK2 ) then
				PlyTable.GAME_flPeekFireTime = CurTime() + .2
			elseif CurTime() > ( PlyTable.GAME_flPeekFireTime || 0 ) then
				PlyTable.GAME_sCoverState = nil
				PlyTable.GAME_flPeekUpMinimumTime = nil
				return
			end
			if !PlyTable.GAME_flPeekUpMinimumTime then PlyTable.GAME_flPeekUpMinimumTime = CurTime() + .2 end
			if CurTime() <= PlyTable.GAME_flPeekUpMinimumTime then
				ply:SetNW2Bool( "CTRL_bPredictedCantShoot", true )
				cmd:RemoveKey( IN_ATTACK )
				cmd:RemoveKey( IN_ATTACK2 )
			else ply:SetNW2Bool "CTRL_bPredictedCantShoot" end
			ply:SetNW2Bool "CTRL_bInCover"
			PlyTable.CTRL_bInCover = nil
			ply:SetNW2Int( "CTRL_Peek", cmd:KeyDown( IN_ZOOM ) && COVER_FIRE_UP || COVER_BLINDFIRE_UP )
			cmd:RemoveKey( IN_DUCK )
			local aEye = ply:EyeAngles()
			local bInCover
			local EyeVector = aEye:Forward()
			local EyeVectorFlat = aEye:Forward()
			EyeVectorFlat.z = 0
			EyeVectorFlat:Normalize()
			local vView = ply:GetPos() + ply:GetViewOffset()
			local trStand = util_TraceLine {
				start = vView,
				endpos = vView + EyeVectorFlat * ply:OBBMaxs()[ 1 ] * COVER_BOUND_SIZE,
				mask = MASK_SOLID,
				filter = function( pEntity )
					if pEntity == ply || pEntity.__PROJECTILE__ then return end
					return true
				end
			}
			local vViewDucked = ply:GetPos() + ply:GetViewOffsetDucked()
			local trDuck = util_TraceLine {
				start = vViewDucked,
				endpos = vViewDucked + EyeVectorFlat * ply:OBBMaxs()[ 1 ] * COVER_BOUND_SIZE,
				mask = MASK_SOLID,
				filter = function( pEntity )
					if pEntity == ply || pEntity.__PROJECTILE__ then return end
					return true
				end
			}
			if !trDuck.Hit || trStand.Hit then
				PlyTable.GAME_sCoverState = nil
				PlyTable.GAME_flPeekUpMinimumTime = nil
				return
			end
		elseif s == "MOVE" then
			if cmd:KeyDown( IN_FORWARD ) || cmd:KeyDown( IN_BACK ) || cmd:KeyDown( IN_MOVELEFT ) || cmd:KeyDown( IN_MOVERIGHT ) then ply.GAME_sCoverState = nil return end
			if !PlyTable.GAME_flPeekTime then
				PlyTable.GAME_flPeekTime = CurTime() + .1
			elseif cmd:KeyDown( IN_ZOOM ) then
				PlyTable.GAME_flPeekFireTime = nil
			elseif cmd:KeyDown( IN_ATTACK ) || cmd:KeyDown( IN_ATTACK2 ) then
				PlyTable.GAME_flPeekFireTime = CurTime() + .2
			elseif CurTime() > ( PlyTable.GAME_flPeekFireTime || 0 ) && CurTime() > ( PlyTable.GAME_flPeekTime || 0 ) then
				PlyTable.GAME_sCoverState = "FROM"
				PlyTable.GAME_flPeekUpMinimumTime = nil
				return
			end
			cmd:AddKey( IN_WALK )
			ply:SetNW2Bool "CTRL_bInCover"
			PlyTable.CTRL_bInCover = nil
			ply:SetNW2Int( "CTRL_Peek", cmd:KeyDown( IN_ZOOM ) && PlyTable.GAME_EPeek || PlyTable.GAME_EPeekBlind )
			if !PlyTable.GAME_flPeekUpMinimumTime then PlyTable.GAME_flPeekUpMinimumTime = CurTime() + .25 end
			local bPredictedCantShoot
			if CurTime() <= ( PlyTable.GAME_flPeekUpMinimumTime || 0 ) then
				bPredictedCantShoot = true
				cmd:RemoveKey( IN_ATTACK )
				cmd:RemoveKey( IN_ATTACK2 )
			end
			local d = PlyTable.GAME_vPeekTarget - ply:GetPos()
			d[ 3 ] = 0
			d:Normalize()
			local dEyeFlat = ply:GetAimVector()
			dEyeFlat[ 3 ] = 0
			dEyeFlat:Normalize()
			local bMove
			local s = PlyTable.GAME_bPeekForceCrouch
			if s == false then
				cmd:RemoveKey( IN_DUCK )
				local vMins, vMaxs = ply:OBBMins(), ply:OBBMaxs()
				vMins[ 3 ] = 0
				vMaxs[ 3 ] = 0
				bMove = util_TraceHull( {
					start = ply:GetPos() + ply:GetViewOffsetDucked(),
					endpos = ply:GetPos() + ply:GetViewOffset(),
					mask = MASK_SOLID,
					mins = vMins,
					maxs = vMaxs,
					filter = function( pEntity )
						if pEntity == ply || pEntity.__PROJECTILE__ then return end
						return true
					end
				} ).Hit || util_TraceLine( {
					start = ply:GetPos() + ply:GetViewOffset(),
					endpos = ply:GetPos() + ply:GetViewOffset() + dEyeFlat * ply:OBBMaxs()[ 1 ] * COVER_BOUND_SIZE,
					mask = MASK_SOLID,
					filter = function( pEntity )
						if pEntity == ply || pEntity.__PROJECTILE__ then return end
						return true
					end
				} ).Hit
			elseif s then
				cmd:AddKey( IN_DUCK )
				bMove = util_TraceLine( {
					start = ply:GetPos() + ply:GetViewOffsetDucked(),
					endpos = ply:GetPos() + ply:GetViewOffsetDucked() + dEyeFlat * ply:OBBMaxs()[ 1 ] * COVER_BOUND_SIZE,
					mask = MASK_SOLID,
					filter = function( pEntity )
						if pEntity == ply || pEntity.__PROJECTILE__ then return end
						return true
					end
				} ).Hit
			elseif PlyTable.GAME_bPeekUnCrouchIfCan then
				bMove = util_TraceLine( {
					start = ply:GetPos() + ply:GetViewOffsetDucked(),
					endpos = ply:GetPos() + ply:GetViewOffsetDucked() + dEyeFlat * ply:OBBMaxs()[ 1 ] * COVER_BOUND_SIZE,
					mask = MASK_SOLID,
					filter = function( pEntity )
						if pEntity == ply || pEntity.__PROJECTILE__ then return end
						return true
					end
				} ).Hit
				cmd:RemoveKey( IN_DUCK )
			else
				local v = ply:GetPos() + ( cmd:KeyDown( IN_DUCK ) && ply:GetViewOffsetDucked() || ply:GetViewOffset() )
				bMove = util_TraceLine( {
					start = v,
					endpos = v + dEyeFlat * ply:OBBMaxs()[ 1 ] * COVER_BOUND_SIZE,
					mask = MASK_SOLID,
					filter = function( pEntity )
						if pEntity == ply || pEntity.__PROJECTILE__ then return end
						return true
					end
				} ).Hit
			end

			if bMove then
				PlyTable.GAME_flPeekUpMinimumTime = math.max( ply.GAME_flPeekUpMinimumTime, CurTime() + .15 )
				PlyTable.GAME_flPeekTime = CurTime() + .15
				ply:SetNW2Bool( "CTRL_bPredictedCantShoot", true )
				cmd:RemoveKey( IN_ATTACK )
				cmd:RemoveKey( IN_ATTACK2 )
				cmd:SetForwardMove( ply:GetRunSpeed() * d:Dot( ply:GetForward() ) )
				cmd:SetSideMove( ply:GetRunSpeed() * d:Dot( ply:GetRight() ) )
			else ply:SetNW2Bool( "CTRL_bPredictedCantShoot", bPredictedCantShoot ) end

		else//if s == "FROM" then
			PlyTable.GAME_flPeekTime = nil
			ply:SetNW2Bool "CTRL_bPredictedCantShoot"
			if cmd:KeyDown( IN_FORWARD ) || cmd:KeyDown( IN_BACK ) || cmd:KeyDown( IN_MOVELEFT ) || cmd:KeyDown( IN_MOVERIGHT ) then ply.GAME_sCoverState = nil return end
			local bInCover
			local dEyeFlat = -PlyTable.GAME_vPeekSourceHitNormal
			dEyeFlat.z = 0
			dEyeFlat:Normalize()
			local v = PlyTable.GAME_vPeekSource
			local trOriginalStand, trOriginalDuck = util_TraceLine {
				start = v + ply:GetViewOffset(),
				endpos = v + ply:GetViewOffset() + dEyeFlat * ply:OBBMaxs()[ 1 ] * COVER_BOUND_SIZE,
				mask = MASK_SOLID,
				filter = function( pEntity )
					if pEntity == ply || pEntity.__PROJECTILE__ then return end
					return true
				end
			}, util_TraceLine {
				start = v + ply:GetViewOffsetDucked(),
				endpos = v + ply:GetViewOffsetDucked() + dEyeFlat * ply:OBBMaxs()[ 1 ] * COVER_BOUND_SIZE,
				mask = MASK_SOLID,
				filter = function( pEntity )
					if pEntity == ply || pEntity.__PROJECTILE__ then return end
					return true
				end
			}
			if !trOriginalStand.Hit then cmd:AddKey( IN_DUCK ) end
			if !trOriginalDuck.Hit then PlyTable.GAME_sCoverState = nil return end
			local vView = ply:GetPos() + ply:GetViewOffset()
			local trStand = util_TraceLine {
				start = vView,
				endpos = vView + dEyeFlat * ply:OBBMaxs()[ 1 ] * COVER_BOUND_SIZE,
				mask = MASK_SOLID,
				filter = function( pEntity )
					if pEntity == ply || pEntity.__PROJECTILE__ then return end
					return true
				end
			}
			local vViewDucked = ply:GetPos() + ply:GetViewOffsetDucked()
			local trDuck = util_TraceLine {
				start = vViewDucked,
				endpos = vViewDucked + dEyeFlat * ply:OBBMaxs()[ 1 ] * COVER_BOUND_SIZE,
				mask = MASK_SOLID,
				filter = function( pEntity )
					if pEntity == ply || pEntity.__PROJECTILE__ then return end
					return true
				end
			}
			local bDuck, tr
			if ply:IsOnGround() then
				if cmd:KeyDown( IN_DUCK ) then
					if trDuck.Hit then
						bDuck = true
						bInCover = true
						tr = trDuck
					end
				else
					if trDuck.Hit && trStand.Hit then
						bInCover = true
						tr = trStand
					end
				end
			end
			if bInCover then
				PlyTable.GAME_sCoverState = nil
				return
			else
				cmd:AddKey( IN_WALK )
				local d = PlyTable.GAME_vPeekSource - ply:GetPos()
				d[ 3 ] = 0
				d:Normalize()
				local dEyeFlat = ply:GetAimVector()
				dEyeFlat[ 3 ] = 0
				dEyeFlat:Normalize()
				cmd:SetForwardMove( ply:GetRunSpeed() * d:Dot( ply:GetForward() ) )
				cmd:SetSideMove( ply:GetRunSpeed() * d:Dot( ply:GetRight() ) )
			end
		end
	else
		PlyTable.GAME_flPeekFireTime = nil
		local wep = ply:GetActiveWeapon()
		if IsValid( wep ) && !cmd:KeyDown( IN_ZOOM ) then
			local cap = wep.GetCapabilities
			if cap then
				cap = cap( wep )
				if bit.band( cap, CAP_INNATE_MELEE_ATTACK1 ) != 0 || bit.band( cap, CAP_WEAPON_MELEE_ATTACK1 ) != 0 then
					ply:SetNW2Bool "CTRL_bInCover"
					ply.CTRL_bInCover = nil
					ply:SetNW2Int( "CTRL_Peek", COVER_PEEK_NONE )
					return
				end
			end
		end

		local bThirdPerson = ( cvars.Bool "bAllowThirdPerson" && ply:GetInfoNum( "bThirdPerson", 0 ) == 1 )
		local aEye = bThirdPerson && ( ply.GAME_dThirdPersonCamera || ply:GetAimVector() ):Angle() || ply:EyeAngles()
		local bInCover

		local EyeVector = aEye:Forward()

		local EyeVectorFlat = Vector( EyeVector )
		EyeVectorFlat[ 3 ] = 0
		EyeVectorFlat:Normalize()

		local vView = ply:GetPos() + ply:GetViewOffset()
		local trStand = util_TraceLine {
			start = vView,
			endpos = vView + EyeVectorFlat * ply:OBBMaxs()[ 1 ] * COVER_BOUND_SIZE,
			mask = MASK_SOLID,
			filter = function( pEntity )
				if pEntity == ply || pEntity.__PROJECTILE__ then return end
				return true
			end
		}
		local vViewDucked = ply:GetPos() + ply:GetViewOffsetDucked()
		local trDuck = util_TraceLine {
			start = vViewDucked,
			endpos = vViewDucked + EyeVectorFlat * ply:OBBMaxs()[ 1 ] * COVER_BOUND_SIZE,
			mask = MASK_SOLID,
			filter = function( pEntity )
				if pEntity == ply || pEntity.__PROJECTILE__ then return end
				return true
			end
		}
		local bDuck, tr
		if ply:IsOnGround() then
			if cmd:KeyDown( IN_DUCK ) then
				if trDuck.Hit then
					bDuck = true
					bInCover = true
					tr = trDuck
				end
			else
				if trDuck.Hit && trStand.Hit then
					bInCover = true
					tr = trStand
				end
			end
		end
		ply:SetNW2Bool "CTRL_bPredictedCantShoot"
		if bInCover then
			// NOTE: Force variables will do nothing when `nil`. This is intended so that
			// covers who allow being both crouched and uncrouched during peeks work!
			local vMins, vMaxs = ply:OBBMins(), ply:OBBMaxs()
			vMins[ 3 ] = 0
			vMaxs[ 3 ] = 0
			local bUp, bLeft, bRight, bLeftForceCrouch, bRightForceCrouch = bDuck && !trStand.Hit && !util_TraceHull( {
				start = ply:GetPos() + ply:GetViewOffsetDucked(),
				endpos = ply:GetPos() + ply:GetViewOffset(),
				mask = MASK_SOLID,
				mins = vMins,
				maxs = vMaxs,
				filter = ply
			} ).Hit
			local vLeft, vRight = ply:GetPos() + tr.HitNormal:Angle():Right() * ply:OBBMaxs()[ 2 ] / HULL_HUMAN_MAXS[ 2 ] * 24, ply:GetPos() - tr.HitNormal:Angle():Right() * ply:OBBMaxs()[ 2 ] / HULL_HUMAN_MAXS[ 2 ] * 24
			if !util_TraceLine( {
				start = ply:GetPos() + ply:GetViewOffsetDucked(),
				endpos = vLeft + ply:GetViewOffsetDucked(),
				filter = ply,
				mask = MASK_SOLID
			} ).Hit && util_TraceLine( {
				start = vLeft,
				endpos = vLeft - Vector( 0, 0, ply:GetStepSize() ),
				filter = ply,
				mask = MASK_SOLID
			} ).Hit then
				local trDuck = util_TraceLine {
					start = vLeft + ply:GetViewOffsetDucked(),
					endpos = vLeft + ply:GetViewOffsetDucked() + EyeVectorFlat * ply:OBBMaxs()[ 1 ] * COVER_BOUND_SIZE,
					mask = MASK_SOLID,
					filter = ply
				}
				local trStand = util_TraceLine {
					start = vLeft + ply:GetViewOffset(),
					endpos = vLeft + ply:GetViewOffset() + EyeVectorFlat * ply:OBBMaxs()[ 1 ] * COVER_BOUND_SIZE,
					mask = MASK_SOLID,
					filter = ply
				}
				if !trDuck.Hit && !trStand.Hit then bLeft = true
				elseif !trStand.Hit && trDuck.Hit then
				elseif !trDuck.Hit && trStand.Hit then bLeft = true bLeftForceCrouch = true end
			end
			if !util_TraceLine( {
				start = ply:GetPos() + ply:GetViewOffsetDucked(),
				endpos = vRight + ply:GetViewOffsetDucked(),
				filter = ply,
				mask = MASK_SOLID
			} ).Hit && util_TraceLine( {
				start = vRight,
				endpos = vRight - Vector( 0, 0, ply:GetStepSize() ),
				filter = ply,
				mask = MASK_SOLID
			} ).Hit then
				local trDuck = util_TraceLine {
					start = vRight + ply:GetViewOffsetDucked(),
					endpos = vRight + ply:GetViewOffsetDucked() + EyeVectorFlat * ply:OBBMaxs()[ 1 ] * COVER_BOUND_SIZE,
					mask = MASK_SOLID,
					filter = ply
				}
				local trStand = util_TraceLine {
					start = vRight + ply:GetViewOffset(),
					endpos = vRight + ply:GetViewOffset() + EyeVectorFlat * ply:OBBMaxs()[ 1 ] * COVER_BOUND_SIZE,
					mask = MASK_SOLID,
					filter = ply
				}
				if !trDuck.Hit && !trStand.Hit then bRight = true
				elseif !trStand.Hit && trDuck.Hit then bRightForceCrouch = false
				elseif !trDuck.Hit && trStand.Hit then bRight = true bRightForceCrouch = true end
			end

			local OVERRIDE_VARIANTS
			if bUp then
				if bThirdPerson && ( !bLeft != !bRight ) then
					if bLeft then
						OVERRIDE_VARIANTS = COVER_VARIANTS_LEFT
					else
						OVERRIDE_VARIANTS = COVER_VARIANTS_RIGHT
					end
				end

				local f = math.NormalizeAngle( math.AngleDifference( ( -trDuck.HitNormal ):Angle()[ 2 ], aEye[ 2 ] ) )
				if !bLeft && !bRight then
					VARIANTS = COVER_VARIANTS_BOTH
					if f < -10 then
						OVERRIDE_VARIANTS = COVER_VARIANTS_LEFT
					elseif f > 10 then
						OVERRIDE_VARIANTS = COVER_VARIANTS_RIGHT
					else
						OVERRIDE_VARIANTS = COVER_VARIANTS_BOTH
					end
				elseif bLeft && f < -2 then
					VARIANTS = COVER_VARIANTS_LEFT
				elseif bRight && f > 2 then
					VARIANTS = COVER_VARIANTS_RIGHT
				else
					VARIANTS = COVER_VARIANTS_BOTH
				end
			else
				if bLeft && bRight then
					local f = math.NormalizeAngle( math.AngleDifference( ( -trDuck.HitNormal ):Angle()[ 2 ], aEye[ 2 ] ) )
					if f < -2 then
						VARIANTS = COVER_VARIANTS_LEFT
					elseif f > 2 then
						VARIANTS = COVER_VARIANTS_RIGHT
					end
				elseif bLeft then
					VARIANTS = COVER_VARIANTS_LEFT
				elseif bRight then
					VARIANTS = COVER_VARIANTS_RIGHT
				else VARIANTS = COVER_VARIANTS_BOTH end
			end

			if cmd:KeyDown( IN_ATTACK ) || cmd:KeyDown( IN_ATTACK2 ) || cmd:KeyDown( IN_ZOOM ) then
				if VARIANTS == COVER_VARIANTS_BOTH && bUp then
					PlyTable.GAME_sCoverState = "DUCK"
					return
				elseif VARIANTS == COVER_VARIANTS_LEFT then
					PlyTable.GAME_sCoverState = "MOVE"
					PlyTable.GAME_bPeekForceCrouch = bLeftForceCrouch
					PlyTable.GAME_vPeekTarget = vLeft
					PlyTable.GAME_bPeekUnCrouchIfCan = aEye[ 1 ] < -5.625
					PlyTable.GAME_vPeekSource = ply:GetPos()
					PlyTable.GAME_vPeekSourceHitNormal = tr.HitNormal
					PlyTable.GAME_EPeek = COVER_FIRE_LEFT
					PlyTable.GAME_EPeekBlind = COVER_BLINDFIRE_LEFT
					return
				elseif VARIANTS == COVER_VARIANTS_RIGHT then
					PlyTable.GAME_sCoverState = "MOVE"
					PlyTable.GAME_bPeekForceCrouch = bRightForceCrouch
					PlyTable.GAME_vPeekTarget = vRight
					PlyTable.GAME_bPeekUnCrouchIfCan = aEye[ 1 ] < -5.625
					PlyTable.GAME_vPeekSource = ply:GetPos()
					PlyTable.GAME_vPeekSourceHitNormal = tr.HitNormal
					PlyTable.GAME_EPeek = COVER_FIRE_RIGHT
					PlyTable.GAME_EPeekBlind = COVER_BLINDFIRE_RIGHT
					return
				end
			end
			PlyTable.CTRL_bInCover = true
			ply:SetNW2Bool( "CTRL_bInCover", true )
			ply:SetNW2Int( "CTRL_Variants", OVERRIDE_VARIANTS || VARIANTS )
			ply:SetNW2Int( "CTRL_Peek", COVER_PEEK_NONE )
		else
			PlyTable.CTRL_bInCover = nil
			ply:SetNW2Bool "CTRL_bInCover"
			ply:SetNW2Int( "CTRL_Peek", COVER_PEEK_NONE )
		end
	end

	BloodlossStuff( ply, cmd ) // Run it twice so that we neutralize RemoveKey( IN_DUCK ) in case it was called
end

function QuickSlide_Handle( ply )
	local vel = GetVelocity( ply )
	local f = CEntity_GetNW2Float( ply, "CTRL_flSlideSpeed", 0 )
	if CEntity_GetNW2Bool( ply, "CTRL_bSliding" ) && ( !ply.Alive || ply.Alive && ply:Alive() ) && vel:Length() > 8 && CEntity_IsOnGround( ply ) && f > 8 && ( !ply:IsPlayer() || ply:IsPlayer() && CPlayer_KeyDown( ply, IN_DUCK ) && CPlayer_KeyDown( ply, IN_SPEED ) ) then
		local v = ply:GetAimVector()
		v.z = 0
		v:Normalize()

		local flSpeed = ply.GAME_flSlideSpeed || ply:GetRunSpeed() * 1.5
		local t = CEntity_GetTable( ply )
		f = f - flSpeed * ( t.CTRL_flSlideSpeedDecay || ( 2 / 3 ) ) * FrameTime()

		CEntity_SetNW2Float( ply, "CTRL_flSlideSpeed", f )

		local s = t.CTRL_pSlideLoop
		if s then
			s:ChangeVolume( vel:Length() / flSpeed )
			local p = vel:Length() / flSpeed
			s:ChangeVolume( p )
			s:ChangePitch( math.Remap( p, 0, 1, 80, 100 ) )
		end

		t.GAME_flNextSlide = CurTime() + 1

		return v * f
	else
		local t = CEntity_GetTable( ply )
		local v = t.CTRL_pSlideLoop
		if v then
			v:Stop()
			t.CTRL_pSlideLoop = nil
		end
		CEntity_SetNW2Bool( ply, "CTRL_bSliding", false )
	end
end

function QuickSlide_Start( ply, t )
	CEntity_SetNW2Bool( ply, "CTRL_bSliding", true )
	local t = t || CEntity_GetTable( ply )
	local f = t.GAME_flSlideSpeed || ply:GetRunSpeed() * 1.5
	CEntity_SetNW2Float( ply, "CTRL_flSlideSpeed", f )
	local s = CreateSound( ply, t.CTRL_sSlideLoop || "HumanSlideLoop" )
	t.CTRL_pSlideLoop = s
	s:Play()
end

function QuickSlide_CalcLength( ply )
	local v = ply.GAME_flSlideSpeed || ply:GetRunSpeed() * 1.5
	local d = v * ( CEntity_GetTable( ply ).CTRL_flSlideSpeedDecay || ( 2 / 3 ) )
	return ( v * v ) / ( 2 * d )
end

hook.Add( "Move", "GameImprovements", function( ply, mv )
	if !ply:Alive() then return end

	if !CEntity_GetNW2Bool( ply, "CTRL_bSliding" ) && QuickSlide_Can( ply ) then
		local t = CEntity_GetTable( ply )
		if CPlayer_KeyDown( ply, IN_SPEED ) && CPlayer_KeyDown( ply, IN_DUCK ) && QuickSlide_Can( ply, t ) then QuickSlide_Start( ply, t ) end
	end

	local v = QuickSlide_Handle( ply )
	if v then mv:SetVelocity( v ) end
end )

NOT_A_VOICELINE = NOT_A_VOICELINE || {}

NOT_A_VOICELINE[ "npc/antlion_guard/growl_idle.wav" ] = true
NOT_A_VOICELINE[ "npc/antlion_guard/growl_high.wav" ] = true
NOT_A_VOICELINE[ "npc/antlion_guard/confused1.wav" ] = true
NOT_A_VOICELINE[ "npc/antlion/fly1.wav" ] = true
NOT_A_VOICELINE[ "npc/attack_helicopter/aheli_rotor_loop1.wav" ] = true
NOT_A_VOICELINE[ "npc/attack_helicopter/aheli_wash_loop3.wav" ] = true
NOT_A_VOICELINE[ "npc/combine_gunship/dropship_engine_near_loop1.wav" ] = true
NOT_A_VOICELINE[ "npc/combine_gunship/dropship_engine_distant_loop1.wav" ] = true
NOT_A_VOICELINE[ "npc/combine_gunship/dropship_dropping_pod_loop1.wav" ] = true
NOT_A_VOICELINE[ "npc/combine_gunship/dropship_onground_loop1.wav" ] = true
NOT_A_VOICELINE[ "npc/combine_gunship/engine_rotor_loop1.wav" ] = true
NOT_A_VOICELINE[ "npc/combine_gunship/engine_whine_loop1.wav" ] = true
NOT_A_VOICELINE[ "npc/combine_gunship/gunship_engine_loop3.wav" ] = true
NOT_A_VOICELINE[ "AirRaidSirenOscillatorLoop.wav" ] = true
NOT_A_VOICELINE[ "npc/stalker/laser_burn.wav" ] = true
NOT_A_VOICELINE[ "npc/stalker/laser_flesh.wav" ] = true
NOT_A_VOICELINE[ "npc/fast_zombie/breathe_loop1.wav" ] = true
NOT_A_VOICELINE[ "npc/fast_zombie/gurgle_loop1.wav" ] = true
NOT_A_VOICELINE[ "npc/manhack/mh_blade_loop1.wav" ] = true
NOT_A_VOICELINE[ "npc/manhack/mh_engine_loop1.wav" ] = true
NOT_A_VOICELINE[ "npc/manhack/mh_engine_loop2.wav" ] = true
NOT_A_VOICELINE[ "npc/roller/mine/combine_mine_active_loop1.wav" ] = true
NOT_A_VOICELINE[ "npc/roller/mine/rmine_movefast_loop1.wav" ] = true
NOT_A_VOICELINE[ "npc/roller/mine/rmine_moveslow_loop1.wav" ] = true
NOT_A_VOICELINE[ "npc/roller/mine/rmine_seek_loop2.wav" ] = true
NOT_A_VOICELINE[ "npc/zombie/moan_loop1.wav" ] = true
NOT_A_VOICELINE[ "npc/zombie/moan_loop2.wav" ] = true
NOT_A_VOICELINE[ "npc/zombie/moan_loop3.wav" ] = true
NOT_A_VOICELINE[ "npc/zombie/moan_loop4.wav" ] = true

util.AddNetworkString "CaptionSound"
util.AddNetworkString "GiveMeMahTerrorBlur"

SOUND_JOBS = SOUND_JOBS || {}

function SOUND_JOBS.WeaponRecord( pEntity, pData )
	pEntity.SOUND_flLastPitch = pData.Pitch
end

function SOUND_JOBS.WeaponRecordReverb( pEntity, pData )
	pEntity.SOUND_flLastLevel = pData.SoundLevel
end

function SOUND_JOBS.WeaponAuto( pEntity, pData )
	pData.Pitch = pEntity.SOUND_flLastPitch
	pEntity.SOUND_flLastPitch = nil
end

function SOUND_JOBS.WeaponReverb( pEntity, pData )
	pData.SoundLevel = pEntity.SOUND_flLastLevel
end

function SOUND_JOBS.WeaponReverbFree( pEntity, pData )
	pData.SoundLevel = pEntity.SOUND_flLastLevel
	pEntity.SOUND_flLastLevel = nil
end

hook.Add( "EntityEmitSound", "GameImprovements", function( Data )
	local pEntity = Data.Entity

	for _, s in ipairs( pEntity.SOUND_JOBS || {} ) do SOUND_JOBS[ s ]( pEntity, Data ) end

	pEntity.SOUND_JOBS = nil

	local flSet = pEntity.SOUND_SET_flVolume
	if flSet then
		Data.Volume = flSet

		pEntity.SOUND_SET_flVolume = nil
	end

	local pOwner = GetOwner( pEntity )

	local bUnableToPinpointLocation = pEntity.SOUND_CONTEXT_bUnableToPinpointLocation

	Data.Pos = pEntity.SOUND_vOrigin || Data.Pos
	pEntity.SOUND_vOrigin = nil

	pEntity.SOUND_CONTEXT_pContext = nil
	pEntity.SOUND_CONTEXT_bUnableToPinpointLocation = nil

	local fCallOnAllHearers = pEntity.SOUND_CONTEXT_fCallOnAllHearers || function() end

	local sSoundName = Data.SoundName
	pEntity.GAME_sLastSoundPath = sSoundName

	local flDuration = SoundDuration( Data.SoundName )
	pEntity.GAME_flLastSoundDuration = flDuration

	if Data.Volume <= .05 then return true end

	if pEntity.GAME_bPlayerFootstep then
		local flSpeed = pEntity:GetVelocity():Length()
		if flSpeed <= pEntity:GetSlowWalkSpeed() * 1.1 then // walk
			Data.Volume = .25
			Data.SoundLevel = 45
		elseif flSpeed <= pEntity:GetWalkSpeed() * 1.1 then // jog
			Data.Volume = .5
			Data.SoundLevel = 50
		else // sprint
			Data.Volume = 1
			Data.SoundLevel = 80
		end
	end

	local bFoot=pEntity.GAME_bPlayerFootstep

	pEntity.GAME_bPlayerFootstep = nil

	local flDistance = math_Clamp( Data.SoundLevel ^ ( Data.SoundLevel >= 100 && 1.95547 || 1.5 ), 0, 18000 )

	local vPos = Data.Pos || ( pEntity:GetPos() + pEntity:OBBCenter() )

	local flDecibels = pEntity.SOUND_flFakeTerrorDecibels || Data.SoundLevel
	pEntity.SOUND_flFakeTerrorDecibels = nil

	local bSmoothEntry = pEntity.SOUND_bSmoothEntry
	pEntity.SOUND_bSmoothEntry = nil

	local flDistSqr = flDistance * flDistance
	for pActor in pairs( __ACTOR_LIST__ ) do
		if pActor == pEntity || pActor == pOwner then continue end
	
		local ActorTable = CEntity_GetTable( pActor )
		if bUnableToPinpointLocation then
			// Nothing, for now
			// TODO: "What was that sound?", based on context?
		else
			local f = ActorTable.flHearingStrength
			if f > 0 && ActorTable.GetShootPos( pActor ):DistToSqr( vPos ) <= flDistSqr * f * f then
				fCallOnAllHearers( pActor )
				ActorTable.OnHeardSomething( pActor, pOwner, Data, flDecibels, bSmoothEntry )
			end
		end
	end

	if Data.Flags != SND_CHANGE_VOL && Data.Flags != SND_CHANGE_PITCH && Data.Flags != SND_STOP then
		local sRealSound = sSoundName:match "^[%^%)]*(.*)"

		local cColor
		local fCaptionColor = pOwner.CaptionColor
		if fCaptionColor then
			cColor = fCaptionColor( pOwner )
		else
			local fPlayerColor = pOwner.GetPlayerColor
			if fPlayerColor then
				cColor = fPlayerColor( pOwner ):ToColor()
			else cColor = color_white end
		end

		local flDistSqr = flDistance * flDistance

		local tCaptionPlayers = {}

		local flShockDist = math.Clamp( math.Remap( flDecibels, 85, 100, 0, 1 ), 0, 1 ) + ( math.max( 0, math.Remap( flDecibels, 120, 180, 0, 1 ) ) ^ 3 ) * 4 + ( math.max( 0, math.Remap( flDecibels, 180, 200, 0, 1 ) ) ^ 3 ) * 6
		local flShock = math.Clamp( math.Remap( flDecibels, 85, 100, 0, 1 ), 0, 1 ) + ( math.max( 0, math.Remap( flDecibels, 150, 180, 0, 1 ) ) ^ 3 ) * 9 + ( math.max( 0, math.Remap( flDecibels, 180, 200, 0, 1 ) ) ^ 3 ) * 20

		for _, ply in player_Iterator() do
			local flDistToPlrSqr = ply:EyePos():DistToSqr( vPos )
			if flDistToPlrSqr > flDistSqr then continue end

			fCallOnAllHearers( ply )

			local flTerrorSqr = ply:BoundingRadius() * 40 * ( flDecibels / 100 ) * flShockDist
			flTerrorSqr = flTerrorSqr * flTerrorSqr

			net_Start( "GiveMeMahTerrorBlur", false )
				net_WriteFloat( ( bSmoothEntry || flDistToPlrSqr > flTerrorSqr || flDecibels <= 85 ) && 0 ||
				flDecibels
				* flShock
				* math.Clamp( math.Remap( flDistToPlrSqr, 0, flTerrorSqr, 1, 0 ), 0, 1 ) )
			net_Send( ply )

			table_insert( tCaptionPlayers, ply )
		end

		if !table_IsEmpty( tCaptionPlayers ) then
			net_Start( "CaptionSound", false )
				net_WriteColor( cColor, false )
				net_WriteString( sRealSound )
				net_WriteFloat( flDuration )
			net_Send( tCaptionPlayers )
		end
	end

	return true
end )

hook.Add( "EntityRemoved", "GameImprovements", function( pEntity )
	local t = pEntity.GAME_tIWantACallBackWhenThisIsRemoved
	if t then
		for _, f in ipairs( t ) do
			f()
		end
	end
	pEntity.GAME_tIWantACallBackWhenThisIsRemoved = nil
end )

include "Voice.lua"
