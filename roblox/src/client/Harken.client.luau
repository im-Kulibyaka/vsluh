--!nonstrict
-- Монстр «Harken»: анимация на каждом устройстве. Ходит персонаж обычным образом, здесь только кости. Движения те же, что у Organator
-- (src/client/Module): стойка, шаг и бег из Gait, прыжок из Leap, поверх - позы ударов, их присылает live/harken.luau (атрибут Pose).
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService, Debris = game:GetService("RunService"), game:GetService("Debris")
local Harken = require(ReplicatedStorage:WaitForChild("Harken")) :: any
local Gait = require(script.Parent:WaitForChild("Gait")) :: any
local Leap = require(script.Parent:WaitForChild("Leap")) :: any
local Strike = require(script.Parent:WaitForChild("Strike")) :: any
local player = Players.LocalPlayer

local STAND = Harken.STAND
-- Голос - сухие щелчки костей очередью; шаг - тяжёлый удар с гулом
local CLICKS = { 9113542694, 9113542645, 9113542856, 9113544629, 9113542363, 9113542386, 9113540587 }
local STEPS = { 18769416860, 124499547710959 }
local BOOM = 365001429
local function play(parent, id, volume, pitch, near, far)
	local sound = Instance.new("Sound")
	sound.SoundId, sound.Volume, sound.PlaybackSpeed = "rbxassetid://" .. id, volume, pitch
	sound.RollOffMode, sound.RollOffMinDistance, sound.RollOffMaxDistance = Enum.RollOffMode.InverseTapered, near, far
	sound.Parent = parent
	sound:Play()
	Debris:AddItem(sound, 6)
end
-- Очередь щелчков: разгоняется и к концу замедляется
local function chatter(from, text, size)
	local count, pitch = text:match("^(%d+) ([%d.]+)")
	count, pitch = tonumber(count) or 3, (tonumber(pitch) or 1) * (3 / size) ^ 0.25
	local at, random = 0, Random.new(#text + count)
	for index = 1, count do
		local share = index / count
		task.delay(at, function()
			if from.Parent then
				play(from, CLICKS[random:NextInteger(1, #CLICKS)], 2.6, pitch * random:NextNumber(0.9, 1.15), 14 * size, 130 * size)
			end
		end)
		at += 0.05 + 0.09 * math.abs(share - 0.55) + random:NextNumber(0, 0.02)
	end
end
local rigs = {}
local solid = RaycastParams.new()
solid.FilterType, solid.IgnoreWater, solid.RespectCanCollide = Enum.RaycastFilterType.Exclude, true, true
local scanned = 0
local function scan()
	if os.clock() - scanned < 0.3 then
		return
	end
	scanned = os.clock()
	local people = {}
	for _, item in workspace:GetChildren() do
		if item:IsA("Model") and item:FindFirstChildOfClass("Humanoid") then
			table.insert(people, item)
		end
	end
	solid.FilterDescendantsInstances = people
end
local function animate(model, character, root, delta)
	local rig = rigs[model]
	if not rig then
		rig = { skins = {}, leap = Leap.new(), phase = 0, moving = 0, pace = 0, turn = 0, heading = nil, reach = 0, hold = 0, goal = nil, drop = { 0, 0, 0 }, up = {}, steps = 0, click = model:GetAttribute("Click"), pose = {}, start = 0, seconds = 0.2, style = Enum.EasingStyle.Sine, text = nil }
		rigs[model] = rig
	end
	local body = model:FindFirstChild("Skin")
	local SIZE = body and body:GetAttribute("Size") or rig.size or Harken.SIZE -- размер приходит вместе с сеткой: live/harken.luau
	rig.size = SIZE
	local FAST = 50 * math.sqrt(SIZE / Harken.SIZE) -- скорость полного бега
	local soft = 1 - math.exp(-delta * 8)
	local velocity = root.AssemblyLinearVelocity
	local speed = Vector2.new(velocity.X, velocity.Z).Magnitude
	Leap.update(rig.leap, root, STAND, character, delta)
	rig.moving += (math.clamp(speed / 5, 0, 1) - rig.moving) * soft
	rig.pace += (math.clamp(speed / FAST, 0, 1) - rig.pace) * soft
	local _, heading = root.CFrame:ToOrientation()
	local spin = ((heading - (rig.heading or heading) + math.pi) % (2 * math.pi) - math.pi) / math.max(delta, 1 / 240)
	rig.heading = heading
	rig.turn += (math.clamp(spin / 4, -1, 1) - rig.turn) * soft
	local step = 2 * 9.2 * SIZE * math.sin(math.rad(13 + 25 * rig.pace)) -- длина шага из размаха ног: ступни не скользят
	rig.phase = (rig.phase + math.pi * speed / step * delta * (1 - rig.leap.air)) % (2 * math.pi)

	local clock = os.clock()
	local angles = Gait.mix(Gait.idle(clock), Gait.run(rig.phase, rig.pace, rig.turn), rig.moving)
	angles = Gait.mix(angles, Gait.air(rig.leap.rise, clock), rig.leap.air)
	Gait.add(angles, Gait.crouch(rig.leap.land * (1 - rig.leap.air)))
	angles.Mouth, angles.Claw = { 8 + 12 * rig.pace, 0, 0 }, { 0, 0.15 + 0.5 * rig.leap.air, 0 }
	Strike.read(rig, model)
	Strike.apply(rig, angles)

	-- Захват: рука тянется к добыче (Prey), схваченная (HarkenGrip) переходит в ладонь и держится в ней
	local prey, grip = model:FindFirstChild("Prey"), root:FindFirstChild("HarkenGrip")
	local held = prey and prey.Value
	rig.reach = math.clamp(rig.reach + delta / 0.28 * (if held and not grip then 1 else -1), 0, 1)
	rig.hold = if grip then math.min(rig.hold + delta / 0.3, 1) else 0
	if grip then
		rig.from = rig.from or root.CFrame * grip.C0
	else
		rig.from = nil
	end
	local base = CFrame.new(root.Position) * CFrame.Angles(0, heading, 0) * CFrame.new(0, -STAND, 0)
	local hold = rig.hold * rig.hold * (3 - 2 * rig.hold)
	local goal = if grip then rig.from.Position elseif held then held.Position else nil
	rig.goal = if goal then goal else rig.goal
	if rig.goal and rig.reach + rig.hold > 0 then
		local spot = base:PointToObjectSpace(rig.goal)
		local share = if grip then 1 - hold else rig.reach * rig.reach * (3 - 2 * rig.reach)
		angles.Reach = { spot.X, spot.Y, spot.Z, share }
	end
	local parts = Harken.solve(base, angles, rig.drop, clock, SIZE)
	-- Земля под ногами и кистью своя: склоны. Место берётся из этого кадра, высота - к следующему
	local near = (workspace.CurrentCamera.CFrame.Position - root.Position).Magnitude < 400 * math.max(SIZE / 3, 1)
	for index, name in { "ToeL", "ToeR", "Hand" } do
		local floor, at = 0, parts[name].Position
		if near and rig.leap.air < 0.3 then
			local hit = workspace:Raycast(Vector3.new(at.X, base.Y + 5 * SIZE, at.Z), Vector3.new(0, -8 * SIZE, 0), solid)
			floor = if hit then (hit.Position.Y - base.Y) / SIZE else 0
		end
		rig.drop[index] += (floor - rig.drop[index]) * (1 - math.exp(-16 * delta))
	end
	-- Шаг слышно, когда поднятая ступня встала; после прыжка - обе сразу
	for index, name in { "ToeL", "ToeR" } do
		local high = (parts[name].Position.Y - base.Y) / SIZE - rig.drop[index]
		if high > 0.3 or rig.leap.air > 0.6 then
			rig.up[index] = true
		elseif high < 0.1 and rig.leap.air < 0.4 and rig.up[index] then
			rig.up[index] = nil
			rig.steps += 1
			local spot = Instance.new("Attachment")
			spot.Parent = workspace.Terrain
			spot.WorldPosition = parts[name].Position
			Debris:AddItem(spot, 6)
			local pitch = (3 / SIZE) ^ 0.3 * (0.92 + math.random() * 0.16)
			play(spot, STEPS[index], 3, pitch, 14 * SIZE, 170 * SIZE)
			play(spot, BOOM, 1.6, 0.7 * pitch, 14 * SIZE, 170 * SIZE)
		end
	end
	local back = root.CFrame:Inverse()
	if grip then
		local shake = if grip:GetAttribute("Squeeze") then 0.16 else 0 -- бьётся в сжатом кулаке
		local palm = Harken.palm(parts, SIZE) + Vector3.new(math.noise(clock * 14, 1), math.noise(clock * 14, 5), math.noise(clock * 14, 9)) * shake * 2
		grip.C0 = back * rig.from:Lerp(CFrame.new(palm) * base.Rotation * CFrame.Angles(0, math.pi, 0), hold)
	end
	for _, title in { "Skin", "Horn" } do
		local skin = model:FindFirstChild(title)
		if rig.skins[title] and rig.skins[title].skin ~= skin then -- другой размер: сетка новая
			rig.skins[title] = nil
		end
		if skin and skin:IsA("BasePart") and not rig.skins[title] then
			local _, bones, found = Harken.skin(skin, skin:GetAttribute("Size"))
			if found > 0 and found == skin:GetAttribute("Bones") then -- кости приходят по сети не разом
				rig.skins[title] = { skin = skin, bones = bones }
			end
		end
	end
	local worst, count = 0, 0
	for _, item in rig.skins do
		local bones = item.bones
		count += 1
		for name, item in bones do
			item.bone.Transform = item.before * (back * parts[name]) * item.after
			worst = math.max(worst, (item.bone.TransformedWorldCFrame.Position - parts[name].Position).Magnitude)
		end
	end
	local eye = model:FindFirstChild("Eye") -- откуда смотрит от первого лица: src/client/FirstBody
	local seat = eye and eye:FindFirstChild("Hold")
	if seat then
		seat.C0 = back * parts.Head * CFrame.new(0, 0.7 * SIZE, -0.6 * SIZE)
	end
	local click = model:GetAttribute("Click")
	if click ~= rig.click then
		rig.click = click
		if click and eye then
			chatter(eye, click, SIZE)
		end
	end
	if character == player.Character then
		Gait.spider = `harken: сеток {count}, отстаёт {math.round(worst * 100) / 100}, скорость {math.round(speed)}, бег {math.round(rig.pace * 10) / 10}, в воздухе {math.round(rig.leap.air * 10) / 10}, рука вперёд {math.round((angles.RightShoulder or { 0 })[1])}, рот {math.round(angles.Mouth[1])}, до добычи {if held then math.round((Harken.palm(parts, SIZE) - held.Position).Magnitude * 10) / 10 else "-"}, макушка {math.round((parts.Head * Vector3.new(0, 1.6 * SIZE, 0)).Y - base.Y)}, ступни {math.round(math.min(parts.ToeL.Y, parts.ToeR.Y) * 10 - base.Y * 10) / 10}, размер {math.round(SIZE * 100) / 100}, шагов {rig.steps}, щелчки {rig.click or "-"}`
	end
end
RunService.PreSimulation:Connect(function(delta)
	for _, other in Players:GetPlayers() do
		local character = other.Character
		local model, root = character and character:FindFirstChild("Harken"), character and character:FindFirstChild("HumanoidRootPart")
		if model and root then
			scan()
			animate(model, character, root, delta)
		end
	end
	for model in rigs do
		if not model:IsDescendantOf(workspace) then
			rigs[model] = nil
		end
	end
end)
