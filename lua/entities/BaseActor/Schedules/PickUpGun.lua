local CALM_AIM_STIFFNESS = 2 / 3
local CALM_AIM_DAMPING = 1 + 2 / 3

local function PickUpGun( self, pSchedule, MyTable )
	local flTime = CurTime() + 1 + math.random() * math.random() * 8

	local flNextLook = 0

	local pWeapon = pSchedule.pWeapon

	local aLookOffset

	if CurTime() > ( MyTable.flNextWeaponLookAround || 0 ) then
		if !pSchedule.aInitialFacing then
			pSchedule.aInitialFacing = pWeapon:GetPos() - self:EyePos()
			pSchedule.aInitialFacing[ 3 ] = 0
			if math.random( 2 ) == 1 then pSchedule.aInitialFacing:Negate() end
			pSchedule.aInitialFacing = pSchedule.aInitialFacing:Angle()
		end
	
		MyTable.vaAimTargetBody = pSchedule.aInitialFacing
	
		while CurTime() <= flTime do
			MyTable.WEAPON_STANCE = WEAPON_STANCE_SHOULDER
	
			MyTable.Stand( self )
	
			MyTable.flOverrideAimStiffnessThisTick = MyTable.flAimStiffness * CALM_AIM_STIFFNESS
			MyTable.flOverrideAimDampingThisTick = MyTable.flAimDamping * CALM_AIM_DAMPING
	
			if CurTime() > flNextLook then
				aLookOffset = Angle( math.Rand( -20, 20 ), math.Rand( -50, 50 ) )
				MyTable.vaAimTargetPose = MyTable.vaAimTargetBody + aLookOffset
				flNextLook = CurTime() + ( math.abs( aLookOffset[ 1 ] ) + math.abs( aLookOffset[ 2 ] ) ) / ( 120 - 100 * math.random() * math.random() )
			end
	
			coroutine.yield()
		end
	
		MyTable.vaAimTargetPose = nil
	
		flNextLook = 0
	
		if math.random( 2 ) == 1 then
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
		
			local flTime = CurTime() + 1 + math.random() * math.random() * 8
		
			while CurTime() <= flTime do
				MyTable.WEAPON_STANCE = WEAPON_STANCE_SHOULDER
	
				MyTable.Stand( self )
	
				MyTable.flOverrideAimStiffnessThisTick = MyTable.flAimStiffness * CALM_AIM_STIFFNESS
				MyTable.flOverrideAimDampingThisTick = MyTable.flAimDamping * CALM_AIM_DAMPING
	
				if CurTime() > flNextLook then
					aLookOffset = Angle( math.Rand( -20, 20 ), math.Rand( -50, 50 ) )
					MyTable.vaAimTargetPose = MyTable.vaAimTargetBody + aLookOffset
					flNextLook = CurTime() + ( math.abs( aLookOffset[ 1 ] ) + math.abs( aLookOffset[ 2 ] ) ) / ( 120 - 100 * math.random() * math.random() )
				end
		
				coroutine.yield()
			end
		end
	end

	local pPath = pSchedule.pPath
	if !pPath then
		pPath = Path "Follow"
		pSchedule.pPath = pPath
	end

	local flStuckTime, vLastPos = 0, self:GetPos()

	while flStuckTime <= 4 do
		MyTable.WEAPON_STANCE = WEAPON_STANCE_SHOULDER

		MyTable.flOverrideAimStiffnessThisTick = MyTable.flAimStiffness * CALM_AIM_STIFFNESS
		MyTable.flOverrideAimDampingThisTick = MyTable.flAimDamping * CALM_AIM_DAMPING

		if CurTime() > flNextLook then
			aLookOffset = Angle( math.Rand( -20, 20 ), math.Rand( -60, 60 ) )
			flNextLook = CurTime() + ( math.abs( aLookOffset[ 1 ] ) + math.abs( aLookOffset[ 2 ] ) ) / ( 120 - 100 * math.random() * math.random() )
		end

		local vGoal = pWeapon:GetPos()

		local pGoal = pPath:GetCurrentGoal()
		if pGoal then
			MyTable.vaAimTargetBody = MyTable.aNavigation || ( pGoal.pos - self:GetPos() ):Angle()
		else
			MyTable.vaAimTargetBody = GetVelocity( self ):Angle()
		end

		MyTable.vaAimTargetPose = MyTable.vaAimTargetBody + aLookOffset

		if LevelOfDetail( pSchedule, "flNextPath" ) then MyTable.ComputePath( self, pPath, vGoal ) end

		MyTable.MoveAlongPath( self, pPath, MyTable.flWalkSpeed )

		local f = self:OBBMaxs()[ 1 ]
		if self:GetPos():DistToSqr( vGoal ) <= f * f then
			MyTable.SetSchedule( self, "AlertLookAround", MyTable )
		end

		local f = MyTable.flWalkSpeed * MyTable.m_flFrameTime
		if self:GetPos():DistToSqr( vLastPos ) <= f * f then
			flStuckTime = flStuckTime + MyTable.m_flFrameTime
		else
			flStuckTime = math.max( 0, flStuckTime - MyTable.m_flFrameTime )
		end
		vLastPos = self:GetPos()

		local v = self:GetShootPos()
		local f = MyTable.GAME_flReach
		f = f * f
		if v:DistToSqr( pWeapon:NearestPoint( v ) ) <= f || self:GetPos():DistToSqr( pWeapon:NearestPoint( self:GetPos() ) ) <= f then
			MyTable.SetActiveWeapon( self, pWeapon, MyTable )
			return true
		end

		coroutine.yield()
	end
end

RegisterSchedule( "PickUpGun", { Execute = function( self, pSchedule, MyTable )
	if !table.IsEmpty( MyTable.tEnemies ) then
		MyTable.flNextWeaponLookAround = CurTime() + 10 - ( 1 - math.random() * math.random() ) * 10
		return false
	end

	local pWeapon = pSchedule.pWeapon

	if !IsValid( pWeapon ) || IsValid( pWeapon:GetOwner() ) || IsValid( pWeapon:GetParent() ) then
		MyTable.flNextWeaponLookAround = CurTime() + 10 - ( 1 - math.random() * math.random() ) * 10
		return false
	end

	local pCoroutine = pSchedule.m_pCoroutine

	if !pSchedule.m_pCoroutine then
		pCoroutine = coroutine.create( PickUpGun )
		pSchedule.m_pCoroutine = pCoroutine
	end

	local bNoErrors, Return = coroutine.resume( pCoroutine, self, pSchedule, MyTable )
	if !bNoErrors then
		MyTable.flNextWeaponLookAround = CurTime() + 10 - math.random() * math.random() * 10
		return true
	end
end } )
