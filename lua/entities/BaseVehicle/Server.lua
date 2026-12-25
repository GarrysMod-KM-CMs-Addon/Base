ENT.TRAVERSES = TRAVERSES_NONE
ENT.flMass = 1
ENT.flBuoyancy = 0
ENT.flExitTime = 0

ENT.pSeats = {}
ENT.pSeatBinds = {}
ENT.pUserToSeat = {}
ENT.pCommands = {}

ENT.AutomaticFrameAdvance = true

function ENT:SelectEnterSeat( pPlayer ) end

function ENT:Initialize() self:SetUseType( SIMPLE_USE ) end

function ENT:AllowPassengerDamage() return true end

function ENT:Think()
	for sSeat, pSeat in pairs( self.pSeats ) do
		local pUser = pSeat.pUser

		if !IsValid( pUser ) then
			if pUser != nil then self.pUserToSeat[ pUser ] = nil end
			continue
		end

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

	if pUser:IsPlayer() then pUser:SendLua( [[chat.AddText(Color(255,255,255),language.GetPhrase"]] .. pSeat.sName .. [[Name")]] ) end

	pUser.GAME_pVehicle = self

	pSeat.pUser = pUser

	self.pUserToSeat[ pUser ] = sSeat

	pUser:SetNW2Entity( "GAME_pVehicle", self )
	pUser:SetNW2String( "GAME_sSeat", sSeat )
	pUser:SetParent( self )
	pUser:SetLocalPos( pSeat.vSeat )
	pUser:SetLocalAngles( pSeat.aSeat || angle_zero )
end

function ENT:SwitchSeats( pUser, sSeat )
	self.pSeats[ self.pUserToSeat[ pUser ] ].pUser = nil

	local pSeat = self.pSeats[ sSeat ]

	if pUser:IsPlayer() then pUser:SendLua( [[chat.AddText(Color(255,255,255),language.GetPhrase"]] .. pSeat.sName .. [[Name")]] ) end

	pSeat.pUser = pUser

	self.pUserToSeat[ pUser ] = sSeat

	pUser:SetNW2Entity( "GAME_pVehicle", self )
	pUser:SetNW2String( "GAME_sSeat", sSeat )
	pUser:SetParent( self )
	pUser:SetLocalPos( pSeat.vSeat )
	pUser:SetLocalAngles( pSeat.aSeat || angle_zero )
end
