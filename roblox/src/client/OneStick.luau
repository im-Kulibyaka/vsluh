--!strict
-- С каждой стороны экрана работает только один джойстик: пока палец держит его, соседние касаний не замечают.
local OneStick = {}
local SIDES: { [string]: string } = { Fly = "L", L = "L", TurnL = "L", SwingL = "L", Look = "R", R = "R", TurnR = "R", SwingR = "R" }
local taken: { [string]: string } = {}

function OneStick.take(kind: string): boolean
	local side = SIDES[kind]
	if side and taken[side] and taken[side] ~= kind then
		return false
	end
	if side then
		taken[side] = kind
	end
	return true
end
function OneStick.free(kind: string)
	local side = SIDES[kind]
	if side and taken[side] == kind then
		taken[side] = nil
	end
end

return OneStick
