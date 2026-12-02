// TODO: Allow direct FireWeapon calls and remove this completely

DEFINE_BASECLASS "BaseWeapon"

SWEP.Crosshair = "Open"
SWEP.sHoldType = "RPG"

SWEP.Primary_flSpreadX = 0
SWEP.Primary_flSpreadY = 0
SWEP.Primary_sProjectile = ""

SWEP.Instructions = "Primary to shoot."

local CEntity, CWeapon = FindMetaTable "Entity", FindMetaTable "Weapon"

local CEntity_GetTable = CEntity.GetTable
local CEntity_GetOwner = CEntity.GetOwner
local CEntity_EmitSound = CEntity.EmitSound
local CWeapon_SetHoldType = CWeapon.SetHoldType
local CWeapon_SetNextPrimaryFire = CWeapon.SetNextPrimaryFire
local Vector = Vector
local PLAYER_ATTACK1 = PLAYER_ATTACK1
local EffectData = EffectData
local util_Effect = util.Effect
local CurTime = CurTime

function SWEP:Initialize()
	BaseClass.Initialize( self )
	CWeapon_SetHoldType( self, CEntity_GetTable( self ).sHoldType )
end

// Handle launch velocity here
// NOTE: vDirection is not normalized. However, feel free
// to use Normalize (in place) instead of GetNormalized,
// as it is not used anywhere after this
function SWEP:LaunchProjectile( pProjectile/*, dDirection*/ )
	// For versatility reasons, this is NOT called automatically
	pProjectile:Spawn()
end

local ents_Create = ents.Create
local math_Rand = math.Rand

function SWEP:GetProjectilePositionOwner( pOwner, MyTable ) return pOwner:GetShootPos() end

function SWEP:PrimaryAttack()
	local MyTable = CEntity_GetTable( self )

	if !MyTable.CanPrimaryAttack( self, MyTable ) then return end

	if SERVER then
		local pOwner = CEntity_GetOwner( self )
		local pProjectile = ents_Create( MyTable.Primary_sProjectile )
		if IsValid( pOwner ) then
			pProjectile:SetOwner( pOwner )
			pProjectile:SetPos( MyTable.GetProjectilePositionOwner( self, pOwner, MyTable ) )
			pOwner:SetAnimation( PLAYER_ATTACK1 )
		else
			pProjectile:SetOwner( self )
			pProjectile:SetPos( self:GetPos() + self:OBBCenter() )
		end
		local flX = math_Rand( -.5, .5 ) + math_Rand( -.5, .5 )
		local flY = math_Rand( -.5, .5 ) + math_Rand( -.5, .5 )
		local aAim = MyTable.GetAimVector( self, MyTable ):Angle()
		local v = aAim:Forward() + flX * MyTable.Primary_flSpreadX * aAim:Right() + flY * MyTable.Primary_flSpreadY * aAim:Up()
		pProjectile:SetAngles( v:Angle() )
		MyTable.LaunchProjectile( self, pProjectile, v, MyTable )

		if MyTable.bBulletLight then
			local flMuzzleFlashTime = math.Clamp( MyTable.Primary_flDelay * ( 1 + ( 1 - math.random() * math.random() ) * 4 ), 0, .6 )
			net.Start "EphemeralLight"
				local tColor = MyTable.tBulletLightColor
				net.WriteFloat( tColor[ 4 ] / 255 * ViolentAssRandomInternal() ) // Brightness
				net.WriteFloat( ( tColor[ 5 ] || 384 ) * ViolentAssRandomInternal() ) // Size
				local f = flMuzzleFlashTime * ViolentAssRandomInternal()
				net.WriteFloat( f ) // Existence length
				net.WriteFloat( f ) // Fade time
				net.WriteVector( pProjectile:GetPos() ) // Position
				net.WriteUInt( tColor[ 1 ], 8 ) net.WriteUInt( tColor[ 2 ], 8 ) net.WriteUInt( tColor[ 3 ], 8 ) // R, G, B
			net.Broadcast()
		end
	end

	MyTable.ShootEffects( self, MyTable )
	local s = MyTable.sSound
	if s then CEntity_EmitSound( self, s ) end
	s = MyTable.sSoundAuto
	if s then CEntity_EmitSound( self, s ) end
	MyTable.flLastShot = CurTime()
	self:CallOnClient "LastShot"
	MyTable.TakePrimaryAmmo( self, 1 )
	CWeapon_SetNextPrimaryFire( self, CurTime() + MyTable.Primary_flDelay )
end

weapons.Register( SWEP, "BaseProjectileWeapon_DEPRECATED" )
