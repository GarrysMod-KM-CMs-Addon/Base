// TODO: Only inspect the ground if we're searching a place where an enemy recently was

ENT.tAlertSearchedAreas = {}
ENT.tAlertContext = {}

local function fGetAlertContinuousRate( MyTable )
	local flAmount = MyTable.LAT_flAmount
	local flFloor = MyTable.LAT_flManifoldFloor
	local flCrit = MyTable:LAT_GetCritical()

	if flAmount < flFloor then return 0 end
	if flAmount >= flCrit then return 999 end

	local flRatio = ( flAmount - flFloor ) / ( flCrit - flFloor )
	return .014 + .236 * ( flRatio ^ .82 )
end

local function fCalcAlertVoid( MyTable )
	local flAmount = MyTable.LAT_flAmount

	if flAmount >= MyTable.LAT_flSize * .72 && math.random() < .85 then return flAmount end

	local flResidual = flAmount < 18 && math.Rand( 1, 2 ) || ( MyTable.LAT_flResidualMin * math.Rand( .8, 1.2 ) )
	local flVoidable = math.max( 0, flAmount - flResidual )
	local flVoidFraction = math.Rand( .80, .92 )

	return math.min( flVoidable * flVoidFraction, flAmount )
end

local function fAlertExcrete( self, MyTable )
	local flVoidAmount = fCalcAlertVoid( MyTable )

	MyTable.sCallMeInRunBehaviour = "Excrete"
	MyTable.fCallMeInRunBehaviour = function()
		MyTable.NormalExcrete( self, flVoidAmount, MyTable, function()
			MyTable.vaAimTargetPose = nil
		end )
	end
end

function ENT:PrepareAlert( MyTable )
	//	MyTable.tAlertSearchedAreas = {}
	MyTable.tAlertContext = {}
end

function ENT:ShareAlertContext( pOther, MyTable )
	// Nuh uh!
	//	pOther.tAlertSearchedAreas = {}
	pOther.tAlertContext = table.Copy( MyTable.tAlertContext )
	pOther:SetSchedule( "Alert" ).ALERT_PREPARED = true
end

RegisterSchedule( "Alert", { Execute = function( self, pSchedule, MyTable )
	local tEnemies = MyTable.tEnemies
	if !table.IsEmpty( tEnemies ) then return true end

	MyTable.EScheduleState = ACTOR_STATE_ALERT

	if !pSchedule.ALERT_PREPARED then MyTable.PrepareAlert( self, MyTable ) end

	MyTable.SetSchedule( self, "AlertFindDestination", MyTable )
end } )

local function LookAround( self, pSchedule, MyTable )
	if math.random( 5 ) == 1 then
		local pNew = MyTable.SetSchedule( self, "AlertFindDestination", MyTable )
		pNew.bShutTheHellUp = math.random( 3 ) == 1 && !pSchedule.bShutTheHellUp || !!pSchedule.bShutTheHellUp
		pNew.bInspectTheGround = math.random( 3 ) == 1 && !pSchedule.bInspectTheGround || !!pSchedule.bInspectTheGround
		pNew.flInspectTheGround = math.random( 3 ) == 1 && ( math.random() * .5 ) || pSchedule.flInspectTheGround
		return
	end

	local flTime = CurTime() + 1 + math.random() * math.random() * 8

	local flNextLook = 0

	MyTable.vaAimTargetBody = pSchedule.aInitialFacing

	while CurTime() <= flTime do
		MyTable.Stand( self, MyTable.bILoveToInspectTheGround && pSchedule.bInspectTheGround && pSchedule.flInspectTheGround || 1 )

		if CurTime() > flNextLook then
			local a = Angle( math.Rand( -20, 20 ), math.Rand( -70, 70 ) )
			MyTable.vaAimTargetPose = MyTable.vaAimTargetBody + a
			flNextLook = CurTime() + ( math.abs( a[ 1 ] ) + math.abs( a[ 2 ] ) ) / math.Rand( 20, 40 )
		end

		coroutine.yield()
	end

	if math.random( 3 ) == 1 then
		local pNew = MyTable.SetSchedule( self, "AlertFindDestination", MyTable )
		pNew.bShutTheHellUp = math.random( 3 ) == 1 && !pSchedule.bShutTheHellUp || !!pSchedule.bShutTheHellUp
		pNew.bInspectTheGround = math.random( 3 ) == 1 && !pSchedule.bInspectTheGround || !!pSchedule.bInspectTheGround
		pNew.flInspectTheGround = math.random( 3 ) == 1 && ( math.random() * .5 ) || pSchedule.flInspectTheGround
		return
	end

	MyTable.vaAimTargetPose = nil

	local t, i = {}, 0
	local f = MyTable.ForceTurnAroundLeft
	if f then table.insert( t, f ) i = i + 1 end
	local f = MyTable.ForceTurnAroundRight
	if f then table.insert( t, f ) i = i + 1 end
	local f = MyTable.ForceTurnLeft
	if f then table.insert( t, f ) i = i + 1 end
	local f = MyTable.ForceTurnRight
	if f then table.insert( t, f ) i = i + 1 end

	if i > 0 then
		MyTable.sCallMeInRunBehaviour = "ForceTurn"
		MyTable.fCallMeInRunBehaviour = function()
			t[ math.random( i ) ]( self, MyTable )
			MyTable.vaAimTargetBody = self:GetAngles()
		end

		coroutine.yield()
	else
		MyTable.vaAimTargetBody = ( -pSchedule.aInitialFacing:Forward() ):Angle()
	
		coroutine.wait( math.Rand( 1, 2 ) )
	end

	flNextLook = 0

	local flTime = CurTime() + 1 + math.random() * math.random() * 8

	while CurTime() <= flTime do
		MyTable.Stand( self, MyTable.bILoveToInspectTheGround && pSchedule.bInspectTheGround && pSchedule.flInspectTheGround || 1 )

		if CurTime() > flNextLook then
			local a = Angle( math.Rand( -20, 20 ), math.Rand( -70, 70 ) )
			MyTable.vaAimTargetPose = MyTable.vaAimTargetBody + a
			flNextLook = CurTime() + ( math.abs( a[ 1 ] ) + math.abs( a[ 2 ] ) ) / math.Rand( 20, 40 )
		end

		coroutine.yield()
	end

	local pNew = MyTable.SetSchedule( self, "AlertFindDestination", MyTable )
	pNew.bShutTheHellUp = math.random( 3 ) == 1 && !pSchedule.bShutTheHellUp || !!pSchedule.bShutTheHellUp
	pNew.bInspectTheGround = math.random( 3 ) == 1 && !pSchedule.bInspectTheGround || !!pSchedule.bInspectTheGround
	pNew.flInspectTheGround = math.random( 3 ) == 1 && ( math.random() * .5 ) || pSchedule.flInspectTheGround
end

RegisterSchedule( "AlertLookAround", { Execute = function( self, pSchedule, MyTable )
	local tEnemies = MyTable.tEnemies
	if !table.IsEmpty( tEnemies ) then return true end

	MyTable.EScheduleState = ACTOR_STATE_ALERT

	if !pSchedule.aInitialFacing then
		local aAngles = self:GetAngles()
		aAngles[ 3 ] = 0 // Juuuust in case
		pSchedule.aInitialFacing = aAngles
	end

	if pSchedule.bShutTheHellUp == nil then pSchedule.bShutTheHellUp = math.random( 2 ) == 1 end
	if pSchedule.bInspectTheGround == nil then pSchedule.bInspectTheGround = math.random( 2 ) == 1 end
	if pSchedule.flInspectTheGround == nil then pSchedule.flInspectTheGround = math.random() * .5 end

	if pSchedule.bShutTheHellUp then
		local fHush = MyTable.GekkoChirpControllerHush
		if fHush then fHush( self, MyTable, MyTable.m_flFrameTime ) end
	else
		local fRaise = MyTable.GekkoChirpControllerRandom
		if fRaise then fRaise( self, MyTable, MyTable.m_flFrameTime ) end
	end

	local pCoroutine = pSchedule.m_pCoroutine

	if !pSchedule.m_pCoroutine then
		pCoroutine = coroutine.create( LookAround )
		pSchedule.m_pCoroutine = pCoroutine
	end

	local bNoErrors, Return = coroutine.resume( pCoroutine, self, pSchedule, MyTable )
	if !bNoErrors then return true end
end } )

// TODO: As they walk, they should turn their head left and/or right
// using tracelines to aforementioned directions
local function GoToDestination( self, pSchedule, MyTable )
	local vGoal = pSchedule.pDestination:GetCenter()

	local pPath = pSchedule.pPath
	if !pPath then
		pPath = Path "Follow"
		pSchedule.pPath = pPath
	end

	local flStuckTime, vLastPos = 0, self:GetPos()

	while flStuckTime <= 4 do
		if MyTable.LAT_flAmount && math.random() <= fGetAlertContinuousRate( MyTable ) * MyTable.m_flFrameTime then
			fAlertExcrete( self, MyTable, pSchedule.vInvestigatePos )
			return
		end

		local pGoal = pPath:GetCurrentGoal()
		if pGoal then
			MyTable.vaAimTargetBody = MyTable.aNavigation || ( pGoal.pos - self:GetPos() ):Angle()
		else
			MyTable.vaAimTargetBody = GetVelocity( self ):Angle()
		end
		MyTable.vaAimTargetPose = self:GetAngles()

		if LevelOfDetail( pSchedule, "flNextPath" ) then MyTable.ComputePath( self, pPath, vGoal ) end

		MyTable.MoveAlongPath( self, pPath, MyTable.flWalkSpeed, MyTable.bILoveToInspectTheGround && pSchedule.bInspectTheGround && pSchedule.flInspectTheGround || 1 )

		local f = self:OBBMaxs()[ 1 ]
		if self:GetPos():DistToSqr( vGoal ) <= f * f then
			local pNew = MyTable.SetSchedule( self, "AlertLookAround", MyTable )
			pNew.bShutTheHellUp = math.random( 3 ) == 1 && !pSchedule.bShutTheHellUp || !!pSchedule.bShutTheHellUp
			pNew.bInspectTheGround = math.random( 3 ) == 1 && !pSchedule.bInspectTheGround || !!pSchedule.bInspectTheGround
			pNew.flInspectTheGround = math.random( 3 ) == 1 && ( math.random() * .5 ) || pSchedule.flInspectTheGround
			return
		end

		local f = MyTable.flWalkSpeed * MyTable.m_flFrameTime
		if self:GetPos():DistToSqr( vLastPos ) <= f * f then
			flStuckTime = flStuckTime + MyTable.m_flFrameTime
		else
			flStuckTime = math.max( 0, flStuckTime - MyTable.m_flFrameTime )
		end
		vLastPos = self:GetPos()

		coroutine.yield()
	end

	local pNew = MyTable.SetSchedule( self, "AlertLookAround", MyTable )
	pNew.bShutTheHellUp = math.random( 3 ) == 1 && !pSchedule.bShutTheHellUp || !!pSchedule.bShutTheHellUp
	pNew.bInspectTheGround = math.random( 3 ) == 1 && !pSchedule.bInspectTheGround || !!pSchedule.bInspectTheGround
	pNew.flInspectTheGround = math.random( 3 ) == 1 && ( math.random() * .5 ) || pSchedule.flInspectTheGround
end

local function TellAlliesTheAreaIsClear( MyTable, EIdentifier )
	MyTable.tAlertSearchedAreas[ EIdentifier ] = CurTime()

	for pAlly in pairs( MyTable:GetAlliesByClass() ) do
		if pAlly.EScheduleState == ACTOR_STATE_ALERT then
			pAlly.tAlertSearchedAreas[ EIdentifier ] = CurTime()
		end
	end
end

RegisterSchedule( "AlertFindDestination", { Execute = function( self, pSchedule, MyTable )
	local tEnemies = MyTable.tEnemies
	if !table.IsEmpty( tEnemies ) then return true end

	MyTable.EScheduleState = ACTOR_STATE_ALERT

	MyTable.vaAimTargetBody = nil
	MyTable.vaAimTargetPose = nil

	if pSchedule.bShutTheHellUp == nil then pSchedule.bShutTheHellUp = math.random( 2 ) == 1 end
	if pSchedule.bInspectTheGround == nil then pSchedule.bInspectTheGround = math.random( 2 ) == 1 end
	if pSchedule.flInspectTheGround == nil then pSchedule.flInspectTheGround = math.random() * .5 end

	if pSchedule.bShutTheHellUp then
		local fHush = MyTable.GekkoChirpControllerHush
		if fHush then fHush( self, MyTable, MyTable.m_flFrameTime ) end
	else
		local fRaise = MyTable.GekkoChirpControllerRandom
		if fRaise then fRaise( self, MyTable, MyTable.m_flFrameTime ) end
	end

	local pDestination = pSchedule.pDestination
	if !pDestination then
		MyTable.Stand( self, MyTable.bILoveToInspectTheGround && pSchedule.bInspectTheGround && pSchedule.flInspectTheGround || 1 )

		if MyTable.LAT_flAmount && math.random() <= fGetAlertContinuousRate( MyTable ) * MyTable.m_flFrameTime then
			fAlertExcrete( self, MyTable, pSchedule.vInvestigatePos )
			return
		end

		if pSchedule.bSearching then return end

		pSchedule.bSearching = true

		ACTOR_QUEUE( function()
			if !IsValid( self ) || MyTable.Schedule != pSchedule then return true end

			local pIterator = MyTable.SearchAreas( self, nil, function() return math.random() end, MyTable )

			while true do
				for i = 1, 16 do
					if !IsValid( self ) || MyTable.Schedule != pSchedule then return true end

					local pArea = pIterator()
					if pArea == nil then
						local pNew = MyTable.SetSchedule( self, "AlertLookAround", MyTable )
						pNew.bShutTheHellUp = math.random( 3 ) == 1 && !pSchedule.bShutTheHellUp || !!pSchedule.bShutTheHellUp
						pNew.bInspectTheGround = math.random( 3 ) == 1 && !pSchedule.bInspectTheGround || !!pSchedule.bInspectTheGround
						pNew.flInspectTheGround = math.random( 3 ) == 1 && ( math.random() * .5 ) || pSchedule.flInspectTheGround
						return true
					end

					if MyTable.tAlertSearchedAreas[ pArea:GetID() ] then
						coroutine.yield()
						continue
					end

					// TODO: Replace this with an actually adequate traceline lmfao
					if pArea:IsPartiallyVisible( self:GetPos() + self:OBBCenter(), self ) then
						TellAlliesTheAreaIsClear( MyTable, pArea:GetID() )
						coroutine.yield()
						continue
					end

					TellAlliesTheAreaIsClear( MyTable, pArea:GetID() )
					pSchedule.pDestination = pArea
					return true
				end
			end
		end )

		return
	end

	local pCoroutine = pSchedule.m_pCoroutine

	if !pSchedule.m_pCoroutine then
		pCoroutine = coroutine.create( GoToDestination )
		pSchedule.m_pCoroutine = pCoroutine
	end

	local bNoErrors, Return = coroutine.resume( pCoroutine, self, pSchedule, MyTable )
	if !bNoErrors then return true end
end } )
