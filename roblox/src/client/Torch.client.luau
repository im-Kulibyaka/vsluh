--!strict
-- Слабый фонарь «Мглистого лога»: светит туда, куда смотрит камера. Свой луч ставится каждый кадр прямо по камере; лучи других идут по
-- атрибуту Gaze, который их устройства присылают через сервер (live/flashlight.luau). Включён ли фонарь, видно по SpotLight в Lens.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Report = require(script.Parent:WaitForChild("Gait")) :: any -- показания для Report
local player = Players.LocalPlayer
local remote = ReplicatedStorage:WaitForChild("Remotes"):WaitForChild("Input") :: RemoteEvent
local RANGE, ANGLE, POWER = 46, 44, 1.5 -- слабый: пятно впереди, дальше темнота
local EYES = Vector3.new(0, 1.5, 0) -- от середины тела, а не от головы: она качается при ходьбе, и луч дрожал бы

type Torch = { part: BasePart, beam: SpotLight, way: Vector3, tool: Tool }
local torches: { [Player]: Torch } = {}
local sent, last = 0, Vector3.zero

local function drop(other: Player)
	local torch = torches[other]
	if torch then
		torch.part:Destroy()
		torches[other] = nil
	end
end
Players.PlayerRemoving:Connect(drop)

local function kindle(other: Player, tool: Tool, way: Vector3): Torch
	local part = Instance.new("Part")
	part.Name, part.Size, part.Transparency, part.Anchored = "Torch", Vector3.one * 0.2, 1, true
	part.CanCollide, part.CanQuery, part.CanTouch, part.CastShadow = false, false, false, false
	local beam = Instance.new("SpotLight")
	beam.Face, beam.Range, beam.Angle, beam.Brightness = Enum.NormalId.Front, RANGE, ANGLE, POWER
	beam.Color, beam.Shadows, beam.Parent = Color3.fromRGB(255, 236, 200), other == player, part -- тени только от своего: чужие телефон не потянет
	part.Parent = workspace.Terrain
	local torch: Torch = { part = part :: BasePart, beam = beam, way = way, tool = tool }
	torches[other] = torch
	return torch
end

RunService:BindToRenderStep("Torch", Enum.RenderPriority.Camera.Value + 8, function(delta: number)
	local look = (workspace.CurrentCamera :: Camera).CFrame.LookVector
	local valley = workspace:GetAttribute("Map") == "valley"
	for _, other in Players:GetPlayers() do
		local character = other.Character
		local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
		local tool = character and character:FindFirstChild("Фонарик") :: Tool?
		local lens = tool and tool:FindFirstChild("Lens")
		local lamp = lens and lens:FindFirstChildOfClass("SpotLight")
		if not valley or not root or not tool or not lamp or not lamp.Enabled then
			drop(other)
			continue
		end
		local way = if other == player then look else other:GetAttribute("Gaze") :: any or root.CFrame.LookVector
		local torch = torches[other]
		if torch and torch.tool ~= tool then
			drop(other)
			torch = nil :: any
		end
		torch = torch or kindle(other, tool, way)
		torch.way = torch.way:Lerp(way, 1 - math.exp(-delta * (if other == player then 22 else 10)))
		if torch.way.Magnitude < 0.05 then
			torch.way = way
		end
		local aim = CFrame.lookAlong(root.Position + EYES, torch.way)
		torch.part.CFrame = aim * CFrame.new(0.35, -0.25, -0.9)
		if other == player then
			torch.beam.Brightness = POWER * (1 - 0.8 * (Report.dim or 0)) -- рядом с Мглецом лампочка садится (Mglets.client)
		end
		-- Сам фонарь в руке поворачивается туда же
		local hold = tool:FindFirstChild("Steady", true)
		if hold and hold:IsA("Weld") then
			hold.C0 = CFrame.new(hold.C0.Position) * (root.CFrame.Rotation:Inverse() * aim.Rotation)
		end
	end
	local mine = torches[player]
	if valley and os.clock() - sent > 0.12 and look:Dot(last) < 0.9995 then -- и без фонаря: Мглец чует, что на него смотрят
		sent, last = os.clock(), look
		remote:FireServer("gaze", "", look)
	end
	Report.torch = if mine then `горит, мимо камеры {math.round(math.deg(math.acos(math.clamp(mine.part.CFrame.LookVector:Dot(look), -1, 1))) * 10) / 10}°` else "нет"
end)
