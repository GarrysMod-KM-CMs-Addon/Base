AddCSLuaFile()
DEFINE_BASECLASS "BaseActor"

ENT.__ACTOR_PLAYER__ = true

if SERVER then include "Server.lua" end

scripted_ents.Register( ENT, "BaseActorPlayer" )