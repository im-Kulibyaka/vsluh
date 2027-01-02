--!strict
-- Превью барьера: пока он в руках, игрок видит, куда встанет стена. Размер и расстояние - в атрибуте Ghost предмета,
-- само место считается так же, как на сервере (place в live/barrier.luau).
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local Gait = require(script.Parent:WaitForChild("Gait")) :: any
local player = Players.LocalPlayer
local GLOW = Color3.fromRGB(70, 225, 255)

local model = Instance.new("Model")
model.Name = "BarrierGhost"
local parts: { [BasePart]: (Vector3) -> (Vector3, CFrame) } = {}
local function piece(transparency: number, fit: (Vector3) -> (Vector3, CFrame))
	local part = Instance.new("Part")
	part.Anchored, part.CanCollide, part.CanQuery, part.CanTouch, part.CastShadow = true, false, false, false, false
	part.Material, part.Color, part.Transparency = Enum.Material.Neon, GLOW, transparency
	part.Parent = model
	parts[part] = fit
end
piece(0.86, function(size)
	return Vector3.new(size.X, size.Y, 0.1), CFrame.identity
end)
for _, side in { -1, 1 } do
	piece(0.35, function(size)
		return Vector3.new(0.16, size.Y, 0.16), CFrame.new(side * size.X / 2, 0, 0)
	end)
	piece(0.35, function(size)
		return Vector3.new(size.X, 0.16, 0.16), CFrame.new(0, side * size.Y / 2, 0)
	end)
end

local floor = RaycastParams.new()
floor.FilterType = Enum.RaycastFilterType.Include
RunService:BindToRenderStep("BarrierGhost", Enum.RenderPriority.Camera.Value + 7, function()
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
	local tool = character and character:FindFirstChild("Барьер")
	local size = tool and tool:GetAttribute("Ghost") :: any
	if not root or typeof(size) ~= "Vector3" or player:GetAttribute("IsMonster") then
		model.Parent, Gait.ghost = nil, nil
		return
	end
	local look = root.CFrame.LookVector * Vector3.new(1, 0, 1)
	look = if look.Magnitude > 0.05 then look.Unit else -Vector3.zAxis
	local spot = root.Position + look * size.Z
	local base = workspace:FindFirstChild("Baseplate")
	floor.FilterDescendantsInstances = if base then { workspace.Terrain :: Instance, base } else { workspace.Terrain :: Instance }
	local hit = workspace:Raycast(spot + Vector3.new(0, 14, 0), Vector3.new(0, -60, 0), floor)
	local low = if hit then hit.Position.Y else root.Position.Y - 3
	local at = CFrame.lookAlong(Vector3.new(spot.X, low + size.Y / 2 - 1, spot.Z), look)
	local glow = (tool :: Instance):GetAttribute("Glow") :: any or GLOW -- цвет, который выбрал игрок
	for part, fit in parts do
		local wide, place = fit(size)
		part.Size, part.CFrame, part.Color = wide, at * place, glow
	end
	model.Parent = workspace
	Gait.ghost = `{math.round(at.X * 10) / 10},{math.round(at.Y * 10) / 10},{math.round(at.Z * 10) / 10}`
end)
