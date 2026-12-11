RegisterSchedule( "LegSpin", {
	Execute = function( self, pSchedule, MyTable )
		local pEnemy, pTrueEnemy = MyTable.Enemy

		if IsValid( pEnemy ) then
			local pE, pTE = self:SetupEnemy( pEnemy )
			pEnemy, pTrueEnemy = pE, pTE
			local f = self:BoundingRadius()
			f = f * f
			local v = self:GetPos()
			if pEnemy.__ACTOR_BULLSEYE__ && v:DistToSqr( pEnemy:NearestPoint( v ) ) <= f && ( pEnemy == pTrueEnemy || pTrueEnemy:NearestPoint( pEnemy:GetPos() ):DistToSqr( pEnemy:GetPos() ) > f ) then
				self:ReportPositionAsClear( pEnemy:GetPos() )
				return
			end
		end

		local pData = pSchedule.pSpinnyData

		local pEnemyPath = MyTable.pEnemyPath
		if !pEnemyPath then
			pEnemyPath = Path "Follow"
			MyTable.pEnemyPath = pEnemyPath
		end

		if !pSchedule.bStartedTheSpinnn then
			pSchedule.bStartedTheSpinnn = true

			// TODO: Make this and all the other values change as we go...
			// This will fuck up the calculation below though. And my head.
			pSchedule.flSpinSpeed = math.Rand( pData.GetMinimumSpinSpeed(), pData.GetMaximumSpinSpeed() )

			local flMin, flMax = pData.GetMinimumMoveSpeed(), pData.GetMaximumMoveSpeed()
			pSchedule.flSpinMoveSpeed = math.Rand( Lerp( .5, flMin, flMax ), flMax )

			local flMin, flMax = pData.GetMinimumMoveAcceleration(), pData.GetMaximumMoveAcceleration()
			pSchedule.flSpinMoveAcceleration = math.Rand( Lerp( .5, flMin, flMax ), flMax )

			local flMin, flMax = pData.GetMinimumMoveDeceleration(), pData.GetMaximumMoveDeceleration()
			pSchedule.flSpinMoveDeceleration = math.Rand( Lerp( .5, flMin, flMax ), flMax )

			pSchedule.flSpinQuitChance = math.Rand( .05, 1 / 3 )

			local p = {}
			pSchedule.pEntitiesLegsHaveBeenInContactWith = p
			for sLeg in pairs( pData.Legs ) do p[ sLeg ] = {} end

			MyTable.AnimationSystemHalt( self, MyTable )
			MyTable.PlaySequenceAndMove( self, pData.BeginSequence(), pSchedule.flSpinSpeed, true, function( _, flCycle ) MyTable.Look( self, MyTable ) end )

			if IsValid( pEnemy ) && pEnemyPath:IsValid() then
				pEnemyPath:MoveCursorToClosestPosition( self:GetPos() )
				pSchedule.flForcedSpinTime = CurTime() + math.Clamp( ( pEnemyPath:GetLength() - pEnemyPath:GetCursorPosition() ) / pSchedule.flSpinMoveSpeed, 0, 10 )
			else pSchedule.flForcedSpinTime = 0 end

			return
		end

		MyTable.vaAimTargetBody = nil

		local pEntitiesLegsHaveBeenInContactWith = pSchedule.pEntitiesLegsHaveBeenInContactWith
		for sLeg, pLeg in pairs( pData.Legs ) do
			local pEntitiesLegHaveBeenInContactWith = pEntitiesLegsHaveBeenInContactWith[ sLeg ]
			local pNew = {}

			local bHitSomething

			// For those who really wanna debug this...
			//	debugoverlay.SweptBox(pLeg.Start( self ),pLeg.End( self ),pLeg.Mins(),pLeg.Maxs(),angle_zero,.1,Color(255,0,0))

			if util.TraceHull( {
				start = pLeg.Start( self ),
				endpos = pLeg.End( self ),
				mins = pLeg.Mins(),
				maxs = pLeg.Maxs(),
				filter = function( pEntity )
					if pEntity == self || IsBullshitNonSolidEntity( pEntity ) || MyTable.Disposition( self, pEntity, MyTable ) == D_LI then return false end

					pNew[ pEntity ] = true

					if pEntitiesLegHaveBeenInContactWith[ pEntity ] then return false end

					pLeg.SendEmFlying( self, pEntity, pSchedule.flSpinSpeed )

					bHitSomething = true

					return false
				end
			} ).HitWorld then
				pNew.WORLD = true
				if !pEntitiesLegHaveBeenInContactWith.WORLD then bHitSomething = true end
			end

			if bHitSomething then self:EmitSound( pLeg.SlapSound() ) end

			pEntitiesLegsHaveBeenInContactWith[ sLeg ] = pNew
		end

		// TODO: Allow people to cut off start and end frames so we can spin without micro teleports
		MyTable.DoRootMotionSequence( self, pData.LoopSequence(), pSchedule.flSpinSpeed, true, MyTable )

		local pLocomotion = MyTable.loco
		pLocomotion:SetDesiredSpeed( pSchedule.flSpinMoveSpeed )
		pLocomotion:SetAcceleration( pSchedule.flSpinMoveAcceleration )
		pLocomotion:SetDeceleration( pSchedule.flSpinMoveDeceleration )
		pLocomotion:SetJumpHeight( 0 )

		if IsValid( pEnemy ) then
			MyTable.ManageFlankPath( self, pEnemyPath, pEnemy, pSchedule, MyTable )
		end

		MyTable.GroundMovement( self, pEnemyPath )

		if CurTime() > pSchedule.flForcedSpinTime && math.random() <= pSchedule.flSpinQuitChance * MyTable.m_flFrameTime || !IsValid( pEnemy ) && ( math.random() <= pSchedule.flSpinQuitChance * MyTable.m_flFrameTime * 4 ) then return true end
	end,

	OnLeave = function( self, pSchedule, MyTable, pNew )
		if !pSchedule.bStartedTheSpinnn then return end
		MyTable.sCallMeInRunBehaviour = "LegSpinStop"
		MyTable.fCallMeInRunBehaviour = function()
			local pData = pSchedule.pSpinnyData
			MyTable.AnimationSystemHalt( self, MyTable )
			MyTable.PlaySequenceAndMove( self, pData.EndSequence(), pSchedule.flSpinSpeed, true, function( _, flCycle ) MyTable.Look( self, MyTable ) end )

			local f = pSchedule.fOnComplete
			if f && f( self, pSchedule, MyTable ) then return end

			return true
		end
	end
} )
