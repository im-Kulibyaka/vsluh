--!strict
-- Воздух «Мглистого лога»: пылинки, которые видны только в луче фонаря, и редкие клочья тумана у земли. Ездит за камерой на каждом устройстве.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Land = require(ReplicatedStorage:WaitForChild("Land")) :: any

local function cloud(name: string, size: Vector3, settings: { [string]: any }): Part
	local part = Instance.new("Part")
	part.Name, part.Size, part.Anchored, part.Transparency = name, size, true, 1
	part.CanCollide, part.CanQuery, part.CanTouch, part.CastShadow = false, false, false, false
	local emitter = Instance.new("ParticleEmitter") :: any
	emitter.Texture, emitter.LightInfluence, emitter.LightEmission = "rbxasset://textures/particles/smoke_main.dds", 1, 0
	emitter.Shape, emitter.ShapeStyle = Enum.ParticleEmitterShape.Box, Enum.ParticleEmitterShapeStyle.Volume
	for key, value in settings do
		emitter[key] = value
	end
	emitter.Parent = part
	return part
end
local function veiled(clear: number): NumberSequence -- появляется и тает плавно
	return NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.3, clear), NumberSequenceKeypoint.new(0.7, clear), NumberSequenceKeypoint.new(1, 1) })
end
-- Не "Mist": туман с таким именем рассеивает фонарь (Senses)
local dust = cloud("ValleyDust", Vector3.new(16, 9, 22), {
	Rate = 16, Lifetime = NumberRange.new(3, 5), Speed = NumberRange.new(0.1, 0.5), SpreadAngle = Vector2.new(180, 180), Size = NumberSequence.new(0.07), Transparency = veiled(0.35),
	Color = ColorSequence.new(Color3.fromRGB(190, 190, 180)),
})
local mist = cloud("ValleyMist", Vector3.new(70, 2, 70), {
	Rate = 2.2, Lifetime = NumberRange.new(7, 10), Speed = NumberRange.new(0.3, 1.1), SpreadAngle = Vector2.new(180, 20), Size = NumberSequence.new(9, 17), Transparency = veiled(0.93),
	Color = ColorSequence.new(Color3.fromRGB(150, 156, 160)), Rotation = NumberRange.new(0, 360), RotSpeed = NumberRange.new(-5, 5),
})
RunService:BindToRenderStep("Air", Enum.RenderPriority.Camera.Value + 30, function()
	local camera = workspace.CurrentCamera
	local here = camera ~= nil and Land.valley()
	dust.Parent = if here then workspace.Terrain else nil -- не в камере: её могут заменить, и тогда они пропали бы с ней
	mist.Parent = dust.Parent
	if here then
		local at = (camera :: Camera).CFrame
		dust.CFrame = at * CFrame.new(0, 0, -12)
		mist.Position = Vector3.new(at.X, math.min(Land.height(at.X, at.Z) + 2, at.Y), at.Z)
	end
end)
