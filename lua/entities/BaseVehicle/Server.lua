ENT.TRAVERSES = TRAVERSES_NONE
ENT.flMass = 1
ENT.flBuoyancy = 0
ENT.flExitTime = 0

ENT.pSeats = {}

ENT.AutomaticFrameAdvance = true

function ENT:SelectEnterSeat( pPlayer ) end

function ENT:Initialize()
	self:SetUseType( SIMPLE_USE )
end

function ENT:PlayerControls( pPlayer, pCommand )
	
end

function ENT:Think()
	for sSeat, pSeat in pairs( self.pSeats ) do
		local pUser = pSeat.pUser
		if !IsValid( pUser ) then continue end
		pUser:SetNW2Entity( "GAME_pVehicle", self )
		pUser:SetNW2String( "GAME_sSeat", sSeat )
		pUser:SetParent( self )
		// TODO: Does this even properly work lmao
		pUser:SetLocalPos( pSeat.vSeat )
		pUser:SetLocalAngles( pSeat.aSeat || angle_zero )
	end

	self:NextThink( CurTime() )
	return true
end

function ENT:Use( _, pPlayer )
	if !pPlayer:IsPlayer() then return end

	if IsValid( pPlayer:GetNW2Entity "GAME_pVehicle" ) then return end

	local sSeat = self:SelectEnterSeat( pPlayer )

	if !sSeat then
		pPlayer:SendLua [[chat.AddText(Color(255,0,0),language.GetPhrase"VehicleFull")]]
		return
	end

	self:EnterVehicle( pPlayer, sSeat )
end

function ENT:EnterVehicle( pUser, sSeat )
	local pSeat = self.pSeats[ sSeat ]

	if pUser:IsPlayer() then pUser:SendLua( [[chat.AddText(Color(0,255,0),language.GetPhrase"]] .. pSeat.sName .. [[")]] ) end

	pSeat.pUser = pUser

	pUser:SetNW2Entity( "GAME_pVehicle", self )
	pUser:SetNW2String( "GAME_sSeat", sSeat )
	pUser:SetParent( self )
	pUser:SetLocalPos( pSeat.vSeat )
	pUser:SetLocalAngles( pSeat.aSeat || angle_zero )
end

function ENT:LeaveDestroyedVehicle()
end
