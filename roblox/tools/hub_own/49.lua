-- Самолёт: обычный самолёт вместо тела. Джойстик - вперёд, назад и в стороны туда, куда смотрит камера,
-- E и прыжок - выше, Q - ниже, SHIFT - медленно, Z - звук мотора, X - приземлиться
local player = game.Players.LocalPlayer
local char = player.Character
local torso, humanoid = char.Torso, char.Humanoid
local mouse, camera = player:GetMouse(), workspace.CurrentCamera

for _, item in char:GetDescendants() do
	if item:IsA("BasePart") or item:IsA("Decal") then
		item.Transparency = 1
	end
end
local plane = Instance.new("Part")
plane.Name, plane.Size, plane.CanCollide, plane.Massless = "HubPlane", Vector3.new(3, 2, 6), false, true
local mesh = Instance.new("SpecialMesh", plane)
mesh.MeshType, mesh.MeshId, mesh.TextureId = Enum.MeshType.FileMesh, "rbxassetid://498194022", "rbxassetid://498194025"
mesh.Scale = Vector3.new(0.2, 0.2, 0.2)
plane.CFrame, plane.Parent = torso.CFrame, char
local weld = Instance.new("Weld", plane)
weld.Part0, weld.Part1, weld.C1 = torso, plane, CFrame.new(0, 0.5, 0) * CFrame.Angles(0, math.rad(270), 0)

local engine = Instance.new("Sound", torso)
engine.SoundId, engine.Volume, engine.Looped = "rbxassetid://439771510", 0.6, true
engine:Play()
local start = Instance.new("Sound", torso)
start.SoundId, start.Volume = "rbxassetid://131353021", 0.6
start:Play()

local keys, flying = {}, true
local hold, turn = Instance.new("BodyPosition"), Instance.new("BodyGyro")
hold.MaxForce, hold.P, hold.D, hold.Position = Vector3.one * math.huge, 10000, 1000, torso.Position + Vector3.new(0, 12, 0)
turn.MaxTorque, turn.P, turn.CFrame = Vector3.one * math.huge, 6000, torso.CFrame
hold.Parent, turn.Parent = torso, torso
humanoid.PlatformStand = true

local function land()
	flying = false
	hold:Destroy()
	turn:Destroy()
	plane:Destroy()
	engine:Stop()
	humanoid.PlatformStand = false
	for _, item in char:GetDescendants() do
		if (item:IsA("BasePart") and item.Name ~= "HumanoidRootPart") or item:IsA("Decal") then
			item.Transparency = 0
		end
	end
end
mouse.KeyDown:Connect(function(key)
	keys[key] = true
	if key == "x" and flying then
		land()
	elseif key == "z" and flying then
		if engine.Playing then
			engine:Stop()
		else
			engine:Play()
		end
	end
end)
mouse.KeyUp:Connect(function(key)
	keys[key] = nil
end)

local speed, bank = 0, 0
while flying and char.Parent and humanoid.Health > 0 do
	local step = wait()
	local view = camera.CFrame
	local way = Vector3.zero
	if keys.w then way += view.LookVector end
	if keys.s then way -= view.LookVector end
	if keys.d then way += view.RightVector end
	if keys.a then way -= view.RightVector end
	if keys.e or keys[" "] then way += Vector3.yAxis end
	if keys.q then way -= Vector3.yAxis end
	local moving = way.Magnitude > 0.1
	speed = math.min(if moving then speed + 90 * step else 0, if keys["0"] then 30 else 140) -- разгон
	if moving and hold.Parent then
		local goal = hold.Position + way.Unit * speed * step
		hold.Position = torso.Position + (goal - torso.Position).Unit * math.min((goal - torso.Position).Magnitude, 40) -- не улетает вперёд самолёта
	end
	bank += ((if keys.a then 30 elseif keys.d then -30 else 0) - bank) * 0.15 -- крен в повороте
	if turn.Parent then
		turn.CFrame = view.Rotation * CFrame.Angles(0, 0, math.rad(bank))
	end
end
