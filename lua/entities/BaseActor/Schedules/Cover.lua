local table_IsEmpty = table.IsEmpty
local HasRangeAttack, HasMeleeAttack = HasRangeAttack, HasMeleeAttack
local util_TraceLine = util.TraceLine
local util_TraceHull = util.TraceHull
local util_DistanceToLine = util.DistanceToLine
local random = math.random
local Rand = math.Rand
local unpack = unpack
local CurTime = CurTime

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

// Small suppressed, does NOT want someone else to help yet
function ENT:DLG_Suppressed() end
// Large suppressed, DOES want someone else to help now
// No functionality here for now, but it'll be here, so do BaseClass.DLG_Pinned( self, MyTable )
function ENT:DLG_Pinned( MyTable ) end

// See the code, I have no easy way of explaining this one
ENT.flSuppressionTraceFraction = .8

local util_TraceLine = util.TraceLine
local util_TraceHull = util.TraceHull

ENT.flHoldFireTime = 48

function ENT:DLG_HoldFire()
	self.bHoldFire = true
	local tAllies = self:GetAlliesByClass()
	if tAllies then
		for ent in pairs( tAllies ) do
			if IsValid( ent ) then ent.bHoldFire = true end
		end
	end
end

ENT.Moving_WEAPON_STANCE = WEAPON_STANCE_SHOULDER

PATH_STABILIZER = 1 / 3

ACTOR_PITCH_ANGLES_UP = { 0 }
for a = 5.625, 90, 5.625 do
	table.insert( ACTOR_PITCH_ANGLES_UP, a )
	table.insert( ACTOR_PITCH_ANGLES_UP, -a )
end

ACTOR_PITCH_ANGLES_DOWN = { 0 }
for a = 5.625, 90, 5.625 do
	table.insert( ACTOR_PITCH_ANGLES_DOWN, -a )
	table.insert( ACTOR_PITCH_ANGLES_DOWN, a )
end

ACTOR_PITCH_ANGLES_LEFT = { 0 }
for a = 5.625, 22.5, 5.625 do
	table.insert( ACTOR_PITCH_ANGLES_LEFT, -a )
	table.insert( ACTOR_PITCH_ANGLES_LEFT, a )
end

ACTOR_PITCH_ANGLES_RIGHT = { 0 }
for a = 5.625, 22.5, 5.625 do
	table.insert( ACTOR_PITCH_ANGLES_RIGHT, a )
	table.insert( ACTOR_PITCH_ANGLES_RIGHT, -a )
end

local STEP = 5.625

ACTOR_PITCH_ANGLES_SHORT_UP = { 0 }
for a = STEP, 22.5, STEP do
	table.insert( ACTOR_PITCH_ANGLES_SHORT_UP, a )
	table.insert( ACTOR_PITCH_ANGLES_SHORT_UP, -a )
end

ACTOR_PITCH_ANGLES_SHORT_DOWN = { 0 }
for a = STEP, 22.5, STEP do
	table.insert( ACTOR_PITCH_ANGLES_SHORT_DOWN, -a )
	table.insert( ACTOR_PITCH_ANGLES_SHORT_DOWN, a )
end

ACTOR_PITCH_ANGLES_SHORT_LEFT = { 0 }
for a = STEP, 22.5, STEP do
	table.insert( ACTOR_PITCH_ANGLES_SHORT_LEFT, -a )
	table.insert( ACTOR_PITCH_ANGLES_SHORT_LEFT, a )
end

ACTOR_PITCH_ANGLES_SHORT_RIGHT = { 0 }
for a = STEP, 22.5, STEP do
	table.insert( ACTOR_PITCH_ANGLES_SHORT_RIGHT, a )
	table.insert( ACTOR_PITCH_ANGLES_SHORT_RIGHT, -a )
end

function ENT:FindAlarm( MyTable )
	local flAlarm, vPos, pAlarm = math.huge, MyTable.GetShootPos( self ), NULL // NULL because ent.pAlarm ( if nil ) == pAlarm ( which is nil )
	local t = __ALARMS__[ self:Classify() ]
	if t then
		for ent in pairs( t ) do
			if !IsValid( ent ) || ent.bIsOn then continue end
			local d = ent:NearestPoint( vPos ):DistToSqr( vPos )
			// Don't go out of audible range, even if an ally alarm. Why?
			// Because it's not funny to run kilometers away from the battlefield to it like an idiot
			if d >= flAlarm || Either( ent.flAudibleDistSqr == 0, self:Visible( ent ), d >= ent.flAudibleDistSqr ) then continue end
			local f = ent.flCoolDown
			if CurTime() <= f then continue end
			local b
			if tAllies then
				for pAlly in pairs( tAllies ) do
					if !IsValid( pAlly ) || pAlly == self then continue end
					local pSchedule = pAlly.Schedule
					if pSchedule && pSchedule.pAlarm == pAlarm then b = true break end
				end
			end
			if b then continue end
			pAlarm, flAlarm = ent, d
		end
	end
	if IsValid( pAlarm ) then return pAlarm end
	t = __ALARMS__[ CLASS_NONE ]
	if t then
		for ent in pairs( t ) do
			if !IsValid( ent ) || ent.bIsOn then continue end
			local d = ent:NearestPoint( vPos ):DistToSqr( vPos )
			if d >= flAlarm || Either( ent.flAudibleDistSqr == 0, self:Visible( ent ), d >= ent.flAudibleDistSqr ) then continue end
			local f = ent.flCoolDown
			if f && CurTime() <= f then continue end
			local b
			if tAllies then
				for pAlly in pairs( tAllies ) do
					if !IsValid( pAlly ) || pAlly == self then continue end
					local pSchedule = pAlly.Schedule
					if pSchedule && pSchedule.pAlarm == pAlarm then b = true break end
				end
			end
			if b then continue end
			pAlarm, flAlarm = ent, d
		end
	end
	if IsValid( pAlarm ) then return pAlarm end
end

function ENT:PullAlarmIfAvailable( MyTable )
	local pAlarm = MyTable.FindAlarm( self, MyTable )
	if IsValid( pAlarm ) then
		local pSchedule = MyTable.SetSchedule( self, "PullAlarm", MyTable )
		pSchedule.pAlarm = pAlarm
		MyTable.pAlarm = pAlarm
		return true
	end
end
