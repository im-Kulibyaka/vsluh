-- Вид от первого лица (камера приближена до упора): видно всё своё тело, у людей ещё и руки перед собой. Обычно Roblox в этом виде прячет персонажа
-- и держит камеру на высоте головы человека; здесь камера встаёт туда, где глаза у самого монстра, чуть впереди лица.
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local Gait = require(script.Parent:WaitForChild("Gait")) :: any -- eye: глаза головы VR; показания для Report

local player = Players.LocalPlayer
-- Кость головы и сдвиг от неё: вперёд и вверх, в студах
local BONES: { [string]: { any } } = { locust = { "Head", 2.6, 0.6 }, organator = { "Bone.003", 5, 3 } }
local place: Vector3? = nil -- глаза относительно корня, сглажены: голова качается при ходьбе
local bones: { [Instance]: Bone } = {}

local function eyes(character: Model, root: BasePart, look: Vector3): Vector3?
	local kind = player:GetAttribute("MonsterKind")
	if kind == "head" then
		return Gait.eye
	end
	local info = BONES[kind]
	if info then
		local bone = bones[character]
		if not bone or not bone.Parent then
			for _, item in character:GetDescendants() do
				if item:IsA("Bone") and item.Name == info[1] then
					bone = item
					bones = { [character :: Instance] = item }
					break
				end
			end
		end
		return if bone then bone.TransformedWorldCFrame.Position + look * info[2] + Vector3.new(0, info[3], 0) else nil
	end
	local head = character:FindFirstChild("Head") :: BasePart?
	if head and not player:GetAttribute("IsMonster") then
		return head.Position + look * 0.35 + Vector3.new(0, 0.15, 0)
	end
	return if head then head.Position + look * (head.Size.Z * 0.55 + 0.3) + Vector3.new(0, head.Size.Y * 0.15, 0) else nil
end

-- Тело смотрит туда же, куда камера: иначе из глаз видно спину. Пока приближено, поворачиваем сами
local turning: Humanoid? = nil
local function release()
	if turning and turning.Parent then
		turning.AutoRotate = true
	end
	turning = nil
end

local ON_HEAD = { Hat = true, Hair = true, Face = true, Eyebrow = true, Eyelash = true, Unknown = true }
local function worn(item: Instance): boolean
	local accessory = item:FindFirstAncestorOfClass("Accessory")
	return accessory ~= nil and ON_HEAD[accessory.AccessoryType.Name] == true
end

-- Руки человека: приподняты, чтобы попадали в кадр. Меняется только на своём экране. Занятая предметом рука не трогается
local ARMS = { { "LeftUpperArm", "LeftShoulder", 48, 9 }, { "LeftLowerArm", "LeftElbow", 42, 0 }, { "RightUpperArm", "RightShoulder", 48, -9 }, { "RightLowerArm", "RightElbow", 42, 0 } }
local raise = 0 -- 0 опущены .. 1 подняты
local human = false
local written: { [Instance]: { raw: CFrame, put: CFrame } } = {}
RunService.Stepped:Connect(function(_, delta)
	raise += ((if human then 1 else 0) - raise) * (1 - math.exp(-delta * 10))
	local character = player.Character
	if raise < 0.01 or not character or character:GetAttribute("Pose") then
		table.clear(written)
		return
	end
	local busy = character:FindFirstChildOfClass("Tool") ~= nil
	for _, arm in ARMS do
		local part = character:FindFirstChild(arm[1])
		local joint: any = part and part:FindFirstChild(arm[2])
		if joint and (joint:IsA("Motor6D") or joint:IsA("AnimationConstraint")) and not (busy and arm[1]:sub(1, 5) == "Right") then
			local last, now = written[joint], joint.Transform
			local raw = if last and now:FuzzyEq(last.put, 1e-4) then last.raw else now -- анимация сустав не трогала
			joint.Transform = CFrame.Angles(math.rad(arm[3] * raise), 0, math.rad(arm[4] * raise)) * raw
			written[joint] = { raw = raw, put = joint.Transform }
		end
	end
end)

RunService:BindToRenderStep("FirstBody", Enum.RenderPriority.Last.Value + 1, function(delta)
	local character, camera = player.Character, workspace.CurrentCamera
	local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
	local close = camera and camera.CameraType ~= Enum.CameraType.Scriptable and (camera.CFrame.Position - camera.Focus.Position).Magnitude < 1.5
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	-- Камера на другом теле (контроль над игроком) - не вмешиваемся
	local mine = camera and camera.CameraSubject and character and (camera.CameraSubject :: Instance):IsDescendantOf(character)
	if not character or not root or not humanoid or not camera or not close or not mine or humanoid.Health <= 0 then
		release()
		human = false
		place, Gait.first = nil, nil
		return
	end
	local monster = player:GetAttribute("IsMonster")
	human = not monster
	local flat = camera.CFrame.LookVector * Vector3.new(1, 0, 1)
	flat = if flat.Magnitude > 0.05 then flat.Unit else root.CFrame.LookVector
	if player:GetAttribute("MonsterKind") ~= "head" and not root.Anchored and not humanoid.PlatformStand and not humanoid.Sit then
		if humanoid.AutoRotate then
			turning, humanoid.AutoRotate = humanoid, false
		end
		if turning == humanoid and root.CFrame.LookVector:Dot(flat) < 0.9999 then
			root.CFrame = CFrame.lookAlong(root.Position, flat)
		end
	elseif turning then
		release()
	end
	local at = eyes(character, root, flat)
	if not at then
		return
	end
	local offset = at - root.Position
	place = if place and player:GetAttribute("MonsterKind") ~= "head" then place:Lerp(offset, math.min(delta * 14, 1)) else offset
	local shift = root.Position + (place :: Vector3) - camera.CFrame.Position
	camera.CFrame += shift
	if not character:GetAttribute("Invisible") then
		for _, item: any in character:GetDescendants() do
			if item:IsA("BasePart") or item:IsA("Decal") then
				-- У человека голова и то, что на ней надето, закрывали бы обзор
				local own = not monster and (item.Name == "Head" or item.Parent.Name == "Head" or worn(item))
				item.LocalTransparencyModifier = if own then 1 else 0
			end
		end
	end
	Gait.first = `тело к взгляду {root.CFrame.LookVector:Dot(flat) // 0.01 / 100} глаза над корнем {(place :: Vector3).Y // 0.1 / 10} впереди {(place :: Vector3):Dot(flat) // 0.1 / 10}`
end)
