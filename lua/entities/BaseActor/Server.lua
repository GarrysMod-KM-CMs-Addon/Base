include "Aim.lua"
include "Disposition.lua"
include "Vehicles.lua"
include "Weapons.lua"
include "Senses.lua"
include "Schedule.lua"
include "Path.lua"
include "Suppression.lua"
include "CombatState.lua"
include "Script.lua"
include "Search.lua"
include "Interaction.lua"
include "Animation.lua"
include "Mind.lua"
include "Pursuit.lua"
include "Sentence.lua"
include "Skill.lua"
include "Defense.lua"

function ENT:RangeAttack()
	if self.bHoldFire then return end

	self:WeaponPrimaryVolley()

	self.flWeaponPrimaryVolleyTimeMin = 0
	self.flWeaponPrimaryVolleyTimeMax = 3

	self.flWeaponPrimaryVolleyBreakMin = 0
	self.flWeaponPrimaryVolleyBreakMax = 1

	self.flWeaponPrimaryVolleyNonAutomaticDelayMin = 0
	self.flWeaponPrimaryVolleyNonAutomaticDelayMax = .4

	return true
end

ENT.pActiveBodyTemplates = {}
ENT.pActiveWeaponTemplates = {}

local min = math.min
local exp = math.exp

local function FRILerpRate( flRate, flFrameTime ) return min( 1, 1 - exp( -flRate * flFrameTime ) ) end

ENT.GAME_flThrowForce = 1024

function ENT:ModifyMoveAimVector() end

local CEntity = FindMetaTable "Entity"

local CEntity_GetTable = CEntity.GetTable

local coroutine_create = coroutine.create
local coroutine_status = coroutine.status
local coroutine_resume = coroutine.resume

ENT.flLastCall = 0
function ENT:RapidFireCode( MyTable )
	if MyTable.m_bFiringIsAllowed then
		MyTable.WeaponPrimaryAttack( self, MyTable )

		local pWeapon = MyTable.Weapon
		if IsValid( pWeapon ) then
			local pPrimary = pWeapon.Primary
			if pPrimary && !pPrimary.Automatic then
				MyTable.flWeaponPrimaryVolleyNonAutomaticDelay = CurTime() +
					math.Rand(
						MyTable.flWeaponPrimaryVolleyNonAutomaticDelayMin,
						MyTable.flWeaponPrimaryVolleyNonAutomaticDelayMax )
			end
		end
	end
end

function ENT:BehaveStart()
	local MyTable = CEntity_GetTable( self )

	MyTable.RunBehaviour( self, MyTable )

	local sTimer = EntityUniqueIdentifier( self )
	timer.Create( sTimer, 0, 0, function()
		if !IsValid( self ) then timer.Remove( sTimer ) return end
	
		MyTable.RapidFireCode( self, MyTable )
	end )
end

function ENT:BehaveUpdate()
	local MyTable = CEntity_GetTable( self )

	MyTable.RapidFireCode( self, MyTable )

	local coBehaveThread = MyTable.m_coBehaveThread

	if !coBehaveThread then return end

	if coroutine_status( coBehaveThread ) == "dead" then
		MyTable.m_coBehaveThread = nil
		MyTable.RunBehaviour( self, MyTable )
		ErrorNoHalt( self, "MY COROUTINE DIED!\n" )
		return
	end

	local bOk, sMessage = coroutine_resume( coBehaveThread, MyTable )
	if bOk == false then
		MyTable.m_coBehaveThread = nil
		ErrorNoHalt( self, "Error: ", sMessage, "\n" )
		MyTable.RunBehaviour( self, MyTable )
	end
end

function ENT:GAME_Think( MyTable ) MyTable.RapidFireCode( self, MyTable ) end

ENT.vHullMins = HULL_HUMAN_MINS
ENT.vHullMaxs = HULL_HUMAN_MAXS

ENT.vHullDuckMins = HULL_HUMAN_DUCK_MINS
ENT.vHullDuckMaxs = HULL_HUMAN_DUCK_MAXS

ENT.vViewOffset = Vector( 0, 0, 60 )
ENT.vViewOffsetDucked = Vector( 0, 0, 38 )
function ENT:GetViewOffset( MyTable ) return ( MyTable || CEntity_GetTable( self ) ).vViewOffset end
function ENT:GetViewOffsetDucked( MyTable ) return ( MyTable || CEntity_GetTable( self ) ).vViewOffsetDucked end

ENT.GAME_flReach = 64

ENT.flHungerDepletion = -1
ENT.flHunger = -1
ENT.flHungerLimit = -1

ENT.flThirstDepletion = -1
ENT.flThirst = -1
ENT.flThirstLimit = -1

ENT.flBoldness = -1

local math = math
local math_max = math.max
local math_ceil = math.ceil

local ents_Create = ents.Create
local CEntity_SetOwner = CEntity.SetOwner

function ENT:CreateProjectile( sClass )
	local pProjectile = ents_Create( sClass )
	if !IsValid( pProjectile ) then return end
	CEntity_GetTable( pProjectile ).iClass = self:Classify()
	CEntity_SetOwner( pProjectile, self )
	return pProjectile
end

function ENT:CreateActor( sClass )
	local pActor = ents_Create( sClass )
	if !IsValid( pActor ) then return end
	CEntity_GetTable( pActor ).iClass = self:Classify()
	// TODO: Copy our enemies to them
	return pActor
end

function ENT:Stand() self.loco:SetDesiredSpeed( 0 ) self.loco:Approach( self:GetPos(), 1 ) end

function ENT:OnKilled( dmg )
	if self.bDead then return true end
	self.bDead = true
	for wep in pairs( self.tWeapons ) do self:DropWeapon( wep ) end
	local pAttacker = dmg:GetAttacker()
	if IsValid( pAttacker ) then
		local fAddFrags = pAttacker.AddFrags
		if fAddFrags then fAddFrags( pAttacker, math_max( 1, math_ceil( self:GetMaxHealth() / 100 ) ) ) end
	end
	timer.Simple( .1, function()
		for pActor in pairs( __ACTOR_LIST__ ) do
			if !pActor:CanSee( self ) then continue end
			local pSchedule = pActor.Schedule
			if !pSchedule || pSchedule.m_sName != "StartleNoise" then continue end
			local sSound = pSchedule.tData.SoundName
			pActor.tSoundHarmless[ sSound ] = nil
			pActor.tSoundHarmful[ sSound ] = ( pActor.tSoundHarmful[ sSound ] || 0 ) + 1
		end
	end )
	hook.Run( "OnNPCKilled", self, dmg:GetAttacker(), dmg:GetInflictor() )
end

function ENT:ClearThreatToClass( MyTable )
	MyTable = MyTable || CEntity_GetTable( self )
	local t = MyTable.tThreatToClass
	if !t then return end
	local n = {}
	for ent in pairs( MyTable.tEnemies ) do
		if ent.__ACTOR_BULLSEYE__ then
			local _, p = self:SetupEnemy( ent )
			ent = p
		end
		local f = ent.Classify
		if !f then continue end
		n[ f( ent ) ] = true
	end
	MyTable.tThreatToClass = n
end

function ENT:MoveAlongPath() end
function ENT:MoveAlongPathToCover( pPath, tFilter, flTolerance ) self:MoveAlongPath( pPath, math.abs( pPath:GetLength() - pPath:GetCursorPosition() ) <= ( flTolerance || self.flPathTolerance ) && self.flWalkSpeed || self.flTopSpeed, 1, tFilter ) end

ENT.bHoldFire = true

local HITGROUP_GENERIC = HITGROUP_GENERIC
ENT.ELastHitGroup = HITGROUP_GENERIC
function ENT:LastHitGroup() return self.ELastHitGroup end
function ENT:SetLastHitGroup( i ) self.ELastHitGroup = i || HITGROUP_GENERIC end

ENT.bBoneCrunchSounds = true

function ENT:OnCreateRagdoll( pRagdoll )
	pRagdoll.bBoneCrunchSounds = self.bBoneCrunchSounds
end

local math_Rand = math.Rand
local util_Decal = util.Decal
function ENT:BloodSplatter( dDamage )
	if ( self.GAME_ERagdollBloodColor || self:GetBloodColor() ) != BLOOD_COLOR_RED then return end

	local bFallDamage = dDamage:IsDamageType( DMG_CRUSH )

	if bFallDamage && self.bBoneCrunchSounds then
		if dDamage:GetDamage() > 30 then
			if dDamage:GetDamage() > 50 then
				self:EmitSound "BoneFleshyBreakQ"
				self:EmitSound "BoneFleshyCrackQ"
			else self:EmitSound "BoneFleshyBreak" end
		elseif dDamage:GetDamage() > 5 then
			if dDamage:GetDamageForce():Length() > 800 then
				self:EmitSound "BoneFleshyCrackQ"
				self:EmitSound "BoneFleshyCrackQ"
			else self:EmitSound "BoneFleshyCrack" end
		end
	end

	local flBlood = self:GetNW2Float( "GAME_flBlood", 1 )
	// Do not do this. IRL bodies are messy and can almost never be fully drained.
	//	if flBlood <= 0 then return end

	local MyTable = CEntity_GetTable( self )

	local vForce = dDamage:GetDamageForce()
	local vDamage = dDamage:GetDamagePosition()
	local vNearest = self:NearestPoint( vDamage )

	if vForce == vector_origin then
		if vDamage != vector_origin then
			vForce = ( vNearest - vDamage ):GetNormalized()
		end
	end

	if vDamage != vector_origin then
		local pEffectData = EffectData()
		pEffectData:SetOrigin( vNearest )
		pEffectData:SetNormal( -vForce )
		pEffectData:SetFlags( 3 )
		pEffectData:SetColor( 0 )
		pEffectData:SetScale( 4 )
		util.Effect( "BloodSpray", pEffectData )

		local pEffectData = EffectData()
		pEffectData:SetOrigin( vNearest )
		pEffectData:SetNormal( -vForce )
		util.Effect( "BloodImpact", pEffectData )
	end

	local flHolyShitMultiplier, flMaxHealth, flSpread

	if bFallDamage then
		flSpread = .75
		flHolyShitMultiplier = 2 + flBlood
		flMaxHealth = ( self.GAME_flOldMaxHealth || self:GetMaxHealth() ) * .5
	else
		flSpread = .5
		flHolyShitMultiplier = .5 + flBlood * .5
		flMaxHealth = self.GAME_flOldMaxHealth || self:GetMaxHealth()
	end

	local flForce = math.Clamp( dDamage:GetDamage() / flMaxHealth, 1, 4 ) * 16
	vForce:Normalize()
	local vPosition = dDamage:GetDamagePosition()
	local aAim = vForce:Angle()

	local f = math.Clamp( dDamage:GetDamage() / flMaxHealth, 1, 4 ) * math_Rand( 1, 2 ) * flHolyShitMultiplier
	if f < 1 then
		if math_Rand( 0, 1 / f ) <= 1 then
			util_Decal( "Blood", vPosition, vPosition + ( aAim:Forward() + ( math_Rand( -.5, .5 ) + math_Rand( -.5, .5 ) ) * flSpread * aAim:Right() + ( math_Rand( -.5, .5 ) + math_Rand( -.5, .5 ) ) * .2 * aAim:Up() ):GetNormalized() * flForce * math_Rand( .5, 1 ), self )
		end
	else
		for i = 0, f do
			util_Decal( "Blood", vPosition, vPosition + ( aAim:Forward() + ( math_Rand( -.5, .5 ) + math_Rand( -.5, .5 ) ) * flSpread * aAim:Right() + ( math_Rand( -.5, .5 ) + math_Rand( -.5, .5 ) ) * .2 * aAim:Up() ):GetNormalized() * flForce * math_Rand( .5, 1 ), self )
		end
	end

	//	flForce = flForce * .5
	//	local f = math.Clamp( dDamage:GetDamage() / flMaxHealth, 0, 4 ) * math_Rand( 1, 2 ) * flHolyShitMultiplier
	if f < 1 then
		if math_Rand( 0, 1 / f ) <= 1 then
			util_Decal( "Blood", vPosition, vPosition - ( aAim:Forward() + ( math_Rand( -.5, .5 ) + math_Rand( -.5, .5 ) ) * flSpread * aAim:Right() + ( math_Rand( -.5, .5 ) + math_Rand( -.5, .5 ) ) * .2 * aAim:Up() ):GetNormalized() * flForce * math_Rand( .5, 1 ), self )
		end
	else
		for i = 0, f do
			util_Decal( "Blood", vPosition, vPosition - ( aAim:Forward() + ( math_Rand( -.5, .5 ) + math_Rand( -.5, .5 ) ) * flSpread * aAim:Right() + ( math_Rand( -.5, .5 ) + math_Rand( -.5, .5 ) ) * .2 * aAim:Up() ):GetNormalized() * flForce * math_Rand( .5, 1 ), self )
		end
	end
end

local math_max = math.max

function ENT:OnTakeDamage( dDamage )
	local MyTable = CEntity_GetTable( self )

	// To prevent crazy physics
	local v = dDamage:GetDamageForce()
	local l = v:Length()
	v:Normalize()

	local pPhys = self:GetPhysicsObject()
	if IsValid( pPhys ) then v:Mul( min( l, 4096 * pPhys:GetMass() ) ) end

	dDamage:SetDamageForce( v )

	hook.Run( "ScalePlayerDamage", self, MyTable.ELastHitGroup, dDamage )
	self:SetNW2Float( "GAME_flBleeding", self:GetNW2Float( "GAME_flBleeding", 0 ) +
	dDamage:GetDamage() / ( math_max( self:Health(), self:GetMaxHealth() ) * 112 ) )

	local pPhys = self:GetPhysicsObject()
	if IsValid( pPhys ) then AddVelocity( self, dDamage:GetDamageForce() / pPhys:GetMass() ) end

	MyTable.ELastHitGroup = HITGROUP_GENERIC
	MyTable.BloodSplatter( self, dDamage )
	MyTable.bHoldFire = nil

	self:SetNW2Float( "GAME_flBleeding", math.min( self.GAME_flMaxBleedingPerHit || MAX_BLEEDING_PER_HIT, self:GetNW2Float( "GAME_flBleeding", 0 ) + dDamage:GetDamage() / ( self:GetMaxHealth() * 112 ) ) )
end

ENT.flHearingStrength = 1

ENT.EDumbNPCState = NPC_STATE_NONE
function ENT:GetNPCState() return self.EDumbNPCState end
function ENT:SetNPCState( i ) self.EDumbNPCState = i end

function ENT:GetShootPos()
	local v = self:GetPos()
	v:Add( self:GetUp() * self:OBBMaxs()[ 3 ] * .77777777777778 )
	return v
end
function ENT:EyePos() return self:GetShootPos() end

function ENT:GetHull() return self.vHullMins, self.vHullMaxs end
function ENT:GetHullDuck() return self.vHullDuckMins, self.vHullDuckMaxs end

function ENT:TranslateActivity( n ) return n end

__ACTOR_LIST__ = __ACTOR_LIST__ || {}
local __ACTOR_LIST__ = __ACTOR_LIST__

local SafeRemoveEntity = SafeRemoveEntity

function ENT:KilledRemoveFromAllyList( MyTable )
	MyTable = MyTable || CEntity_GetTable( self )

	__ACTOR_LIST__[ self ] = nil
	for _, pData in pairs( MyTable.tBullseyes ) do SafeRemoveEntity( pData[ 1 ] ) end

	local iClass = MyTable.GetNPCClass( self )
	if iClass != CLASS_NONE then
		local t = MyTable.GetActorTableByClass()[ iClass ]
		if t then t[ self ] = nil end
	end
end

function ENT:OnRemove()
	local MyTable = CEntity_GetTable( self )
	MyTable.KilledRemoveFromAllyList( self, MyTable )
end

local CEntity_GetAngles = CEntity.GetAngles
local CEntity_SetAngles = CEntity.SetAngles

function ENT:Tick( MyTable, aAngles )
	if MyTable.bPhysics then return end

	aAngles = aAngles || CEntity_GetAngles( self )
	if aAngles[ 1 ] != 0 || aAngles[ 3 ] != 0 then 
		aAngles[ 1 ] = 0
		aAngles[ 3 ] = 0
		CEntity_SetAngles( self, aAngles )
	end
end

local CEntity_GetPhysicsObject = CEntity.GetPhysicsObject
local CEntity_GetParent = CEntity.GetParent
local CEntity_PhysicsDestroy = CEntity.PhysicsDestroy
local CEntity_WaterLevel = CEntity.WaterLevel
local CEntity_GetPos = CEntity.GetPos

local IsValid = IsValid

function ENT:DoPhysicsStuff( phys, MyTable ) end

local sv_gravity = GetConVar "sv_gravity"

// Overwhelming size overwhelms air resistance.
// To slow an object down, air resistance has to create enough upward force to match the object's weight.
// For example, read the Gekko's.
ENT.flGravityMultiplierInAir = 1

function ENT:GetMyGravity() return sv_gravity:GetFloat() * self.flGravityMultiplierInAir end

function ENT:ResetGravity( pLocomotion ) ( pLocomotion || self.loco ):SetGravity( self.bPhysics && 0 || self:GetMyGravity() ) end

// Does the physics object take the lead, or the locomotion?
// Do note that if the physics object takes the lead, the
// locomotion will not work, but if the locomotion takes
// the lead, the physics will still somewhat work.
ENT.bPhysics = false
function ENT:Think()
	local MyTable = CEntity_GetTable( self )

	MyTable.RapidFireCode( self, MyTable )

	local pPhys, aAngles = CEntity_GetPhysicsObject( self )

	if IsValid( pPhys ) then
		MyTable.DoPhysicsStuff( self, pPhys, MyTable )
	
		if MyTable.bPhysics then
			MyTable.loco:SetGravity( 0 )
			pPhys:Wake()
			local loco = MyTable.loco
			loco:SetStepHeight( 0 )
			loco:SetJumpHeight( 0 )
		else
			if IsValid( CEntity_GetParent( self ) ) then
				CEntity_PhysicsDestroy( self )
			else
				aAngles = CEntity_GetAngles( self )
				if CEntity_WaterLevel( self ) == 0 then
					pPhys:SetPos( CEntity_GetPos( self ) )
					pPhys:SetAngles( aAngles )
				else
					pPhys:UpdateShadow( CEntity_GetPos( self ), aAngles, 0 )
				end
			end
		end
	end

	if IsValid( MyTable.GAME_pVehicle ) then
		self:SetActiveWeapon( NULL )
		if self:GetCollisionGroup() != COLLISION_GROUP_WORLD then self:SetCollisionGroup( COLLISION_GROUP_WORLD ) end
	elseif self:GetCollisionGroup() != COLLISION_GROUP_NPC then self:SetCollisionGroup( COLLISION_GROUP_NPC ) end
	
	MyTable.Tick( self, MyTable, aAngles )
end

local FL_OBJECT = FL_OBJECT
function ENT:Initialize()
	self:AddFlags( FL_OBJECT )

	__ACTOR_LIST__[ self ] = true

	self:SetNPCClass( self:GetNPCClass() ) // Required for ally searches to work

	self.m_vLastPos = self:GetPos()

	self:AddCallback( "PhysicsCollide", function( self, pData )
		local pEntity = pData.HitEntity

		if !IsValid( pEntity ) then return end

		local pPhysics = pData.HitObject
		if !pEntity:IsPlayerHolding() then
			local flDamage = math.floor( ( pData.TheirOldVelocity:Length() * pData.HitObject:GetMass() ) * .001 )
			if flDamage > 10 then
				local pDamage = DamageInfo()

				if pEntity:IsVehicle() && IsValid( pEntity:GetDriver() ) then
					pDamage:SetAttacker( pEntity:GetDriver() )
				elseif IsValid( pEntity:GetPhysicsAttacker() ) then
					pDamage:SetAttacker( pEntity:GetPhysicsAttacker() )
				else pDamage:SetAttacker( pEntity ) end

				pDamage:SetInflictor( pEntity )
				pDamage:SetDamage( flDamage )

				if pEntity:IsVehicle() then pDamage:SetDamageType( DMG_VEHICLE )
				else pDamage:SetDamageType( DMG_CRUSH ) end

				pDamage:SetDamageForce( pPhysics:GetVelocity() )

				self:TakeDamageInfo( pDamage )
			end
		end
	end )
end

function ENT:HandleKeyValue( Key, Value ) end

function ENT:GAME_OnRangeAttacked( _, _, _, flDamage )
	local MyTable = CEntity_GetTable( self )
	MyTable.GAME_flSuppression = MyTable.GAME_flSuppression + flDamage
	MyTable.flSuppressionRecoverTime = CurTime() + 3
	MyTable.flCombatStateSuppressionRecoverTime = CurTime() + 6
	MyTable.flCombatStateSuppression = MyTable.flCombatStateSuppression + flDamage
end

local ProtectedCall = ProtectedCall
local ai_disabled, developer = GetConVar "ai_disabled", GetConVar "developer"
local coroutine_yield = coroutine.yield
local math_Approach = math.Approach
local math_Clamp = math.Clamp
local math_abs = math.abs
local math_AngleDifference = math.AngleDifference
local FrameTime = FrameTime
local CEntity_Health = CEntity.Health
local CEntity_GetPoseParameter = CEntity.GetPoseParameter
local CEntity_SetPoseParameter = CEntity.SetPoseParameter
local CEntity_GetRight = CEntity.GetRight
local Angle = Angle
local math_exp = math.exp
local math_abs = math.abs

ENT.m_sPitchPoseParameter = "aim_pitch"
ENT.m_sYawPoseParameter = "aim_yaw"

ENT.flYawVelocity = 0
ENT.vAimVelocity = Vector()

ENT.flAimStiffness = 64
ENT.flAimDamping = 8

ENT.flBodyStiffness = 14
ENT.flBodyDamping = 8

ENT.m_flLastHandleTurningCall = 0

// Will smoothly slow down respective axes if vaAimTargetBody/vaAimTargetPose are unset.
// This is handy when playing sequences with root motion and wanting to move the head only.
function ENT:HandleTurning( MyTable )
	local flFrameTime = CurTime() - MyTable.m_flLastHandleTurningCall

	MyTable.m_flLastHandleTurningCall = CurTime()

	local Angles = CEntity_GetAngles( self )
	local aAim = Angle( Angles )
	local v = MyTable.vaAimTargetPose
	local aDesAim

	if v then
		if isangle( v ) then aDesAim = v
		else aDesAim = ( v - MyTable.GetShootPos( self, MyTable ) ):Angle() end
	else aDesAim = Angles end

	local vAimVelocity = MyTable.vAimVelocity

	local sPitch = MyTable.m_sPitchPoseParameter
	local sYaw = MyTable.m_sYawPoseParameter

	local flPitch = CEntity_GetPoseParameter( self, sPitch )
	local flYaw = CEntity_GetPoseParameter( self, sYaw )

	local flAimStiffnessThisTick = MyTable.flOverrideAimStiffnessThisTick || MyTable.flAimStiffness
	MyTable.flOverrideAimStiffnessThisTick = nil

	local flAimDampingThisTick = MyTable.flOverrideAimDampingThisTick || MyTable.flAimDamping
	MyTable.flOverrideAimDampingThisTick = nil

	vAimVelocity:Add( Vector(
		math_AngleDifference( aDesAim[ 1 ], Angles[ 1 ] + flPitch ),
		math_AngleDifference( aDesAim[ 2 ], Angles[ 2 ] + flYaw )
	) * flAimStiffnessThisTick * flFrameTime )
	vAimVelocity:Mul( math_exp( -flAimDampingThisTick * flFrameTime ) )

	MyTable.vAimVelocity = vAimVelocity

	flPitch = flPitch + ( vAimVelocity[ 1 ] * flFrameTime )
	CEntity_SetPoseParameter( self, sPitch, flPitch )
	aAim[ 1 ] = aAim[ 1 ] + flPitch

	flYaw = flYaw + ( vAimVelocity[ 2 ] * flFrameTime )
	CEntity_SetPoseParameter( self, sYaw, flYaw )
	aAim[ 2 ] = aAim[ 2 ] + flYaw

	MyTable.aAim = aAim
	MyTable.vAim = aAim:Forward()

	if MyTable.bCantTurnBody then return flFrameTime end

	local v = MyTable.vaAimTargetBody || CEntity_GetAngles( self )
	if isangle( v ) then v = v:Forward() else v = ( v - self:GetShootPos() ):GetNormalized() end

	local flYawVelocity = MyTable.flYawVelocity

	local flBodyStiffnessThisTick = MyTable.flOverrideBodyStiffnessThisTick || MyTable.flBodyStiffness
	MyTable.flOverrideBodyStiffnessThisTick = nil

	local flBodyDampingThisTick = MyTable.flOverrideBodyDampingThisTick || MyTable.flBodyDamping
	MyTable.flOverrideBodyDampingThisTick = nil

	flYawVelocity = ( flYawVelocity + math_AngleDifference( v:Angle()[ 2 ], Angles[ 2 ] ) * flBodyStiffnessThisTick * flFrameTime ) * math_exp( -flBodyDampingThisTick * flFrameTime )

	MyTable.flYawVelocity = flYawVelocity

	local pLocomotion = MyTable.loco
	pLocomotion:SetMaxYawRate( math_abs( MyTable.flYawVelocity ) )

	v = CEntity_GetPos( self ) + Angle( 0, Angles[ 2 ] + math.Clamp( MyTable.flYawVelocity * flFrameTime, -90, 90 ), 0 ):Forward() * 128

	pLocomotion.FaceTowards( pLocomotion, v )

	// Prevent ANYTHING (yes, anything, including path follows) else from telling us where to face like a nosy lil bitch lol
	pLocomotion:SetMaxYawRate( 0 )

	return flFrameTime
end

ENT.flSuppressionRecoverTime = 0
ENT.flCombatStateSuppressionRecoverTime = 0

local Lerp = Lerp

local CVector = FindMetaTable "Vector"
local CVector_Sub = CVector.Sub
local CVector_Div = CVector.Div

function ENT:__GetVelocity__() return Vector( CEntity_GetTable( self ).m_vManualVelocity ) end

function ENT:DoSpecials( MyTable ) end

ENT.m_flFrameTime = 0
function ENT:RunBehaviour( MyTable )
	MyTable.m_coBehaveThread = coroutine_create( function( MyTable, flInterval )
		while true do
			local flNow = CurTime()
			local flLast = MyTable.m_flLastRunBehaviourCall || flNow

			MyTable.m_flPreviousRunBehaviourCall = flLast

			local flFrameTime = min( flNow - flLast, .1 )

			MyTable.ResetGravity( self )

			local vMyPos = CEntity_GetPos( self )
			local vVelocity = Vector( vMyPos )
			local vLast = MyTable.m_vLastPos
			if vLast then
				CVector_Sub( vVelocity, vLast )
				CVector_Div( vVelocity, flFrameTime )
			end
			MyTable.m_vLastPos = vMyPos
			MyTable.m_vManualVelocity = vVelocity

			local f = MyTable.fCallMeInRunBehaviour
			if f && f( self, MyTable ) then MyTable.fCallMeInRunBehaviour = nil MyTable.sCallMeInRunBehaviour = nil end

			MyTable.m_flLastRunBehaviourCall = flNow
			MyTable.m_flFrameTime = flFrameTime

			MyTable.DoSpecials( self, MyTable )

			local pController = MyTable.GAME_pController
			if IsValid( pController ) then
				local fCallMeInRunBehaviour = MyTable.fCallMeInRunBehaviour
				if fCallMeInRunBehaviour && fCallMeInRunBehaviour( self, MyTable ) then MyTable.fCallMeInRunBehaviour = nil MyTable.sCallMeInRunBehaviour = nil end

				MyTable.CalcCombatState( self, MyTable )

				if CurTime() > MyTable.flSuppressionRecoverTime then
					MyTable.GAME_flSuppression = Lerp( FRILerpRate( 2, flFrameTime ), MyTable.GAME_flSuppression, 0 )
				end

				if CurTime() > MyTable.flCombatStateSuppressionRecoverTime then
					MyTable.flCombatStateSuppression = Lerp( FRILerpRate( .1, flFrameTime ), MyTable.flCombatStateSuppression, 0 )
				end

				MyTable.HandleTurning( self, MyTable )

				MyTable.HandleControl( self, MyTable, pController )

				MyTable.AnimationSystemTick( self, MyTable )

				coroutine_yield()
				continue
			end

			if ai_disabled:GetInt() == 1 then coroutine_yield() continue end

			MyTable.CalcCombatState( self, MyTable )

			if CurTime() > MyTable.flSuppressionRecoverTime then
				MyTable.GAME_flSuppression = Lerp( FRILerpRate( 2, flFrameTime ), MyTable.GAME_flSuppression, 0 )
			end

			if CurTime() > MyTable.flCombatStateSuppressionRecoverTime then
				MyTable.flCombatStateSuppression = Lerp( FRILerpRate( .1, flFrameTime ), MyTable.flCombatStateSuppression, 0 )
			end

			MyTable.HandleSentences( self, MyTable )
			MyTable.HandleTurning( self, MyTable )
			MyTable.Look( self, MyTable, true )
			MyTable.Behaviour( self, MyTable )

			coroutine_yield()
		end
	end )
end

function ENT:Crouching() return self:GetCrouchTarget() <= .5 end
function ENT:SetCrouchTarget( flTarget ) end
function ENT:GetCrouchTarget() return 1 end

ENT.GAME_bPassesAsNPC = true

if !CEntity._PreActorIsNPC then
	CEntity._PreActorIsNPC = CEntity.IsNPC

	CEntity.IsNPC = function( pEntity ) return pEntity.GAME_bPassesAsNPC || pEntity:_PreActorIsNPC() end
end
