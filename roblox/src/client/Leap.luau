-- Прыжок и приземление больших монстров: одно состояние на тело, углы берутся из Gait (роли LeftHip, Waist, ...).
local Gait = require(script.Parent:WaitForChild("Gait")) :: any
local Leap = {}

export type State = { air: number, rise: number, fall: number, land: number }

function Leap.new(): State
	return { air = 0, rise = 0, fall = 0, land = 0 }
end

function Leap.update(state: State, root: BasePart, stand: number, character: Instance, delta: number)
	local params = RaycastParams.new()
	params.FilterDescendantsInstances = { character }
	params.RespectCanCollide = true
	local speed = root.AssemblyLinearVelocity.Y
	local grounded = workspace:Raycast(root.Position, Vector3.new(0, -stand - 2.5, 0), params) ~= nil and speed < 25
	state.air += ((if grounded then 0 else 1) - state.air) * (1 - math.exp(-delta * 12))
	state.rise += (math.clamp(speed / 45, -1, 1) - state.rise) * (1 - math.exp(-delta * 8))
	if not grounded then
		state.fall = math.min(state.fall, speed)
	else
		if state.fall < -12 then
			state.land = math.clamp(-state.fall / 85, 0.35, 1)
		end
		state.fall = 0
	end
	state.land *= math.exp(-delta * 4)
	return state.air > 0.01 or state.land > 0.01
end

-- Повороты по ролям в осях тела и доля приседа при касании земли
function Leap.turns(state: State): ({ [string]: CFrame }, number)
	local crouch = state.land * (1 - state.air)
	local angles, result = Gait.air(state.rise, os.clock()), {}
	local low = Gait.crouch(crouch)
	for role, angle in angles do
		local extra = low[role] or { 0, 0, 0 }
		result[role] = CFrame.Angles(
			math.rad(angle[1] * state.air + extra[1]),
			math.rad(angle[2] * state.air + extra[2]),
			math.rad(angle[3] * state.air + extra[3])
		)
	end
	return result, crouch
end

return Leap
