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
