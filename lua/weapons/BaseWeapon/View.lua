local min = math.min
local exp = math.exp

local function FRILerpRate( flRate, flFrameTime ) return min( 1, 1 - exp( -flRate * flFrameTime ) ) end

local CEntity = FindMetaTable "Entity"
local CPlayer = FindMetaTable "Player"

local CEntity_GetTable = CEntity.GetTable
local CEntity_IsOnGround = CEntity.IsOnGround
local CEntity_GetNW2Bool = CEntity.GetNW2Bool
local math_Clamp = math.Clamp
local CPlayer_KeyDown = CPlayer.KeyDown
local CEntity_GetVelocity = CEntity.GetVelocity
local CPlayer_GetRunSpeed = CPlayer.GetRunSpeed
local CPlayer_GetWalkSpeed = CPlayer.GetWalkSpeed
local CPlayer_Crouching = CPlayer.Crouching
local CPlayer_InVehicle = CPlayer.InVehicle
local CPlayer_IsSprinting = CPlayer.IsSprinting
local CPlayer_KeyDown = CPlayer.KeyDown

local vFinal, vFinalVel = Vector(), Vector()
local vFinalAngle, vFinalAngleVel = Vector(), Vector()

local vTarget = Vector()
local vTargetAngle = Vector()

local vViewFinal, vViewFinalVel = Vector(), Vector()
local vViewFinalAngle, vViewFinalAngleVel = Vector(), Vector()

local vBezier = Vector()
local vBezierAngle = Vector()

local vInstantTarget, vInstantTargetAngle = Vector(), Vector()
local vFinalRatherQuick, vFinalRatherQuickAngle = Vector(), Vector()
local vFinalRatherQuickVel, vFinalRatherQuickAngleVel = Vector(), Vector()
local vTargetRatherQuick, vTargetRatherQuickAngle = Vector(), Vector()

local vViewFinalRatherQuick, vViewFinalRatherQuickVel = Vector(), Vector()
local vViewFinalRatherQuickAngle, vViewFinalRatherQuickAngleVel = Vector(), Vector()
local vViewTargetRatherQuick, vViewTargetRatherQuickAngle = Vector(), Vector()

local vViewFinalAdd, vViewFinalAddVel = Vector(), Vector()
local vViewTargetAdd = Vector(), Vector()

local random = math.random
local Rand = math.Rand

local MIN_SHAKE_DELAY, MAX_SHAKE_DELAY = .05, .1

WEAPON_SWAY = Vector()
WEAPON_SWAY_CAM = Vector()
WEAPON_SWAY_CAM_SHORT = Vector()

local flLandTime, flJumpTime = 0, 0
SWEP.flSwayStabilizer = .415
SWEP.ViewModelFOV = 1 // This is handled dynamically
SWEP.flViewModelX = 0
SWEP.flViewModelY = 0
SWEP.flViewModelZ = 0
SWEP.vViewModelAim = false
SWEP.vViewModelAimAngle = false
SWEP.flSwayScale = 10
SWEP.flSway = 4
SWEP.SwayScale = 0
SWEP.BobScale = 0

SWEP.WPN_SHOOT = WPN_RIFLE
SWEP.WPN_COVER = WPN_RIFLE

//	local WEAPON_SPRINT_DEFAULT = Vector( 1.228, 1.358, -.94 )
//	local WEAPON_SPRINT_DEFAULT_ANGLE = Vector( -10.554, 34.167, -20 )

local WEAPON_SPRINT_RIFLE_DEFAULT = Vector( -2, 4, -2 )
local WEAPON_SPRINT_RIFLE_DEFAULT_ANGLE = Vector( -10, 30, -30 )

local WEAPON_SPRINT_RIFLEUP_DEFAULT = Vector( -3, 4, -3 )
local WEAPON_SPRINT_RIFLEUP_DEFAULT_ANGLE = Vector( 2, 35, -10 )

local WEAPON_SPRINT_SNIPER_DEFAULT = Vector( -2, 4, -2 )
local WEAPON_SPRINT_SNIPER_DEFAULT_ANGLE = Vector( -10, 30, -30 )

local WEAPON_SPRINT_PISTOL_DEFAULT = Vector( 0, 2, -4 )
local WEAPON_SPRINT_PISTOL_DEFAULT_ANGLE = Vector( -16, 0, -22.5 )

SWEP.flAimMultiplier = 1
SWEP.flFoV = UNIVERSAL_FOV
SWEP.flLastEyeYaw = 0
SWEP.flBobScale = 1
SWEP.flAimSway = 1 / 3
SWEP.flPartiallyModeledAimSway = 1 / 3
SNIPER_AIMING_MULTIPLIER = .5
SNIPER_AIMING_SWAY_MULTIPLIER = .5
local SPRING_STIFFNESS_CURRENT, SPRING_DAMPING_CURRENT
local SPRING_CAMERA_STIFFNESS_CURRENT, SPRING_CAMERA_DAMPING_CURRENT
local math_cos = math.cos
local math_sin = math.sin
local math_abs = math.abs
local math_exp = math.exp
local math_AngleDifference = math.AngleDifference
local math_NormalizeAngle = math.NormalizeAngle
local CEntity_WaterLevel = CEntity.WaterLevel
local CPlayer_GetWalkSpeed = CPlayer.GetWalkSpeed
local CPlayer_InVehicle = CPlayer.InVehicle
local bOnGroundLast
local math_Remap = math.Remap

function SWEP:AdjustMouseSensitivity()
	local f = CEntity_GetTable( self ).flFoV
	if f then f = f / UNIVERSAL_FOV end
	return f
end

local CPlayer_IsSprinting = CPlayer.IsSprinting
local CPlayer_Crouching = CPlayer.Crouching
local CEntity_GetNW2Int = CEntity.GetNW2Int
local function BezierY( f, a, b, c )
	f = f * 3.2258
	return ( 1 - f ) ^ 2 * a + 2 * ( 1 - f ) * f * b + ( f ^ 2 ) * c
end
local util_TraceLine = util.TraceLine
local flLastCalcViewCall = 0

local flRecoilCameraShakeLerped = 0

local vActualCameraSway, vActualCameraSwayShort = Vector(), Vector()

local aLastView = Angle()

local aLastEyeAnglesInternal = Angle()

local TimeScale = TimeScale

function SWEP:CalcView( ply, pos, ang )
	SPRING_CAMERA_STIFFNESS_CURRENT = 400
	SPRING_CAMERA_DAMPING_CURRENT = -30

	local MyTable = CEntity_GetTable( self )

	local f = SysTime()
	local flFrameTime = ( f - flLastCalcViewCall ) * TimeScale()
	flLastCalcViewCall = f

	vTarget, vTargetAngle = Vector(), Vector()
	vViewTargetRatherQuick, vViewTargetRatherQuickAngle = Vector(), Vector()
	vViewTargetAdd:Zero()

	local bSprinting = CEntity_IsOnGround( ply ) && !CEntity_GetNW2Bool( ply, "CTRL_bSliding" ) && CEntity_GetNW2Bool( ply, "CTRL_bSprinting" )

	// TODO: Springs for sway, maybe?
	// EDIT: Yeah we definitely need springs but I'm too lazy to add them rn
	if !cvars.Bool "developer" then
		WEAPON_SWAY_CAM[ 1 ] = WEAPON_SWAY_CAM[ 1 ] - math_NormalizeAngle( ang[ 1 ] - aLastEyeAnglesInternal[ 1 ] )
		WEAPON_SWAY_CAM[ 2 ] = WEAPON_SWAY_CAM[ 2 ] - math_NormalizeAngle( ang[ 2 ] - aLastEyeAnglesInternal[ 2 ] )
		WEAPON_SWAY_CAM[ 3 ] = WEAPON_SWAY_CAM[ 3 ] - math_NormalizeAngle( ang[ 2 ] - aLastEyeAnglesInternal[ 2 ] ) * .1

		local f = .1 + .4 * MyTable.flAimMultiplier
		WEAPON_SWAY_CAM_SHORT[ 1 ] = WEAPON_SWAY_CAM_SHORT[ 1 ] - math_NormalizeAngle( ang[ 1 ] - aLastEyeAnglesInternal[ 1 ] ) * f
		WEAPON_SWAY_CAM_SHORT[ 2 ] = WEAPON_SWAY_CAM_SHORT[ 2 ] - math_NormalizeAngle( ang[ 2 ] - aLastEyeAnglesInternal[ 2 ] ) * f

		WEAPON_SWAY_CAM_SHORT[ 3 ] = WEAPON_SWAY_CAM_SHORT[ 3 ] - math_NormalizeAngle( ang[ 2 ] - aLastEyeAnglesInternal[ 2 ] ) * .1

		aLastEyeAnglesInternal:Set( ang )

		local bSniping = MyTable.bSniper && MyTable.flAimMultiplier <= ( MyTable.flSniperAimingMultiplier || SNIPER_AIMING_MULTIPLIER )

		local flLerpSpeed = FRILerpRate( 10, flFrameTime )

		if MyTable.__VIEWMODEL_FULLY_MODELED__ then
			f = .25 + 2.5 * MyTable.flAimMultiplier
			WEAPON_SWAY_CAM_SHORT[ 1 ] = Lerp( flLerpSpeed, math_Clamp( WEAPON_SWAY_CAM_SHORT[ 1 ], -f, f ), 0 )
			WEAPON_SWAY_CAM_SHORT[ 2 ] = Lerp( flLerpSpeed, math_Clamp( WEAPON_SWAY_CAM_SHORT[ 2 ], -2, 2 ), 0 )
		else
			f = .5 + 2.25 * MyTable.flAimMultiplier
			WEAPON_SWAY_CAM_SHORT[ 1 ] = Lerp( flLerpSpeed, math_Clamp( WEAPON_SWAY_CAM_SHORT[ 1 ], -f, f ), 0 )
			WEAPON_SWAY_CAM_SHORT[ 2 ] = Lerp( flLerpSpeed, math_Clamp( WEAPON_SWAY_CAM_SHORT[ 2 ], -f, f ), 0 )
		end

		WEAPON_SWAY_CAM_SHORT[ 3 ] = Lerp( FRILerpRate( 5, flFrameTime ), math_Clamp( WEAPON_SWAY_CAM_SHORT[ 3 ], -20, 20 ), 0 )

		if bSniping then
			flLerpSpeed = FRILerpRate( 5, flFrameTime )

			WEAPON_SWAY_CAM[ 1 ] = Lerp( flLerpSpeed, math_Clamp( WEAPON_SWAY_CAM[ 1 ], -5, 5 ), 0 )
			WEAPON_SWAY_CAM[ 2 ] = Lerp( flLerpSpeed, math_Clamp( WEAPON_SWAY_CAM[ 2 ], -5, 5 ), 0 )
		elseif bSprinting then
			flLerpSpeed = FRILerpRate( math_Clamp( ( ( math_abs( WEAPON_SWAY_CAM[ 1 ] ) + math_abs( WEAPON_SWAY_CAM[ 2 ] ) ) ) / 1.5, 0, 25 ), flFrameTime )

			WEAPON_SWAY_CAM[ 1 ] = Lerp( flLerpSpeed, math_Clamp( WEAPON_SWAY_CAM[ 1 ], -11.25, 11.25 ), 0 )
			WEAPON_SWAY_CAM[ 2 ] = Lerp( flLerpSpeed, math_Clamp( WEAPON_SWAY_CAM[ 2 ], -11.25, 11.25 ), 0 )
		else
			flLerpSpeed = FRILerpRate( math_Clamp( ( math_abs( WEAPON_SWAY_CAM[ 1 ] ) + math_abs( WEAPON_SWAY_CAM[ 2 ] ) ), 0, 25 ) * random() * random() * .5, flFrameTime )

			local f = CurTime() > MyTable.flReloadTime && 11.25 || 1

			WEAPON_SWAY_CAM[ 1 ] = Lerp( flLerpSpeed, math_Clamp( WEAPON_SWAY_CAM[ 1 ], -f, f ), 0 )
			WEAPON_SWAY_CAM[ 2 ] = Lerp( flLerpSpeed, math_Clamp( WEAPON_SWAY_CAM[ 2 ], -15, 15 ), 0 )
		end

		WEAPON_SWAY_CAM[ 3 ] = Lerp( FRILerpRate( 1, flFrameTime ), math_Clamp( WEAPON_SWAY_CAM[ 3 ], -10, 10 ), 0 )

		flLerpSpeed = FRILerpRate( 7.5, flFrameTime )

		vActualCameraSway[ 1 ] = Lerp( flLerpSpeed, vActualCameraSway[ 1 ], WEAPON_SWAY_CAM[ 1 ] )
		vActualCameraSway[ 2 ] = Lerp( flLerpSpeed, vActualCameraSway[ 2 ], WEAPON_SWAY_CAM[ 2 ] )
		vActualCameraSway[ 3 ] = Lerp( flLerpSpeed, vActualCameraSway[ 3 ], WEAPON_SWAY_CAM[ 3 ] )

		vActualCameraSwayShort[ 1 ] = Lerp( flLerpSpeed, vActualCameraSwayShort[ 1 ], WEAPON_SWAY_CAM_SHORT[ 1 ] )
		vActualCameraSwayShort[ 2 ] = Lerp( flLerpSpeed, vActualCameraSwayShort[ 2 ], WEAPON_SWAY_CAM_SHORT[ 2 ] )
		vActualCameraSwayShort[ 3 ] = Lerp( flLerpSpeed, vActualCameraSwayShort[ 3 ], WEAPON_SWAY_CAM_SHORT[ 3 ] )

		ang[ 1 ] = ang[ 1 ] + vActualCameraSway[ 1 ]
		ang[ 2 ] = ang[ 2 ] + vActualCameraSway[ 2 ]
		ang[ 3 ] = ang[ 3 ] + vActualCameraSway[ 3 ]

		vTarget[ 3 ] = vTarget[ 3 ] + WEAPON_SWAY_CAM_SHORT[ 1 ]
		vTarget[ 2 ] = vTarget[ 2 ] + WEAPON_SWAY_CAM_SHORT[ 2 ]
		ang[ 3 ] = ang[ 3 ] + WEAPON_SWAY_CAM_SHORT[ 3 ]
	end

	if CEntity_IsOnGround( ply ) then
		if bSprinting then
			local flVelocity = CEntity_GetVelocity( ply ):Length()
			if flVelocity > 10 then
				SPRING_CAMERA_STIFFNESS_CURRENT = SPRING_CAMERA_STIFFNESS_CURRENT * 4

				local f = min( 1, flVelocity / CPlayer_GetRunSpeed( ply ) ) * MyTable.flBobScale

				local flBreathe = RealTime() * 18

				vViewTargetAdd[ 2 ] = vViewTargetAdd[ 2 ] + math_sin( flBreathe * .5 ) * f * 4
				vViewTargetAdd[ 3 ] = vViewTargetAdd[ 3 ] + ( 1 - math_abs( math_sin( flBreathe * .5 ) ) ) * f * 4

				vTargetAngle[ 1 ] = vTargetAngle[ 1 ] + math_cos( flBreathe ) * ( 1 + 1 / 3 ) * f
				vTargetAngle[ 2 ] = vTargetAngle[ 2 ] + math_sin( flBreathe * .5 ) * ( 1 + 1 / 3 ) * f
				vTargetAngle[ 3 ] = vTargetAngle[ 3 ] + math_cos( flBreathe * .5 ) * ( 1 + 1 / 3 ) * f
			end
		else
			local flVelocity = CEntity_GetVelocity( ply ):Length()
			if flVelocity > 10 then
				local f = min( 1, flVelocity / CPlayer_GetWalkSpeed( ply ) ) * MyTable.flBobScale

				local flBreathe = RealTime() * 12
				local flBreatheFast = RealTime() * 14

				local flMult = MyTable.flAimMultiplier * f

				vViewTargetAdd[ 2 ] = vViewTargetAdd[ 2 ] + math_sin( flBreathe * .5 ) * f * 2 * flMult
				vViewTargetAdd[ 3 ] = vViewTargetAdd[ 3 ] + ( 1 - math_abs( math_sin( flBreathe * .5 ) ) ) * f * 2 * flMult

				vTargetAngle:Add( Vector( math_sin( flBreathe ), math_cos( flBreathe * .5 ), math_sin( flBreathe * .5 ) ) * ( flMult * .5 ) )

				f = f * ( 1 - MyTable.flAimMultiplier ) * 1 / 3
				vTarget:Add( Vector( 0, -math_sin( flBreatheFast * .5 ) * 2 / 3, ( math_abs( math_cos( flBreatheFast * .5 ) ) - .5 ) ) * f )
				vTargetAngle:Add( Vector( math_sin( flBreatheFast ) * -2, 0, math_cos( flBreatheFast * .5 ) ) * f )
			end

			// TODO: IIRC humans make a liiittle more movements when moving around
			//	// Technically, you're bracing your head for the move, not bobbing in that direction
			//	if CPlayer_KeyDown( ply, IN_MOVELEFT ) then
			//		vTargetAngle[ 3 ] = vTargetAngle[ 3 ] - 3 // * flVelocity / CPlayer_GetWalkSpeed( ply )
			//	elseif CPlayer_KeyDown( ply, IN_MOVERIGHT ) then
			//		vTargetAngle[ 3 ] = vTargetAngle[ 3 ] + 3 // * flVelocity / CPlayer_GetWalkSpeed( ply )
			//	end
		end
	end

	local p = CEntity_GetNW2Int( ply, "CTRL_Peek" )
	if p == COVER_FIRE_LEFT then
		vTargetAngle[ 3 ] = vTargetAngle[ 3 ] - 3
	elseif p == COVER_FIRE_RIGHT then
		vTargetAngle[ 3 ] = vTargetAngle[ 3 ] + 3
	elseif p == COVER_BLINDFIRE_LEFT then
		vTargetAngle[ 3 ] = vTargetAngle[ 3 ] - 5
	elseif p == COVER_BLINDFIRE_RIGHT then
		vTargetAngle[ 3 ] = vTargetAngle[ 3 ] + 5
	end

	local pViewModel = ply:GetViewModel()
	if IsValid( pViewModel ) then
		local t = VIEWMODEL_CAMERA_ANIMATIONS[ pViewModel:GetModel() ]
		if t then
			local f = t[ pViewModel:GetSequenceName( pViewModel:GetSequence() ) ]
			if f then
				f( pViewModel, vTarget, vTargetAngle )
			end
		end
	end

	vViewTargetRatherQuick:Add( vBezier )
	vViewTargetRatherQuickAngle:Add( vBezierAngle )

	vViewFinalAddVel = vViewFinalAddVel + ( vViewTargetAdd - vViewFinalAdd ) * SPRING_CAMERA_STIFFNESS_CURRENT * flFrameTime
	vViewFinalAddVel = vViewFinalAddVel * math_exp( SPRING_CAMERA_DAMPING_CURRENT * flFrameTime )
	vViewFinalAdd = vViewFinalAdd + vViewFinalAddVel * flFrameTime

	pos:Add( vViewFinalAdd[ 1 ] * ang:Forward() )
	pos:Add( vViewFinalAdd[ 2 ] * ang:Right() )
	pos:Add( vViewFinalAdd[ 3 ] * ang:Up() )

	vViewFinalVel = vViewFinalVel + ( vTarget - vViewFinal ) * SPRING_CAMERA_STIFFNESS_CURRENT * flFrameTime
	vViewFinalVel = vViewFinalVel * math_exp( SPRING_CAMERA_DAMPING_CURRENT * flFrameTime )
	vViewFinal = vViewFinal + vViewFinalVel * flFrameTime

	vViewFinalAngleVel = vViewFinalAngleVel + ( vTargetAngle - vViewFinalAngle ) * SPRING_CAMERA_STIFFNESS_CURRENT * flFrameTime
	vViewFinalAngleVel = vViewFinalAngleVel * math_exp( SPRING_CAMERA_DAMPING_CURRENT * flFrameTime )
	vViewFinalAngle = vViewFinalAngle + vViewFinalAngleVel * flFrameTime

	ang:RotateAroundAxis( ang:Right(), vViewFinalAngle[ 1 ] )
	ang:RotateAroundAxis( ang:Up(), vViewFinalAngle[ 2 ] )
	ang:RotateAroundAxis( ang:Forward(), vViewFinalAngle[ 3 ] )

	pos:Add( vViewFinal[ 1 ] * ang:Forward() )
	pos:Add( vViewFinal[ 2 ] * ang:Right() )
	pos:Add( vViewFinal[ 3 ] * ang:Up() )

	vViewFinalRatherQuickVel = vViewFinalRatherQuickVel + ( vViewTargetRatherQuick - vViewFinalRatherQuick ) * SPRING_CAMERA_STIFFNESS_CURRENT * 2 * flFrameTime
	vViewFinalRatherQuickVel = vViewFinalRatherQuickVel * math_exp( SPRING_CAMERA_DAMPING_CURRENT * flFrameTime )
	vViewFinalRatherQuick = vViewFinalRatherQuick + vViewFinalRatherQuickVel * flFrameTime

	vViewFinalRatherQuickAngleVel = vViewFinalRatherQuickAngleVel + ( vViewTargetRatherQuickAngle - vViewFinalRatherQuickAngle ) * SPRING_CAMERA_STIFFNESS_CURRENT * 2 * flFrameTime
	vViewFinalRatherQuickAngleVel = vViewFinalRatherQuickAngleVel * math_exp( SPRING_CAMERA_DAMPING_CURRENT  * flFrameTime )
	vViewFinalRatherQuickAngle = vViewFinalRatherQuickAngle + vViewFinalRatherQuickAngleVel * flFrameTime

	ang:RotateAroundAxis( ang:Right(), vViewFinalRatherQuickAngle[ 1 ] )
	ang:RotateAroundAxis( ang:Up(), vViewFinalRatherQuickAngle[ 2 ] )
	ang:RotateAroundAxis( ang:Forward(), vViewFinalRatherQuickAngle[ 3 ] )

	pos:Add( vViewFinalRatherQuick[ 1 ] * ang:Forward() )
	pos:Add( vViewFinalRatherQuick[ 2 ] * ang:Right() )
	pos:Add( vViewFinalRatherQuick[ 3 ] * ang:Up() )

	local flMultiplier = MyTable.flAimMultiplier || 0
	if MyTable.bSniper && flMultiplier <= ( MyTable.flSniperAimingMultiplier || SNIPER_AIMING_MULTIPLIER ) && !MyTable.bSniperNoSway then
		flMultiplier = ( MyTable.flSniperAimingSwayMultiplier || SNIPER_AIMING_SWAY_MULTIPLIER )
	else flMultiplier = 0 end

	local flSway = MyTable.flSway * flMultiplier
	local flSwayNeg = -flSway

	ang:RotateAroundAxis( ang:Right(), -math_Clamp( flSway * WEAPON_SWAY[ 1 ] / MyTable.flSwayScale, flSwayNeg, flSway ) )
	ang:RotateAroundAxis( ang:Up(), -math_Clamp( flSwayNeg * WEAPON_SWAY[ 2 ] / MyTable.flSwayScale, flSwayNeg, flSway ) )

	local flSwayVector = flSway * MyTable.flSwayStabilizer
	local flSwayVectorNeg = -flSwayVector

	pos:Sub( math_Clamp( ( flSwayVectorNeg * WEAPON_SWAY[ 1 ] / MyTable.flSwayScale ), flSwayVectorNeg, flSwayVector ) * ang:Up() )
	pos:Sub( math_Clamp( ( flSwayVectorNeg * WEAPON_SWAY[ 2 ] / MyTable.flSwayScale ), flSwayVectorNeg, flSwayVector ) * ang:Right() )

	local flRecoilCameraShake = MyTable.flRecoilCameraShake

	local flDelay = math_Clamp( MyTable.Primary_flDelay, MIN_SHAKE_DELAY, MAX_SHAKE_DELAY )

	flRecoilCameraShakeLerped = Lerp( FRILerpRate( 100000 / flDelay, flFrameTime ), flRecoilCameraShakeLerped, flRecoilCameraShake )

	ang[ 3 ] = ang[ 3 ] + math_sin( RealTime() * ( 2 * math.pi ) / flDelay ) * flRecoilCameraShakeLerped * MyTable.flRecoil ^ .5 * 2

	MyTable.flRecoilCameraShake = Lerp( FRILerpRate( 1 / flDelay, flFrameTime ), flRecoilCameraShake, 0 )

	local flMultiplierShake = 1 + math.abs( math_sin( RealTime() * ( 2 * math.pi ) / flDelay ) ) * .06 * flRecoilCameraShakeLerped * MyTable.flRecoil ^ .5 * 2

	aLastView:Set( ang )

	local v = MyTable.flCustomZoomFoV
	if v then
		if MyTable.bSniper then
			local f = MyTable.flAimMultiplier <= ( MyTable.flSniperAimingMultiplier || SNIPER_AIMING_MULTIPLIER ) && v || UNIVERSAL_FOV
			MyTable.flFoV = f * flMultiplierShake
			return pos, ang, f
		else
			local f = math_Remap( MyTable.flAimMultiplier, 1, 0, UNIVERSAL_FOV, v )
			MyTable.flFoV = f * flMultiplierShake
			return pos, ang, f
		end
	end

	local f = math_Remap( MyTable.flAimMultiplier, 1, 0, UNIVERSAL_FOV, UNIVERSAL_FOV * .9 ) * flMultiplierShake
	MyTable.flFoV = f
	return pos, ang, f
end

SWEP.flViewModelSprint = 0

local COVER_BLINDFIRE_LEFT_POSE = Vector( 0, -7, 2 )
local COVER_BLINDFIRE_LEFT_POSE_ANGLE = Vector( 0, 0, -30 )

local COVER_BLINDFIRE_RIGHT_POSE = Vector( 0, 2, 1.5 )
local COVER_BLINDFIRE_RIGHT_POSE_ANGLE = Vector( 0, 0, 15 )

local COVER_BLINDFIRE_UP_POSE = Vector( -4, 1.8, 2 )
local COVER_BLINDFIRE_UP_POSE_ANGLE = Vector( 0, 0, -50 )

local math_Approach = math.Approach
local flLastCalcViewModelViewCall = SysTime()

local SPRINT_ANIMATION_VIEWMODEL = {
	[ WPN_PISTOL ] = function( MyTable, f, flViewModelSprint )
		local flBreathe = RealTime() * 8

		vTarget:Add( MyTable.vSprint || WEAPON_SPRINT_PISTOL_DEFAULT * flViewModelSprint )
		vTargetAngle:Add( MyTable.vSprintAngle || WEAPON_SPRINT_PISTOL_DEFAULT_ANGLE * flViewModelSprint )

		vTarget:Add( Vector( math_cos( flBreathe ) * -1, 2, math_cos( flBreathe ) * -2 + math_cos( RealTime() * 10 ) * 2 ) * flViewModelSprint )
		vTargetAngle:Add( Vector( math_cos( flBreathe ) * 22.5, math_cos( flBreathe ) * 11.25, 0 ) * flViewModelSprint )
	end,

	[ WPN_RIFLE ] = function( MyTable, f, flViewModelSprint )
		local flBreathe = RealTime() * 18
		vTarget = vTarget + ( ( MyTable.vSprint || WEAPON_SPRINT_RIFLE_DEFAULT ) + Vector( 0, ( ( math_cos( flBreathe * .5 ) + 1 ) * 1.25 ) * f, -math_cos( flBreathe ) * f ) ) * flViewModelSprint
		vTargetAngle = vTargetAngle + ( ( MyTable.vSprintAngle || WEAPON_SPRINT_RIFLE_DEFAULT_ANGLE ) + Vector( ( ( math_cos( flBreathe * .5 ) + 1 ) * -2.5 ) * f, ( ( math_cos( flBreathe * .5 ) + 1 ) * 7.5 ) * f ) ) * flViewModelSprint
	end,

	[ WPN_RIFLEUP ] = function( MyTable, f, flViewModelSprint )
		local flBreathe = RealTime() * 18
		vTarget = vTarget + ( ( MyTable.vSprint || WEAPON_SPRINT_RIFLEUP_DEFAULT ) + Vector( 0, ( math_cos( flBreathe * .5 ) * 1.25 ) * f, -math_cos( flBreathe ) * f ) ) * flViewModelSprint
		vTargetAngle = vTargetAngle + ( ( MyTable.vSprintAngle || WEAPON_SPRINT_RIFLEUP_DEFAULT_ANGLE ) + Vector( ( ( math_cos( flBreathe * .5 ) + 1 ) * -2.5 ) * f, ( math_cos( flBreathe * .5 ) * 7.5 ) * f ) ) * flViewModelSprint
	end,

	[ WPN_SNIPER ] = function( MyTable, f, flViewModelSprint )
		local flBreathe = RealTime() * 18
		vTarget = vTarget + ( ( MyTable.vSprint || WEAPON_SPRINT_SNIPER_DEFAULT ) + Vector( 0, ( ( math_cos( flBreathe * .5 ) + 1 ) * 1.25 ) * f, -math_cos( flBreathe ) * f ) ) * flViewModelSprint
		vTargetAngle = vTargetAngle + ( ( MyTable.vSprintAngle || WEAPON_SPRINT_SNIPER_DEFAULT_ANGLE ) + Vector( ( ( math_cos( flBreathe * .5 ) + 1 ) * -2.5 ) * f, ( ( math_cos( flBreathe * .5 ) + 1 ) * 7.5 ) * f ) ) * flViewModelSprint
	end
}


local COVER_CENTER = Vector( -20, 0, -8 )
local COVER_CENTER_ANGLE = Vector( 70, 5, 10 )

local COVER_LEFT = Vector( -20, 6.5, -8 )
local COVER_LEFT_ANGLE = Vector( 70, 5, 25 )

local COVER_RIGHT = Vector( -20, -8, -8 )
local COVER_RIGHT_ANGLE = Vector( 70, 0, -10 )


local COVER_CENTER_ALT = Vector( -15.2, -9, -12 )
local COVER_CENTER_ALT_ANGLE = Vector( 50, 0, -20 )

local COVER_LEFT_ALT = Vector( -11.3, -10, -9 )
local COVER_LEFT_ALT_ANGLE = Vector( 50, -15, -45 )

local COVER_RIGHT_ALT = Vector( -12.8, -14, -5 )
local COVER_RIGHT_ALT_ANGLE = Vector( 50, 15, -40 )


local math_max = math.max

//	local flAimingRecoilBack, flAimingRecoilBackLerped = 0, 0
//	local flAimingRecoilPitchTurn, flAimingRecoilPitchTurnLerped = 0, 0
//	local flAimingRecoilYawTurn, flAimingRecoilYawTurnLerped = 0, 0
//	
//	local flHipRecoilBack, flHipRecoilBackLerped = 0, 0
//	
local flHipRecoilRollTurn, flHipRecoilRollTurnLerped = 0, 0

local flHipRecoilPitchTurn, flHipRecoilPitchTurnLerped = 0, 0
local flHipRecoilYawTurn, flHipRecoilYawTurnLerped = 0, 0

local flRecoilPistolJump, flRecoilPistolJumpLerped = 0, 0
local flAimingRecoilPistolJump, flAimingRecoilPistolJumpLerped = 0, 0

include "Springs.lua"

local pRecoilKickSpring = CreateImportantSpring( 40, 1 )
local pRecoilVectorSpring = CreateImportantSpring( 40, 1 )
local pRecoilAngleSpring = CreateImportantSpring( 80, 1 )

local vRecoilKickTarget = Vector()
local vRecoilVectorTarget = Vector()
local aRecoilAngleTarget = Angle()
local flRecoilResetSpeed = 1

// TODO: Affect the camera with recoil
local tApplyRecoil = {
	[ WPN_RIFLE ] = function( MyTable, flFrameTime, flAimMultiplier, ply, pos, ang )
		for _, tAnimation in ipairs( MyTable.tShootAnimations ) do
			vRecoilKickTarget[ 1 ] = -( Rand( .5, 1 ) ^ .15 )

			vRecoilVectorTarget[ 2 ] = Rand( -1, 1 )
			vRecoilVectorTarget[ 3 ] = Rand( -1, 1 )

			aRecoilAngleTarget[ 1 ] = tAnimation[ 2 ]
			aRecoilAngleTarget[ 2 ] = tAnimation[ 3 ]
			aRecoilAngleTarget[ 3 ] = Rand( -1, 1 )

			flRecoilResetSpeed = -1
		end

		MyTable.tShootAnimations = {}

		flRecoilResetSpeed = Lerp( FRILerpRate( 1 / MyTable.Primary_flDelay, flFrameTime ), flRecoilResetSpeed, 5 )

		vRecoilVectorTarget[ 1 ] = math_Approach( vRecoilVectorTarget[ 1 ], 0, flRecoilResetSpeed * flFrameTime )
		vRecoilVectorTarget[ 2 ] = math_Approach( vRecoilVectorTarget[ 2 ], 0, flRecoilResetSpeed * flFrameTime )
		vRecoilVectorTarget[ 3 ] = math_Approach( vRecoilVectorTarget[ 3 ], 0, flRecoilResetSpeed * flFrameTime )

		pRecoilVectorSpring.SetStiffness( Lerp( flAimMultiplier, 120, 80 ) )
		pRecoilVectorSpring.SetDamping( Lerp( flAimMultiplier, 1.2, 1.25 ) )
		pRecoilVectorSpring.SetTarget( vRecoilVectorTarget[ 1 ], vRecoilVectorTarget[ 2 ], vRecoilVectorTarget[ 3 ] )
		pRecoilVectorSpring.Decay( flFrameTime )

		vRecoilKickTarget[ 1 ] = math_Approach( vRecoilKickTarget[ 1 ], 0, flFrameTime / MyTable.Primary_flDelay )
		vRecoilKickTarget[ 2 ] = math_Approach( vRecoilKickTarget[ 2 ], 0, flFrameTime / MyTable.Primary_flDelay )
		vRecoilKickTarget[ 3 ] = math_Approach( vRecoilKickTarget[ 3 ], 0, flFrameTime / MyTable.Primary_flDelay )

		pRecoilKickSpring.SetStiffness( Lerp( flAimMultiplier, 240, 120 ) )
		pRecoilKickSpring.SetDamping( 8 )
		pRecoilKickSpring.SetTarget( vRecoilKickTarget[ 1 ], vRecoilKickTarget[ 2 ], vRecoilKickTarget[ 3 ] )
		pRecoilKickSpring.Decay( flFrameTime )

		aRecoilAngleTarget[ 1 ] = math.ApproachAngle( aRecoilAngleTarget[ 1 ], 0, flRecoilResetSpeed * flFrameTime )
		aRecoilAngleTarget[ 2 ] = math.ApproachAngle( aRecoilAngleTarget[ 2 ], 0, flRecoilResetSpeed * flFrameTime )
		aRecoilAngleTarget[ 3 ] = math.ApproachAngle( aRecoilAngleTarget[ 3 ], 0, flRecoilResetSpeed * flFrameTime )

		pRecoilAngleSpring.SetStiffness( Lerp( flAimMultiplier, 120, 80 ) )
		pRecoilAngleSpring.SetDamping( Lerp( flAimMultiplier, .85, 1.25 ) )
		pRecoilAngleSpring.SetTarget( aRecoilAngleTarget[ 1 ], aRecoilAngleTarget[ 2 ], aRecoilAngleTarget[ 3 ] )
		pRecoilAngleSpring.Decay( flFrameTime )

		local vAdd = Vector( pRecoilVectorSpring.Unpack() )
		vAdd[ 1 ] = vAdd[ 1 ]
		vAdd[ 2 ] = vAdd[ 2 ] * Lerp( flAimMultiplier, .1, .35 )
		vAdd[ 3 ] = vAdd[ 3 ] * Lerp( flAimMultiplier, .1, .35 )
		vAdd:Rotate( ang )
		pos:Add( vAdd )

		vAdd = Vector( pRecoilKickSpring.Unpack() )
		vAdd[ 1 ] = vAdd[ 1 ] * Lerp( flAimMultiplier, 2 * ( MyTable.flAimShoot || 4 ), 6 * ( MyTable.flAimShootHip || MyTable.flAimShoot || 4 ) )
		vAdd[ 2 ] = vAdd[ 2 ] * Lerp( flAimMultiplier, .1, .35 )
		vAdd[ 3 ] = vAdd[ 3 ] * Lerp( flAimMultiplier, .1, .35 )
		vAdd:Rotate( ang )

		pos:Add( vAdd )

		local flResultP, flResultY, flResultR = pRecoilAngleSpring.Unpack()

		return flResultP * Lerp( flAimMultiplier, .04, 2 / 3 ), flResultY * Lerp( flAimMultiplier, .08, 2 / 3 ), flResultR
	end,

	[ WPN_SNIPER ] = function() return 0, 0, 0 end,

	//	[ WPN_SUBMACHINEGUN ] = function( MyTable, flFrameTime, flAimMultiplier, ply, pos, ang )
	//		local flDelay = min( MyTable.Primary_flDelay, .2 )
	//		
	//		local flAimingFireMul = 1 - flAimMultiplier
	//		
	//		local flPitchTurn, flYawTurn, flRollTurn = 0, 0, 0
	//		
	//		for _, tAnimation in ipairs( MyTable.tShootAnimations ) do
	//			flHipRecoilBack = 4 * flAimMultiplier
	//			flHipRecoilPitchTurn = tAnimation[ 2 ] * 1.25 * flAimMultiplier
	//			flHipRecoilYawTurn = tAnimation[ 3 ] * 1.25 * flAimMultiplier
	//			flHipRecoilRollTurn = Rand( -1, 1 ) * 3 * flAimMultiplier
	//		
	//			flAimingRecoilBack = 1 * flAimingFireMul
	//			flAimingRecoilPitchTurn = tAnimation[ 2 ] * .05 * flAimingFireMul
	//			flAimingRecoilYawTurn = tAnimation[ 3 ] * .1 * flAimingFireMul
	//		end
	//		
	//		MyTable.tShootAnimations = {}
	//		
	//		
	//		flHipRecoilBack = Lerp( FRILerpRate( .5 / flDelay, flFrameTime ), flHipRecoilBack, 0 )
	//		flHipRecoilBackLerped = Lerp( FRILerpRate( .5 / flDelay, flFrameTime ), flHipRecoilBackLerped, flHipRecoilBack )
	//		
	//		flHipRecoilPitchTurn = Lerp( FRILerpRate( .25 / flDelay, flFrameTime ), flHipRecoilPitchTurn, 0 )
	//		flHipRecoilPitchTurnLerped = Lerp( FRILerpRate( .25 / flDelay, flFrameTime ), flHipRecoilPitchTurnLerped, flHipRecoilPitchTurn )
	//		
	//		flHipRecoilYawTurn = Lerp( FRILerpRate( .25 / flDelay, flFrameTime ), flHipRecoilYawTurn, 0 )
	//		flHipRecoilYawTurnLerped = Lerp( FRILerpRate( .25 / flDelay, flFrameTime ), flHipRecoilYawTurnLerped, flHipRecoilYawTurn )
	//		
	//		flHipRecoilRollTurn = Lerp( FRILerpRate( .25 / flDelay, flFrameTime ), flHipRecoilRollTurn, 0 )
	//		flHipRecoilRollTurnLerped = Lerp( FRILerpRate( .25 / flDelay, flFrameTime ), flHipRecoilRollTurnLerped, flHipRecoilRollTurn )
	//		
	//		
	//		flAimingRecoilBack = Lerp( FRILerpRate( 1 / flDelay, flFrameTime ), flAimingRecoilBack, 0 )
	//		flAimingRecoilBackLerped = Lerp( FRILerpRate( 2 / flDelay, flFrameTime ), flAimingRecoilBackLerped, flAimingRecoilBack )
	//		
	//		flAimingRecoilPitchTurn = Lerp( FRILerpRate( 1.5 / flDelay, flFrameTime ), flAimingRecoilPitchTurn, 0 )
	//		flAimingRecoilPitchTurnLerped = Lerp( FRILerpRate( 3 / flDelay, flFrameTime ), flAimingRecoilPitchTurnLerped, flAimingRecoilPitchTurn )
	//		
	//		flAimingRecoilYawTurn = Lerp( FRILerpRate( 1.5 / flDelay, flFrameTime ), flAimingRecoilYawTurn, 0 )
	//		flAimingRecoilYawTurnLerped = Lerp( FRILerpRate( 3 / flDelay, flFrameTime ), flAimingRecoilYawTurnLerped, flAimingRecoilYawTurn )
	//		
	//		
	//		pos:Sub( ang:Forward() * ( flAimingRecoilBackLerped + flHipRecoilBackLerped ) )
	//		
	//		flPitchTurn = flPitchTurn
	//		+ flAimingRecoilPitchTurnLerped
	//		+ flHipRecoilPitchTurnLerped
	//		
	//		flYawTurn = flYawTurn
	//		+ flAimingRecoilYawTurnLerped
	//		+ flHipRecoilYawTurnLerped
	//		
	//		flRollTurn = flRollTurn + flHipRecoilRollTurnLerped
	//		
	//		return flPitchTurn, flYawTurn, flRollTurn
	//	end,

	[ WPN_PISTOL ] = function( MyTable, flFrameTime, flAimMultiplier, ply, pos, ang )
		local flDelay = min( MyTable.Primary_flDelay, .2 )
	
		local flAimingFireMul = 1 - flAimMultiplier
	
		local flPitchTurn, flYawTurn, flRollTurn = 0, 0, 0

		for _, tAnimation in ipairs( MyTable.tShootAnimations ) do
			flHipRecoilYawTurn = tAnimation[ 3 ] * flAimMultiplier * 1.5
			flHipRecoilRollTurn = Rand( -1, 1 ) * flAimMultiplier * 2

			flRecoilPistolJump = flAimMultiplier
			flAimingRecoilPistolJump = flAimingFireMul
		end

		MyTable.tShootAnimations = {}

		flHipRecoilYawTurn = Lerp( FRILerpRate( 1.5 / flDelay, flFrameTime ), flHipRecoilYawTurn, 0 )
		flHipRecoilYawTurnLerped = Lerp( FRILerpRate( 3 / flDelay, flFrameTime ), flHipRecoilYawTurnLerped, flHipRecoilYawTurn )

		flHipRecoilRollTurn = Lerp( FRILerpRate( 1 / flDelay, flFrameTime ), flHipRecoilRollTurn, 0 )
		flHipRecoilRollTurnLerped = Lerp( FRILerpRate( 1 / flDelay, flFrameTime ), flHipRecoilRollTurnLerped, flHipRecoilRollTurn )

		flRecoilPistolJump = Lerp( FRILerpRate( 1 / flDelay, flFrameTime ), flRecoilPistolJump, 0 )
		flRecoilPistolJumpLerped = Lerp( FRILerpRate( 3 / flDelay, flFrameTime ), flRecoilPistolJumpLerped, flRecoilPistolJump )

		flDelay = min( MyTable.Primary_flDelay, .05 )

		flAimingRecoilPistolJump = Lerp( FRILerpRate( .5 / flDelay, flFrameTime ), flAimingRecoilPistolJump, 0 )
		flAimingRecoilPistolJumpLerped = Lerp( FRILerpRate( 3 / flDelay, flFrameTime ), flAimingRecoilPistolJumpLerped, flAimingRecoilPistolJump )

		pos:Sub( ang:Forward() * ( flAimingRecoilPistolJumpLerped * 3 + flRecoilPistolJumpLerped * 4 ) )
		pos:Add( ang:Up() * ( flAimingRecoilPistolJumpLerped * .1 + flRecoilPistolJumpLerped * .8 ) )

		flPitchTurn = flPitchTurn + flAimingRecoilPistolJumpLerped * .8 + flRecoilPistolJumpLerped * .5
	
		flYawTurn = flYawTurn + flHipRecoilYawTurnLerped

		flRollTurn = flRollTurn + flHipRecoilRollTurnLerped

		return flPitchTurn, flYawTurn, flRollTurn
	end,

	[ WPN_SHOTGUN ] = function( MyTable, flFrameTime, flAimMultiplier, ply, pos, ang )
		local flDelay = min( MyTable.Primary_flDelay, .2 )
	
		local flAimingFireMul = 1 - flAimMultiplier
	
		local flPitchTurn, flYawTurn, flRollTurn = 0, 0, 0

		for _, tAnimation in ipairs( MyTable.tShootAnimations ) do
			flHipRecoilYawTurn = tAnimation[ 3 ] * flAimMultiplier * .1
			flHipRecoilRollTurn = Rand( -1, 1 ) * flAimMultiplier * .1

			flRecoilPistolJump = flAimMultiplier
			flAimingRecoilPistolJump = flAimingFireMul
		end

		MyTable.tShootAnimations = {}

		flHipRecoilYawTurn = Lerp( FRILerpRate( 1.5 / flDelay, flFrameTime ), flHipRecoilYawTurn, 0 )
		flHipRecoilYawTurnLerped = Lerp( FRILerpRate( 3 / flDelay, flFrameTime ), flHipRecoilYawTurnLerped, flHipRecoilYawTurn )

		flHipRecoilRollTurn = Lerp( FRILerpRate( 1 / flDelay, flFrameTime ), flHipRecoilRollTurn, 0 )
		flHipRecoilRollTurnLerped = Lerp( FRILerpRate( 1 / flDelay, flFrameTime ), flHipRecoilRollTurnLerped, flHipRecoilRollTurn )

		flRecoilPistolJump = Lerp( FRILerpRate( 1 / flDelay, flFrameTime ), flRecoilPistolJump, 0 )
		flRecoilPistolJumpLerped = Lerp( FRILerpRate( 3 / flDelay, flFrameTime ), flRecoilPistolJumpLerped, flRecoilPistolJump )

		flDelay = min( MyTable.Primary_flDelay, .05 )

		flAimingRecoilPistolJump = Lerp( FRILerpRate( .5 / flDelay, flFrameTime ), flAimingRecoilPistolJump, 0 )
		flAimingRecoilPistolJumpLerped = Lerp( FRILerpRate( 3 / flDelay, flFrameTime ), flAimingRecoilPistolJumpLerped, flAimingRecoilPistolJump )

		pos:Sub( ang:Forward() * ( flAimingRecoilPistolJumpLerped * 3 + flRecoilPistolJumpLerped * 4 ) )
		pos:Add( ang:Up() * ( flAimingRecoilPistolJumpLerped * .1 + flRecoilPistolJumpLerped * .8 ) )

		flPitchTurn = flPitchTurn + flAimingRecoilPistolJumpLerped * .4 + flRecoilPistolJumpLerped * .5
	
		flYawTurn = flYawTurn + flHipRecoilYawTurnLerped

		flRollTurn = flRollTurn + flHipRecoilRollTurnLerped

		return flPitchTurn, flYawTurn, flRollTurn
	end
}

local function ApplyRecoil( MyTable, flFrameTime, flAimMultiplier, ply, pos, ang )
	local fFunction = tApplyRecoil[ MyTable.WPN_SHOOT ]
	if fFunction then return fFunction( MyTable, flFrameTime, flAimMultiplier, ply, pos, ang )
	else return tApplyRecoil[ WPN_RIFLE ]( MyTable, flFrameTime, flAimMultiplier, ply, pos, ang ) end
end

local vActualSway = Vector()

SWEP.flHipSwayStabilizer = .3

local function ApplySway( MyTable, pos, ang, flMultiplier, flPitchTurn, flYawTurn, flRollTurn, flFrameTime )
	local flSway = MyTable.flSway
	local flSwayNeg = -flSway
	local flSwayVector = flSway * ( MyTable.flSwayStabilizer * ( 1 - flMultiplier ) + MyTable.flHipSwayStabilizer * flMultiplier )
	local flSwayVectorNeg = -flSwayVector

	local flSwayScale = MyTable.flSwayScale

	local flLerpSpeed = FRILerpRate( 3 * ( CurTime() <= ( ( MyTable.flLastShot + MyTable.Primary_flDelay * 2 ) ) && ( 12 + ( MyTable.flIronsightCloseness || 0 ) ) || 1 ), flFrameTime )

	WEAPON_SWAY[ 1 ] = Lerp( flLerpSpeed, math_Clamp( WEAPON_SWAY[ 1 ], -flSwayScale, flSwayScale ), 0 )
	WEAPON_SWAY[ 2 ] = Lerp( flLerpSpeed, math_Clamp( WEAPON_SWAY[ 2 ], -flSwayScale, flSwayScale ), 0 )

	flLerpSpeed = FRILerpRate( 15, flFrameTime )

	vActualSway[ 1 ] = Lerp( flLerpSpeed, vActualSway[ 1 ], WEAPON_SWAY[ 1 ] )
	vActualSway[ 2 ] = Lerp( flLerpSpeed, vActualSway[ 2 ], WEAPON_SWAY[ 2 ] )

	ang:RotateAroundAxis( ang:Right(), flSway * ( vActualSway[ 1 ] * flMultiplier / flSwayScale + flPitchTurn ) )
	pos:Add( flSwayVectorNeg * ( vActualSway[ 1 ] * flMultiplier / flSwayScale + flPitchTurn ) * ang:Up() )

	ang:RotateAroundAxis( ang:Up(), flSwayNeg * ( vActualSway[ 2 ] * flMultiplier / flSwayScale + flYawTurn ) )
	pos:Add( flSwayVectorNeg * ( vActualSway[ 2 ] * flMultiplier / flSwayScale + flYawTurn ) * ang:Right() )

	ang:RotateAroundAxis( ang:Forward(), flSway * flRollTurn * MyTable.flAimMultiplier )
	pos:Sub( ( flSwayVectorNeg * flRollTurn ) * .2 * MyTable.flAimMultiplier * ang:Up() )
end

local function CoverPose( MyTable, ply, vTarget, vTargetAngle )
	if !MyTable.__VIEWMODEL_FULLY_MODELED__ then
		vTargetAngle[ 1 ] = vTargetAngle[ 1 ] + 45
		vTarget[ 1 ] = vTarget[ 1 ] - 10 - MyTable.flViewModelX + ( MyTable.flCoverX || 0 )
		vTarget[ 2 ] = vTarget[ 2 ] + ( MyTable.vViewModelAim && ( MyTable.vViewModelAim[ 1 ] * .5 ) || 2 ) - MyTable.flViewModelY * .5 + ( MyTable.flCoverY || 0 )
		vTarget[ 3 ] = vTarget[ 3 ] - 10 - MyTable.flViewModelZ + ( MyTable.flCoverZ || 0 )
		return
	end

	if MyTable.WPN_COVER == WPN_RIFLEUP then
		local f = CEntity_GetNW2Int( ply, "CTRL_Variants" )
		if f == COVER_VARIANTS_LEFT then
			vTarget:Add( COVER_LEFT_ALT )
			vTargetAngle:Add( COVER_LEFT_ALT_ANGLE )
		elseif f == COVER_VARIANTS_RIGHT then
			vTarget:Add( COVER_RIGHT_ALT )
			vTargetAngle:Add( COVER_RIGHT_ALT_ANGLE )
		else
			vTarget:Add( COVER_CENTER_ALT )
			vTargetAngle:Add( COVER_CENTER_ALT_ANGLE )
		end
	else
		local f = CEntity_GetNW2Int( ply, "CTRL_Variants" )
		if f == COVER_VARIANTS_LEFT then
			vTarget:Add( COVER_LEFT )
			vTargetAngle:Add( COVER_LEFT_ANGLE )
		elseif f == COVER_VARIANTS_RIGHT then
			vTarget:Add( COVER_RIGHT )
			vTargetAngle:Add( COVER_RIGHT_ANGLE )
		else
			vTarget:Add( COVER_CENTER )
			vTargetAngle:Add( COVER_CENTER_ANGLE )
		end
	end
end

local deg = math.deg
local atan = math.atan
local tan = math.tan
local rad = math.rad

SWEP.flViewModelFoV = 48

local function DoViewSprings( pos, ang, flFrameTime )
	vFinalVel = vFinalVel + ( vTarget - vFinal ) * SPRING_STIFFNESS_CURRENT * flFrameTime
	vFinalVel = vFinalVel * math_exp( SPRING_DAMPING_CURRENT * flFrameTime )
	vFinal = vFinal + vFinalVel * flFrameTime

	vFinalAngleVel = vFinalAngleVel + ( vTargetAngle - vFinalAngle ) * SPRING_STIFFNESS_CURRENT * flFrameTime
	vFinalAngleVel = vFinalAngleVel * math_exp( SPRING_DAMPING_CURRENT * flFrameTime )
	vFinalAngle = vFinalAngle + vFinalAngleVel * flFrameTime

	ang:RotateAroundAxis( ang:Right(), vFinalAngle[ 1 ] )
	ang:RotateAroundAxis( ang:Up(), vFinalAngle[ 2 ] )
	ang:RotateAroundAxis( ang:Forward(), vFinalAngle[ 3 ] )

	vFinalRatherQuickVel = vFinalRatherQuickVel + ( vTargetRatherQuick - vFinalRatherQuick ) * SPRING_STIFFNESS_CURRENT * flFrameTime
	vFinalRatherQuickVel = vFinalRatherQuickVel * math_exp( SPRING_DAMPING_CURRENT * flFrameTime )
	vFinalRatherQuick = vFinalRatherQuick + vFinalRatherQuickVel * flFrameTime

	vFinalRatherQuickAngleVel = vFinalRatherQuickAngleVel + ( vTargetRatherQuickAngle - vFinalRatherQuickAngle ) * SPRING_STIFFNESS_CURRENT * flFrameTime
	vFinalRatherQuickAngleVel = vFinalRatherQuickAngleVel * math_exp( SPRING_DAMPING_CURRENT * flFrameTime )
	vFinalRatherQuickAngle = vFinalRatherQuickAngle + vFinalRatherQuickAngleVel * flFrameTime

	ang:RotateAroundAxis( ang:Right(), vFinalRatherQuickAngle[ 1 ] )
	ang:RotateAroundAxis( ang:Up(), vFinalRatherQuickAngle[ 2 ] )
	ang:RotateAroundAxis( ang:Forward(), vFinalRatherQuickAngle[ 3 ] )

	pos:Add( vFinal[ 1 ] * ang:Forward() )
	pos:Add( vFinal[ 2 ] * ang:Right() )
	pos:Add( vFinal[ 3 ] * ang:Up() )

	pos:Add( vFinalRatherQuick[ 1 ] * ang:Forward() )
	pos:Add( vFinalRatherQuick[ 2 ] * ang:Right() )
	pos:Add( vFinalRatherQuick[ 3 ] * ang:Up() )
end

local tan, atan, rad, deg = math.tan, math.atan, math.rad, math.deg

function SWEP:CalcViewModelView( _, pos, ang )
	SPRING_STIFFNESS_CURRENT = 400
	SPRING_DAMPING_CURRENT = -30

	local f = SysTime()
	local flFrameTime = ( f - flLastCalcViewModelViewCall ) * TimeScale()
	flLastCalcViewModelViewCall = f

	local MyTable = CEntity_GetTable( self )
	local ply = LocalPlayer()

	local flFoVScale = ( tan( rad( MyTable.flViewModelFoV * .5 ) ) / tan( rad( MyTable.flFoV * .5 ) ) ) * tan( rad( ply:GetInfoNum( "fov_desired", UNIVERSAL_FOV ) * .5 ) )
	MyTable.ViewModelFOV = deg( atan( flFoVScale ) ) * 2

	vBezier, vBezierAngle = Vector(), Vector()
	vTargetRatherQuick, vTargetRatherQuickAngle = Vector(), Vector()

	MyTable.flBobScale = math_Remap( math_Clamp( ply:Health() / ply:GetMaxHealth(), 0, 1 ), 0, 1, 1.25, 1 )

	local flScale = ( tan( rad( MyTable.flViewModelFoV * .5 ) ) / tan( rad( ply:GetInfoNum( "fov_desired", UNIVERSAL_FOV ) * .5 ) ) )
	ang[ 1 ] = ang[ 1 ] + math_AngleDifference( ang[ 1 ], aLastView[ 1 ] ) * flScale
	ang[ 2 ] = ang[ 2 ] + math_AngleDifference( ang[ 2 ], aLastView[ 2 ] ) * flScale
	ang[ 3 ] = ang[ 3 ] + math_AngleDifference( ang[ 3 ], aLastView[ 3 ] ) * flScale

	local bSprinting = CEntity_GetNW2Bool( ply, "CTRL_bSprinting" )
	local bSliding = CEntity_GetNW2Bool( ply, "CTRL_bSliding" )
	local bInCover = CEntity_GetNW2Bool( ply, "CTRL_bInCover" ) && !CEntity_GetNW2Bool( ply, "CTRL_bGunUsesCoverStance" )
	local bZoom = ( !MyTable.bPreventIronsightReloads || CurTime() > MyTable.flReloadTime ) && ( !MyTable.bPreventIronsightDraws || CurTime() > MyTable.flDrawTime ) && !bSprinting && !bSliding && !bInCover && CEntity_IsOnGround( ply ) && CPlayer_KeyDown( ply, IN_ZOOM )

	// This is not how that works lmao
	//	local vAim = MyTable.vViewModelAim
	//	if vAim then
	//		vTarget = vAim * ( 1 - MyTable.flAimMultiplier )
	//		local vAimAngle = MyTable.vViewModelAimAngle
	//		vTargetAngle = vAimAngle && ( vAimAngle * ( 1 - MyTable.flAimMultiplier ) ) || Vector()
	//	else bZoom = nil vTarget, vTargetAngle = Vector(), Vector() end

	local vAim = MyTable.vViewModelAim
	if !vAim then bZoom = nil end
	vTarget:Zero() // Cool ass C++ optimization
	vTargetAngle:Zero() // Hire me rn VALVe I am SO cool with this basic piece of code

	local flPitchTurn, flYawTurn, flRollTurn = ApplyRecoil( MyTable, flFrameTime, MyTable.flAimMultiplier, ply, pos, ang )

	vInstantTarget, vInstantTargetAngle = Vector(), Vector()
	if IsValid( ply:GetNW2Entity "GAME_pVehicle" ) then vInstantTarget = vInstantTarget - Vector( 0, 0, 999999 ) end

	if !MyTable.bCoverNotAnimated && bInCover then
		MyTable.flViewModelSprint = Lerp( FRILerpRate( 5, flFrameTime ), MyTable.flViewModelSprint, 0 )
		if CurTime() > MyTable.flReloadTime then CoverPose( MyTable, ply, vTarget, vTargetAngle ) end
	else
		local p, b = CEntity_GetNW2Int( ply, "CTRL_Peek" )
		if p == COVER_FIRE_LEFT then
			//	vTargetAngle.z = vTargetAngle.z - 22.5
		elseif p == COVER_FIRE_RIGHT then
			//	vTargetAngle.z = vTargetAngle.z + 22.5
		elseif MyTable.__VIEWMODEL_FULLY_MODELED__ then
			if p == COVER_BLINDFIRE_UP then
				vTarget:Add( COVER_BLINDFIRE_UP_POSE )
				vTargetAngle:Add( COVER_BLINDFIRE_UP_POSE_ANGLE )
			elseif p == COVER_BLINDFIRE_LEFT then
				//	if CPlayer_Crouching( ply ) && !bZoom then vTarget = vTarget + Vector( -1, 1, .5 ) b = true end
				b = true
				vTarget:Add( COVER_BLINDFIRE_LEFT_POSE )
				vTargetAngle:Add( COVER_BLINDFIRE_LEFT_POSE_ANGLE )
			elseif p == COVER_BLINDFIRE_RIGHT then
				//	if CPlayer_Crouching( ply ) && !bZoom then vTarget = vTarget + Vector( -1, -1, .5 ) b = true end
				b = true
				vTarget:Add( COVER_BLINDFIRE_RIGHT_POSE )
				vTargetAngle:Add( COVER_BLINDFIRE_RIGHT_POSE_ANGLE )
			end
		elseif p == COVER_BLINDFIRE_LEFT then
			vTargetAngle[ 3 ] = vTargetAngle[ 3 ] - 45
		elseif p == COVER_BLINDFIRE_RIGHT then
			vTargetAngle[ 3 ] = vTargetAngle[ 3 ] + 45
		end

		local bOnGround, bWantsToSprint = CEntity_IsOnGround( ply )
		if IsValid( ply:GetNW2Entity "GAME_pVehicle" ) then
			MyTable.flViewModelSprint = Lerp( FRILerpRate( 5, flFrameTime ), MyTable.flViewModelSprint, 0 )
			bOnGroundLast = true
		elseif bOnGround then
			if !b && CPlayer_Crouching( ply ) && !bZoom then
				// This is basically
				//	vTarget = vTarget + Vector( -1, -1, .5 )
				// but with cocaine induced speed.
				// Don't ask me why I did this even though it absolutely BREEZED as
				//	vTarget:Add( Vector( -1, -1, .5 )
				// I gotta be a badass :)
				vTarget[ 1 ] = vTarget[ 1 ] - 1
				vTarget[ 2 ] = vTarget[ 2 ] - 1
				vTarget[ 3 ] = vTarget[ 3 ] + .5
			end

			bOnGroundLast = true

			if bSliding then
			elseif bSprinting && !MyTable.bSprintNotAnimated then
				bWantsToSprint = true
				local flSprint = MyTable.flViewModelSprint
				local f = min( 1, CEntity_GetVelocity( ply ):Length() / CPlayer_GetRunSpeed( ply ) ) * MyTable.flBobScale
				local fFunction = SPRINT_ANIMATION_VIEWMODEL[ MyTable.WPN_SPRINT ]
				if fFunction then fFunction( MyTable, f, MyTable.flViewModelSprint ) else SPRINT_ANIMATION_VIEWMODEL[ WPN_RIFLE ]( MyTable, f, flSprint ) end
			else
				local flVelocity = CEntity_GetVelocity( ply ):Length()
				if !bZoom then
					if CPlayer_KeyDown( ply, IN_MOVELEFT ) then
						if MyTable.bSprintNotAnimated then
							vTargetAngle[ 2 ] = vTargetAngle[ 3 ] - 7 * flVelocity / CPlayer_GetWalkSpeed( ply )
						else
							vTargetAngle[ 2 ] = vTargetAngle[ 2 ] - 4 * flVelocity / CPlayer_GetWalkSpeed( ply )
						end
					elseif CPlayer_KeyDown( ply, IN_MOVERIGHT ) then
						if MyTable.bSprintNotAnimated then
							vTargetAngle[ 2 ] = vTargetAngle[ 3 ] + 7 * flVelocity / CPlayer_GetWalkSpeed( ply )
						else
							vTargetAngle[ 3 ] = vTargetAngle[ 3 ] + 7 * flVelocity / CPlayer_GetWalkSpeed( ply )
						end
					end
				end

				local flVelocity = CEntity_GetVelocity( ply ):Length()
				if flVelocity > 10 then
					local f = min( 1, flVelocity / CPlayer_GetRunSpeed( ply ) ) * MyTable.flBobScale * MyTable.flAimMultiplier
					local flBreathe = RealTime() * 12
					vTarget:Add( Vector( 0, math_sin( flBreathe * .5 ) * ( 1 / 3 ), ( ( 2 / 3 ) - math_abs( math_cos( flBreathe * .5 ) ) * ( 1 + 1 / 3 ) ) * 2 ) * f )
					vTargetAngle:Add( Vector( math_sin( flBreathe ) * 3, 0, math_cos( flBreathe * .5 ) ) * f * ( -1 / 3 ) )
				end
			end
		else
			MyTable.flViewModelSprint = Lerp( FRILerpRate( 5, flFrameTime ), MyTable.flViewModelSprint, 0 )
			flLandTime = RealTime() + .31
			if bOnGroundLast then
				flJumpTime = RealTime() + .31
				flLandTime = 0
				bOnGroundLast = nil
			end
		end

		if CEntity_WaterLevel( ply ) < 1 then
			if RealTime() <= flJumpTime then
				SPRING_STIFFNESS_CURRENT = SPRING_STIFFNESS_CURRENT * 1.5
				local f = .31 - ( flJumpTime - RealTime() )
				local xx = BezierY( f, 0, -4, 0 )
				local yy = 0
				local zz = BezierY( f, 0, -2, -5 )
				local pt = BezierY( f, 0, -4.36, 10 )
				local yw = xx
				local rl = BezierY( f, 0, -10.82, -5 )
				vBezier = Vector( yy, xx, zz * .5 )
				if !MyTable.bJumpingNotAnimated && CurTime() > MyTable.flLastShot + MyTable.Primary_flDelay && !CPlayer_KeyDown( ply, IN_ZOOM ) then
					vTargetRatherQuick:Add( vBezier * 2 )
					vTargetRatherQuickAngle:Add( Vector( pt * .2, yw, rl ) )
				end
				vBezierAngle = Vector( math_cos( RealTime() * 18 ) * 2, math_sin( RealTime() * 22 ) * 4, math_sin( RealTime() * 24 ) * 2 )
			elseif !bOnGround then
				SPRING_STIFFNESS_CURRENT = SPRING_STIFFNESS_CURRENT * 1.5
				local flBreathe = RealTime() * 30
				vBezier = Vector( 0, math_cos( flBreathe * .5 ) * .0625, ( math_sin( flBreathe / 3 ) * .0625 ) )
				vBezierAngle = Vector( ( math_sin( flBreathe / 3 ) * .25 ), math_cos( flBreathe * .5 ) * .25 )
				if !MyTable.bJumpingNotAnimated && CurTime() > MyTable.flLastShot + MyTable.Primary_flDelay && !CPlayer_KeyDown( ply, IN_ZOOM ) then
					vTargetRatherQuick:Add( Vector( 0, math_cos( flBreathe * .5 ) * .0625, -5 * .2 + ( math_sin( flBreathe / 3 ) * .0625 ) ) )
					vTargetRatherQuickAngle:Add( Vector( 10 * .2 - ( math_sin( flBreathe / 3 ) * .25 ), math_cos( flBreathe * .5 ) * .25, -5 ) )
				end
			elseif RealTime() <= flLandTime then
				SPRING_STIFFNESS_CURRENT = SPRING_STIFFNESS_CURRENT * 1.5
				if bWantsToSprint then MyTable.flViewModelSprint = Lerp( FRILerpRate( 2, flFrameTime ), MyTable.flViewModelSprint, 1 ) end
				local f = flLandTime - RealTime()
				local xx = BezierY( f, 0, -4, 0 )
				local yy = 0
				local zz = BezierY( f, 0, 2, -5 )
				local pt = BezierY( f, 0, -34.88, 10 )
				local yw = xx
				local rl = 0 // BezierY( f, 0, -10.82, -5 )
				vBezier = Vector( yy, xx, zz * .5 )
				if !MyTable.bJumpingNotAnimated && CurTime() > MyTable.flLastShot + MyTable.Primary_flDelay && !CPlayer_KeyDown( ply, IN_ZOOM ) then
					vTargetRatherQuick:Add( vBezier * 2 )
					vTargetRatherQuickAngle:Add( Vector( pt * .2, yw, rl ) )
				end
				vBezierAngle = Vector( math_cos( RealTime() * 18 ) * 2, math_sin( RealTime() * 22 ) * 4, math_sin( RealTime() * 24 ) * 2 )
			elseif bWantsToSprint then
				MyTable.flViewModelSprint = Lerp( FRILerpRate( 5, flFrameTime ), MyTable.flViewModelSprint, 1 )
			else MyTable.flViewModelSprint = Lerp( FRILerpRate( 5, flFrameTime ), MyTable.flViewModelSprint, 0 ) end
		elseif bWantsToSprint then
			MyTable.flViewModelSprint = Lerp( FRILerpRate( 5, flFrameTime ), MyTable.flViewModelSprint, 1 )
		else MyTable.flViewModelSprint = Lerp( FRILerpRate( 5, flFrameTime ), MyTable.flViewModelSprint, 0 ) end
	end

	vInstantTarget:Add( Vector( MyTable.flViewModelX, MyTable.flViewModelY, MyTable.flViewModelZ ) )

	pos:Add( vViewFinalAdd[ 1 ] * ang:Forward() )
	pos:Add( vViewFinalAdd[ 2 ] * ang:Right() )
	pos:Add( vViewFinalAdd[ 3 ] * ang:Up() )

	ang:RotateAroundAxis( ang:Right(), vInstantTargetAngle[ 1 ] )
	ang:RotateAroundAxis( ang:Up(), vInstantTargetAngle[ 2 ] )
	ang:RotateAroundAxis( ang:Forward(), vInstantTargetAngle[ 3 ] )

	pos:Add( vInstantTarget[ 1 ] * ang:Forward() )
	pos:Add( vInstantTarget[ 2 ] * ang:Right() )
	pos:Add( vInstantTarget[ 3 ] * ang:Up() )

	if vAim then
		local f = MyTable.flIronsightCloseness
		if f then pos:Sub( f * ( 1 - MyTable.flAimMultiplier ) * ang:Forward() ) end

		local vAimAngle = MyTable.vViewModelAimAngle
		if vAimAngle then
			local v = vAimAngle * ( 1 - MyTable.flAimMultiplier )
			ang:RotateAroundAxis( ang:Right(), v[ 1 ] )
			ang:RotateAroundAxis( ang:Up(), v[ 2 ] )
			ang:RotateAroundAxis( ang:Forward(), v[ 3 ] )
		end

		local v = vAim * ( 1 - MyTable.flAimMultiplier )
		pos:Add( v[ 1 ] * ang:Forward() )
		pos:Add( v[ 2 ] * ang:Right() )
		pos:Add( v[ 3 ] * ang:Up() )
	end

	local flMultiplier = MyTable.flAimMultiplier
	if bZoom then
		flMultiplier = math_max( 0, MyTable.flAimMultiplier - ply:GetNW2Float( "CTRL_flAimSpeed", HUMAN_AIM_SPEED ) * flMultiplier * flFrameTime )
	else
		flMultiplier = min( 1, MyTable.flAimMultiplier + ply:GetNW2Float( "CTRL_flAimSpeed", HUMAN_AIM_SPEED ) * ( 1 - flMultiplier ) * flFrameTime )
	end

	MyTable.flAimMultiplier = flMultiplier

	if MyTable.bSniper && flMultiplier <= ( MyTable.flSniperAimingMultiplier || SNIPER_AIMING_MULTIPLIER ) then
		vInstantTarget = Vector( 0, 0, 999999 )
		flMultiplier = ( MyTable.flSniperAimingSwayMultiplier || SNIPER_AIMING_SWAY_MULTIPLIER )
		pos[ 3 ] = pos[ 3 ] - 1000
	end

	if MyTable.__VIEWMODEL_FULLY_MODELED__ then
		flMultiplier = math_Remap( flMultiplier, 0, 1, MyTable.flAimSway, 1 )
	else
		flMultiplier = math_Remap( flMultiplier, 0, 1, MyTable.flPartiallyModeledAimSway, 1 )
	end

	if bSliding then
		vTarget:Add( MyTable.vSprint || WEAPON_SPRINT_RIFLE_DEFAULT )
		vTargetAngle:Add( MyTable.vSprintAngle || WEAPON_SPRINT_RIFLE_DEFAULT_ANGLE )
	end

	ApplySway( MyTable, pos, ang, flMultiplier, flPitchTurn, flYawTurn, flRollTurn, flFrameTime )

	DoViewSprings( pos, ang, flFrameTime )

	return pos, ang
end
