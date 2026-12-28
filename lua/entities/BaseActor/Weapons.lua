// ENT.Weapon = NULL
ENT.tWeapons = {}

local CEntity = FindMetaTable "Entity"
local CEntity_GetTable = CEntity.GetTable
local CEntity_GetPos = CEntity.GetPos

function ENT:GetActiveWeapon() return CEntity_GetTable( self ).Weapon end
// See lower for SetActiveWeapon

local pairs = pairs
local table = table
local table_insert = table.insert
local table_IsEmpty = table.IsEmpty

function ENT:GetWeapons()
	local t = {}
	for wep in pairs( CEntity_GetTable( self ).tWeapons ) do table_insert( t, wep ) end
	return t
end

local IsValid = IsValid

function ENT:IsWeaponActive() return IsValid( CEntity_GetTable( self ).Weapon ) end
function ENT:HasWeapon() return !table_IsEmpty( CEntity_GetTable( self ).tWeapons ) end // HasWeapon(s)

local ents_Create = ents.Create
local hook_Run = hook.Run
function ENT:Give( sWeaponClass, MyTable )
	local wep = ents_Create( sWeaponClass )
	if !IsValid( wep ) then return end
	if !wep:IsScripted() then wep:Remove() return end
	wep:SetPos( CEntity_GetPos( self ) )
	wep:SetOwner( self )
	wep:Spawn()
	wep:Activate()
	hook_Run( "WeaponEquip", self, wep )
	MyTable = MyTable || CEntity_GetTable( self )
	return MyTable.SetActiveWeapon( self, wep, MyTable )
end

local FSOLID_TRIGGER = FSOLID_NOT_SOLID
local EF_ITEM_BLINK = EF_ITEM_BLINK
local MOVETYPE_NONE = MOVETYPE_NONE
local EF_BONEMERGE = EF_BONEMERGE
local FSOLID_NOT_SOLID = FSOLID_NOT_SOLID
function ENT:SetActiveWeapon( wep, MyTable )
	if !IsValid( wep ) || !wep:IsScripted() then return end
	MyTable = istable( MyTable ) && MyTable || CEntity_GetTable( self )
	local awep = MyTable.Weapon
	if IsValid( awep ) then awep:SetNoDraw( true ) end
	MyTable.Weapon = wep
	wep:SetNoDraw( false )
	wep:SetWeaponHoldType( wep:GetHoldType() )
	wep:SetVelocity( vector_origin )
	wep:RemoveSolidFlags( FSOLID_TRIGGER )
	wep:SetOwner( self )
	wep:RemoveEffects( EF_ITEM_BLINK )
	wep:PhysicsDestroy()
	wep:SetParent( self )
	wep:SetMoveType( MOVETYPE_NONE )
	wep:AddEffects( EF_BONEMERGE )
	wep:AddSolidFlags( FSOLID_NOT_SOLID )
	wep:SetLocalPos( vector_origin )
	wep:SetLocalAngles( angle_zero )
	wep:SetTransmitWithParent( true )
	MyTable.tWeapons[ wep ] = true
	return wep
end

local MOVETYPE_FLYGRAVITY = MOVETYPE_FLYGRAVITY
local SOLID_VPHYSICS = SOLID_VPHYSICS
local MOVETYPE_VPHYSICS = MOVETYPE_VPHYSICS
local SOLID_BBOX = SOLID_BBOX
local bit_bor = bit.bor
local FSOLID_TRIGGER = FSOLID_TRIGGER
local Vector = Vector
local ProtectedCall = ProtectedCall
function ENT:DropWeapon( wep, vVelocity, MyTable )
	MyTable = MyTable || CEntity_GetTable( self )
	local wep = wep == nil && MyTable.Weapon || wep
	if !IsValid( wep ) then return end
	if wep == MyTable.Weapon then MyTable.Weapon = nil end
	if vVelocity == nil then vVelocity = vVelocity || MyTable.EyeAngles( self, MyTable ):Forward() * 400 end
	wep:SetNoDraw( false )
	wep:SetParent()
	wep:CollisionRulesChanged()
	wep:SetOwner( NULL )
	wep:RemoveEffects( EF_BONEMERGE )
	wep:SetMoveType( MOVETYPE_FLYGRAVITY )
	local SF = wep:GetSolidFlags()
	if wep:PhysicsInit( SOLID_VPHYSICS ) then
		wep:SetMoveType( MOVETYPE_VPHYSICS )
		wep:PhysWake()
	else
		wep:SetSolid( SOLID_BBOX )
	end
	wep:SetSolidFlags( bit_bor( SF, FSOLID_TRIGGER ) )
	wep:RemoveSolidFlags( FSOLID_NOT_SOLID )
	wep:SetTransmitWithParent( false )
	ProtectedCall( function() wep:OwnerChanged() end )
	ProtectedCall( function() wep:OnDrop() end )
	wep:SetPos( MyTable.GetShootPos( self, MyTable ) )
	wep:SetAngles( MyTable.EyeAngles( self, MyTable ) )
	local phys = wep:GetPhysicsObject()
	if IsValid( phys ) then
		phys:AddVelocity( vVelocity )
		phys:AddAngleVelocity( Vector( 200, 200, 200 ) )
	else
		wep:SetVelocity( vVelocity )
	end
	wep:OnDrop()
	MyTable.tWeapons[ wep ] = nil
	hook_Run( "PlayerDroppedWeapon", self, wep )
	return wep
end

function ENT:TranslateWeaponActivity( act, MyTable )
	local wep = ( MyTable || CEntity_GetTable( self ) ).Weapon
	if !IsValid( wep ) then return act end
	ProtectedCall( function() act = wep:TranslateActivity( act ) end )
	return act
end

local ACT_MP_RELOAD_CROUCH = ACT_MP_RELOAD_CROUCH
local ACT_MP_RELOAD_STAND = ACT_MP_RELOAD_STAND
function ENT:DoReloadGesture( MyTable )
	MyTable = MyTable || CEntity_GetTable( self )
	local act = MyTable.TranslateActivity( self, MyTable.Crouching( self, MyTable ) && ACT_MP_RELOAD_CROUCH || ACT_MP_RELOAD_STAND, MyTable )
	local seq = self:SelectWeightedSequence( act )
	self:AddGesture( act )
	return self:SequenceDuration( seq )
end

local CurTime = CurTime
local timer_Simple = timer.Simple
ENT.flWeaponReloadTime = 0
function ENT:WeaponReload( MyTable )
	MyTable = MyTable || CEntity_GetTable( self )
	local wep = MyTable.Weapon
	if !IsValid( wep ) || CurTime() <= MyTable.flWeaponReloadTime then return end
	wep:SetClip1( 0 )
	local t = MyTable.DoReloadGesture( self, MyTable )
	MyTable.flWeaponReloadTime = CurTime() + t
	timer_Simple( t, function()
		if IsValid( wep ) && IsValid( self ) && MyTable.tWeapons && MyTable.tWeapons[ wep ] && MyTable.Weapon == wep then
			wep:SetClip1( wep:GetMaxClip1() )
		end
	end )
end
function ENT:WeaponPrimaryAttack( MyTable )
	MyTable = MyTable || CEntity_GetTable( self )
	local pWeapon = MyTable.Weapon
	if !IsValid( pWeapon ) then return end
	if CurTime() <= pWeapon:GetNextPrimaryFire() then return end
	local WeaponTable = CEntity_GetTable( pWeapon )
	WeaponTable.PrimaryAttack( pWeapon )
	// Nuh uh!
	//	self:RestartGesture( MyTable.TranslateActivity( self, MyTable.Crouching( self, MyTable ) && ACT_MP_ATTACK_CROUCH_PRIMARYFIRE || ACT_MP_ATTACK_STAND_PRIMARYFIRE, MyTable ) )
	// ^ Yes uh!
	self:RestartGesture( MyTable.TranslateActivity( self, MyTable.Crouching( self, MyTable ) && ACT_MP_ATTACK_CROUCH_PRIMARYFIRE || ACT_MP_ATTACK_STAND_PRIMARYFIRE, MyTable ) )
	return true
end

local math = math
local math_Rand = math.Rand
local unpack = unpack

ENT.flWeaponPrimaryVolleyTimeMin = 0
ENT.flWeaponPrimaryVolleyTimeMax = 3

ENT.flWeaponPrimaryVolleyBreakMin = 0
ENT.flWeaponPrimaryVolleyBreakMax = 1

ENT.flWeaponPrimaryVolleyNonAutomaticDelayMin = 0
ENT.flWeaponPrimaryVolleyNonAutomaticDelayMax = .4

ENT.flWeaponPrimaryVolleyNonAutomaticDelay = 0
ENT.flWeaponPrimaryVolleyTime = 0
ENT.flWeaponPrimaryVolleyTimeNext = 0

function ENT:WeaponPrimaryVolley( MyTable )
	MyTable = MyTable || CEntity_GetTable( self )

	if CurTime() > MyTable.flWeaponPrimaryVolleyTimeNext then
		local t = CurTime() + math_Rand( MyTable.flWeaponPrimaryVolleyTimeMin, MyTable.flWeaponPrimaryVolleyTimeMax )
		MyTable.flWeaponPrimaryVolleyTime = t
		MyTable.flWeaponPrimaryVolleyTimeNext = t + math_Rand(
			MyTable.flWeaponPrimaryVolleyBreakMin,
			MyTable.flWeaponPrimaryVolleyBreakMax )
	end

	if CurTime() <= MyTable.flWeaponPrimaryVolleyTime && CurTime() > MyTable.flWeaponPrimaryVolleyNonAutomaticDelay && MyTable.WeaponPrimaryAttack( self, MyTable ) then
		MyTable.m_pFiringIsAllowed.Weapon = true
	end
end

ENT.tWeaponPrimaryVolleyContainers = {}

// For custom weapons, e.g. the GRAD's Kord
function ENT:WeaponPrimaryVolleyContainer( sWeapon, bAutomatic, MyTable )
	MyTable = MyTable || CEntity_GetTable( self )

	local tWeaponPrimaryVolleyContainers = MyTable.tWeaponPrimaryVolleyContainers
	local tContainer = tWeaponPrimaryVolleyContainers[ sWeapon ]
	if !tContainer then
		tContainer = { flTime = 0, flNext = 0, flSemiDelay = 0 }
		tWeaponPrimaryVolleyContainers[ sWeapon ] = tContainer
	end

	if CurTime() > tContainer.flNext then
		local t = CurTime() + math_Rand( MyTable.flWeaponPrimaryVolleyTimeMin, MyTable.flWeaponPrimaryVolleyTimeMax )
		tContainer.flTime = t
		tContainer.flNext = t + math_Rand(
			MyTable.flWeaponPrimaryVolleyBreakMin,
			MyTable.flWeaponPrimaryVolleyBreakMax )
	end

	if CurTime() <= tContainer.flTime && CurTime() > tContainer.flSemiDelay then
		if !bAutomatic then
			tContainer.flSemiDelay = CurTime() +
				math_Rand(
					MyTable.flWeaponPrimaryVolleyNonAutomaticDelayMin,
					MyTable.flWeaponPrimaryVolleyNonAutomaticDelayMax )
		end

		return true
	end
end

function ENT:GetWeaponClipPrimary() local w = ( MyTable || CEntity_GetTable( self ) ).Weapon if IsValid( w ) then return w:Clip1() else return -1 end end
function ENT:GetWeaponClipSizePrimary() local w = ( MyTable || CEntity_GetTable( self ) ).Weapon if IsValid( w ) then return w:GetMaxClip1() else return -1 end end

local util_TraceLine = util.TraceLine
local util_DistanceToLine = util.DistanceToLine
local math_abs = math.abs
local math_max = math.max
local math_min = math.min
local math_AngleDifference = math.AngleDifference
local isentity = isentity
local rad = math.rad
local cos = math.cos

// TODO: This is old, and stupid.
function ENT:CanAttackHelper( VecOrEnt, MyTable, vOverride, bNoStitching )
	MyTable = MyTable || CEntity_GetTable( self )
	if MyTable.GetWeaponClipPrimary( self, MyTable ) <= 0 then return end
	local pTarget, vTarget
	if isentity( VecOrEnt ) then
		pTarget = VecOrEnt
		vTarget = vOverride || pTarget:GetPos() + pTarget:OBBCenter()
	else vTarget = VecOrEnt end
	local vShoot, vAim = MyTable.GetShootPos( self, MyTable ), MyTable.GetAimVector( self, MyTable )
	local pWeapon = MyTable.Weapon
	local flDot = IsValid( pWeapon ) && ( 1 - math_max( pWeapon.Primary_flSpreadX || .05, pWeapon.Primary_flSpreadY || .05 ) ) || .95
	local tAllies = MyTable:GetAlliesByClass()
	if tAllies then
		for pAlly in pairs( tAllies ) do
			if !IsValid( pAlly ) || self == pAlly then continue end
			local vPoint = pAlly:NearestPoint( vShoot )
			if ( vPoint - vShoot ):GetNormalized():Dot( vAim ) > flDot then return end
		end
	end
	local flTargetDot = ( vTarget - vShoot ):GetNormalized():Dot( vAim )
	if bNoStitching || !IsValid( pTarget ) then return flTargetDot > flDot end
	if flTargetDot > math_max( math_min( flDot, cos( rad( MyTable.flTurnRate ) ) ), ( IsValid( pWeapon ) && pWeapon.flRecoil ) && math_min( math.cos( pWeapon.flRecoil * 2.5 ) ) || 0 ) then return true end
end

function ENT:CanAttackCustom( VecOrEnt, pTrueEnemy, MyTable, vOverride, vAim, vShoot, flSpreadX, flSpreadY, flStitch )
	MyTable = MyTable || CEntity_GetTable( self )

	local pTarget, vTarget

	if isentity( VecOrEnt ) then
		pTarget = VecOrEnt
		vTarget = vOverride || pTarget:GetPos() + pTarget:OBBCenter()
	else vTarget = VecOrEnt end

	if IsValid( pTarget ) then
		if util.TraceLine( {
			start = vShoot,
			endpos = vTarget,
			filter = SimpleRelatedFilterTripleDouble( self, pTarget, pTrueEnemy ),
			mask = MASK_SHOT_HULL
		} ).Hit then return end
	else
		if util.TraceLine( {
			start = vShoot,
			endpos = vTarget,
			filter = SimpleRelatedFilter( self ),
			mask = MASK_SHOT_HULL
		} ).Hit then return end
	end

	local pWeapon = MyTable.Weapon

	local flDot = 1 - math_max( flSpreadX || .05, flSpreadY || .05 )

	local tAllies = MyTable:GetAlliesByClass()
	if tAllies then
		for pAlly in pairs( tAllies ) do
			if !IsValid( pAlly ) || self == pAlly then continue end
			local vPoint = pAlly:NearestPoint( vShoot )
			if ( vPoint - vShoot ):GetNormalized():Dot( vAim ) > flDot then return end
		end
	end

	local flTargetDot = ( vTarget - vShoot ):GetNormalized():Dot( vAim )

	if flTargetDot > math_max( math_min( flDot, cos( rad( flStitch || 10 ) ) ) ) then return true end
end

function ENT:CanAttackCustomSpacePart( VecOrEnt, pTrueEnemy, MyTable, vOverride, vAim, vShoot, flSpreadX, flSpreadY, flStitch )
	MyTable = MyTable || CEntity_GetTable( self )

	local pTarget, vTarget

	if isentity( VecOrEnt ) then
		pTarget = VecOrEnt
		vTarget = vOverride || pTarget:GetPos() + pTarget:OBBCenter()
	else vTarget = VecOrEnt end

	if IsValid( pTarget ) then
		if util.TraceLine( {
			start = vShoot,
			endpos = vTarget,
			filter = SimpleRelatedFilterTripleDouble( self, pTarget, pTrueEnemy ),
			mask = MASK_SHOT_HULL
		} ).Hit then return end
	else
		if util.TraceLine( {
			start = vShoot,
			endpos = vTarget,
			filter = SimpleRelatedFilter( self ),
			mask = MASK_SHOT_HULL
		} ).Hit then return end
	end

	local pWeapon = MyTable.Weapon

	local flDot = 1 - math_max( flSpreadX || .05, flSpreadY || .05 )

	local tAllies = MyTable:GetAlliesByClass()
	if tAllies then
		for pAlly in pairs( tAllies ) do
			if !IsValid( pAlly ) || self == pAlly then continue end
			local vPoint = pAlly:NearestPoint( vShoot )
			if ( vPoint - vShoot ):GetNormalized():Dot( vAim ) > flDot then
				if util.TraceLine( {
					start = vShoot,
					endpos = vPoint,
					filter = SimpleRelatedFilterDouble( self, pAlly ),
					mask = MASK_SHOT_HULL
				} ).Hit then continue end
				return
			end
		end
	end

	return true
end

function ENT:CanAttackCustomAimPart( VecOrEnt, pTrueEnemy, MyTable, vOverride, vAim, vShoot, flSpreadX, flSpreadY, flStitch )
	MyTable = MyTable || CEntity_GetTable( self )

	local pTarget, vTarget

	if isentity( VecOrEnt ) then
		pTarget = VecOrEnt
		vTarget = vOverride || pTarget:GetPos() + pTarget:OBBCenter()
	else vTarget = VecOrEnt end

	local pWeapon = MyTable.Weapon

	local flDot = 1 - math_max( flSpreadX || .05, flSpreadY || .05 )

	local flTargetDot = ( vTarget - vShoot ):GetNormalized():Dot( vAim )

	if flTargetDot > math_max( math_min( flDot, cos( rad( flStitch || 10 ) ) ) ) then return true end
end

// TODO: Make both of these actually work
function ENT:GetLeadTarget( pEntity, pTrueEnemy, MyTable )
	return pEntity:GetPos() + pEntity:OBBCenter()
end

function ENT:CanAttackCustomLeadTarget( pEntity, pTrueEnemy, MyTable, vAim, vShoot, flSpreadX, flSpreadY, flSpeed, flStitch )
	local vTarget = MyTable.GetLeadTarget( self, pEntity, pTrueEnemy, MyTable )

	return MyTable.CanAttackCustom( self, pEntity, pTrueEnemy, MyTable, vTarget, vAim, vShoot, flSpreadX, flSpreadY, flSpeed, flStitch )
end

function ENT:GatherShootingBounds()
	local pWeapon = CEntity_GetTable( self ).Weapon
	if IsValid( pWeapon ) then
		local f = TRACER_SIZE[ CEntity_GetTable( pWeapon ).Primary_sTracer || "Bullet" ] || TRACER_SIZE.Bullet
		return Vector( -f, -f, -f ), Vector( f, f, f )
	else
		local f = TRACER_SIZE.Bullet
		return Vector( -f, -f, -f ), Vector( f, f, f )
	end
end
