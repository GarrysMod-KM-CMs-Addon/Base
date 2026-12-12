local CEntity = FindMetaTable "Entity"
local CEntity_GetTable = CEntity.GetTable
local CEntity_GetPos = CEntity.GetPos
local CEntity_GetAngles = CEntity.GetAngles

// ENT.Enemy = NULL
function ENT:SetEnemy( e ) local MyTable = CEntity_GetTable( self ) MyTable.UpdateEnemyMemory( e, CEntity_GetPos( e ), CEntity_GetAngles( e ), MyTable ) end
function ENT:GetEnemy() return CEntity_GetTable( self ).Enemy end

local IsValid = IsValid

function ENT:SetupEnemy( pBullseye )
	local pEnemy = pBullseye
	if pEnemy.__ACTOR_BULLSEYE__ then
		while pEnemy.__ACTOR_BULLSEYE__ && IsValid( pEnemy.Enemy ) do
			pEnemy = pEnemy.Enemy
		end
	end

	return pBullseye, pEnemy
end

local util_TraceLine = util.TraceLine

local math = math
local math_abs = math.abs
local math_AngleDifference = math.AngleDifference

local insert = table.insert

local MASK_VISIBLE_AND_NPCS = MASK_VISIBLE_AND_NPCS

local isentity = isentity

local CEntity_OBBCenter = CEntity.OBBCenter
local CEntity_WaterLevel = CEntity.WaterLevel
local CEntity_GetOwner = CEntity.GetOwner
local CEntity_GetAngles = CEntity.GetAngles

ENT.flLastEnemy = 0

ENT.bCantSeeUnderWater = true
ENT.bVisNot360 = true

// Must be half of the actual value, since it's calculated as an absolute difference
ENT.flVisionYaw = 60
ENT.flVisionPitch = 30

function ENT:CanSee( vec, MyTable )
	MyTable = MyTable || CEntity_GetTable( self )
	local veh, ent
	if isentity( vec ) then
		if !IsValid( vec ) then return end
		local TheirTable = CEntity_GetTable( vec )
		veh = TheirTable.GAME_pVehicle
		if MyTable.bCantSeeUnderWater && CEntity_WaterLevel( vec ) == 3 then return end
		ent = vec
		vec = CEntity_GetPos( vec ) + CEntity_OBBCenter( vec )
	end
	local t = { self }
	if IsValid( ent ) then insert( t, ent ) end
	if IsValid( veh ) then insert( t, veh ) end
	veh = self.GAME_pVehicle
	if IsValid( veh ) then insert( t, veh ) end
	if MyTable.bVisNot360 then
		local des, aim = ( vec - MyTable.GetShootPos( self ) ):Angle(), MyTable.aAim || CEntity_GetAngles( self )
		if math_abs( math_AngleDifference( des.y, aim.y ) ) > MyTable.flVisionYaw then return end
		if !IsValid( veh ) && math_abs( math_AngleDifference( des.p, aim.p ) ) > MyTable.flVisionPitch then return end
	end
	return !util_TraceLine( {
		start = MyTable.GetShootPos( self ),
		endpos = vec,
		mask = MASK_VISIBLE_AND_NPCS,
		filter = t
	} ).Hit
end

ENT.tEnemies = {} // Entity (even invalid, will be filtered) -> true
ENT.tBullseyes = {} // EntityUniqueIdentifier -> { BaseActorBullseye, Source Entity (Even invalid), Entity (even invalid) }

function ENT:AlertGotAllEnemies( MyTable )
	MyTable.PrepareAlert( self, MyTable )

	MyTable.tAlertContext = { flEnemySeen = CurTime() }

	MyTable.SetSchedule( self, "Alert", MyTable ).ALERT_PREPARED = true
end

local CEntity_Remove = CEntity.Remove
function ENT:ReportPositionAsClear( vec, MyTable, bDontSetAlertIfClear )
	MyTable = MyTable || CEntity_GetTable( self )

	local tAllies = MyTable:GetAlliesByClass()
	if tAllies then
		for pAlly in pairs( tAllies ) do
			local tBullseyes = CEntity_GetTable( pAlly ).tBullseyes
			for Key, tData in pairs( tBullseyes ) do
				local p = tData[ 1 ]
				if !IsValid( p ) then tBullseyes[ Key ] = nil continue end
				if CEntity_GetPos( p ):DistToSqr( vec ) <= 65536/*256*/ then
					CEntity_Remove( p )
					tBullseyes[ Key ] = nil
				end
			end
		end
	end

	if !bDontSetAlertIfClear && table.IsEmpty( MyTable.tBullseyes ) then MyTable.AlertGotAllEnemies( self, MyTable ) end
end

function ENT:UpdateEnemyMemory( pEnemy, vPos, aAngles ) self:SetupBullseye( pEnemy, vPos || pEnemy:GetPos(), aAngles || pEnemy:GetAngles() ) end

// For external senses, e.g. the GRAD's tactile laser
function ENT:UpdateMemory( pObject )
	if self:Disposition( pObject ) == D_HT then
		self:SetupBullseye( pObject, nil, nil, nil, true )
		return "Hostile"
	end
end

local EntityUniqueIdentifier = EntityUniqueIdentifier

local math_min = math.min

// TODO: Decrease this when we get a proper GetVelocity( pTrueEnemy ) implementation!
ACTOR_FREE_KNOWLEDGE = 1.5

function ENT:SetupBullseye( pEnemy, vPos, aAngles, MyTable, bSense, bSenseRecursion )
	MyTable = MyTable || CEntity_GetTable( self )

	local fAlive = pEnemy.Alive
	if fAlive && !fAlive( pEnemy ) then return end

	if pEnemy:Health() <= 0 then return end

	if !vPos then
		vPos = pEnemy:GetPos()
		vPos:Add( pEnemy:OBBCenter() )
	end

	if !aAngles then aAngles = ( pEnemy.GetAimVector && pEnemy:GetAimVector() || pEnemy:GetForward() ):Angle() end

	local pTrueEnemy = pEnemy
	if pTrueEnemy.__ACTOR_BULLSEYE__ then
		while pTrueEnemy.__ACTOR_BULLSEYE__ && IsValid( pTrueEnemy.Enemy ) do
			pTrueEnemy = pTrueEnemy.Enemy
		end
	end

	local sIdentifier = EntityUniqueIdentifier( pTrueEnemy )

	local pBullseye = MyTable.tBullseyes[ sIdentifier ]
	if pBullseye then pBullseye = pBullseye[ 1 ] end
	if !IsValid( pBullseye ) then
		pBullseye = ents.Create "BaseActorBullseye"
		pBullseye:Spawn()
	end

	MyTable.tBullseyes[ sIdentifier ] = { pBullseye, pEnemy, pTrueEnemy }

	local BullseyeTable = CEntity_GetTable( pBullseye )

	BullseyeTable.flTime = CurTime()
	BullseyeTable.Enemy = pTrueEnemy
	BullseyeTable.Owner = self
	BullseyeTable.GAME_BoundMins = pTrueEnemy:OBBMins()
	BullseyeTable.GAME_BoundMaxs = pTrueEnemy:OBBMaxs()
	BullseyeTable.__VELOCITY__ = GetVelocity( pEnemy )

	// TODO: We should use a trace here. Why don't we? Simple. I'm lazy and don't wanna write it right now.
	//	local v = GetVelocity( pTrueEnemy )
	//	local l = v:Length()
	//	v:Normalize()
	//	v:Mul( math_min( l, self:BoundingRadius() ) )
	//	vPos:Add( v )

	pBullseye:SetPos( vPos )
	pBullseye:SetAngles( aAngles )

	local fGetAimVector = pTrueEnemy.GetAimVector
	if fGetAimVector then
		local v = fGetAimVector( pTrueEnemy )
		function BullseyeTable:GetAimVector() return v end
	end

	local fGetShootPos = pTrueEnemy.GetShootPos
	if fGetShootPos then
		local v = fGetShootPos( pTrueEnemy )
		function BullseyeTable:GetShootPos() return v end
	end

	if InRangeAttack( pTrueEnemy ) then
		BullseyeTable.IN_RANGE_ATTACK = true
		BullseyeTable.IN_NOT_RANGE_ATTACK = nil
	else
		BullseyeTable.IN_RANGE_ATTACK = nil
		BullseyeTable.IN_NOT_RANGE_ATTACK = true
	end

	if HasRangeAttack( pTrueEnemy ) then
		BullseyeTable.HAS_RANGE_ATTACK = true
		BullseyeTable.HAS_NOT_RANGE_ATTACK = nil
	else
		BullseyeTable.HAS_RANGE_ATTACK = nil
		BullseyeTable.HAS_NOT_RANGE_ATTACK = true
	end

	if HasMeleeAttack( pTrueEnemy ) then
		BullseyeTable.HAS_MELEE_ATTACK = true
		BullseyeTable.HAS_NOT_MELEE_ATTACK = nil
	else
		BullseyeTable.HAS_MELEE_ATTACK = nil
		BullseyeTable.HAS_NOT_MELEE_ATTACK = true
	end

	CopyMeleeData( BullseyeTable, CEntity_GetTable( pTrueEnemy ) )

	pBullseye:SetHealth( pTrueEnemy:Health() )
	pBullseye:SetMaxHealth( pTrueEnemy:GetMaxHealth() )

	if bSense && !bSenseRecursion then
		local flFreeKnowledgeEndTime = CurTime() + ACTOR_FREE_KNOWLEDGE

		local sTimer = "ActorFreeKnowledge_" .. EntityUniqueIdentifier( self ) .. "_" .. EntityUniqueIdentifier( pTrueEnemy )

		timer.Create( sTimer, 0, 0, function()
			if !IsValid( self ) || !IsValid( pTrueEnemy ) || CurTime() > flFreeKnowledgeEndTime then timer.Remove( sTimer, flFreeKnowledgeEndTime ) return end

			MyTable.SetupBullseye( self, pTrueEnemy, nil, nil, MyTable, true, true )
		end )
	end

	return pBullseye
end

local pairs = pairs

function ENT:OnOtherKilled( pKilled )
	local MyTable = CEntity_GetTable( self )

	local sIdentifier = EntityUniqueIdentifier( pKilled )

	local tBullseyes = MyTable.tBullseyes

	local tData = tBullseyes[ sIdentifier ]
	if tData then
		local pBullseye, pTrueEnemy = tData[ 1 ], tData[ 3 ]
	
		if IsValid( pBullseye ) then CEntity_Remove( pBullseye ) end

		tBullseyes[ sIdentifier ] = nil
	end

	local tAllies = MyTable:GetAlliesByClass()
	if tAllies then
		for pAlly in pairs( tAllies ) do
			local tBullseyes = CEntity_GetTable( pAlly ).tBullseyes
			local tData = tBullseyes[ sIdentifier ]
			if tData then
				local pBullseye, pTrueEnemy = tData[ 1 ], tData[ 3 ]

				if IsValid( pBullseye ) then CEntity_Remove( pBullseye ) end

				tBullseyes[ sIdentifier ] = nil
			end
		end
	end

	if table.IsEmpty( tBullseyes ) then
		MyTable.PrepareAlert( self, MyTable )

		MyTable.tAlertContext = { flEnemySeen = CurTime(), bEnemyKilled = true }

		MyTable.SetSchedule( self, "Alert", MyTable ).ALERT_PREPARED = true
	end
end

ENT.flMaxVisionRange = 12000

local math_Remap = math.Remap

function ENT:GetBrightnessColor( c/*, MyTable*/ ) return c.r * .00083372549 + c.g * .00280470588 + c.b * .00028313725 end

// The less, the better we see in the dark. Unlike bNightVision, we cannot see in complete darkness.
ENT.flLuminosityPower = .1
function ENT:GetVisionStrengthIncreaseSpeed( VecOrEnt, vEyePos, MyTable )
	MyTable = MyTable || CEntity_GetTable( self )
	if isentity( VecOrEnt ) then
		local flRealVisionRange = MyTable.flMaxVisionRange + ( math.max( 0, VecOrEnt:BoundingRadius() - 316.832123 ) ^ 1.25 ) * 58.745 * ( MyTable.flMaxVisionRange / 12000 )
		if MyTable.bNightVision then return 6 * math_Remap( vEyePos:Distance( VecOrEnt:GetPos() + VecOrEnt:OBBCenter() ), 0, flRealVisionRange, 1, 0 ) end
		// Players send this via net messages. Sadly, there is no way to measure this on the server,
		// and as such no way for an Actor to not see another Actor in the darkness :(
		local c = CEntity_GetTable( VecOrEnt ).GAME_cLuminosity
		if c then return 6 * math_Remap( vEyePos:Distance( VecOrEnt:GetPos() + VecOrEnt:OBBCenter() ), 0, flRealVisionRange, 1, 0 ) * MyTable.GetBrightnessColor( self, c, MyTable ) ^ MyTable.flLuminosityPower end
		VecOrEnt = VecOrEnt:GetPos() + VecOrEnt:OBBCenter()
	end
	return 3 * math_Remap( vEyePos:Distance( VecOrEnt ), 0, MyTable.flMaxVisionRange, 1, 0 )
end

local HUGE_Z = Vector( 0, 0, 999999 )

local ents_FindInPVS = ents.FindInPVS

local table_Count = table.Count

local math_Rand = math.Rand

local math_Clamp = math.Clamp

local CurTime = CurTime

function ENT:OnSeeWeapon( pWeapon, vEyePos, tAllies, MyTable )
	if MyTable.bCannotCarryWeapons || pWeapon:NearestPoint( vEyePos ):DistToSqr( vEyePos ) > 9437184/*3072*/ then return end

	local pSchedule = MyTable.Schedule
	if pSchedule && pSchedule.m_sName == "PickUpGun" then return end

	// I already have this gun... but why not take the other one too?
	//	local sTargetClass = pWeapon:GetClass()
	//	for wep in pairs( MyTable.tWeapons ) do
	//		if wep:GetClass() == sTargetClass then
	//			return
	//		end
	//	end

	for pAlly in pairs( tAllies ) do
		local pSchedule = pAlly.Schedule
		if pSchedule && pSchedule.pWeapon == pWeapon then return end
	end

	pSchedule = MyTable.SetSchedule( self, "PickUpGun", MyTable )
	pSchedule.pWeapon = pWeapon
end

function ENT:DLG_Spot(/* pEnemy, MyTable */) end

// If we are in combat with multiple enemies, and we see that there is
// no enemy at a position, can we remove that bullseye?
ENT.bCombatForgetHostiles = true
// ENT.bCombatForgetLastHostile = true // Same as above but for one enemy
ENT.flLastLookTime = 0
ENT.flNextLookTime = 0
// If we've seen something, and then it went out of sight, don't delete the info about it yet!
// Instead, decrease the vision strength of it by this and only delete the info about it when it's zero.
// This way, it's harder for enemies to run away, since every half a second they're re-noticed,
// as opposed to having to wait the whole spot time over and over again when they're a pixel out of sight
//
// NOTE: This does NOT grant the Actors free knowledge! tVisionStrength is only used to determine
// how much we've spotted something, NOT to decide if we can or can't see it.
//
// 1 / seconds to lose completely
ENT.flLoseSpeed = .2 // 5
ENT.tVisionStrength = {} // Entity (even invalid, will be filtered) -> Float [ 0, 1 ]
ENT.tAlertEntities = {} // Entities that we might wanna be concerned about, such as enemies who won't attack first
ENT.tNextWeaponCheck = {}

local ipairs = ipairs

ENT.tLastVisionEntities = {}

RegisterSchedule( "ShareAlertInstantly", { Execute = function( self, pSchedule, MyTable )
	MyTable.EScheduleState = ACTOR_STATE_ALERT
	local pAlly = pSchedule.pAlly
	if !IsValid( pAlly ) then MyTable.SetSchedule( self, "Alert", MyTable ) return end
	MyTable.ShareAlertContext( self, pAlly, MyTable )
	MyTable.SetSchedule( self, "Alert", MyTable )
end } )

ENT.m_sDefaultShareAlertSchedule = "ShareAlertInstantly"

function ENT:OnSeeUnalertedAlly( pAlly, MyTable )
	if MyTable.Schedule && MyTable.Schedule.m_sName == MyTable.m_sDefaultShareAlertSchedule then return end
	MyTable.SetSchedule( self, MyTable.m_sDefaultShareAlertSchedule, MyTable ).pAlly = pAlly
end

function ENT:Look( MyTable, bSystem )
	MyTable = MyTable || CEntity_GetTable( self )

	if MyTable.m_bScript then return end

	local flFrameTime = math_abs( CurTime() - MyTable.flLastLookTime )

	local tVisionStrength = {}
	local tVisibleEnemies = {}
	local tAlertEntities = {}
	local iNumEnemies = table_Count( MyTable.tEnemies )
	local tEnemies = {}
	local tOldVisionStrength = MyTable.tVisionStrength
	local flVisionDistSqr = MyTable.flMaxVisionRange * MyTable.flMaxVisionRange
	local vEyePos = MyTable.GetShootPos( self )
	local tAllies = MyTable.GetAlliesByClass( self )
	local bCombatForgetHostiles = MyTable.bCombatForgetHostiles
	local bCombatForgetLastHostile = MyTable.bCombatForgetLastHostile
	local fReportPositionAsClear = MyTable.ReportPositionAsClear
	local bClear = !IsValid( MyTable.Enemy ) && table.IsEmpty( MyTable.tEnemies ) && table.IsEmpty( MyTable.tBullseyes )
	local bNotClear = !bClear
	local bMelee, bRange
	local tWeapons = {}
	local bAlert = MyTable.EScheduleState == ACTOR_STATE_ALERT

	for _, ent in ipairs( MyTable.tLastVisionEntities ) do
		if !IsValid( ent ) || pEntity == self then continue end

		if vEyePos:DistToSqr( CEntity_GetPos( ent ) + CEntity_OBBCenter( ent ) ) > flVisionDistSqr then continue end

		local TheirTable = CEntity_GetTable( ent )
		if TheirTable.DEATH_bFallingDead || TheirTable.DEATH_bSeemsDead then continue
		elseif !( bAlert && TheirTable.__ACTOR__ && MyTable.Disposition( self, ent ) == D_LI && ( TheirTable.EScheduleState || -1 ) < ACTOR_STATE_ALERT && !IsValid( TheirTable.Enemy ) ) then
			if bNotClear || !TheirTable.__WEAPON__ || IsValid( CEntity_GetOwner( ent ) ) then
				if TheirTable.__PROJECTILE__ ||
				!TheirTable.__ACTOR_BULLSEYE__ &&
				MyTable.Disposition( self, ent ) != D_HT ||
				!MyTable.CanSee( self, ent ) then continue end
			end
		end

		if tOldVisionStrength[ ent ] then
			if TheirTable.__ACTOR__ && MyTable.Disposition( self, ent ) == D_LI then
				if bAlert && ( TheirTable.EScheduleState || -1 ) < ACTOR_STATE_ALERT && !IsValid( TheirTable.Enemy ) then
					tVisionStrength[ ent ] = math_Clamp( tOldVisionStrength[ ent ] - flFrameTime + MyTable.GetVisionStrengthIncreaseSpeed( self, ent, vEyePos ) * flFrameTime, 0, 1 )
					if tVisionStrength[ ent ] >= 1 && bSystem then
						MyTable.OnSeeUnalertedAlly( self, ent, MyTable, TheirTable )
					end
				end
			elseif TheirTable.__WEAPON__ && !IsValid( CEntity_GetOwner( ent ) ) then
				if CurTime() > ( MyTable.tNextWeaponCheck[ ent ] || 0 ) && tOldVisionStrength[ ent ] >= 1 then // Omagad, a gun!!!
					insert( tWeapons, { ent, ent:GetPos():DistToSqr( vEyePos ) } )
					MyTable.tNextWeaponCheck[ ent ] = CurTime() + 2
					continue
				end
				tVisionStrength[ ent ] = math_Clamp( tOldVisionStrength[ ent ] - flFrameTime + MyTable.GetVisionStrengthIncreaseSpeed( self, ent, vEyePos ) * flFrameTime, 0, 1 )
			elseif TheirTable.__ACTOR_BULLSEYE__ then
				if !bMelee && HasMeleeAttack( ent ) then bMelee = true end
				if !bRange && HasRangeAttack( ent ) then bRange = true end
				if tAllies && TheirTable.Owner == self then
					local f = tOldVisionStrength[ ent ]
					if f && f >= 1 then
						if bCombatForgetLastHostile || bCombatForgetHostiles && iNumEnemies > 1 then
							local p = ent.Enemy
							if IsValid( p ) then
								local v = tOldVisionStrength[ p ]
								if v && v >= 1 then continue end
							end
							fReportPositionAsClear( self, CEntity_GetPos( ent ), MyTable )
							iNumEnemies = iNumEnemies - 1
						end
					else
						// Slower so they have some time to reappear before the combat is cancelled
						tVisionStrength[ ent ] = math_Clamp( f - flFrameTime * .1 + MyTable.GetVisionStrengthIncreaseSpeed( self, ent, vEyePos ) * flFrameTime * .1, 0, 1 )
					end
				end
			else
				if !bMelee && HasMeleeAttack( ent ) then bMelee = true end
				if !bRange && HasRangeAttack( ent ) then bRange = true end
				tVisionStrength[ ent ] = math_Clamp( tOldVisionStrength[ ent ] - flFrameTime + MyTable.GetVisionStrengthIncreaseSpeed( self, ent, vEyePos ) * flFrameTime, 0, 1 )
				if tVisionStrength[ ent ] >= 1 then
					MyTable.bHoldFire = nil
					MyTable.flLastEnemy = CurTime()
					if MyTable.WillAttackFirst( self, ent ) then
						if bClear then
							bClear = nil
							bNotClear = true
							MyTable.DLG_Spot( self, ent, MyTable )
						end
						tEnemies[ ent ] = true
						tVisibleEnemies[ EntityUniqueIdentifier( ent ) ] = true
						MyTable.SetupBullseye( self, ent, nil, nil, MyTable, true )
					else tAlertEntities[ ent ] = true end
				end
			end
		else tVisionStrength[ ent ] = 0 end
	end

	if bSystem then
		table.SortByMember( tWeapons, 2, true )
		for _, t in ipairs( tWeapons ) do
			local ent = t[ 1 ]
			if !IsValid( ent ) then continue end
			MyTable.OnSeeWeapon( self, ent, vEyePos, tAllies, MyTable )
		end
	end

	MyTable.tAlertEntities = tAlertEntities

	local f = MyTable.flLoseSpeed
	for ent, flt in pairs( tOldVisionStrength ) do
		if !IsValid( ent ) || flt <= 0 || tVisionStrength[ ent ] then continue end
		tVisionStrength[ ent ] = flt - f * FrameTime()
	end

	MyTable.tVisionStrength = tVisionStrength

	local tBullseyes = {}
	for id, data in pairs( MyTable.tBullseyes ) do
		local ent = data[ 1 ]
		if !IsValid( ent ) then continue end
		tBullseyes[ id ] = data
		if tVisibleEnemies[ id ] then continue end
		if !bMelee && HasMeleeAttack( ent ) then bMelee = true end
		if !bRange && HasRangeAttack( ent ) then bRange = true end
		tEnemies[ ent ] = true
	end

	MyTable.bEnemiesHaveMeleeAttack = bMelee
	MyTable.bEnemiesHaveRangeAttack = bRange

	MyTable.tBullseyes = tBullseyes
	MyTable.tEnemies = tEnemies

	local tNextWeaponCheck = MyTable.tNextWeaponCheck
	for pWeapon, flTime in pairs( tNextWeaponCheck ) do
		if !IsValid( pWeapon ) then
			tNextWeaponCheck[ pWeapon ] = nil
		end
	end

	MyTable.flLastLookTime = CurTime()

	if CurTime() <= MyTable.flNextLookTime then return end

	MyTable.flNextLookTime = CurTime() + math_Rand( .08, .12 )

	local tLastVisionEntities = {}

	for _, pEntity in ipairs( ents_FindInPVS( self ) ) do
		if pEntity == self || vEyePos:DistToSqr( CEntity_GetPos( pEntity ) + CEntity_OBBCenter( pEntity ) ) > flVisionDistSqr then continue end

		local TheirTable = CEntity_GetTable( pEntity )
		if TheirTable.DEATH_bFallingDead || TheirTable.DEATH_bSeemsDead then continue
		elseif !( bAlert && TheirTable.__ACTOR__ && MyTable.Disposition( self, pEntity ) == D_LI && ( TheirTable.EScheduleState || -1 ) < ACTOR_STATE_ALERT && !IsValid( TheirTable.Enemy ) ) then
			if bNotClear || !TheirTable.__WEAPON__ || IsValid( CEntity_GetOwner( pEntity ) ) then
				if TheirTable.__PROJECTILE__ ||
				!TheirTable.__ACTOR_BULLSEYE__ &&
				MyTable.Disposition( self, pEntity ) != D_HT ||
				!MyTable.CanSee( self, pEntity ) then continue end
			end
		end

		insert( tLastVisionEntities, pEntity )
	end

	MyTable.tLastVisionEntities = tLastVisionEntities

	local flNearestDistSqr, pNearestEnemy = math.huge
	for _, tData in pairs( tBullseyes ) do
		local pBullseye = tData[ 1 ]
		local flDistSqr = ( CEntity_GetPos( pBullseye ) + CEntity_OBBCenter( pBullseye ) ):DistToSqr( vEyePos )
		if flDistSqr >= flNearestDistSqr then continue end
		pNearestEnemy, flNearestDistSqr = pBullseye, flDistSqr
	end

	MyTable.Enemy = pNearestEnemy
end

function ENT:GetStartleSoundLevel( sName )
	local t = self.tSoundHarmless[ sName ]
	return 110 * math.Remap( 1 + ( t && t[ 1 ] || 1 ) * self.flBoldness, 0, 128, 1, 2 )
end

ENT.tSoundHarmless = {}
ENT.tSoundHarmful = {}

function ENT:NoiseReflex( MyTable, Disposition, Other, Data )
	if !self.tSoundHarmful[ Data.SoundName ] then
		local t = self.tSoundHarmless[ Data.SoundName ]
		if Data.Volume <= .33 ||
		Data.SoundLevel <= self:GetStartleSoundLevel( Data.SoundName ) ||
		self:GetStartleSoundTime( Data.SoundName, Data.SoundLevel ) <= .5 then return end
	end
	local pSchedule = MyTable.Schedule
	if pSchedule then
		if pSchedule.m_sName == "StartleNoise" then
			pSchedule.tData = Data
			pSchedule.flConsecutiveSounds = pSchedule.flConsecutiveSounds + 1
			return
		end
	end
	pSchedule = MyTable.SetSchedule( self, "StartleNoise", MyTable )
	pSchedule.tData = Data
	pSchedule.flConsecutiveSounds = 1
	pSchedule.bSoundWasNotHarmless = self.tSoundHarmful[ Data.SoundName ]
end

// NOTE: pEntity can be an ally!
function ENT:DLG_Startle(/* pEntity, MyTable */) end

local math_max = math.max
function ENT:OnHeardSomething( Other, Data )
	local MyTable = CEntity_GetTable( self )
	if MyTable.m_bScript then return end
	local d = MyTable.Disposition( self, Other, MyTable )
	if MyTable.bCanStartle then MyTable.NoiseReflex( self, MyTable, d, Other, Data ) end
	if d == D_LI then
		local OtherTable = CEntity_GetTable( Other )
		if !OtherTable.__ACTOR__ || OtherTable.DEATH_bFallingDead || OtherTable.DEATH_bSeemsDead then return end
		if !OtherTable.bHoldFire then
			MyTable.bHoldFire = nil
			MyTable.flLastEnemy = math_max( MyTable.flLastEnemy, OtherTable.flLastEnemy )
		end
		if IsValid( OtherTable.Enemy ) && !IsValid( MyTable.Enemy ) then MyTable.DLG_Startled( self, Other, MyTable ) end
		for k, d in pairs( OtherTable.tBullseyes ) do
			local beye = d[ 1 ]
			if IsValid( beye ) then
				local ent = d[ 2 ]
				if IsValid( ent ) then
					local t = self.tBullseyes[ k ]
					if t then
						local meye = t[ 1 ]
						if IsValid( meye ) && meye.flTime > beye.flTime then
							OtherTable.SetupBullseye( Other, ent, CEntity_GetPos( meye ), CEntity_GetAngles( meye ), OtherTable )
						else MyTable.SetupBullseye( self, ent, CEntity_GetPos( beye ), CEntity_GetAngles( beye ), MyTable ) end
					else
						MyTable.SetupBullseye( self, ent, CEntity_GetPos( beye ), CEntity_GetAngles( beye ), MyTable )
					end
				end
			end
		end
	elseif d == D_HT || d == D_FR then
		if !MyTable.WillAttackFirst( self, Other ) then return end
		if !IsValid( MyTable.Enemy ) && table.IsEmpty( MyTable.tEnemies ) && table.IsEmpty( MyTable.tBullseyes ) then
			// The timer helps with avoiding the overload of having hundreds of sounds play
			// simultaneously on one tick and hundreds more in response, which is so heavy that
			// it causes an instant crash as if someone typed quit in the console!
			timer.Simple( math_Rand( 0, 1 ), function()
				if !IsValid( self ) then return end
				MyTable.DLG_Startle( self, Other, MyTable )
			end )
			MyTable.flLastEnemy = CurTime()
			MyTable.SetupBullseye( self, Other, nil, nil, MyTable, true )
		else
			MyTable.flLastEnemy = CurTime()
			MyTable.SetupBullseye( self, Other, nil, nil, MyTable, true )
			MyTable.bHoldFire = nil // Important!
		end
	end
end
