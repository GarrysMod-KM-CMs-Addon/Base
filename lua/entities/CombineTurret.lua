// TODO: Find a way to make the weapon NOT stuck in the turret's ass,
// 'cause that looks very silly, and is supposed to be on top... I guess?
// The original Half-Life 2 turrets had a gun built-in, which's what made 'em unoriginal,
// these ones don't, so I think putting the weapons in the barrel place is a good idea

AddCSLuaFile()
DEFINE_BASECLASS "BaseActor"

scripted_ents.Register( ENT, "CombineTurret" )
scripted_ents.Alias( "npc_turret_floor", "CombineTurret" )

ENT.CATEGORIZE = {
	Combine = true,
	Turret = true
}

sound.Add {
	name = "CombineTurretDetonate",
	channel = CHAN_AUTO,
	level = 150,
	pitch = 100,
	sound = "npc/turret_floor/die.wav"
}

list.Set( "NPC", "npc_turret_floor", {
	Name = "#CombineTurret",
	Class = "CombineTurret",
	Category = "Combine"
} )

if CLIENT then return end

ENT.bNightVision = true

ENT.flTopSpeed = 0
ENT.flJogSpeed = 0
ENT.flWalkSpeed = 0

ENT.bPhysics = true

ENT.bCantTurnBody = true

ENT.bCombatForgetLastHostile = true

local CEntity_EmitSound = FindMetaTable( "Entity" ).EmitSound

ENT.m_iDefaultClass = CLASS_COMBINE

function ENT:SelectSchedule() end

function ENT:GetShootPos() return self:GetBonePosition( 3 ) end

function ENT:DoReloadGesture() return 1 end

function ENT:RangeAttack()
	self:WeaponPrimaryAttack() // NOT WeaponPrimaryVolley! // EDIT: Use Volley when we get a schedule...
end

// TODO: Use a schedule here? And rework this dogshit
function ENT:Behaviour()
	local c = self:GetWeaponClipPrimary()
	if c != -1 && c <= 0 then self:WeaponReload() return end
	if IsValid( self.Enemy ) then
		local tNearestEnemies = {}
		for ent in pairs( self.tEnemies ) do if IsValid( ent ) then table.insert( tNearestEnemies, { ent, ent:GetPos():DistToSqr( self:GetPos() ) } ) end end
		table.SortByMember( tNearestEnemies, 2, true )
		local aForward = self:GetAngles()
		local flAimYawDistance = math.abs( self:GetPoseParameterRange( self:LookupPoseParameter "aim_yaw" ) )
		local flAimPitchDistance = math.abs( self:GetPoseParameterRange( self:LookupPoseParameter "aim_pitch" ) )
		local tAllies = self:GetAlliesByClass()
		for _, d in ipairs( tNearestEnemies ) do
			local pEnemy = d[ 1 ]
			local v = pEnemy:GetPos() + pEnemy:OBBCenter()
			local d = ( v - self:GetShootPos() ):GetNormalized()
			local a = d:Angle()
			if math.abs( math.AngleDifference( a[ 2 ], aForward[ 2 ] ) ) > flAimYawDistance || math.abs( math.AngleDifference( a[ 1 ], aForward[ 1 ] ) ) > flAimPitchDistance then continue end
			if util.TraceLine( {
				start = self:GetShootPos(),
				endpos = v,
				filter = self, pEnemy,
				mask = MASK_SHOT_HULL
			} ).Fraction <= self.flSuppressionTraceFraction then continue end
			self.vaAimTargetPose = v
			if !self:CanAttackHelper( pEnemy ) then return end
			if !self.bHoldFire then self:RangeAttack() end
			return
		end
		self.vaAimTargetPose = self:GetAngles()
	else self.vaAimTargetPose = self:GetAngles() end
end

function ENT:Initialize()
	self:SetModel "models/combine_turrets/floor_turret.mdl"
	self:SetHealth( 2048 )
	self:SetMaxHealth( 2048 )
	self:SetBloodColor( BLOOD_COLOR_MECH )
	self:SetUseType( SIMPLE_USE )
	self:PhysicsInit( SOLID_VPHYSICS )
	local pPhys = self:GetPhysicsObject()
	if IsValid( pPhys ) then pPhys:SetDamping( 0, 24 ) end
	BaseClass.Initialize( self )
end

function ENT:Use( _, pCaller )
	local pWeapon = self.Weapon
	if IsValid( pWeapon ) then
		local f = pCaller.PickupWeapon
		if !f then return end
		self:DropWeapon()
		f( pCaller, pWeapon )
		local f = pCaller.SelectWeapon
		if !f then return end
		f( pCaller, pWeapon )
	else
		local f = pCaller.GetActiveWeapon
		if !f then return end
		pWeapon = f( pCaller )
		f = pCaller.DropWeapon
		if !f then return end
		f( pCaller, pWeapon )
		self:SetActiveWeapon( pWeapon )
	end
end

function ENT:OnKilled( ... )
	if BaseClass.OnKilled( self, ... ) then return end
	CEntity_EmitSound( self, "CombineTurretDetonate" )
	self:Remove()
end
