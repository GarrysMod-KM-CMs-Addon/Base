local vGravity = Vector( 0, 0, -480 )
local vHeavyGravity = Vector( 0, 0, -580 )
local vMistGravity = Vector( 0, 0, -35 )

local Rand = math.Rand
local random = math.random

local tBloodMats = {}
for i = 1, 8 do
	tBloodMats[ i ] = CreateMaterial( "RedBloodGSW_Particle_" .. i, "UnlitGeneric", {
		[ "$basetexture" ] = "decals/blood" .. i,
		[ "$vertexcolor" ] = 1,
		[ "$vertexalpha" ] = 1,
		[ "$translucent" ] = 1
	} )
end

local function GetSpreadDir( vForward, vRight, vUp, flSpread, flVertMult, flDownBias )
	local flYaw = ( Rand( -.5, .5 ) + Rand( -.5, .5 ) ) * flSpread
	local flPitch = ( ( Rand( -.5, .5 ) + Rand( -.5, .5 ) ) * flSpread * flVertMult ) - flDownBias

	return ( vForward + flYaw * vRight + flPitch * vUp ):GetNormalized()
end

local function DropSettleCallback( pParticle, vHitPos, vHitNormal )
	pParticle:SetVelocity( vector_origin )
	pParticle:SetGravity( vector_origin )
	pParticle:SetStartLength( 0 )
	pParticle:SetEndLength( 0 )
	pParticle:SetRollDelta( 0 )
	pParticle:SetCollide( false )
end

function EFFECT:Init( pData )
	local vOrigin = pData:GetOrigin()
	local vNormal = pData:GetNormal()

	local aAim = vNormal:Angle()
	local vForward = aAim:Forward()
	local vRight = aAim:Right()
	local vUp = aAim:Up()

	local pEmitter = ParticleEmitter( vOrigin )
	if !IsValid( pEmitter ) then return end

	for i = 1, 14 do
		local vDir = GetSpreadDir( vForward, vRight, vUp, .5, .4, .06 )
		local pMist = pEmitter:Add( tBloodMats[ random( 1, 8 ) ], vOrigin + vNormal * 1.5 )

		if pMist then
			local flRed = 35 + random() * random() * 220
			pMist:SetVelocity( vDir * Rand( 45, 165 ) )
			pMist:SetDieTime( Rand( .28, .55 ) )
			pMist:SetStartAlpha( random( 110, 165 ) )
			pMist:SetEndAlpha( 0 )
			pMist:SetStartSize( Rand( 1.5, 3.2 ) )
			pMist:SetEndSize( Rand( 4.5, 8.5 ) )
			pMist:SetRoll( Rand( -180, 180 ) )
			pMist:SetRollDelta( Rand( -2.5, 2.5 ) )
			pMist:SetColor( flRed, random() * random() * flRed * .08, random() * random() * flRed * .07 )
			pMist:SetAirResistance( 85 )
			pMist:SetGravity( vMistGravity )
		end
	end

	for i = 1, 12 do
		local vDir = GetSpreadDir( vForward, vRight, vUp, .35, .32, .12 )
		local pFine = pEmitter:Add( tBloodMats[ random( 1, 8 ) ], vOrigin + vNormal * 2 )

		if pFine then
			local flRed = 30 + random() * random() * 225
			pFine:SetVelocity( vDir * Rand( 30, 420 ) )
			pFine:SetDieTime( Rand( 1.0, 2.0 ) )
			pFine:SetStartAlpha( 255 )
			pFine:SetEndAlpha( 0 )
			pFine:SetStartSize( Rand( 1.6, 3.2 ) )
			pFine:SetEndSize( Rand( 1.1, 2.0 ) )
			pFine:SetStartLength( Rand( 7, 15 ) )
			pFine:SetEndLength( Rand( 2, 5 ) )
			pFine:SetRoll( Rand( -180, 180 ) )
			pFine:SetRollDelta( Rand( -4, 4 ) )
			pFine:SetColor( flRed, random() * random() * flRed * .07, random() * random() * flRed * .06 )
			pFine:SetAirResistance( Rand( 55, 115 ) )
			pFine:SetGravity( vGravity )

			pFine:SetCollide( true )
			pFine:SetBounce( 0 )
			pFine:SetCollideCallback( DropSettleCallback )
		end
	end

	for i = 1, 6 do
		local vDir = GetSpreadDir( vForward, vRight, vUp, .55, .38, .22 )
		local pHeavy = pEmitter:Add( tBloodMats[ random( 1, 8 ) ], vOrigin + vNormal * 2 )

		if pHeavy then
			local flRed = 20 + random() * random() * 225
			pHeavy:SetVelocity( vDir * Rand( 15, 240 ) )
			pHeavy:SetDieTime( Rand( 1.4, 2.6 ) )
			pHeavy:SetStartAlpha( 255 )
			pHeavy:SetEndAlpha( 0 )
			pHeavy:SetStartSize( Rand( 2.4, 4.4 ) )
			pHeavy:SetEndSize( Rand( 2.0, 3.6 ) )
			pHeavy:SetStartLength( Rand( 4, 9 ) )
			pHeavy:SetEndLength( Rand( 2, 4 ) )
			pHeavy:SetRoll( Rand( -180, 180 ) )
			pHeavy:SetRollDelta( Rand( -3, 3 ) )
			pHeavy:SetColor( flRed, random() * random() * flRed * .06, random() * random() * flRed * .06 )
			pHeavy:SetAirResistance( Rand( 25, 70 ) )
			pHeavy:SetGravity( vHeavyGravity )

			pHeavy:SetCollide( true )
			pHeavy:SetBounce( 0 )
			pHeavy:SetCollideCallback( DropSettleCallback )
		end
	end

	pEmitter:Finish()
end

function EFFECT:Think() return false end

function EFFECT:Render() end
