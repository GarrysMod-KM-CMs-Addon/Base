RegisterSchedule( "VehicleAirMoveToLoS", { Execute = function( self, pSchedule, MyTable )
	local tEnemies = MyTable.tEnemies
	if table.IsEmpty( tEnemies ) then return true end
	local pEnemy = MyTable.Enemy
	if !IsValid( pEnemy ) then MyTable.AlertGotAllEnemies( self, MyTable ) return true end
	local pEnemy, pTrueEnemy = MyTable.SetupEnemy( self, pEnemy )
	local pVehicle = MyTable.GAME_pVehicle
	if bit.band( pVehicle.TRAVERSES, TRAVERSES_AIR ) == 0 then MyTable.SetSchedule( self, "VehicleBase", MyTable ) return end

	if !pSchedule.vPoint then pSchedule.vPoint = self:GetPos() end
	if !pSchedule.vStart then pSchedule.vStart = self:GetPos() end

	local vEnemy = pEnemy:GetPos() + pEnemy:OBBCenter()
	local vCenter = pVehicle:GetPos() + pVehicle:OBBCenter()
	local vPoint = pSchedule.vPoint

	if !MyTable.bHoldFire && pVehicle:MachineGunWeaponCanHit( vEnemy, pTrueEnemy ) then
		local a = ( vEnemy - vCenter ):Angle()
		a[ 1 ] = 0
		a[ 3 ] = 0
		pVehicle:Turn( a )
		pVehicle:AimWeapon( vEnemy )

		if pVehicle:MachineGunWeaponHits( vEnemy, pTrueEnemy ) then
			MyTable.flWeaponPrimaryVolleyTimeMin = 0
			MyTable.flWeaponPrimaryVolleyTimeMax = 8

			MyTable.flWeaponPrimaryVolleyBreakMin = 0
			MyTable.flWeaponPrimaryVolleyBreakMax = 2

			if MyTable.WeaponPrimaryVolleyContainer( self, "VehicleMachineGun", true, MyTable ) then pVehicle:FireMachineGunWeapon() end
		end
	else
		local a = ( vPoint - pSchedule.vStart ):Angle()
		a[ 1 ] = 0 // Should ideally be clamped between something like [ -45, 45 ] but who cares
		a[ 3 ] = 0
		pVehicle:Turn( a )
		pVehicle:AimWeapon( a )
	end

	local tr = util.TraceLine {
		start = vPoint,
		endpos = vEnemy,
		filter = IsValid( pTrueEnemy ) && { self, pEnemy, pTrueEnemy } || { self, pEnemy },
		mask = MASK_SHOT_HULL
	}

	// If we can't see them from there, tell engage to find us a new point...
	if tr.Hit then MyTable.SetSchedule( self, "VehicleAirEngage", MyTable ) return end

	pVehicle:Move( DEPRECATED_CalculateVelocity( vPoint, vCenter, pVehicle:GetPhysicsObject():GetVelocity(), pVehicle.flTopSpeed, pVehicle.flAcceleration ) )
	if vCenter:DistToSqr( vPoint ) <= ( pVehicle:BoundingRadius() * pVehicle:BoundingRadius() ) then
		MyTable.SetSchedule( self, "VehicleAirEngage", MyTable )
	end
end } )
