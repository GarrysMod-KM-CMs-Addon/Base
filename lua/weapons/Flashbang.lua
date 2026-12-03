DEFINE_BASECLASS "BaseThrowable"

SWEP.Category = "#Category.Throwables"
SWEP.PrintName = "#Flashbang"
SWEP.Purpose = "Flashbang. Unknown manufacturer."
SWEP.ViewModel = "models/weapons/cstrike/c_eq_flashbang.mdl"
SWEP.WorldModel = "models/weapons/w_eq_flashbang.mdl"
SWEP.Spawnable = true

if CLIENT then return end

local util = util
local util_BlastDamage = util.BlastDamage
local CEntity = FindMetaTable "Entity"
local CEntity_GetTable = CEntity.GetTable
local CEntity_GetPos = CEntity.GetPos
local CEntity_OBBCenter = CEntity.OBBCenter
local CEntity_Remove = CEntity.Remove
local EffectData = EffectData
local util_Effect = util.Effect

SWEP.GRENADE_flRadius = 84

SWEP.__PROJECTILE_EXPLOSION__ = true
SWEP.EXPLOSION_flDamage = 16

SWEP.__FLASHBANG__ = true
SWEP.FLASHBANG_flRadius = 600
SWEP.FLASHBANG_flBlindTime = 5
SWEP.FLASHBANG_flBlindFadeTime = 10

SWEP.GRENADE_flMinimumTime = 2.2
SWEP.GRENADE_flMaximumTime = 2.4

local SCREENFADE_IN = SCREENFADE.IN
local color_white = color_white

function SWEP:DetonateThink()
	local MyTable = CEntity_GetTable( self )
	local vPos = CEntity_GetPos( self ) + CEntity_OBBCenter( self )

	function MyTable:GAME_OnHurtSomething( pVictim, pDamage )
		pDamage:ScaleDamage( 0 )

		local fScreenFade = pVictim.ScreenFade
		if fScreenFade then
			local MyTable = CEntity_GetTable( self )
			fScreenFade( pVictim, SCREENFADE_IN, color_white, MyTable.FLASHBANG_flBlindTime, MyTable.FLASHBANG_flBlindFadeTime )
		end
	end

	util_BlastDamage( self, self, vPos, MyTable.FLASHBANG_flRadius, 1 )

	MyTable.GAME_OnHurtSomething = nil

	util_BlastDamage( self, self, vPos, MyTable.GRENADE_flRadius, MyTable.EXPLOSION_flDamage )

	local pEffectData = EffectData()
	pEffectData:SetOrigin( vPos )
	pEffectData:SetFlags( 128 )
	util_Effect( "Explosion", pEffectData )

	CEntity_Remove( self )
end
