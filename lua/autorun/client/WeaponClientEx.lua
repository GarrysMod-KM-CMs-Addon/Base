local tan = math.tan
local EyePos = EyePos
local ScrH = ScrH
local Distance = FindMetaTable( "Vector" ).Distance

local DEG2RAD_HALF = math.pi / 360
local TWO_THIRDS = 2 / 3

// Don't ask why this lives here xD
local l_flLastFOV = 90
hook.Add( "RenderScene", "Graphics", function( _, _, flFOV ) l_flLastFOV = flFOV end )
function EyeFoV() return l_flLastFOV end

function Tangent2Pixel( flTangent, vMuzzle, vTarget )
	if !flTangent || flTangent == 0 then return 0 end

	local flEyeDist = Distance( EyePos(), vTarget )
	if flEyeDist <= .001 then return 0 end

	return flTangent * ( Distance( vMuzzle, vTarget ) / flEyeDist ) * ( ScrH() * TWO_THIRDS ) / tan( l_flLastFOV * DEG2RAD_HALF )
end
