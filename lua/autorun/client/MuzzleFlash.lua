local RENDERMODE_TRANSALPHA = RENDERMODE_TRANSALPHA
local ParticleEmitter = ParticleEmitter
local math_max = math.max
local math_Rand = math.Rand
local math_random = math.random
local VectorRand = VectorRand
local abs = math.abs
local vector_origin = vector_origin
local RealFrameTime = RealFrameTime

function CREATE_GENERIC_MUZZLEFLASH( EFFECT, FLASH )
	EFFECT.m_flLifeTime = math.huge
	
	function EFFECT:Init( pData )
		self:SetRenderMode( RENDERMODE_TRANSALPHA )

		local fGetPos/*, fGetAngles*/ = function() return vector_origin end//, function() return angle_zero end

		local v = pData:GetStart()
		local pEntity = pData:GetEntity()
	
		if !IsValid( pEntity ) then return end
	
		local pOwner = pEntity:GetOwner()
	
		local fGetMuzzleFlashPosition = pEntity.GetMuzzleFlashPosition
		local bCustomPosition = fGetMuzzleFlashPosition && fGetMuzzleFlashPosition( pEntity, FLASH.sName || "MuzzleFlashGeneric", iGetMaterialIndex )
		if bCustomPosition then
			local iGetMaterialIndex = pData:GetMaterialIndex()
			fGetPos = function()
				if !IsValid( pEntity ) then return vector_origin end
				return fGetMuzzleFlashPosition( pEntity, FLASH.sName || "MuzzleFlashGeneric", iGetMaterialIndex ) || vector_origin
			end
		end
	
		//	local fGetMuzzleFlashAngles = pEntity.GetMuzzleFlashAngles
		//	local bCustomAngles = fGetMuzzleFlashAngles && fGetMuzzleFlashAngles( pEntity, "MuzzleFlashGeneric", iGetMaterialIndex )
		//	if bCustomAngles then
		//		local iGetMaterialIndex = pData:GetMaterialIndex()
		//		fGetAngles = function()
		//			if !IsValid( pEntity ) then return angle_zero end
		//			return fGetMuzzleFlashAngles( pEntity, "MuzzleFlashGeneric", iGetMaterialIndex ) || angle_zero
		//		end
		//	end
	
		if !bCustomPosition && IsValid( pEntity ) then
			if IsValid( pOwner ) then
				local iAttachment = pData:GetAttachment()
				v = self:GetTracerShootPos( vector_origin, pEntity, iAttachment )
				fGetPos = function()
					if !IsValid( self ) then return vector_origin end
					return self:GetTracerShootPos( vector_origin, pEntity, iAttachment )
				end
			end
	
			if v == vector_origin then
				fGetPos = function()
					if !IsValid( pEntity ) then return vector_origin end
	
					// Render origin changes the "real" position of the entity on the client,
					// thus GetPos() and GetAngles() can be used to never worry about nil values
	
					//	local vRenderOrigin = pEntity:GetRenderOrigin()
					//	local aRenderAngles = pEntity:GetRenderAngles()
					//	if aRenderAngles then vRenderOrigin = vRenderOrigin + aRenderAngles:Forward() * 13 + aRenderAngles:Up() * 6 end

					local vRenderOrigin = pEntity:GetPos()
					local aRenderAngles = pEntity:GetAngles()
					vRenderOrigin = vRenderOrigin + aRenderAngles:Forward() * 13 + aRenderAngles:Up() * 6
	
					return vRenderOrigin
				end
			end
		end

		//	if !bCustomAngles then
		//		fGetAngles = function()
		//			if !IsValid( pOwner ) then return angle_zero end
		//			return pOwner:EyeAngles()
		//		end
		//	end
	
		self.m_pEntity = pEntity

		local vVelocity = IsValid( pOwner ) && pOwner:GetVelocity() || vector_origin
		local pEmitter = ParticleEmitter( fGetPos() )
		local flLifeTime = FLASH.flSingleLifeTime ||
		math_max( RealFrameTime() * 2.5, 1 / pData:GetMagnitude() ) // I call this one a flash guard :)
		* ( .5 + ( math_random() * math_random() ) ^ 1.5 * 1.5 )
		local flScale = ( FLASH.flScaleMain || 1 ) - ( FLASH.flScaleSubtract || .5 ) * math_random() ^ ( 1 + 1 / 3 )

		local bFirstPerson
		if pOwner == LocalPlayer() && !pOwner:ShouldDrawLocalPlayer() then
			bFirstPerson = true
			flScale = flScale * .3
		end
	
		local aAngles = pData:GetAngles()
		local vForward = aAngles:Forward()
		local vRight = aAngles:Right()
		local vUp = aAngles:Up()

		local flR, flG, flB = FLASH.flRed || 255, FLASH.flGreen || 180, FLASH.flBlue || 120

		for i = 1, 24 do
			local pPart = pEmitter:Add( "effects/muzzleflash" .. math_random( 1, 4 ), fGetPos() )
	
			local flResultingSpreadRight = ( math_Rand( -.5, .5 ) + math_Rand( -.5, .5 ) )
			local flResultingSpreadUp = ( math_Rand( -.5, .5 ) + math_Rand( -.5, .5 ) )
			local vAdd = ( vForward + flResultingSpreadRight * vRight + flResultingSpreadUp * vUp ):GetNormalized()
			pPart:SetVelocity( vAdd * ( .1 + .9 * ( .5 * ( 2 - abs( flResultingSpreadRight ) - abs( flResultingSpreadUp ) ) ) ^ 2 ) * flScale / flLifeTime * 48 )
			pPart.m_vOffset = Vector()
	
			pPart:SetDieTime( flLifeTime * math_Rand( 1, 1.25 ) )
			pPart:SetStartAlpha( 255 )
			pPart:SetEndAlpha( 0 )
			pPart:SetStartSize( math_Rand( 16, 20 ) * flScale )
			pPart:SetEndSize( math_Rand( 16, 20 ) * flScale )
			pPart:SetRoll( math_Rand( 180, 480 ) )
			pPart:SetRollDelta( math_Rand( -1, 1 ) )
			pPart:SetColor( flR, flG, flB )
			pPart:SetAirResistance( 140 )
	
			pPart:SetNextThink( CurTime() )
			pPart:SetThinkFunction( function()
				local vOffset = pPart.m_vOffset
				vOffset:Add( pPart:GetVelocity() * FrameTime() )
				local v = Vector( vOffset )
				//	v:Rotate( fGetAngles() )
				v:Add( fGetPos() )
				pPart:SetPos( v )
				pPart:SetNextThink( CurTime() )
			end )
		end
	
		for i = 1, 24 do
			local pPart = pEmitter:Add( "effects/muzzleflash" .. math_random( 1, 4 ), fGetPos() )
	
			local flResultingSpreadRight = ( math_Rand( -.5, .5 ) + math_Rand( -.5, .5 ) ) / 3
			local flResultingSpreadUp = ( math_Rand( -.5, .5 ) + math_Rand( -.5, .5 ) ) / 3
			local vAdd = ( vForward + flResultingSpreadRight * vRight + flResultingSpreadUp * vUp ):GetNormalized()
			pPart:SetVelocity( vAdd * ( .1 + .9 * ( .5 * ( 2 - abs( flResultingSpreadRight ) - abs( flResultingSpreadUp ) ) ) ^ 2 ) * flScale / flLifeTime * 48 )
			pPart.m_vOffset = Vector()
	
			pPart:SetDieTime( flLifeTime * math_Rand( 1, 1.25 ) )
			pPart:SetStartAlpha( 255 )
			pPart:SetEndAlpha( 0 )
			pPart:SetStartSize( math_Rand( 16, 20 ) * flScale )
			pPart:SetEndSize( math_Rand( 16, 20 ) * flScale )
			pPart:SetRoll( math_Rand( 180, 480 ) )
			pPart:SetRollDelta( math_Rand( -1, 1 ) )
			pPart:SetColor( flR, flG, flB )
			pPart:SetAirResistance( 140 )
	
			pPart:SetNextThink( CurTime() )
			pPart:SetThinkFunction( function()
				local vOffset = pPart.m_vOffset
				vOffset:Add( pPart:GetVelocity() * FrameTime() )
				local v = Vector( vOffset )
				//	v:Rotate( fGetAngles() )
				v:Add( fGetPos() )
				pPart:SetPos( v )
				pPart:SetNextThink( CurTime() )
			end )
		end
	
		for i = 1, 6 do
			local pPart = pEmitter:Add( bFirstPerson && "MuzzleFlashHeatHazeView" || "MuzzleFlashHeatHazeWorld", fGetPos() )
		
			local flResultingSpreadRight = ( math_Rand( -.5, .5 ) + math_Rand( -.5, .5 ) )
			local flResultingSpreadUp = ( math_Rand( -.5, .5 ) + math_Rand( -.5, .5 ) )
			local vAdd = ( vForward + flResultingSpreadRight * vRight + flResultingSpreadUp * vUp ):GetNormalized()
			pPart:SetVelocity( vAdd / math_max( .1, abs( flResultingSpreadRight ) + abs( flResultingSpreadUp ) ) * flScale / flLifeTime * 4 )
			pPart.m_vOffset = Vector()
		
			pPart:SetDieTime( flLifeTime * math_Rand( 2, 5 ) )
			pPart:SetStartAlpha( 0 )
			pPart:SetEndAlpha( 255 )
			pPart:SetStartSize( math_Rand( 32, 48 ) * flScale )
			pPart:SetEndSize( 0 )
			pPart:SetRoll( math_Rand( 180, 480 ) )
			pPart:SetRollDelta( math_Rand( -3, 3 ) )
			pPart:SetColor( flR, flG, flB )
			pPart:SetAirResistance( 140 )
		
			pPart:SetNextThink( CurTime() )
			pPart:SetThinkFunction( function()
				local vOffset = pPart.m_vOffset
				vOffset:Add( pPart:GetVelocity() * FrameTime() )
				local v = Vector( vOffset )
				//	v:Rotate( fGetAngles() )
				v:Add( fGetPos() )
				pPart:SetPos( v )
				pPart:SetNextThink( CurTime() )
			end )
		end

		self.m_flLifeTime = CurTime() + flLifeTime * 5
	
		pEmitter:Finish()
	end
	
	function EFFECT:Render() end
	function EFFECT:Think() return CurTime() <= self.m_flLifeTime end
end
