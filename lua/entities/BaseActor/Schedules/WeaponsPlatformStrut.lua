// TODO: Dramatic gunning turn? Not sure how that'd work with DRY lol

// Casual range bladder urgency (per-event probability for volley openers)
local function fGetStrutExcreteChance( MyTable )
	local flAmount = MyTable.LAT_flAmount
	local flFloor = MyTable.LAT_flManifoldFloor
	local flCrit = MyTable:LAT_GetCritical()

	if flAmount <= flFloor then return 0 end
	if flAmount >= flCrit then return 1 end

	local flRatio = ( flAmount - flFloor ) / ( flCrit - flFloor )
	return math.Clamp( .2 + .8 * ( flRatio ^ .58 ), 0, 1 )
end

// Continuous per-second hazard rate while suppressing at range
local function fGetStrutContinuousRate( MyTable )
	local flAmount = MyTable.LAT_flAmount
	local flFloor = MyTable.LAT_flManifoldFloor
	local flCrit = MyTable:LAT_GetCritical()

	if flAmount <= flFloor then return 0 end
	if flAmount >= flCrit then return 999 end

	local flRatio = math.Clamp( ( flAmount - flFloor ) / ( flCrit - flFloor ), 0, 1 )
	return .022 + .258 * ( flRatio ^ .85 )
end

local function fCalcStrutVoid( MyTable )
	local flAmount = MyTable.LAT_flAmount

	if flAmount >= MyTable.LAT_flSize * .72 && math.random() < .85 then return flAmount end

	local flResidual = flAmount < 18 && math.Rand( .8, 1.5 ) || ( MyTable.LAT_flResidualMin * math.Rand( .75, 1.15 ) )
	local flVoidable = math.max( 0, flAmount - flResidual )
	local flVoidFraction = math.Rand( .82, .95 )

	return math.min( flVoidable * flVoidFraction, flAmount )
end

local function fStrutExcrete( self, MyTable, pSchedule, pEnemy )
	local flVoidAmount = fCalcStrutVoid( MyTable )

	MyTable.TauntExcrete( self, flVoidAmount, MyTable, function()
		if IsValid( pEnemy ) then MyTable.vaAimTargetPose = pEnemy:GetPos() + pEnemy:OBBCenter() end
	end )

	if math.random( 4 ) == 1 then MyTable.SetSchedule( self, "WeaponsPlatformMelee", MyTable ) end
end

RegisterSchedule( "WeaponsPlatformStrut", { Execute = function( self, pSchedule, MyTable )
	MyTable.flDontDoIntimidationWalkTime = CurTime() + 1
	MyTable.sDontDoIntimidationWalkTime = "WeaponsPlatformStrut"

	local fGekkoChirpControllerCombat = MyTable.GekkoChirpControllerCombat
	if fGekkoChirpControllerCombat then fGekkoChirpControllerCombat( self, MyTable ) end

	if table.IsEmpty( MyTable.tBullseyes ) then MyTable.AlertGotAllEnemies( self, MyTable ) return true end

	local pEnemy = MyTable.Enemy
	if !IsValid( pEnemy ) then MyTable.AlertGotAllEnemies( self, MyTable ) return true end

	local pEnemy, pTrueEnemy = self:SetupEnemy( pEnemy )

	local f
	local fCommonDistanceValue = MyTable.CommonDistanceValue
	if fCommonDistanceValue then
		f = fCommonDistanceValue( self, MyTable ) * 1.25
	end
	f = f || self:BoundingRadius()
	f = f * f
	local v = self:GetPos()
	if pEnemy.__ACTOR_BULLSEYE__ && v:DistToSqr( pEnemy:NearestPoint( v ) ) <= f && ( pEnemy == pTrueEnemy || pTrueEnemy:NearestPoint( pEnemy:GetPos() ):DistToSqr( pEnemy:GetPos() ) > f ) then
		self:ReportPositionAsClear( pEnemy:GetPos() )
		return
	end

	if !pSchedule.m_bInitialized then
		if self:Visible( pEnemy ) then pSchedule.bStopFirstTaunt = true end

		pSchedule.m_bInitialized = true
	end

	local f = MyTable.CheckAndDoDumbMelee
	if f then
		local p = f( self, MyTable, pEnemy, pTrueEnemy )
		if p then
			p.fOnComplete = function()
				if math.random( 3 ) == 1 then
					MyTable.SetSchedule( self, "WeaponsPlatformMelee", MyTable )
					return true
				end

				MyTable.SetSchedule( self, pSchedule, MyTable )
				return true
			end
			p.fOnInterrupt = p.fOnComplete
			return
		end
	end

	if MyTable.HandleDefense( self, MyTable ) != DEF_SAFE then
		MyTable.SetSchedule( self, "WeaponsPlatformMelee", MyTable )
		return
	end

	// Really low chance to just go "ah fuck it"
	if math.random() <= .012 * MyTable.m_flFrameTime then
		MyTable.SetSchedule( self, "WeaponsPlatformMelee", MyTable )
		return
	end

	local pEnemyPath = MyTable.pEnemyPath
	if !pEnemyPath then
		pEnemyPath = Path "Follow"
		MyTable.pEnemyPath = pEnemyPath
	end

	MyTable.ManageFlankPath( self, pEnemyPath, pEnemy, pSchedule, MyTable )

	MyTable.MoveAlongPath( self, pEnemyPath, MyTable.flPurposeWalkSpeed || MyTable.flWalkSpeed, _, SimpleRelatedFilterTripleDouble( self, pEnemy, pTrueEnemy ), nil, nil, nil, function()
		if MyTable.HandleHeadJumpStill && pEnemyPath:IsValid() && MyTable.IsInterceptJumpLegalMedium( self, pEnemy, nil, true ) then
			//	pEnemyPath:Invalidate()

			MyTable.HandleHeadJumpStill( self, MyTable, pEnemy, pSchedule, function()
				if math.random( 3 ) == 1 then
					MyTable.SetSchedule( self, "WeaponsPlatformMelee", MyTable )
					return true
				end

				MyTable.SetSchedule( self, pSchedule, MyTable )
				return true
			end )

			return true
		end
	end, function()
		if MyTable.HandleHeadJumpStill && pEnemyPath:IsValid() && MyTable.IsInterceptJumpLegalMedium( self, pEnemy, nil, true ) then
			pEnemyPath:Invalidate()

			MyTable.HandleHeadJumpStill( self, MyTable, pEnemy, pSchedule, function()
				if math.random( 3 ) == 1 then
					MyTable.SetSchedule( self, "WeaponsPlatformMelee", MyTable )
					return true
				end

				MyTable.SetSchedule( self, pSchedule, MyTable )
				return true
			end )

			return true
		end
	end )

	local pGoal = pEnemyPath:GetCurrentGoal()
	if pGoal then
		MyTable.vaAimTargetBody = ( pGoal.pos - self:GetPos() ):Angle()
	else
		MyTable.vaAimTargetBody = pEnemy:GetPos()
	end

	local pHead = MyTable.pActiveBodyTemplates.Head
	if pHead then
		pHead.SetAimTarget( self, pEnemy:GetPos() + pEnemy:OBBCenter() )
	
		local pMachineGun = MyTable.pActiveWeaponTemplates.MachineGun
	
		local flDelay = math.Clamp( pMachineGun.Damage() / pEnemy:Health(), 0, 1 )

		local vPos, dDir = pMachineGun.BarrelVector( self ), pMachineGun.BarrelDirection( self )

		if !pSchedule.iMode then pSchedule.iMode = math.random( 3 ) end

		if pSchedule.iMode == 1 then
			MyTable.flWeaponPrimaryVolleyTimeMin = 0
			MyTable.flWeaponPrimaryVolleyTimeMax = 6

			MyTable.flWeaponPrimaryVolleyBreakMin = 0
			MyTable.flWeaponPrimaryVolleyBreakMax = 1

			MyTable.flWeaponPrimaryVolleyNonAutomaticDelayMin = 0
			MyTable.flWeaponPrimaryVolleyNonAutomaticDelayMax = 0
		elseif pSchedule.iMode == 2 && flDelay > 60 / 425 then
			MyTable.flWeaponPrimaryVolleyTimeMin = 0
			MyTable.flWeaponPrimaryVolleyTimeMax = 6

			MyTable.flWeaponPrimaryVolleyBreakMin = 0
			MyTable.flWeaponPrimaryVolleyBreakMax = 1

			MyTable.flWeaponPrimaryVolleyNonAutomaticDelayMin = 60 / 425
			MyTable.flWeaponPrimaryVolleyNonAutomaticDelayMax = 60 / 425
		else
			MyTable.flWeaponPrimaryVolleyTimeMin = 0
			MyTable.flWeaponPrimaryVolleyTimeMax = 3

			MyTable.flWeaponPrimaryVolleyBreakMin = 0
			MyTable.flWeaponPrimaryVolleyBreakMax = .5

			MyTable.flWeaponPrimaryVolleyNonAutomaticDelayMin = 0
			MyTable.flWeaponPrimaryVolleyNonAutomaticDelayMax = flDelay * ( 1 - math.random() * math.random() )
		end

		local bAttack = MyTable.CanAttackCustomSpacePart( self, pEnemy, pTrueEnemy, MyTable, nil, dDir, vPos, pMachineGun.SpreadX(), pMachineGun.SpreadY() )

		if bAttack then
			pSchedule.vLastSuppress = pEnemy:GetPos() + pEnemy:OBBCenter()
			pSchedule.bContinueSuppressing = math.random( 2 ) == 1

			if pSchedule.bWasSuppressing then
				if math.random( 2 ) == 1 then
					if pSchedule.iMode == 1 then pSchedule.iMode = math.random( 2, 3 )
					elseif pSchedule.iMode == 2 then pSchedule.iMode = math.random( 2 ) == 1 && 1 || 3
					elseif pSchedule.iMode == 3 then pSchedule.iMode = math.random( 1, 2 ) end
				end

				pSchedule.bWasSuppressing = nil
			end

			if MyTable.CanAttackCustomAimPart( self, pEnemy, pTrueEnemy, MyTable, nil, dDir, vPos, pMachineGun.SpreadX(), pMachineGun.SpreadY() ) && MyTable.WeaponPrimaryVolleyContainer( self, "MachineGun", nil, MyTable ) then
				FireWeapon( self, "MachineGun", pMachineGun )
			end
		else
			local vLastSuppress = pSchedule.vLastSuppress
			if !vLastSuppress then MyTable.SetSchedule( self, "WeaponsPlatformMelee", MyTable ) return end

			local vEnemy = pEnemy:GetPos() + pEnemy:OBBCenter()
			if vLastSuppress:Distance( vEnemy ) > self:GetPos():Distance( vEnemy ) ^ .8 then
				MyTable.SetSchedule( self, "WeaponsPlatformMelee", MyTable )
				return
			end

			if !pSchedule.bWasSuppressing then
				if math.random( 2 ) == 1 then
					if pSchedule.iMode == 1 then pSchedule.iMode = math.random( 2, 3 )
					elseif pSchedule.iMode == 2 then pSchedule.iMode = math.random( 2 ) == 1 && 1 || 3
					elseif pSchedule.iMode == 3 then pSchedule.iMode = math.random( 1, 2 ) end
				end

				pSchedule.bWasSuppressing = true
			end

			if pSchedule.bContinueSuppressing then
				pHead.SetAimTarget( self, vLastSuppress )

				if MyTable.WeaponPrimaryVolleyContainer( self, "MachineGun", nil, MyTable ) && MyTable.CanAttackCustom( self, vLastSuppress, pTrueEnemy, MyTable, nil, dDir, vPos, pMachineGun.SpreadX(), pMachineGun.SpreadY() ) then
					FireWeapon( self, "MachineGun", pMachineGun )
				end
			end
		end
	
		if !pSchedule.flAttackMooDelay then pSchedule.flAttackMooDelay = math.random() * math.random() * 2 end
	
		if bAttack then
			if MyTable.sChargeSchedule then
				local flDistance = pEnemyPath:GetLength() - pEnemyPath:GetCursorPosition()

				local f = MyTable.flChargeSpeed * MyTable.flChargeTimeMin * .4

				if flDistance <= f && math.random() <= MyTable.m_flFrameTime * .012 then
					local pCharge = MyTable.SetSchedule( self, MyTable.sChargeSchedule, MyTable )
					pCharge.fOnComplete = function()
						if math.random( 3 ) == 1 then
							MyTable.SetSchedule( self, "WeaponsPlatformMelee", MyTable )
							return true
						end

						MyTable.SetSchedule( self, pSchedule, MyTable )
						MyTable.flDontDoIntimidationWalkTime = CurTime() + 1
						MyTable.sDontDoIntimidationWalkTime = "WeaponsPlatformStrut"
						return true
					end
					pCharge.fOnInterrupt = pCharge.fOnComplete
				end
			end

			if CurTime() > ( pSchedule.flPerformingJump || 0 ) then
				if MyTable.LAT_flAmount && math.random() <= fGetStrutContinuousRate( MyTable ) * MyTable.m_flFrameTime then
					fStrutExcrete( self, MyTable, pSchedule, pEnemy )
					return
				elseif math.random() <= .016 * MyTable.m_flFrameTime then
					MyTable.Taunt( self, pEnemy, MyTable )
					return
				end
			end
	
			if CurTime() <= ( pSchedule.flJustMooed || 0 ) then
				pSchedule.bAttackMooed = true
				pSchedule.flJustMooed = CurTime() + 4
	
			elseif !pSchedule.bAttackMooed && CurTime() > pSchedule.flAttackMooDelay then
				pSchedule.bAttackMooed = true
				pSchedule.flJustMooed = CurTime() + 4

				if !pSchedule.bStopFirstTaunt then
					if MyTable.LAT_flAmount && math.random() < fGetStrutExcreteChance( MyTable ) then
						fStrutExcrete( self, MyTable, pSchedule, pEnemy )
						return
					elseif math.random() <= .4 then
						MyTable.Taunt( self, pEnemy, MyTable )
						return
					end
				elseif MyTable.LAT_flAmount && math.random() < fGetStrutExcreteChance( MyTable ) then
					fStrutExcrete( self, MyTable, pSchedule, pEnemy )
					return
				end
	
				pSchedule.bStopFirstTaunt = nil
	
				MyTable.LowIfAvailable( self, MyTable )
			end
		else
			pSchedule.bWallFire = nil
			pSchedule.bAttackMooed = nil
			pSchedule.flAttackMooDelay = CurTime() + math.random() * math.random() * 2
		end
	else
		MyTable.vaAimTargetPose = pEnemy:GetPos() + pEnemy:OBBCenter()
	end

	if !self:IsOnGround() || CurTime() <= ( pSchedule.flPerformingJump || 0 ) then return end

	if MyTable.sJumpOnTheirHeadSchedule && math.random() <= .035 * MyTable.m_flFrameTime && MyTable.IsInterceptJumpLegal( self, pEnemy ) then
		pEnemyPath:Invalidate()

		if MyTable.HandleHeadJump then
			MyTable.HandleHeadJump( self, MyTable, pEnemy, pSchedule, function()
				if math.random( 3 ) == 1 then
					MyTable.SetSchedule( self, "WeaponsPlatformMelee", MyTable )
					return true
				end

				MyTable.SetSchedule( self, pSchedule, MyTable )
				MyTable.flDontDoIntimidationWalkTime = CurTime() + 1
				MyTable.sDontDoIntimidationWalkTime = "WeaponsPlatformStrut"
				return true
			end )
		else
			local vIntercept = MyTable.InterceptJump( self, pEnemy, nil, MyTable.flJumpHeight )
			if vIntercept then
				vIntercept:Sub( self:GetPos() )

				local pSchedule = MyTable.SetSchedule( self, MyTable.sJumpOnTheirHeadSchedule, MyTable )
				pSchedule.aLook = vIntercept:Angle()
				pSchedule.fOnComplete = function()
					if math.random( 3 ) == 1 then
						MyTable.SetSchedule( self, "WeaponsPlatformMelee", MyTable )
						return true
					end

					MyTable.SetSchedule( self, pSchedule, MyTable )
					MyTable.flDontDoIntimidationWalkTime = CurTime() + 1
					MyTable.sDontDoIntimidationWalkTime = "WeaponsPlatformStrut"
					return true
				end
			end
		end

		return
	end
end } )