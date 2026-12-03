// Currently only this for now
// TODO: Support epic slow walking while shooting them
RegisterSchedule( "SkatePlatform", { Execute = function( self, pSchedule, MyTable )
	MyTable.SetSchedule( self, "SkatePlatformMelee", MyTable )
end } )
