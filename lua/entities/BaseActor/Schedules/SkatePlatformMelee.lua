RegisterSchedule( "SkatePlatformMelee", { Execute = function( self, pSchedule, MyTable )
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

	local pEnemyPath = MyTable.pEnemyPath
	if !pEnemyPath then
		pEnemyPath = Path "Follow"
		MyTable.pEnemyPath = pEnemyPath
	end

	MyTable.ManageFlankPath( self, pEnemyPath, pEnemy, pSchedule, MyTable )

	MyTable.MoveAlongPath( self, pEnemyPath, MyTable.flTopSpeed, _, SimpleRelatedFilterTripleDouble( self, pEnemy, pTrueEnemy ) )

	if self:Visible( pEnemy ) then
		local vEnemy = pEnemy:GetPos() + pEnemy:OBBCenter()

		MyTable.vaAimTargetBody = ( vEnemy - self:GetPos() ):Angle()

		if !MyTable.bHoldFire then
			local pActiveBodyTemplates = MyTable.pActiveBodyTemplates
			for sName, pWeapon in pairs( MyTable.pActiveWeaponTemplates ) do
				if sName == "BaseClass" then continue end

				MyTable.flWeaponPrimaryVolleyTimeMin = 0
				MyTable.flWeaponPrimaryVolleyTimeMax = 8

				MyTable.flWeaponPrimaryVolleyBreakMin = 0
				MyTable.flWeaponPrimaryVolleyBreakMax = 6 * math.random()

				MyTable.flWeaponPrimaryVolleyNonAutomaticDelayMin = 0
				MyTable.flWeaponPrimaryVolleyNonAutomaticDelayMax = 2 * math.random()

				if MyTable.WeaponPrimaryVolleyContainer( self, sName, pWeapon.Automatic(), MyTable ) && MyTable.CanAttackCustom( self, pEnemy, pTrueEnemy, MyTable, nil, pWeapon.BarrelDirection( self ), pWeapon.BarrelVector( self ), pWeapon.SpreadX(), pWeapon.SpreadY(), 15 ) then
					FireWeapon( self, sName, pWeapon )
				end

				local pAttachment = pActiveBodyTemplates[ pWeapon.Attachment() ]
				pAttachment.SetAimTarget( self, vEnemy )
			end
		end
	else
		local pGoal = pEnemyPath:GetCurrentGoal()
		if pGoal then MyTable.vaAimTargetBody = ( pGoal.pos - self:GetPos() ):Angle() end
	end

	if !self:IsOnGround() then return end

	if math.random() <= .05 * MyTable.m_flFrameTime then
		// We just ASSUME it has only one legspin and PRAY TO GOD that it does
		local _, pSpinnyData = next( MyTable.LegSpin )
		if pSpinnyData then
			pEnemyPath:MoveCursorToClosestPosition( self:GetPos() )
			if ( pEnemyPath:GetLength() - pEnemyPath:GetCursorPosition() ) / pSpinnyData.GetMaximumMoveSpeed() <= math.Rand( 4, 8 ) then
				local pSpin = MyTable.SetSchedule( self, "LegSpin", MyTable )
				pSpin.pSpinnyData = pSpinnyData
				return
			end
		end
	end

	// TODO: SkatePlatformCircle schedule to
	// drive away while they chase us like idiots
	// so we can just keep shooting them
	// (should trigger when they start meleeing us)
	local EDefense, flOptional = MyTable.HandleDefense( self, MyTable )
	if EDefense >= DEF_NO_ACTION_NEEDED then
		if EDefense == DEF_DONT_ADVANCE_TO_RANGE then
			// TODO: Handle this, duh xD
		else return end
	end

	local f = MyTable.CheckAndDoDumbMelee
	if f then
		local p = f( self, MyTable, pEnemy, pTrueEnemy )
		if p then
			p.fOnComplete = function()
				MyTable.SetSchedule( self, "SkatePlatformMelee", MyTable )
				return true
			end
			p.fOnInterrupt = p.fOnComplete
			return
		end
	end
end } )