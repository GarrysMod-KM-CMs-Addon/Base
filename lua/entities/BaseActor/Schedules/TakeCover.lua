ENT.tPreScheduleResetVariables.vActualCover = false
ENT.tPreScheduleResetVariables.vActualTarget = false

local util_TraceLine = util.TraceLine

local insert = table.insert
local DistanceToLine = util.DistanceToLine
local SortByMember = table.SortByMember

RegisterSchedule( "TakeCover", { Execute = function( self, pSchedule, MyTable )
	MyTable.WEAPON_STANCE = MyTable.Moving_WEAPON_STANCE

	local pEnemy = MyTable.Enemy
	if !IsValid( pEnemy ) then MyTable.AlertGotAllEnemies( self, MyTable ) return true end

	local pEnemy, pTrueEnemy = MyTable.SetupEnemy( self, pEnemy )

	local pEnemyPath = MyTable.pEnemyPath
	if !pEnemyPath then
		pEnemyPath = Path "Follow"
		MyTable.pEnemyPath = pEnemyPath
	end

	local vCover = MyTable.vCover
	local tCover = MyTable.pCover

	if !vCover || !tCover then
		// TODO: This should use new yielded pathing.
		// That, and also, the entire suppression thing here should be replaced with MangaeOnTheMoveSuppressionTarget
		MyTable.ComputeFlankPath( self, pEnemyPath, pEnemy )

		if pSchedule.bBeganSearching then
			MyTable.WEAPON_STANCE = WEAPON_STANCE_AIMING

			local iClip = MyTable.GetWeaponClipPrimary( self, MyTable )
			if iClip!= -1 && iClip <= 0 then MyTable.WeaponReload( self, MyTable ) end

			local vPos = self:GetPos()
	
			local vEnemyCenter = pEnemy:GetPos() + pEnemy:OBBCenter()

			local tFilter = pEnemy == pTrueEnemy && SimpleRelatedFilterDouble( self, pEnemy ) || SimpleRelatedFilterTriple( self, pEnemy, pTrueEnemy )

			local trStandToCenter, trDuckToCenter = util_TraceLine {
				start = vPos + Vector( 0, 0, MyTable.vHullMaxs[ 3 ] ),
				endpos = vEnemyCenter,
				mask = MASK_SHOT_HULL,
				filter = tFilter
			}, util_TraceLine {
				start = vPos + Vector( 0, 0, MyTable.vHullDuckMaxs[ 3 ] ),
				endpos = vEnemyCenter,
				mask = MASK_SHOT_HULL,
				filter = tFilter
			}

			if !trStandToCenter.Hit || !trDuckToCenter.Hit then
				local flHealth = pEnemy:Health()
				local ws, w = 0 // Weapon Strength
				for wep in pairs( MyTable.tWeapons ) do
					if wep.__SPECIAL_WEAPON_TYPE__ then continue end
					local t = wep.Primary_flDelay || 0
					if t <= 0 then continue end
					local d = wep.Primary_flDamage || 0
					if d <= 0 then continue end
					local nws = math.abs( flHealth - 1 / ( wep.Primary.Automatic && t || t + MyTable.flWeaponPrimaryVolleyNonAutomaticDelayMax ) * d * ( wep.Primary_iNum || 1 ) )
					if nws < ws then w, ws = wep, nws end
				end

				if !trStandToCenter.Hit && !trDuckToCenter.Hit then
					if CurTime() > ( pSchedule.flNextDuck || 0 ) then
						pSchedule.bDuck = math.random() <= .5
						pSchedule.flNextDuck = CurTime() + math.Rand( 0, 8 )
					end
					MyTable.Stand( self, pSchedule.bDuck && 0 || 1, MyTable )
				else MyTable.Stand( self, trStandToCenter.Hit && 0 || 1, MyTable ) end

				MyTable.vaAimTargetBody = vEnemyCenter
				MyTable.vaAimTargetPose = MyTable.vaAimTargetBody

				local pWeapon = MyTable.Weapon
				if !IsValid( pWeapon ) then return false end

				local flRecoil = pWeapon.flRecoil
				if flRecoil then
					local flDistance = MyTable.GetShootPos( self, MyTable ):Distance( MyTable.vaAimTargetBody )
					if flRecoil <= 0 || flDistance < 1792 / flRecoil then
						MyTable.flWeaponPrimaryVolleyTimeMin = 0
						MyTable.flWeaponPrimaryVolleyTimeMax = 0
						
						MyTable.flWeaponPrimaryVolleyBreakMin = 0
						MyTable.flWeaponPrimaryVolleyBreakMax = 0
						
						MyTable.flWeaponPrimaryVolleyNonAutomaticDelayMin = 0
						MyTable.flWeaponPrimaryVolleyNonAutomaticDelayMax = .2
					end
				end

				if MyTable.CanAttackHelper( self, pEnemy, MyTable ) then MyTable.RangeAttack( self, MyTable ) end
				return
			else
				local flDistSqr = math.max( 512, math.Remap( vPos:Distance( pEnemy:GetPos() ), 0, 4096, 512, 1024 ) ) / MyTable.flCombatState
				flDistSqr = flDistSqr * flDistSqr
				local vSuppressionPoint = pSchedule.vSuppressionPoint
				// TODO: Validate the point, duh xD
				if vSuppressionPoint then
					local trStandToCenter, trDuckToCenter = util_TraceLine {
						start = vPos + Vector( 0, 0, MyTable.vHullMaxs[ 3 ] ),
						endpos = vSuppressionPoint,
						mask = MASK_SHOT_HULL,
						filter = tFilter
					}, util_TraceLine {
						start = vPos + Vector( 0, 0, MyTable.vHullDuckMaxs[ 3 ] ),
						endpos = vSuppressionPoint,
						mask = MASK_SHOT_HULL,
						filter = tFilter
					}

					if trStandToCenter.Hit && trDuckToCenter.Hit then pSchedule.vSuppressionPoint = nil return end

					if !trStandToCenter.Hit && !trDuckToCenter.Hit then
						if CurTime() > ( pSchedule.flNextDuck || 0 ) then
							pSchedule.bDuck = math.random() <= .5
							pSchedule.flNextDuck = CurTime() + math.Rand( 0, 8 )
						end
						MyTable.Stand( self, pSchedule.bDuck && 0 || 1, MyTable )
					else MyTable.Stand( self, trStandToCenter.Hit && 0 || 1, MyTable ) end

					MyTable.vaAimTargetBody = vSuppressionPoint
					MyTable.vaAimTargetPose = MyTable.vaAimTargetBody

					local pWeapon = MyTable.Weapon
					if !IsValid( pWeapon ) then return false end

					if MyTable.CanAttackHelper( self, vSuppressionPoint, MyTable ) then MyTable.RangeAttack( self, MyTable ) end
				else
					// Suppression searches are relatively light, especially when we use SHORT angles
					if !LevelOfDetail( pSchedule, "flNextSuppressionSearch", .1 ) then return end
					vPos = vPos + Vector( 0, 0, MyTable.vHullMaxs[ 3 ] )
					pEnemyPath:MoveCursorToClosestPosition( self:GetPos() )
					local iCursor = pEnemyPath:GetCursorPosition()
					local aDirection = pEnemyPath:GetPositionOnPath( iCursor )
					pEnemyPath:MoveCursor( self:BoundingRadius() * MyTable.flPathStabilizer )
					aDirection = pEnemyPath:GetPositionOnPath( pEnemyPath:GetCursorPosition() ) - aDirection
					aDirection = aDirection:Angle()
					local vTarget = pEnemy:GetPos() + pEnemy:OBBCenter()
					for _, flGlobalAnglePitch in ipairs( self:GetPos()[ 1 ] > pEnemy:GetPos()[ 1 ] && ACTOR_PITCH_ANGLES_SHORT_UP || ACTOR_PITCH_ANGLES_SHORT_DOWN ) do
						for _, flGlobalAngleYaw in ipairs( math.random( 2 ) == 1 && ACTOR_PITCH_ANGLES_SHORT_LEFT || ACTOR_PITCH_ANGLES_SHORT_RIGHT ) do
							local aAim = aDirection + Angle( flGlobalAnglePitch, flGlobalAngleYaw )
							local vAim = aAim:Forward()
							local tr = util_TraceLine {
								start = vPos,
								endpos = vPos + vAim * 999999,
								mask = MASK_SHOT_HULL,
								filter = tFilter
							}
							local _, vPoint = DistanceToLine( vPos, tr.HitPos, vTarget )
							if util_TraceLine( {
								start = vPoint,
								endpos = vTarget,
								mask = MASK_SHOT_HULL,
								filter = tFilter
							} ).Hit || vPoint:DistToSqr( vTarget ) > flDistSqr then continue end
							pSchedule.vSuppressionPoint = vPoint
							return
						end
					end
				end
			end
			return
		end

		pSchedule.bBeganSearching = true

		ACTOR_QUEUE( function()
			if !IsValid( self ) || MyTable.Schedule != pSchedule || !IsValid( pEnemy ) then return true end

			MyTable.vCover = nil

			self:Stand( self:GetCrouchTarget() )

			local pIterator = MyTable.SearchAreas( self, nil, nil, MyTable )

			local tAllies = MyTable:GetAlliesByClass()

			local flTakenDistSqr = self:OBBMaxs()[ 1 ]
			flTakenDistSqr = flTakenDistSqr * flTakenDistSqr

			local vMaxs = MyTable.vHullDuckMaxs || MyTable.vHullMaxs

			local vHitMaxs = MyTable.vHullDuckHitCheckMaxs || MyTable.vHullDuckMaxs || MyTable.vHullMaxs

			local vMins = Vector( MyTable.vHullDuckMins || MyTable.vHullMins )
			vMins[ 3 ] = vMins[ 3 ] + vMaxs[ 3 ] * .2

			local vForHullMins = Vector( vMins )
			vForHullMins[ 1 ] = vForHullMins[ 1 ] * .75
			vForHullMins[ 2 ] = vForHullMins[ 2 ] * .75

			local vForHullMaxs = Vector( vMaxs )
			vForHullMaxs[ 1 ] = vForHullMaxs[ 1 ] * .75
			vForHullMaxs[ 2 ] = vForHullMaxs[ 2 ] * .75

			local tCovers

			while true do
				for i = 1, 2 do
					if !IsValid( self ) || MyTable.Schedule != pSchedule || !IsValid( pEnemy ) then return true end
	
					local pArea = pIterator()
					if pArea == nil then
						// REPEAT!!! AND TRY HARDER!!!
						pIterator = MyTable.SearchAreas( self, nil, nil, MyTable )
						continue
					end
	
					tCovers = {}
	
					for _, tCover in ipairs( __COVERS_STATIC__[ pArea:GetID() ] || {} ) do
						insert( tCovers, { tCover, DistanceToLine( tCover.vStart, tCover.vEnd, self:GetPos() ) } )
					end
	
					SortByMember( tCovers, 2, true )
	
					for _, tData in ipairs( tCovers ) do
						if !IsValid( self ) || MyTable.Schedule != pSchedule || !IsValid( pEnemy ) then return true end

						local tCover = tData[ 1 ]
	
						if !MyTable.IsValidCoverCandidate( self, tCover, pEnemyPath, MyTable ) then continue end
	
						local vStart, vEnd = tCover.vStart, tCover.vEnd
	
						local vDirection = vEnd - vStart
	
						local flStep, flStart, flEnd
						if vStart:DistToSqr( self:GetPos() ) <= vEnd:DistToSqr( self:GetPos() ) then
							flStart, flEnd, flStep = 0, vDirection:Length(), vMaxs[ 1 ]
						else
							flStart, flEnd, flStep = vDirection:Length(), 0, -vMaxs[ 1 ]
						end
	
						vDirection:Normalize()
	
						local vOff = tCover.bRight && vDirection:Angle():Right() || -vDirection:Angle():Right()
						vOff = vOff * vMaxs[ 1 ] * 1.5

						for flCurrent = flStart, flEnd, flStep do
							local vCover = vStart + vDirection * flCurrent + vOff

							if util.TraceHull( {
								start = vCover,
								endpos = vCover + vMaxs,
								mins = vForHullMins,
								maxs = vForHullMaxs,
								filter = self
							} ).Hit then continue end
	
							// Supply it with vMaxs because we have, in fact, precomputed them
							if !MyTable.IsValidCoverPoint( self, vCover, tCover, pEnemy, pEnemyPath, MyTable, vHitMaxs ) then continue end
	
							if tAllies then
								local b
								for pAlly in pairs( tAllies ) do
									if self == pAlly then continue end
									if pAlly.vActualCover && pAlly.vActualCover:DistToSqr( vCover ) <= flTakenDistSqr || pAlly.vActualTarget && pAlly.vActualTarget:DistToSqr( vCover ) <= flTakenDistSqr then b = true break end
								end
								if b then continue end
							end
	
							MyTable.vCover = vCover
							MyTable.pCover = tCover
	
							pSchedule.bBeganSearching = nil
	
							return true
						end
						coroutine.yield()
					end
				end
				coroutine.yield()
			end
		end )
		return
	end

	MyTable.vActualCover = vCover

	local pPath = pSchedule.pPath
	if !pPath then pPath = Path "Follow" pSchedule.pPath = pPath end

	if LevelOfDetail( pSchedule, "flNextPath" ) then MyTable.ComputePath( self, pPath, vCover ) end

	if LevelOfDetail( pSchedule, "flNextEnemyPath" ) then MyTable.ComputeFlankPath( self, pEnemyPath, pEnemy ) end

	if LevelOfDetail( pSchedule, "flNextCheck" ) && ( !MyTable.IsValidCoverCandidate( self, tCover, pEnemyPath, MyTable ) || !MyTable.IsValidCoverPoint( self, vCover, tCover, pEnemy, pEnemyPath, MyTable ) ) then
		MyTable.vCover = nil
		MyTable.pCover = nil
		// Purge the schedule instead of trying to search with this one again
		MyTable.SetSchedule( self, "TakeCover", MyTable )
		return
	end

	local f = self:OBBMaxs()[ 1 ] * .5
	if self:GetPos():DistToSqr( vCover ) <= ( f * f ) then return true end

	local iClip = MyTable.GetWeaponClipPrimary( self, MyTable )
	if iClip != -1 && iClip <= 0 then MyTable.WeaponReload( self, MyTable ) end

	local vSuppress = MyTable.ManageOnTheMoveSuppressionTarget( self, pSchedule, pEnemy, pTrueEnemy, pEnemyPath )
	if vSuppress then
		MyTable.MoveAlongPath( self, pPath, MyTable.flJogSpeed, 1 )
		MyTable.CenterTarget( self, v, MyTable )
		if MyTable.CanAttackHelper( self, pEnemy, MyTable ) then MyTable.RangeAttack( self, MyTable ) end
	else
		local pGoal = pPath:GetCurrentGoal()
		if pGoal then
			MyTable.vaAimTargetBody = ( pGoal.pos - self:GetPos() ):Angle()
			MyTable.vaAimTargetPose = MyTable.vaAimTargetBody
		end

		MyTable.MoveAlongPathToCover( self, pPath, nil, self:OBBMaxs()[ 1 ] * .5 )
	end
end } )
