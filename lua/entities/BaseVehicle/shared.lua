AddCSLuaFile()

ENT.Type = "anim"
ENT.Base = "base_anim"

DEFINE_BASECLASS "base_anim"

ENT.__VEHICLE__ = true

if SERVER then include "Server.lua" end

scripted_ents.Register( ENT, "BaseVehicle" )
