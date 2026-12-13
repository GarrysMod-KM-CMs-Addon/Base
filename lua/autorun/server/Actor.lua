__SCHEDULE__ = __SCHEDULE__ || {}
local __SCHEDULE__ = __SCHEDULE__

function RegisterSchedule( sName, pData ) __SCHEDULE__[ sName ] = pData end

__INTERACTION__ = __INTERACTION__ || {}
local __INTERACTION__ = __INTERACTION__

function RegisterInteraction( sName, pData ) __INTERACTION__[ sName ] = pData end

__ALARMS__ = __ALARMS__ || {}
__ALARMS_ACTIVE__ = __ALARMS_ACTIVE__ || {}

__ALARM_REINFORCEMENTS__ = __ALARM_REINFORCEMENTS__ || {}
for _, sPath in ipairs( file.Find( "Reinforcements/*.lua", "LUA" ) ) do ProtectedCall( function() include( "Reinforcements/" .. sPath ) end ) end

function Alarm_IsClouded( vOrigin, vPos, pAlarm )
	local tr = util.TraceLine {
		start = vPos,
		endpos = vOrigin,
		filter = pAlarm,
		mask = MASK_VISIBLE_AND_NPCS
	}
	return tr.Fraction <= ( 1 / 3 ) && tr.HitPos:DistToSqr( vPos ) > ( RANGE_ATTACK_SUPPRESSION_BOUND_SIZE * RANGE_ATTACK_SUPPRESSION_BOUND_SIZE )
end

local coroutine_create = coroutine.create

function ACTOR_QUEUE( fFunction )
	if ACTOR_QUEUE_LAST then
		local pNew = { coThread = coroutine_create( fFunction ) }
		local pHead = ACTOR_QUEUE_LAST.pNext
		pNew.pPrev = ACTOR_QUEUE_LAST
		pNew.pNext = pHead
		ACTOR_QUEUE_LAST.pNext = pNew
		pHead.pPrev = pNew
		ACTOR_QUEUE_LAST = pNew
	else
		ACTOR_QUEUE_LAST = { coThread = coroutine_create( fFunction ) }
		ACTOR_QUEUE_LAST.pPrev = ACTOR_QUEUE_LAST
		ACTOR_QUEUE_LAST.pNext = ACTOR_QUEUE_LAST
	end
end

function ACTOR_QUEUE_PATH( fFunction )
	if ACTOR_QUEUE_PATH_LAST then
		local pNew = { coThread = coroutine_create( fFunction ) }
		local pHead = ACTOR_QUEUE_PATH_LAST.pNext
		pNew.pPrev = ACTOR_QUEUE_PATH_LAST
		pNew.pNext = pHead
		ACTOR_QUEUE_PATH_LAST.pNext = pNew
		pHead.pPrev = pNew
		ACTOR_QUEUE_PATH_LAST = pNew
	else
		ACTOR_QUEUE_PATH_LAST = { coThread = coroutine_create( fFunction ) }
		ACTOR_QUEUE_PATH_LAST.pPrev = ACTOR_QUEUE_PATH_LAST
		ACTOR_QUEUE_PATH_LAST.pNext = ACTOR_QUEUE_PATH_LAST
	end
end

/*
Cover_t : {
	Vector vStart,
	Vector vEnd, 
	Boolean bLeftSide,
	Table tLinks = {
		[ NavigationMeshArea ] = {
			[ INDEX ] = true,
			...
		}
	}
}
*/

// NavigationMeshArea:GetID() -> SequentialTable[ Cover_t ]
__COVERS_STATIC__ = __COVERS_STATIC__ || util.JSONToTable( file.Read( "Covers/" .. game.GetMap() .. "_" .. game.GetMapVersion() .. ".json" ) || "[]", true )

local FLAGS = FCVAR_SERVER_CAN_EXECUTE + FCVAR_NEVER_AS_STRING + FCVAR_NOTIFY + FCVAR_ARCHIVE + FCVAR_CHEAT

CreateConVar(
	"bThirst",
	0,
	FLAGS,
	"Does thirst exist? Disabled by default so maps that don't have water work properly",
	0, 1
)
CreateConVar(
	"bHunger",
	1,
	FLAGS,
	"Does hunger exist? Some entities cannot be hungry even with this enabled.",
	0, 1
)

ACTOR_STATE_IDLE = -1
ACTOR_STATE_PATROL = 0
ACTOR_STATE_SOFTALERT = 1
ACTOR_STATE_ALERT = 2
ACTOR_STATE_COMBAT = 3

function ACTOR_TAKE_CONTROL( pActor, pPlayer )
	local pControlling = pPlayer:GetNW2Entity "GAME_pControlling"
	if IsValid( pControlling ) then ACTOR_STOP_CONTROL( pControlling, pPlayer ) end

	pPlayer:SetNW2Bool( "GAME_bControlling", true )
	pPlayer:SetNW2Entity( "GAME_pControlling", pActor )
	pPlayer:SetNoTarget( true )
	pPlayer:GodEnable()
	pPlayer:SetMoveType( MOVETYPE_NOCLIP )
	pPlayer:SetCollisionGroup( COLLISION_GROUP_WORLD )
	pPlayer:SetNoDraw( true )
	pActor.GAME_pController = pPlayer
end

function ACTOR_STOP_CONTROL( pActor, pPlayer )
	pPlayer:SetNW2Bool "GAME_bControlling"
	pPlayer:SetNW2Entity "GAME_pControlling"
	pPlayer:SetNW2Float( "GAME_flBlood", 0 )
	pPlayer:SetNW2Float( "GAME_flBleeding", 0 )
	pPlayer:SetNoTarget()
	pPlayer:GodDisable()
	pPlayer:SetMoveType( MOVETYPE_WALK )
	pPlayer:SetCollisionGroup( COLLISION_GROUP_PLAYER )
	pPlayer:SetNoDraw()
	pActor.GAME_pController = nil
end

function ACTOR_STOP_CONTROL_INVALID( pPlayer )
	pPlayer:SetNW2Bool "GAME_bControlling"
	pPlayer:SetNW2Entity "GAME_pControlling"
	pPlayer:SetNoTarget()
	pPlayer:GodDisable()
	pPlayer:SetMoveType( MOVETYPE_WALK )
	pPlayer:SetCollisionGroup( COLLISION_GROUP_PLAYER )
	pPlayer:SetNoDraw()
end

local function CalcParallaxAimAngle( vBonePos, vTargetPos, vOffset )
	local vToTarget = vTargetPos - vBonePos
	local flDist = vToTarget:Length()
	local aBase = vToTarget:Angle()

	local flEffDist = math.max( flDist - vOffset[ 1 ], 1 )

	local flYawCorr = math.deg( math.asin( math.Clamp( vOffset[ 2 ] / flEffDist, -.99, .99 ) ) )
	local flPitchCorr = math.deg( math.asin( math.Clamp( vOffset[ 3 ] / flEffDist, -.99, .99 ) ) )

	aBase[ 1 ] = aBase[ 1 ] + flPitchCorr
	aBase[ 2 ] = aBase[ 2 ] + flYawCorr

	return aBase
end

// TODO: Allow different bones to handle pitch and yaw

function RotateBone( self, flFrameTime, pData, MyTable )
	local iBoneID = self:LookupBone( pData.sBone )
	local aBoneAngles = MyTable[ pData.sAngles ]

	local vPos, aAngles = self:GetBonePosition( iBoneID )

	local aShoot = aAngles:Up():Angle()
	if pData.fPostShootAngles then pData.fPostShootAngles( self, aShoot ) end

	local vDelta = Vector()
	local vaTarget = MyTable[ pData.sTarget ]
	local flDontTurnTime = MyTable[ pData.sDontTurnTime ] || 0
	local flPitchClamp = pData.flPitchClamp || 50

	if isvector( vaTarget ) then
		local vOffset = pData.vOffset || vector_origin
		vaTarget = CalcParallaxAimAngle( vPos, vaTarget, vOffset )

		local flPitch = math.AngleDifference( aShoot[ 1 ], aBoneAngles[ 1 ] )
		if CurTime() <= flDontTurnTime then
			vaTarget[ 1 ] = flPitch
			vaTarget[ 2 ] = self:GetAngles()[ 2 ]
		else
			local flDiff = math.AngleDifference( vaTarget[ 1 ], flPitch )
			if flDiff < -flPitchClamp then vaTarget[ 1 ] = flPitch - flPitchClamp
			elseif flDiff > flPitchClamp then vaTarget[ 1 ] = flPitch + flPitchClamp end
		end

		vDelta[ 1 ] = math.AngleDifference( vaTarget[ 1 ], aShoot[ 1 ] )
		vDelta[ 2 ] = math.AngleDifference( vaTarget[ 2 ], aShoot[ 2 ] )
	elseif isangle( vaTarget ) then
		local flPitch = math.AngleDifference( aShoot[ 1 ], aBoneAngles[ 1 ] )
		if CurTime() <= flDontTurnTime then
			vaTarget[ 1 ] = flPitch
			vaTarget[ 2 ] = self:GetAngles()[ 2 ]
		else
			local flDiff = math.AngleDifference( vaTarget[ 1 ], flPitch )
			if flDiff < -flPitchClamp then vaTarget[ 1 ] = flPitch - flPitchClamp
			elseif flDiff > flPitchClamp then vaTarget[ 1 ] = flPitch + flPitchClamp end
		end

		vDelta[ 1 ] = math.AngleDifference( vaTarget[ 1 ], aShoot[ 1 ] )
		vDelta[ 2 ] = math.AngleDifference( vaTarget[ 2 ], aShoot[ 2 ] )
	else
		if CurTime() <= flDontTurnTime then
			local flPitch = math.AngleDifference( aShoot[ 1 ], aBoneAngles[ 1 ] )
			vDelta[ 1 ] = math.AngleDifference( flPitch, aShoot[ 1 ] )
			vDelta[ 2 ] = math.AngleDifference( self:GetAngles()[ 2 ], aShoot[ 2 ] )
		end

		// vDelta is left zero - we must slow down (by vaAimTargetBody polling rules)
		//	local aAngles = self:GetAngles()
		//	vDelta[ 1 ] = math.AngleDifference( aAngles[ 1 ], aShoot[ 1 ] )
		//	vDelta[ 2 ] = math.AngleDifference( aAngles[ 2 ], aShoot[ 2 ] )
	end

	local sOverrideStiffness = pData.sOverrideStiffness
	local sOverrideDamping = pData.sOverrideDamping

	local vVelocity = MyTable[ pData.sVelocity ]
	vVelocity:Add( vDelta * ( MyTable[ sOverrideStiffness ] || MyTable[ pData.sStiffness ] ) * flFrameTime )
	vVelocity:Mul( math.exp( -( MyTable[ sOverrideDamping ] || MyTable[ pData.sDamping ] ) * flFrameTime ) )

	if sOverrideStiffness then MyTable[ sOverrideStiffness ] = nil end
	if sOverrideDamping then MyTable[ sOverrideDamping ] = nil end

	aBoneAngles[ 1 ] = aBoneAngles[ 1 ] + vVelocity[ 1 ] * flFrameTime
	aBoneAngles[ 2 ] = aBoneAngles[ 2 ] + vVelocity[ 2 ] * flFrameTime

	local aSet = Angle()
	aSet[ pData.PitchAxis ] = aBoneAngles[ 1 ]
	aSet[ pData.YawAxis ] = aBoneAngles[ 2 ]

	self:ManipulateBoneAngles( iBoneID, aSet )
end
