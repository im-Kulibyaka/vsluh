-- Эффект удара и убийства Organator, снятый с его модуля: вспышка колец, кровавые куски со следами, отброс, звуки.
-- shared.KillFx(тело, куда отбросить): им бьёт live/harken.luau.
local api = ...
local Debris = game:GetService("Debris")
-- count - сколько частиц за раз, flat - кольца лежат поперёк удара, look - свойства излучателя
local EMITTERS = {
	{ count = 2, flat = false, look = { Rotation = { -360, 360 }, Transparency = { { 0, 1, 0 }, { 0.25, 0.5, 0 }, { 1, 1, 0 } }, Lifetime = { 0.25, 0.5 }, Speed = { 0, 0 }, LightEmission = 1, Size = { { 0, 0, 0 }, { 0.375, 0.938, 0.313 }, { 1, 12.5, 0 } }, Texture = "rbxassetid://7016047535" } },
	{ count = 2, flat = false, look = { Orientation = "VelocityPerpendicular", LightEmission = 1, Transparency = { { 0, 1, 0 }, { 0.25, 0.75, 0 }, { 1, 1, 0 } }, Lifetime = { 0.5, 1 }, Speed = { 0.001, 0.001 }, Size = { { 0, 0, 0 }, { 0.375, 1.563, 0.156 }, { 1, 12.5, 0 } }, SpreadAngle = { -360, 360 }, Texture = "rbxassetid://838367768" } },
	{ count = 2, flat = false, look = { FlipbookMode = "OneShot", FlipbookFramerate = { 45, 45 }, Size = { { 0, 0.313, 0 }, { 0.375, 1.563, 0.313 }, { 1, 12.5, 0 } }, Rotation = { -360, 360 }, Transparency = { { 0, 1, 0 }, { 0.25, 0, 0 }, { 0.75, 0, 0 }, { 1, 1, 0 } }, Lifetime = { 0.125, 0.25 }, Speed = { 0, 0 }, LightEmission = 1, FlipbookLayout = "Grid4x4", Texture = "rbxassetid://10198434999" } },
	{ count = 2, flat = false, look = { FlipbookMode = "OneShot", LightEmission = 1, SpreadAngle = { -360, 360 }, ZOffset = 1, Rotation = { -360, 360 }, Transparency = { { 0, 0, 0 }, { 1, 1, 0 } }, Lifetime = { 1, 2 }, Speed = { 0, 0 }, Size = { { 0, 2.5, 0.313 }, { 1, 12.5, 0 } }, FlipbookLayout = "Grid8x8", Texture = "rbxassetid://10536350143" } },
	{ count = 5, flat = true, look = { Orientation = "VelocityPerpendicular", Rotation = { -360, 360 }, Transparency = { { 0, 0.354, 0.175 }, { 0.201, 0.698, 0.143 }, { 0.662, 0.915, 0.085 }, { 1, 1, 0 } }, Lifetime = { 0.09, 0.15 }, Speed = { 0.004, 0.004 }, SpreadAngle = { 15, 15 }, Size = { { 0, 1.267, 1.267 }, { 0.195, 12.159, 8.263 }, { 0.612, 23.811, 9.638 }, { 1, 29.89, 10.639 } }, Texture = "rbxassetid://13478831328" } },
	{ count = 3, flat = true, look = { RotSpeed = { -55, 55 }, Orientation = "VelocityPerpendicular", Rotation = { -360, 360 }, Transparency = { { 0, 0.354, 0.175 }, { 0.201, 0.698, 0.143 }, { 0.662, 0.915, 0.085 }, { 1, 1, 0 } }, Lifetime = { 0.23, 0.35 }, Speed = { 0.013, 0.013 }, SpreadAngle = { 11, 11 }, Size = { { 0, 4.107, 4.107 }, { 0.194, 16.212, 7.692 }, { 0.608, 26.851, 8.433 }, { 1, 32.17, 8.359 } }, Texture = "rbxassetid://11820076505" } },
	{ count = 4, flat = true, look = { LightEmission = 1, Orientation = "VelocityPerpendicular", Rotation = { -360, 360 }, Transparency = { { 0, 0.354, 0.175 }, { 0.201, 0.698, 0.143 }, { 0.662, 0.915, 0.085 }, { 1, 1, 0 } }, Lifetime = { 0.11, 0.17 }, Speed = { 0.005, 0.005 }, SpreadAngle = { 13, 13 }, Size = { { 0, 1.541, 1.541 }, { 0.195, 14.792, 10.052 }, { 0.612, 28.967, 11.725 }, { 1, 36.362, 12.943 } }, Texture = "rbxassetid://11198241185" } },
	{ count = 4, flat = true, look = { Lifetime = { 0.15, 0.23 }, Speed = { 0.005, 0.005 }, Brightness = 5, FlipbookLayout = "Grid4x4", Texture = "rbxassetid://14353972558", FlipbookMode = "OneShot", SpreadAngle = { 15, 15 }, Rotation = { -360, 360 }, Transparency = { { 0, 0.423, 0.228 }, { 0.234, 0.73, 0.195 }, { 0.693, 0.899, 0.101 }, { 1, 1, 0 } }, Orientation = "VelocityPerpendicular", LightEmission = 1, Size = { { 0, 3.033, 3.033 }, { 0.2, 16.381, 9.979 }, { 0.633, 31.245, 11.06 }, { 1, 39.435, 9.1 } } } },
	{ count = 13, flat = true, look = { RotSpeed = { -230, 230 }, Orientation = "VelocityPerpendicular", Rotation = { -360, 360 }, Transparency = { { 0, 0.556, 0.19 }, { 0.211, 0.767, 0.166 }, { 0.701, 0.947, 0.053 }, { 1, 1, 0 } }, Lifetime = { 0.55, 2.3 }, Speed = { 0.004, 0.004 }, SpreadAngle = { 18, 18 }, Size = { { 0, 4.18, 4.18 }, { 0.237, 18.81, 10.235 }, { 0.602, 29.521, 9.704 }, { 1, 32.917, 8.882 } }, Texture = "rbxassetid://13417315210" } },
	{ count = 15, flat = true, look = { RotSpeed = { -350, 350 }, Orientation = "VelocityPerpendicular", Rotation = { -360, 360 }, Transparency = { { 0, 0.556, 0.19 }, { 0.211, 0.767, 0.166 }, { 0.701, 0.947, 0.053 }, { 1, 1, 0 } }, Lifetime = { 0.55, 2.7 }, Speed = { 0.006, 0.006 }, SpreadAngle = { 20, 20 }, Size = { { 0, 6.144, 6.144 }, { 0.237, 27.646, 15.043 }, { 0.602, 43.389, 14.263 }, { 1, 48.381, 13.055 } }, Texture = "rbxassetid://13417315284" } },
	{ count = 2, flat = false, look = { Color = { { 0, "550000" }, { 1, "550000" } }, ZOffset = 0.3, SpreadAngle = { 360, 360 }, Rotation = { -360, 360 }, Transparency = { { 0, 1, 0 }, { 0.105, 0.824, 0 }, { 0.284, 0.914, 0 }, { 1, 1, 0 } }, Lifetime = { 0.25, 0.5 }, Speed = { 0.002, 0.002 }, Brightness = 5, Size = { { 0, 0, 4.727 }, { 0.1, 9.416, 4.727 }, { 0.2, 14.267, 4.727 }, { 0.3, 16.609, 4.727 }, { 0.4, 17.78, 4.727 }, { 0.5, 18.38, 4.727 }, { 0.6, 18.683, 4.727 }, { 0.7, 18.827, 4.727 }, { 0.8, 18.888, 4.727 }, { 0.9, 18.906, 4.727 }, { 1, 18.908, 4.727 }, { 1, 18.908, 4.727 } }, Texture = "rbxassetid://16074677231" } },
	{ count = 15, flat = false, look = { FlipbookFramerate = { 5, 8 }, Drag = 5, ZOffset = 8, Lifetime = { 0.9, 2 }, Speed = { 16.958, 50.874 }, FlipbookLayout = "Grid4x4", Texture = "rbxassetid://13712007292", Rotation = { -360, 360 }, Transparency = { { 0, 1, 0 }, { 0.076, 0.471, 0 }, { 1, 1, 0 } }, SpreadAngle = { 360, 360 }, Size = { { 0, 0, 6.783 }, { 0.1, 4.349, 6.783 }, { 0.2, 8.459, 6.783 }, { 0.3, 12.299, 6.783 }, { 0.4, 15.836, 6.783 }, { 0.5, 19.025, 6.783 }, { 0.6, 21.81, 6.783 }, { 0.7, 24.117, 6.783 }, { 0.8, 25.846, 6.783 }, { 0.9, 26.872, 6.783 }, { 1, 27.133, 6.783 }, { 1, 27.133, 6.783 } }, Color = { { 0, "550000" }, { 1, "550000" } } } },
	{ count = 8, flat = false, look = { Color = { { 0, "550000" }, { 1, "550000" } }, ZOffset = 0.3, Lifetime = { 0.225, 0.8 }, Speed = { 0.004, 0.004 }, Brightness = 5, Texture = "rbxassetid://12506449597", RotSpeed = { -300, 300 }, Rotation = { -360, 360 }, Transparency = { { 0, 1, 0 }, { 0.099, 0.834, 0 }, { 1, 1, 0 } }, Size = { { 0, 0, 7.133 }, { 0.1, 14.208, 7.133 }, { 0.2, 21.528, 7.133 }, { 0.3, 25.062, 7.133 }, { 0.4, 26.829, 7.133 }, { 0.5, 27.734, 7.133 }, { 0.6, 28.191, 7.133 }, { 0.7, 28.409, 7.133 }, { 0.8, 28.5, 7.133 }, { 0.9, 28.528, 7.133 }, { 1, 28.531, 7.133 }, { 1, 28.531, 7.133 } }, Orientation = "VelocityPerpendicular", SpreadAngle = { 360, 360 } } },
	{ count = 3, flat = false, look = { Color = { { 0, "550000" }, { 1, "550000" } }, ZOffset = 0.3, Lifetime = { 0.225, 0.8 }, Speed = { 0.004, 0.004 }, Brightness = 5, Texture = "rbxassetid://12506449597", RotSpeed = { -300, 300 }, Rotation = { -360, 360 }, Transparency = { { 0, 1, 0 }, { 0.099, 0.834, 0 }, { 1, 1, 0 } }, Size = { { 0, 0, 7.846 }, { 0.1, 15.628, 7.846 }, { 0.2, 23.681, 7.846 }, { 0.3, 27.568, 7.846 }, { 0.4, 29.512, 7.846 }, { 0.5, 30.507, 7.846 }, { 0.6, 31.01, 7.846 }, { 0.7, 31.25, 7.846 }, { 0.8, 31.35, 7.846 }, { 0.9, 31.38, 7.846 }, { 1, 31.384, 7.846 }, { 1, 31.384, 7.846 } }, Orientation = "VelocityPerpendicular", SpreadAngle = { 15, 15 } } },
}
local HITS = { 110747531848532, 84444135405978, 114831997887849, 136418574994417, 102101784494410, 100708454518827, 105305174628865 }
local BITES = { 18512264302, 18512270266, 18512265986, 18512268597 }
local SWINGS = { 101164100, 153647529 }

local function make(class, parent, properties)
	local item = Instance.new(class)
	for name, value in properties do
		item[name] = value
	end
	item.Parent = parent
	return item
end
local function pairsOf(list, build) -- точки { время, значение } в последовательность
	local points = {}
	for index, point in list do
		points[index] = build(point)
	end
	return points
end
local function numbers(list)
	return NumberSequence.new(pairsOf(list, function(point)
		return NumberSequenceKeypoint.new(point[1], point[2], math.min(point[3], 1e3))
	end))
end
local KINDS = {
	Size = numbers, Transparency = numbers,
	Color = function(list)
		return ColorSequence.new(pairsOf(list, function(point)
			return ColorSequenceKeypoint.new(point[1], Color3.fromHex(point[2]))
		end))
	end,
}
for _, name in { "Lifetime", "Speed", "Rotation", "RotSpeed", "FlipbookFramerate" } do
	KINDS[name] = function(list)
		return NumberRange.new(list[1], list[2])
	end
end
KINDS.SpreadAngle = function(list)
	return Vector2.new(list[1], list[2])
end
local flash = make("Part", nil, { Name = "KillFlash", Size = Vector3.one * 1.25, Transparency = 1, Anchored = true, CanCollide = false, CanQuery = false, CanTouch = false })
local middle, center = make("Attachment", flash, { Name = "Middle" }), make("Attachment", flash, { Name = "Center", CFrame = CFrame.Angles(-math.pi / 2, 0, 0) })
for _, info in EMITTERS do
	local emitter = Instance.new("ParticleEmitter")
	emitter.Enabled, emitter.Rate = false, 5
	for name, value in info.look do
		local ok, problem = pcall(function()
			emitter[name] = if KINDS[name] then KINDS[name](value) else value
		end)
		if not ok then
			warn("Эффект убийства: " .. name .. " " .. tostring(problem))
		end
	end
	emitter:SetAttribute("Count", info.count)
	emitter.Parent = if info.flat then center else middle
end
local function play(part, id, volume, speed, rough)
	local sound = make("Sound", nil, { SoundId = "rbxassetid://" .. id, Volume = volume, PlaybackSpeed = speed, RollOffMaxDistance = 250 })
	if rough then
		make("DistortionSoundEffect", sound, { Level = 0.75 })
	end
	sound.Parent = part
	sound:Play()
	Debris:AddItem(sound, 7)
end

shared.KillFx = function(body, way)
	local at = body.Position
	local spot = flash:Clone()
	spot.CFrame = CFrame.lookAlong(at, way)
	spot.Parent = workspace
	Debris:AddItem(spot, 4)
	task.delay(0.05, function() -- чтобы деталь успела появиться на экранах
		for _, item in spot:GetDescendants() do
			if item:IsA("ParticleEmitter") then
				item:Emit(item:GetAttribute("Count"))
			end
		end
	end)
	for _ = 1, 18 do
		local bit = make("Part", nil, {
			Name = "KillBit", Size = Vector3.new(0.5 + math.random() * 0.4, 0.5 + math.random() * 0.35, 0.6 + math.random() * 0.25), Color = Color3.fromHex("420001"), Material = Enum.Material.Mud,
			CanTouch = false, CanQuery = false, CFrame = CFrame.new(at) * CFrame.Angles(math.random() * 6, math.random() * 6, 0),
		})
		bit.CollisionGroup = body.CollisionGroup
		local high, low = make("Attachment", bit, { Position = Vector3.new(0, 0.416, 0) }), make("Attachment", bit, { Position = Vector3.new(0, -0.416, 0) })
		make("Trail", bit, { Attachment0 = low, Attachment1 = high, Texture = "rbxassetid://83017286384387", Color = ColorSequence.new(Color3.fromHex("afafaf")), Lifetime = 1, MinLength = 0.271, FaceCamera = true, Transparency = NumberSequence.new(0, 1), LightInfluence = 1 })
		bit.Parent = workspace
		bit.AssemblyLinearVelocity = Vector3.new(math.random(-30, 30), math.random(10, 45), math.random(-30, 30)) + way * 25
		Debris:AddItem(bit, 10)
	end
	play(body, HITS[math.random(#HITS)], 5, 0.8, true)
	play(body, BITES[math.random(#BITES)], 3, 0.8, true)
	play(body, SWINGS[math.random(#SWINGS)], 4, 1)
	play(body, 9114228524, 6, 0.7)
	if not body.Anchored then -- тело отлетает
		body:SetNetworkOwner(nil)
		Debris:AddItem(make("BodyVelocity", body, { Velocity = way * 45 + Vector3.new(0, 25, 0), MaxForce = Vector3.one * math.huge, P = 1250 }), 0.3)
	end
end
api.onStop(function()
	shared.KillFx = nil
end)
return "Эффект убийства готов"
