hook.Add( "InitPostEntity", "Campaign", function()
	if engine.ActiveGamemode() != "campaign" then
		ErrorNoHaltWithStack "Gamemode must be campaign"

		hook.Add( "Think", "Shit", function()
			for _, pPlayer in player.Iterator() do
				pPlayer:ConCommand "disconnect"
			end
		end )
	end
end )

hook.Add( "PlayerSpawn", "Campaign", function( pPlayer )
	pPlayer:GodEnable()
	pPlayer:SetNoDraw( true )
	pPlayer:SetHealth( 1e8 )
	pPlayer:SetMaxHealth( 1e8 )
end )

hook.Add( "IsSpawnpointSuitable", "Campaign", function() return true end )

include "Voice.lua"
CORE_VOICE_MODE( VOICE_LOBBY )
