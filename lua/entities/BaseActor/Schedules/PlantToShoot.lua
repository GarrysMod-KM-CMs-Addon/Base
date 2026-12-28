// PlantToShoot is just a fancy name I made when making Strogg Blaster Marine
// Actually refers to anything that likes to combat people in the open
// Do not confuse with FreeMovement, which is also in the open, but that's
// because a soldier went "GOING AFTER HIM!!"
// Technically, an enemy that can't plant (e.g. Strogg Shotgun Marine) can still use PlantToShoot

local random = math.random // random is love, random is life

// TODO: Dodging in non-blocked directions

// TODO: Maybe, prolly, use lightweight suppression targets?
// Are they different from on the move suppression targets?
// I have no idea, this will need a whole new R&D department :)

local TraceLine = util.TraceLine
local max = math.max

local coroutine_create = coroutine.create
local coroutine_resume = coroutine.resume
local coroutine_status = coroutine.status

local assert = assert

local function Dodge( self, pSchedule, MyTable, pEnemy )
	MyTable.m_pFiringIsAllowed = {}

	local tValid, iValid = {}, 0

	for sAction, pAction in pairs( MyTable.Dodge ) do
		if sAction == "BaseClass" then continue end

		local vPoint = pAction.Point( self, 1 )

		local flDot = ( vPoint - self:GetPos() ):GetNormalized():Dot( ( pEnemy:GetPos() - self:GetPos() ):GetNormalized() )
		if flDot <= -.9 || flDot >= .9 then continue end

		table.insert( tValid, { pAction.Perform, Lerp( 1 - random() * random() * random() * random(), pAction.MinimumSpeed(), pAction.MaximumSpeed() ) } )

		iValid = iValid + 1
	end

	if iValid > 0 then
		pSchedule.bDodged = true
		local fAction, flMultiplier = unpack( tValid[ random( iValid ) ] )
		fAction( self, MyTable, flMultiplier )
	end
end

// TODO: Properly dodge against things with multiple weapons (e.g., vehicles)
// Returns nil for safe
// Returns false if we MIGHT WANT TO dodge
local function MustDodge( self, pEnemy, pTrueEnemy )
	if pEnemy.GetShootPos && pEnemy.GetAimVector then
		local vShoot = pEnemy:GetShootPos()
		local dShoot = pEnemy:GetAimVector()
		local tr = TraceLine {
			start = vShoot,
			endpos = vShoot + dShoot * 999999,
			mask = MASK_SHOT_HULL,
			filter = SimpleRelatedFilterDouble( pEnemy, pTrueEnemy )
		}
		if tr.Entity == self then return true end
		if TraceLine( {
			start = vShoot,
			endpos = self:GetPos() + self:OBBCenter(),
			mask = MASK_SHOT_HULL,
			filter = SimpleRelatedFilterTripleDouble( self, pEnemy, pTrueEnemy )
		} ).Hit then return end
		if ( self:NearestPoint( tr.HitPos ) - vShoot ):GetNormalized():Dot( dShoot ) > .991444861374 then return false end
	end
end

// TODO: Properly change if we can fire pActiveWeaponTemplates.Weapon dammit! xD

RegisterSchedule( "PlantToShoot", {
	Execute = function( self, pSchedule, MyTable )
		local pEnemy = MyTable.Enemy
		if !IsValid( pEnemy ) then MyTable.AlertGotAllEnemies( self, MyTable ) return true end

		local pEnemy, pTrueEnemy = MyTable.SetupEnemy( self, pEnemy )

		if !pSchedule.flTimer then pSchedule.flTimer = random() * random() * 10 end

		pSchedule.flTimer = pSchedule.flTimer - MyTable.m_flFrameTime

		local pPath = MyTable.pEnemyPath
		if !pPath then
			pPath = Path "Follow"
			MyTable.pEnemyPath = pPath
		end

		MyTable.ManageFlankPath( self, pPath, pEnemy, pSchedule, MyTable )

		local EDefense, flOptional = MyTable.HandleDefense( self, MyTable )
		if EDefense >= DEF_NO_ACTION_NEEDED then
			if EDefense == DEF_DONT_ADVANCE_TO_RANGE then
				// TODO: Handle this, duh xD
			else return end
		end

		local pGoal = pPath:GetCurrentGoal()
		if pGoal then
			MyTable.vaAimTargetBody = MyTable.aNavigation || ( pGoal.pos - self:GetPos() ):Angle()
			MyTable.vaAimTargetPose = MyTable.vaAimTargetBody
		else
			MyTable.vaAimTargetBody = MyTable.aNavigation
			MyTable.vaAimTargetPose = MyTable.vaAimTargetBody
		end

		local vEnemy = pEnemy:GetPos() + pEnemy:OBBCenter()

		local vTarget = pSchedule.vTarget

		if vTarget && vTarget:Distance( vEnemy ) > self:GetPos():Distance( vEnemy ) ^ .8 then
			vTarget = nil
			//	pSchedule.vTarget = nil
		end

		local tr = TraceLine {
			start = MyTable.GetShootPos( self ),
			endpos = vEnemy,
			mask = MASK_SHOT_HULL,
			filter = SimpleRelatedFilterTripleDouble( self, pEnemy, pTrueEnemy )
		}

		if pSchedule.bFireOnTheMove == nil then pSchedule.bFireOnTheMove = random() < .5 end

		if tr.Hit then
			pSchedule.bSeenEnemy = nil
		else
			pSchedule.vTarget = vEnemy

			if !pSchedule.bSeenEnemy && CurTime() > ( pSchedule.flNextSpot || 0 ) then
				MyTable.AnnounceContact( self, MyTable )
			end

			pSchedule.flNextSpot = CurTime() + random() * 8
			pSchedule.bSeenEnemy = true
		end

		if pSchedule.bFireOnTheMove then
			if CurTime() > ( pSchedule.flBurstTime || 0 ) && random() <= 1 * MyTable.m_flFrameTime then pSchedule.bFireOnTheMove = nil end

			local pWeapon = MyTable.pActiveWeaponTemplates.Weapon

			local vShoot, dShoot = pWeapon.BarrelVector( self ), pWeapon.BarrelDirection( self )

			local bEnemy = MyTable.CanAttackCustomSpacePart( self, pEnemy, pTrueEnemy, MyTable, nil, dShoot, vShoot, pWeapon.SpreadX(), pWeapon.SpreadY() )

			if bEnemy || vTarget && MyTable.CanAttackCustomSpacePart( self, vTarget, pTrueEnemy, MyTable, nil, dShoot, vShoot, pWeapon.SpreadX(), pWeapon.SpreadY() ) then
				MyTable.flWeaponPrimaryVolleyTimeMin = 0
				MyTable.flWeaponPrimaryVolleyTimeMax = 6

				MyTable.flWeaponPrimaryVolleyBreakMin = 0
				MyTable.flWeaponPrimaryVolleyBreakMax = 1

				MyTable.flWeaponPrimaryVolleyNonAutomaticDelayMin = 0
				MyTable.flWeaponPrimaryVolleyNonAutomaticDelayMax = 1

				// Strogg don't use CenterTarget. Hunters might... when they are in the game lololo- okay okay I get it! xD
				if bEnemy then
					local vEnemy = pEnemy:GetPos() + pEnemy:OBBCenter()
					MyTable.vaAimTargetBody = vEnemy
					MyTable.vaAimTargetPose = vEnemy
				else
					MyTable.vaAimTargetBody = vTarget
					MyTable.vaAimTargetPose = vTarget
				end

				if MyTable.CanAttackCustomAimPart( self, bEnemy && pEnemy || vTarget, pTrueEnemy, MyTable, nil, dShoot, vShoot, pWeapon.SpreadX(), pWeapon.SpreadY() ) && MyTable.WeaponPrimaryVolleyContainer( self, "Weapon", pWeapon.Automatic(), MyTable ) then
					pSchedule.flBurstTime = math.max( pSchedule.flBurstTime || 0, CurTime() + .5 )

					if pWeapon.IsActive( self ) then
						pWeapon.SetFiringIsAllowed( self, true )
					else
						pWeapon.Deploy( self )
						pSchedule.flBurstTime = math.max( pSchedule.flBurstTime || 0, pWeapon.WillBeReadyBy( self ) + .5 )
					end
	
					MyTable.WEAPON_STANCE = WEAPON_STANCE_AIMING
				end
			else
				MyTable.pActiveWeaponTemplates.Weapon.Holster( self )
				MyTable.WEAPON_STANCE = WEAPON_STANCE_PASSIVE
			end
		else
			if random() <= .4 * MyTable.m_flFrameTime then pSchedule.bFireOnTheMove = true end

			MyTable.pActiveWeaponTemplates.Weapon.Holster( self )
			MyTable.WEAPON_STANCE = WEAPON_STANCE_PASSIVE
		end

		MyTable.MoveAlongPath( self, pPath, MyTable.WEAPON_STANCE == WEAPON_STANCE_PASSIVE && MyTable.flTopSpeed || MyTable.flJogSpeed )

		if CurTime() > ( pSchedule.flBurstTime || 0 ) && pSchedule.flTimer <= 0 then
			local pWeapon = MyTable.pActiveWeaponTemplates.Weapon

			local vShoot, dShoot = pWeapon.BarrelVector( self ), pWeapon.BarrelDirection( self )

			local bDontShoot, vWhere = true
			if MyTable.CanAttackCustomSpacePart( self, pEnemy, pTrueEnemy, MyTable, nil, dShoot, vShoot, pWeapon.SpreadX(), pWeapon.SpreadY() ) then
				bDontShoot = nil
			elseif vTarget && MyTable.CanAttackCustomSpacePart( self, vTarget, pTrueEnemy, MyTable, nil, dShoot, vShoot, pWeapon.SpreadX(), pWeapon.SpreadY() ) then
				vWhere = vTarget
				bDontShoot = nil
			end

			if bDontShoot then
				pSchedule.flTimer = random() * random() * 10

			else
				MyTable.vaAimTargetBody = vEnemy
				MyTable.vaAimTargetPose = vEnemy

				if MyTable.bPlantToShoot then
					if MyTable.IsInPlantDelta( self, vWhere || vEnemy, MyTable ) then
						local pNew = MyTable.SetSchedule( self, "PlantToShootPlant", MyTable )
						pNew.bDodged = pSchedule.bDodged
						pNew.bSeenEnemy = pSchedule.bSeenEnemy
						pNew.vTarget = vWhere
						return
					end
				else
					if MyTable.IsInPewDelta( self, vWhere || vEnemy, MyTable ) then
						local pNew = MyTable.SetSchedule( self, "PlantToShootPew", MyTable )
						pNew.bDodged = pSchedule.bDodged
						pNew.bSeenEnemy = pSchedule.bSeenEnemy
						pNew.vTarget = vWhere
						return
					end
				end
			end
		end

		local bDodge = MustDodge( self, pEnemy, pTrueEnemy )
		if bDodge && random() <= 5 * MyTable.m_flFrameTime || bDodge == false && !pSchedule.bDodged && random() <= .5 * MyTable.m_flFrameTime || random() <= .05 * MyTable.m_flFrameTime && !TraceLine( {
			start = self:EyePos(),
			endpos = pEnemy:GetPos() + pEnemy:OBBCenter(),
			mask = MASK_SHOT_HULL,
			filter = SimpleRelatedFilterTripleDouble( self, pEnemy, pTrueEnemy )
		} ).Hit then
			pSchedule.bDodged = true

			Dodge( self, pSchedule, MyTable, pEnemy )

			if IsValid( pEnemy ) then
				local vEnemy = pEnemy:GetPos() + pEnemy:OBBCenter()
				MyTable.vaAimTargetBody = vEnemy
				MyTable.vaAimTargetPose = vEnemy

				// Always pew at 'em after dodging
				//	if !TraceLine( {
				//		start = MyTable.GetShootPos( self ),
				//		endpos = vEnemy,
				//		mask = MASK_SHOT_HULL,
				//		filter = SimpleRelatedFilterTripleDouble( self, pEnemy, pTrueEnemy )
				//	} ).Hit then
				if MyTable.bPlantToShoot then
					if MyTable.IsInPlantDelta( self, vEnemy, MyTable ) then
						local pNew = MyTable.SetSchedule( self, "PlantToShootPlant", MyTable )
						pNew.bDodged = pSchedule.bDodged
						pNew.bSeenEnemy = pSchedule.bSeenEnemy
						pNew.vTarget = vEnemy
						return
					end
				else
					if MyTable.IsInPewDelta( self, vEnemy, MyTable ) then
						local pNew = MyTable.SetSchedule( self, "PlantToShootPew", MyTable )
						pNew.bDodged = pSchedule.bDodged
						pNew.bSeenEnemy = pSchedule.bSeenEnemy
						pNew.vTarget = vEnemy
						return
					end
				end
			end

			return
		end
	end
} )

RegisterSchedule( "PlantToShootPew", {
	Execute = function( self, pSchedule, MyTable )
		local pCoroutine = pSchedule.pCoroutine

		local pEnemy = MyTable.Enemy
		if !IsValid( pEnemy ) then
			if !pCoroutine then MyTable.AlertGotAllEnemies( self, MyTable ) return true end

			if coroutine_status( pCoroutine ) == "dead" then
				local EDefense, flOptional = MyTable.HandleDefense( self, MyTable )
				if EDefense >= DEF_NO_ACTION_NEEDED then
					if EDefense == DEF_DONT_ADVANCE_TO_RANGE then
						// TODO: Handle this, duh xD
					else return end
				end
	
				local pNew = MyTable.SetSchedule( self, "PlantToShoot", MyTable )
				pNew.bSeenEnemy = pSchedule.bSeenEnemy
	
				return
			end

			assert( coroutine_resume( pCoroutine ) )

			return
		end

		local pEnemy, pTrueEnemy = MyTable.SetupEnemy( self, pEnemy )

		// We can do this even mid coroutine, because why not?!
		// Well, unless we're a Combine Hunter. But those aren't in the game yet :)
		// And, on the second thought, they actualy probably should dodge even when planted.

		local bDodge = MustDodge( self, pEnemy, pTrueEnemy )
		if !pSchedule.bDodged && !pSchedule.bPreDodged && ( bDodge || random() <= 1 / 3 && !TraceLine( {
			start = self:EyePos(),
			endpos = pEnemy:GetPos() + pEnemy:OBBCenter(),
			mask = MASK_SHOT_HULL,
			filter = SimpleRelatedFilterTripleDouble( self, pEnemy, pTrueEnemy )
		} ).Hit ) then
			pSchedule.bDodged = true

			Dodge( self, pSchedule, MyTable, pEnemy )

			if IsValid( pEnemy ) then
				local vEnemy = pEnemy:GetPos() + pEnemy:OBBCenter()
				MyTable.vaAimTargetBody = vEnemy
				MyTable.vaAimTargetPose = vEnemy

				if self:Visible( pEnemy ) && MyTable.IsInPlantDelta( self, vEnemy, MyTable ) then return end
			end

			return
		end

		pSchedule.bPreDodged = true

		if !pCoroutine then
			local bCrouch

			if pEnemy.GetShootPos && pEnemy.GetAimVector then
				if random() < .4 then
					bCrouch = true
				else
					local vShoot = pEnemy:GetShootPos()
					local dShoot = pEnemy:GetAimVector()
	
					local tr = TraceLine {
						start = vShoot,
						endpos = vShoot + dShoot * 999999,
						mask = MASK_SHOT_HULL,
						filter = SimpleRelatedFilterDouble( pEnemy, pTrueEnemy )
					}

					if !TraceLine( {
						start = vShoot,
						endpos = self:GetPos() + self:OBBCenter(),
						mask = MASK_SHOT_HULL,
						filter = SimpleRelatedFilterTripleDouble( self, pEnemy, pTrueEnemy )
					} ).Hit && ( tr.Entity == self || ( self:NearestPoint( tr.HitPos ) - vShoot ):GetNormalized():Dot( dShoot ) > .99619469809 ) && tr.HitPos[ 3 ] > ( self:GetPos() + self:GetUp() * ( MyTable.vHullMaxs[ 3 ] * .75 ) )[ 3 ] then
						bCrouch = random() < .9
					end
				end
			elseif random() < .4 then bCrouch = true end

			pCoroutine = coroutine_create( bCrouch && MyTable.pActiveWeaponTemplates.Weapon.FireCrouchThread || MyTable.pActiveWeaponTemplates.Weapon.FireStandThread )
			pSchedule.pCoroutine = pCoroutine
			assert( coroutine_resume( pCoroutine, self, MyTable ) )
			return
		end

		if coroutine_status( pCoroutine ) == "dead" then
			local EDefense, flOptional = MyTable.HandleDefense( self, MyTable )
			if EDefense >= DEF_NO_ACTION_NEEDED then
				if EDefense == DEF_DONT_ADVANCE_TO_RANGE then
					// TODO: Handle this, duh xD
				else return end
			end

			if MustDodge( self, pEnemy, pTrueEnemy ) || random() <= 1 / 3 && !TraceLine( {
				start = self:EyePos(),
				endpos = pEnemy:GetPos() + pEnemy:OBBCenter(),
				mask = MASK_SHOT_HULL,
				filter = SimpleRelatedFilterTripleDouble( self, pEnemy, pTrueEnemy )
			} ).Hit && !pSchedule.bDodged then
				Dodge( self, pSchedule, MyTable, pEnemy )
				return
			end

			local pNew = MyTable.SetSchedule( self, "PlantToShoot", MyTable )
			pNew.bSeenEnemy = pSchedule.bSeenEnemy
			pNew.vTarget = vTarget

			return
		end

		local vEnemy = pEnemy:GetPos() + pEnemy:OBBCenter()

		local tr = TraceLine {
			start = MyTable.GetShootPos( self ),
			endpos = vEnemy,
			mask = MASK_SHOT_HULL,
			filter = SimpleRelatedFilterTripleDouble( self, pEnemy, pTrueEnemy )
		}

		if !tr.Hit then
			pSchedule.pTarget = pEnemy
			pSchedule.vTarget = vEnemy
		end

		MyTable.vaAimTargetBody = pSchedule.vTarget
		MyTable.vaAimTargetPose = pSchedule.vTarget

		assert( coroutine_resume( pCoroutine ) )
	end
} )

local function LongAssShootFormulaLol( pSchedule )
	pSchedule.flTargetTarget = random() + random() + 30 * random() * random() * random() * random() * random()
	pSchedule.flSuppressTarget = random() + random() + 30 * random() * random() * random()
end

// NOTE: Your PlantThread should most likely support pSchedule.bAimOnly!
RegisterSchedule( "PlantToShootPlant", {
	Execute = function( self, pSchedule, MyTable )
		local pEnemy = MyTable.Enemy
		if !IsValid( pEnemy ) then MyTable.AlertGotAllEnemies( self, MyTable ) return true end

		local pEnemy, pTrueEnemy = MyTable.SetupEnemy( self, pEnemy )

		// We can do this even mid coroutine, because why not?!
		// Well, unless we're a Combine Hunter. But those aren't in the game yet :)
		// And, on the second thought, they actualy probably should dodge even when planted.

		local bDodge = MustDodge( self, pEnemy, pTrueEnemy )
		if bDodge && ( !pSchedule.bPlanted || random() <= 5 * MyTable.m_flFrameTime ) || bDodge == false && !pSchedule.bDodged && random() <= 1 * MyTable.m_flFrameTime || random() <= 1 / 3 && !pSchedule.bDodged && !pSchedule.bPreDodged && !TraceLine( {
			start = self:EyePos(),
			endpos = pEnemy:GetPos() + pEnemy:OBBCenter(),
			mask = MASK_SHOT_HULL,
			filter = SimpleRelatedFilterTripleDouble( self, pEnemy, pTrueEnemy )
		} ).Hit then
			pSchedule.bDodged = true

			pSchedule.flSuppressTimer = 0
			pSchedule.flTargetTimer = 0

			LongAssShootFormulaLol( pSchedule )

			Dodge( self, pSchedule, MyTable, pEnemy )

			if IsValid( pEnemy ) then
				local vEnemy = pEnemy:GetPos() + pEnemy:OBBCenter()
				MyTable.vaAimTargetBody = vEnemy
				MyTable.vaAimTargetPose = vEnemy

				if self:Visible( pEnemy ) && MyTable.IsInPlantDelta( self, vEnemy, MyTable ) then return end
			end

			return
		end

		pSchedule.bPreDodged = true

		if !pSchedule.bInitialized then
			pSchedule.bInitialized = true

			pSchedule.flSuppressTimer = 0
			pSchedule.flTargetTimer = 0

			LongAssShootFormulaLol( pSchedule )
		end

		// TODO: Try to get out of shooting if we need to dodge
		if !pSchedule.bDone then
			local vEnemy = pEnemy:GetPos() + pEnemy:OBBCenter()

			local pWeapon = MyTable.pActiveWeaponTemplates.Weapon

			local vShoot, dShoot = pWeapon.BarrelVector( self ), pWeapon.BarrelDirection( self )

			if MyTable.CanAttackCustomSpacePart( self, pEnemy, pTrueEnemy, MyTable, nil, dShoot, vShoot, pWeapon.SpreadX(), pWeapon.SpreadY() ) then
				local vTarget = pSchedule.vTarget

				if !vTarget || !MyTable.CanAttackCustomSpacePart( self, vTarget, pTrueEnemy, MyTable, nil, dShoot, vShoot, pWeapon.SpreadX(), pWeapon.SpreadY() ) then
					local pNew = MyTable.SetSchedule( self, "PlantToShoot", MyTable )
					pNew.bSeenEnemy = pSchedule.bSeenEnemy
					return
				end

				pSchedule.pTarget = nil

				if pSchedule.bPlanted then
					pSchedule.flSuppressTimer = pSchedule.flSuppressTimer + MyTable.m_flFrameTime
					if pSchedule.flSuppressTimer > pSchedule.flSuppressTarget then pSchedule.bDone = true end
				end
			else
				pSchedule.pTarget = pEnemy
				pSchedule.vTarget = vEnemy

				if pSchedule.bPlanted then
					pSchedule.flTargetTimer = pSchedule.flTargetTimer + MyTable.m_flFrameTime
					if pSchedule.flTargetTimer > pSchedule.flTargetTarget then pSchedule.bDone = true end
				end
			end
		end

		local pCoroutine = pSchedule.pCoroutine

		if !pCoroutine then
			pCoroutine = coroutine_create( MyTable.PlantThread )
			pSchedule.pCoroutine = pCoroutine
			assert( coroutine_resume( pCoroutine, self, pSchedule, MyTable ) )
			return
		end

		if coroutine_status( pCoroutine ) == "dead" then
			local EDefense, flOptional = MyTable.HandleDefense( self, MyTable )
			if EDefense >= DEF_NO_ACTION_NEEDED then
				if EDefense == DEF_DONT_ADVANCE_TO_RANGE then
					// TODO: Handle this, duh xD
				else return end
			end

			if MustDodge( self, pEnemy, pTrueEnemy ) || random() <= 1 / 3 && !TraceLine( {
				start = self:EyePos(),
				endpos = pEnemy:GetPos() + pEnemy:OBBCenter(),
				mask = MASK_SHOT_HULL,
				filter = SimpleRelatedFilterTripleDouble( self, pEnemy, pTrueEnemy )
			} ).Hit && !pSchedule.bDodged then
				Dodge( self, pSchedule, MyTable, pEnemy )
				return
			end

			local pNew = MyTable.SetSchedule( self, "PlantToShoot", MyTable )
			pNew.bSeenEnemy = pSchedule.bSeenEnemy
			pNew.vTarget = pSchedule.vTarget

			return
		end

		assert( coroutine_resume( pCoroutine ) )

		if pSchedule.sReturn == "DELTA" then
			pSchedule.bDone = true
		end
	end
} )
