// TODO: Rewrite this bullshit lol
// (Jk delete it and use a custom API in AT4)

AddCSLuaFile()
DEFINE_BASECLASS "base_point"

sound.Add {
	name = "BaseExplosionEffect.Sound",
	sound = {
		"ambient/explosions/explode_1.wav",
		"ambient/explosions/explode_2.wav",
		"ambient/explosions/explode_4.wav"
	},
	pitch = { 80, 120 },
	level = 150,
	channel = CHAN_STATIC
}

sound.Add {
	name = "BaseExplosionEffect.Water",
	sound = {
		"ambient/explosions/exp1.wav",
		"ambient/explosions/exp2.wav",
		"ambient/explosions/exp3.wav",
		"ambient/explosions/exp4.wav",
		"ambient/explosions/explode_5.wav",
		"ambient/explosions/explode_6.wav",
		"ambient/explosions/citadel_end_explosion1.wav",
		"ambient/explosions/citadel_end_explosion2.wav"
	},
	pitch = { 80, 120 },
	level = 150,
	channel = CHAN_STATIC
}

ENT.PrintName = "#env_explosion"

ENT.flMagnitude = 100

function ENT:KeyValue( Key, Value )
	Key = string.lower( Key )
	if Key == "imagnitude" || k == "magnitude" then self.flMagnitude = tonumber( v ) || 100 end
end
function ENT:AcceptInput( Key, _, _, Value )
	if string.lower( Key || "" ) == "explode" then
		self:Explode()
	end
end

// ENT.SMOKE_TRANSPARENCY = 200
// ENT.SMOKE_SPEED = .1
// ENT.SMOKE_TURN = 45

ENT.FIRE_SPEED = 100

local util_TraceLine, util_Effect, util_BlastDamage, util_ScreenShake = util.TraceLine, util.Effect, util.BlastDamage, util.ScreenShake

function ENT:Explode()
	self:EmitSound( self:WaterLevel() > 0 && "BaseExplosionEffect.Water" || "BaseExplosionEffect.Sound" )
	local flMagnitude = self.flMagnitude
	local flRange = flMagnitude * 3
	local flDist = flRange + 64
	local flDamage = flMagnitude * 64
	util_BlastDamage( self, GetOwner( self ), self:GetPos(), flDist, flDamage )
	for _ = 1, math.max( 5, flRange * .2 ) do // Effects
		local dir = VectorRand()
		local tr = util_TraceLine {
			start = self:GetPos() + dir * 50,
			endpos = self:GetPos() + dir * 50 + VectorRand() * math.Rand( 0, flRange ),
			mask = MASK_SOLID
		}
		local ed = EffectData()
		ed:SetOrigin( tr.HitPos - Vector( 0, 0, 24 ) )
		ed:SetNormal( VectorRand() )
		ed:SetFlags( 4 ) // A brighter kaboom
		util_Effect( "Explosion", ed )
	end
	for i = 1, math.max( 5, flRange * .1 ) do
		local dir = VectorRand()
		util.Decal( "Scorch", self:GetPos() + dir * 50, self:GetPos() + dir * 50 + VectorRand() * flRange )
	end
end
