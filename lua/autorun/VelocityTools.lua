function CalculateSimpleAccelerationAndDecelerationSet( vCurrent, vTarget, flAcceleration, flDeceleration, flDeltaTime )
	local vDesired = vTarget
	local vDelta = vDesired - vCurrent
	local flDist = vDelta:Length()

	if flDist <= 0 then return vDesired end

	local flStep = ( ( vDesired:LengthSqr() < vCurrent:LengthSqr() || vCurrent:Dot( vDesired ) < 0 ) && flDeceleration || flAcceleration ) * flDeltaTime

	if flDist <= flStep then return vDesired end

	return vCurrent + ( vDelta / flDist ) * flStep
end

function CalculateSimpleAccelerationAndDecelerationSetPlanar( vForward, vRight, vUp, vCurrent, vTarget, flTopSpeed, flAcceleration, flDeceleration, flDeltaTime )
	local flUpVel = vCurrent:Dot( vUp )
	local vCurrentPlanar = vCurrent - vUp * flUpVel

	local flSpeed = vTarget:Length()
	local vDesiredPlanar = vForward * vTarget:Dot( vForward ) + vRight * vTarget:Dot( vRight )
	if vDesiredPlanar:LengthSqr() > 0 then
		vDesiredPlanar:Normalize()
		vDesiredPlanar = vDesiredPlanar * flSpeed
	end

	local vDelta = vDesiredPlanar - vCurrentPlanar
	local flDist = vDelta:Length()

	local vResultPlanar
	if flDist <= 0 then
		vResultPlanar = vDesiredPlanar
	else
		local flStep = ( ( vDesiredPlanar:LengthSqr() < vCurrentPlanar:LengthSqr() || vCurrentPlanar:Dot( vDesiredPlanar ) < 0 ) && flDeceleration || flAcceleration ) * flDeltaTime
		vResultPlanar = flDist <= flStep && vDesiredPlanar || ( vCurrentPlanar + ( vDelta / flDist ) * flStep )
	end

	local flPlanarFrac = flTopSpeed > 0 && math.Clamp( vResultPlanar:Length() / flTopSpeed, 0, 1 ) || 0

	return vResultPlanar + vUp * flUpVel, flPlanarFrac
end

local function StepScalarRate( flCurrent, flDesired, flAcceleration, flDeceleration, flDeltaTime )
	local flDelta = flDesired - flCurrent
	local flDist = math.abs( flDelta )

	if flDist <= 0 then return flDesired end

	local bDecelerating = math.abs( flDesired ) < math.abs( flCurrent ) || ( flCurrent * flDesired ) < 0
	local flStep = ( bDecelerating && flDeceleration || flAcceleration ) * flDeltaTime

	if flDist <= flStep then return flDesired end

	return flCurrent + ( flDelta > 0 && flStep || -flStep )
end

// Aligns entity angles toward aTargetAngles with smooth angular acceleration, max turn speed, stopping dist, etc...
function CalculateAngularAccelerationAndDecelerationSet( aCurrent, aTarget, vCurrentAngVel, flMaxSpeed, flAcceleration, flDeceleration, flDeltaTime )
	local flPitchErr = math.AngleDifference( aTarget[ 1 ], aCurrent[ 1 ] )
	local flYawErr = math.AngleDifference( aTarget[ 2 ], aCurrent[ 2 ] )
	local flRollErr = math.AngleDifference( aTarget[ 3 ], aCurrent[ 3 ] )

	local function DesiredAxisRate( flErr )
		local flAbsErr = math.abs( flErr )
		if flAbsErr < .05 then return 0 end

		local flBrakeLimit = math.sqrt( 2 * flDeceleration * flAbsErr )
		local flSpeed = math.min( flMaxSpeed, flBrakeLimit )
		return flErr > 0 && flSpeed || -flSpeed
	end

	local flDesiredRoll = DesiredAxisRate( flRollErr )
	local flDesiredPitch = DesiredAxisRate( flPitchErr )
	local flDesiredYaw = DesiredAxisRate( flYawErr )

	return Vector(
		StepScalarRate( vCurrentAngVel[ 1 ], flDesiredRoll, flAcceleration, flDeceleration, flDeltaTime ),
		StepScalarRate( vCurrentAngVel[ 2 ], flDesiredPitch, flAcceleration, flDeceleration, flDeltaTime ),
		StepScalarRate( vCurrentAngVel[ 3 ], flDesiredYaw, flAcceleration, flDeceleration, flDeltaTime )
	)
end

// TODO: These are shitty wrappers, and they should go outta use!

// This should probably be reworked
function DEPRECATED_CalculateVelocity( vTarget, vPos, vCurrent, flSpeed, flAcceleration, flDeceleration /* UNUSED */, flFrameTime )
	local vDelta = vTarget - vPos
	local flDistance = vDelta:Length()
	if flDistance == 0 then return Vector() end
	local vDir = vDelta:GetNormalized()
	return vCurrent + vDir * math.Approach( vCurrent:Length(), math_min( flSpeed, ( flAcceleration * flDistance ) ^ .5 ), flAcceleration * ( flFrameTime || FrameTime() ) )
end

// Ditto
function DEPRECATED_CalculateAcceleration( vVelocity, vTarget, flAcceleration, flDeceleration /* UNUSED */, flFrameTime )
	local vDelta = vTarget - vVelocity
	local flDistance = vDelta:Length()
	if flDistance == 0 then return Vector() end
	return vDelta:GetNormalized() * math.min( flDistance, flAcceleration * ( flFrameTime || FrameTime() ) )
end
