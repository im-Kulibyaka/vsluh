--!nonstrict
-- Мглец из «Мглистого лога»: движения, голос и страх на каждом устройстве. Сервер (live/mglets.luau) двигает только корень и пишет, что
-- монстр делает (Act), куда смотрит (Aim), за какой ствол держится (Trunk: x, радиус, z; на нём ли он сам - Cling), какая сцена идёт (Clip: имя
-- и время начала) и кого держит (Prey). Здесь ступни и кисти по-настоящему стоят: опора не едет, пока тело проходит над ней.
local ReplicatedStorage, RunService, Debris, Players = game:GetService("ReplicatedStorage"), game:GetService("RunService"), game:GetService("Debris"), game:GetService("Players")
local Mglets = require(ReplicatedStorage:WaitForChild("Mglets")) :: any
local Land = require(ReplicatedStorage:WaitForChild("Land")) :: any
local Gait = require(script.Parent:WaitForChild("Gait")) :: any
local STAND, SIZE, WRIST = Mglets.STAND, Mglets.SIZE, Mglets.WRIST
local FLAT = Vector3.new(1, 0, 1)
local player = Players.LocalPlayer
-- Звуки из лицензированной библиотеки Roblox; вид -> { номера, громкость, высота, слышно до, сколько секунд }
local VOICES = {
	call = { { 9113980507, 9113980319 }, 3, 0.5, 520, 9 }, hiss = { { 9125475729, 9125476001 }, 1.8, 0.8, 120, 4 }, scream = { { 9125474863, 9125474518 }, 2.6, 0.62, 340, 5 },
	creak = { { 9113542645, 9113542363, 9119232904 }, 1.3, 0.6, 130, 4 }, strike = { { 9113734643, 9113734648 }, 2.4, 0.8, 150, 1.6 }, tear = { { 9114487557, 9114487556 }, 3, 0.85, 190, 3 },
	pain = { { 9125474863, 9125474518 }, 2.4, 1.05, 260, 4 }, growl = { { 9125467848, 9113980480 }, 2, 0.7, 110, 3 },
}
local STEP = { 9119232904, 9113582284, 9113581977, 9120258724 }
local function play(parent, id, volume, pitch, far, long)
	local sound = Instance.new("Sound")
	sound.SoundId, sound.Volume, sound.PlaybackSpeed = "rbxassetid://" .. id, volume, pitch
	sound.RollOffMode, sound.RollOffMinDistance, sound.RollOffMaxDistance = Enum.RollOffMode.InverseTapered, 8, far
	sound.Parent = parent
	sound:Play()
	Debris:AddItem(sound, long or 7)
	return sound
end
-- Поза для каждого дела: drop - присел, pitch - наклон, rear - на дыбах, mouth - раскрыта пасть, lean - выглядывает вбок, tilt - голова набок
local ACTS = {
	walk = { drop = 0.5 }, sneak = { drop = 2.3, pitch = -0.05 }, still = { drop = 1.7, tilt = 0.75 }, peek = { drop = 1.5, lean = 1, tilt = -0.55 }, run = { drop = 0.9, mouth = 0.22 },
	climb = { drop = 3 }, perch = { drop = 3.3, tilt = 0.5 }, crouch = { drop = 4, mouth = 0.6 }, leap = { drop = 1.2, mouth = 0.25 }, drop = { mouth = 1, rear = 0.45 }, bite = { mouth = 1, pitch = -0.1 },
	rear = { rear = 1, mouth = 1 }, window = { drop = 1.1, pitch = 0.06, tilt = 0.6 }, stand = { drop = 0.3 },
}
local solid = RaycastParams.new()
solid.FilterType, solid.IgnoreWater, solid.RespectCanCollide = Enum.RaycastFilterType.Exclude, true, true
local rig
local function smooth(value)
	value = math.clamp(value, 0, 1)
	return value * value * (3 - 2 * value)
end
-- Опора возле места: кора ствола или земля. Возвращает, где поверхность, куда она смотрит и насколько согнуть пальцы
local function surface(at, up, trunk, near)
	if trunk then
		local axis = Vector3.new(trunk.X, at.Y, trunk.Z)
		local out = (at - axis) * FLAT
		out = if out.Magnitude > 0.05 then out.Unit else up
		return axis + out * trunk.Y, out, math.clamp(1.5 / trunk.Y, 0.25, 0.9)
	end
	if near then
		local hit = workspace:Raycast(at + up * 7, up * -16, solid)
		if hit then
			return hit.Position, hit.Normal, 0
		end
	end
	return Vector3.new(at.X, at.Y, at.Z), up, 0.15
end
local function planted(at, up, ahead) -- кисть на поверхности пальцами вперёд
	local front = ahead - up * ahead:Dot(up)
	front = if front.Magnitude > 0.05 then front.Unit else up:Cross(Vector3.xAxis).Unit
	return CFrame.lookAlong(at + up * WRIST * SIZE, front, up)
end

local function glint(model) -- глаза: два холодных отблеска в глубине глазниц
	local list = {}
	for side = -1, 1, 2 do
		local eye = Instance.new("Part")
		eye.Name, eye.Shape, eye.Size, eye.Material, eye.Color = "Eye", Enum.PartType.Ball, Vector3.one * 0.17, Enum.Material.Neon, Color3.fromRGB(206, 226, 214)
		eye.Anchored, eye.CanCollide, eye.CanQuery, eye.CanTouch, eye.CastShadow, eye.Parent = true, false, false, false, false, model
		list[side] = eye
	end
	return list
end
local function thrash(character, force) -- бьётся в лапах: плечи, бёдра и шея
	local clock = os.clock() * 11
	for index, name in { "LeftShoulder", "RightShoulder", "LeftHip", "RightHip", "Neck", "LeftElbow", "RightElbow", "LeftKnee", "RightKnee" } do
		local joint = character:FindFirstChild(name, true)
		if joint and joint:IsA("Motor6D") then
			local wild = math.noise(clock * 0.35, index * 7.3) * 2 * force
			local base = if name:find("Shoulder") then 1.5 elseif name:find("Hip") then 0.5 elseif name:find("Elbow") then 0.7 elseif name:find("Knee") then -0.6 else 0.2
			joint.Transform = CFrame.Angles(base + wild, 0, math.noise(clock * 0.3, index * 3.1 + 40) * 1.2 * force)
		end
	end
end

local function animate(model, root, delta)
	local clock = os.clock()
	if not rig or rig.model ~= model then
		rig = { model = model, skins = {}, at = root.CFrame, now = Mglets.still(), lean = 0, speed = 0, sag = 0, fall = 0, voice = model:GetAttribute("Voice"), feet = {}, curl = {}, lift = 0, breath = 0, jerk = 0, nextJerk = clock + 3, blink = clock + 2, steps = 0, slide = 0 }
		rig.eyes = glint(model)
		rig.growl = play(root, 9113985466, 0, 0.62, 70, 1e5) -- хриплое дыхание вблизи
		rig.growl.Looped = true
	end
	local now = rig.now
	local act = model:GetAttribute("Act") or "walk"
	local goal = ACTS[act] or {}
	local soft, quick = 1 - math.exp(-delta * 6), 1 - math.exp(-delta * 14)
	local last = rig.at
	local flying = act == "leap" or act == "drop"
	rig.at = if (rig.at.Position - root.Position).Magnitude > 60 then root.CFrame else rig.at:Lerp(root.CFrame, if flying then 1 - math.exp(-delta * 26) else quick)
	local moved = (rig.at.Position - last.Position) / math.max(delta, 1 / 240)
	local speed = math.min(moved.Magnitude, 90)
	rig.speed += (speed - rig.speed) * soft
	local eye = workspace.CurrentCamera.CFrame.Position
	local near = (eye - root.Position).Magnitude < 260
	-- Сцена: удар, расправа
	local scene, seconds
	local clip = model:GetAttribute("Clip")
	if clip then
		local name, began = clip:match("^(%S+) (%S+)$")
		seconds = math.max(workspace:GetServerTimeNow() - (tonumber(began) or 0), 0)
		if name then
			scene = Mglets.clip(name, seconds, rig.lift / SIZE)
		end
	end
	now.moving += ((if flying then 0 else math.clamp(rig.speed / 4, 0, 1)) - now.moving) * soft
	now.pace += (math.clamp((rig.speed - 8) / 22, 0, 1) - now.pace) * soft
	now.stride = 3 + 4.6 * now.pace
	local stand = 0.66 - 0.24 * now.pace
	local rate = rig.speed / (now.stride * SIZE) * stand -- кругов шага в секунду
	now.phase = (now.phase + rate * delta) % 1
	for _, name in { "drop", "pitch", "rear", "mouth" } do
		local want = if scene and scene[name] then scene[name] else goal[name] or 0
		now[name] += (want - now[name]) * (if scene then 1 - math.exp(-delta * 18) else soft * 1.2)
	end
	-- Дыхание чаще от бега; голова изредка резко дёргается набок
	rig.breath += delta * (1.6 + 3.4 * now.pace + (if scene then 4 else 0))
	now.breath = rig.breath
	if clock > rig.nextJerk then
		rig.jerk, rig.nextJerk = (if math.random() < 0.5 then -1 else 1) * (0.5 + math.random() * 0.6), clock + (if math.random() < 0.3 then 0.16 else 2.5 + math.random() * 6)
	end
	rig.jerk *= math.exp(-delta * 1.1)
	local twist = if scene then scene.twist or 0 else (goal.tilt or 0) + rig.jerk
	now.twist += (twist - now.twist) * (if scene or math.abs(rig.jerk) > 0.35 then 1 - math.exp(-delta * 24) else soft * 0.5)
	rig.lean += ((goal.lean or 0) - rig.lean) * soft
	local base = rig.at * CFrame.new(0, -STAND, 0)
	local aim = model:GetAttribute("Aim")
	local up, side = math.sin(clock * 0.4) * 0.1, math.sin(clock * 0.53) * 0.4
	if scene and scene.look then
		up, side = scene.look[1], scene.look[2]
	elseif aim then
		local way = (base * CFrame.new(0, 7.5 * SIZE, -4 * SIZE)):PointToObjectSpace(aim)
		side = math.clamp(math.atan2(-way.X, -way.Z), -1.6, 1.6)
		up = math.clamp(math.atan2(way.Y, Vector2.new(way.X, way.Z).Magnitude), -1.2, 1.2)
	end
	local turnHead = if scene then 1 - math.exp(-delta * 20) else soft
	now.look[1] += (up - now.look[1]) * turnHead
	now.look[2] += (side - now.look[2]) * turnHead
	now.biting = if scene then scene.biting or 0 else math.max(now.biting - delta * 5, 0)
	now.bite = if scene and scene.bite then scene.bite else now.bite
	base *= CFrame.new(rig.lean * 2.6, 0, 0) * CFrame.Angles(0, 0, -rig.lean * 0.2)

	-- Ноги. Каждая стоит на своём месте в мире; переступает, когда подошла её очередь или когда тело ушло слишком далеко
	local cling = model:GetAttribute("Cling")
	local trunk = model:GetAttribute("Trunk")
	local trunkHere = cling and trunk
	local ahead, above = base.LookVector, base.UpVector
	local low, count, front, back, left, right = 0, 0, 0, 0, 0, 0
	local busy = 0
	for index in Mglets.LEGS do
		busy += if rig.feet[index] and rig.feet[index].from then 1 else 0
	end
	now.feet, now.curl = {}, {}
	for index, leg in Mglets.LEGS do
		local home = base * (leg.foot * FLAT * SIZE * (if trunkHere then Vector3.new(0.9, 1, 1.15) else Vector3.one))
		local foot = rig.feet[index]
		if not foot then
			local at, normal, curl = surface(home, above, trunkHere, near)
			foot = { at = planted(at, normal, ahead), curl = curl, part = 0 }
			rig.feet[index] = foot
		end
		-- Своя опора: рука на стволе, за которым прячется, или на стене у окна
		local held
		if index <= 2 and act == "peek" and trunk and not cling and (index == 1) == (base:PointToObjectSpace(Vector3.new(trunk.X, base.Y, trunk.Z)).X < 0) then
			local at, normal, curl = surface(base * Vector3.new(0, 6.4 * SIZE, -3.2 * SIZE), above, trunk, true)
			held = { planted(at, normal, Vector3.yAxis), curl }
		elseif index <= 2 and act == "window" then
			local from = base * Vector3.new(leg.side * 2.7 * SIZE, 5.6 * SIZE, 1)
			local hit = near and workspace:Raycast(from, ahead * 13, solid)
			held = if hit then { planted(hit.Position, hit.Normal, Vector3.yAxis), -0.1 } else nil
		end
		local part = (now.phase + leg.phase) % 1
		local away = ((foot.at.Position - home) - above * (foot.at.Position - home):Dot(above)).Magnitude
		if flying then
			-- В прыжке передние тянутся вперёд, задние поджаты или отброшены назад
			local air = base * CFrame.new(leg.foot.X * SIZE * 1.1, (if index <= 2 then 4.4 else 2.6) * SIZE, leg.foot.Z * SIZE + (if index <= 2 then -3.6 else 2.6) * SIZE) * CFrame.Angles(if index <= 2 then 0.7 else -0.9, 0, 0)
			foot.at = foot.at:Lerp(air, quick)
			foot.curl += ((if index <= 2 then -0.4 else 0.3) - foot.curl) * quick
			foot.from, foot.air = nil, true
		elseif held then
			foot.at = foot.at:Lerp(held[1], 1 - math.exp(-delta * 9))
			foot.curl += (held[2] - foot.curl) * soft
			foot.from, foot.loose = nil, true
		else
			local due = now.moving > 0.35 and part >= stand and (foot.part or 0) < stand
			local far = away > (if now.moving > 0.35 then 5.2 else 1.3) * SIZE and (busy == 0 or away > 4.6 * SIZE)
			if not foot.from and (due or far or foot.air or foot.loose) then
				foot.from, foot.step = foot.at, 0
				foot.long = if foot.air then 0.09 elseif now.moving > 0.35 then math.clamp((1 - stand) / math.max(rate, 0.1), 0.11, 0.42) else 0.26
				foot.high = (if foot.air then 0 else 0.9 + 1.1 * now.pace) * SIZE
				foot.air, foot.loose = nil, nil
				busy += 1
			end
			if foot.from then
				foot.step += delta / foot.long
				local left_ = math.max(1 - foot.step, 0) * foot.long
				local lead = if now.moving > 0.35 and moved.Magnitude > 0.5 then moved.Unit * now.stride * SIZE * 0.5 else Vector3.zero
				local at, normal, curl = surface(home + moved * left_ + lead, above, trunkHere, near)
				local target = planted(at, normal, ahead)
				local fly = smooth(foot.step)
				foot.at = foot.from:Lerp(target, fly) + above * foot.high * math.sin(math.min(foot.step, 1) * math.pi)
				foot.curl = curl * fly + math.sin(math.min(foot.step, 1) * math.pi) * 0.55
				if foot.step >= 1 then
					foot.at, foot.curl, foot.from = target, curl, nil
					rig.steps += 1
					if near and (now.moving > 0.3 or math.random() < 0.3) then
						play(root, STEP[math.random(#STEP)], (if act == "sneak" then 0.16 else 0.3) + 0.7 * now.pace, 0.5 + math.random() * 0.25, 45 + 110 * now.pace, 3)
					end
				end
			else
				rig.slide = math.max(rig.slide * 0.999, away)
			end
		end
		foot.part = part
		local place = base:ToObjectSpace(foot.at)
		local spot = CFrame.new(place.Position / SIZE) * place.Rotation
		local curl = foot.curl
		local hand = scene and scene.feet and scene.feet[index]
		if hand then -- рука занята: держит или бьёт
			spot = spot:Lerp(hand[1], hand[2])
			curl += ((scene.curl or scene.grip or 0) - curl) * hand[2]
			if hand[2] >= 1 then
				foot.loose = true
				foot.at = base * (CFrame.new(spot.Position * SIZE) * spot.Rotation)
			end
		elseif not flying then
			local high = (foot.at.Position - base.Position):Dot(above) / SIZE - WRIST
			if not held then
				low += high
				count += 1
				if index <= 2 then
					front += high / 2
				else
					back += high / 2
				end
				if leg.side < 0 then
					left += high / 2
				else
					right += high / 2
				end
			end
		end
		now.feet[index], now.curl[index] = spot, curl
	end
	-- Тело ложится на опоры: на склоне наклоняется, после прыжка проседает
	if count == 4 and not trunkHere then
		rig.slope = (rig.slope or 0) + (math.clamp((front - back) / 5.6, -0.5, 0.5) - (rig.slope or 0)) * soft
		rig.tip = (rig.tip or 0) + (math.clamp((left - right) / 3.6, -0.3, 0.3) * -1 - (rig.tip or 0)) * soft
		rig.rise = (rig.rise or 0) + (math.clamp(low / 4, -2, 2) - (rig.rise or 0)) * soft
	else
		rig.slope, rig.tip, rig.rise = (rig.slope or 0) * (1 - soft), (rig.tip or 0) * (1 - soft), (rig.rise or 0) * (1 - soft)
	end
	if rig.wasFlying and not flying then
		rig.fall = 9
	end
	rig.wasFlying = flying
	rig.fall += (-rig.sag * 120 - rig.fall * 13) * delta
	rig.sag = math.clamp(rig.sag + rig.fall * delta, -0.6, 2.4)
	local keep, pitch = now.drop, now.pitch
	now.drop = math.clamp(now.drop + rig.sag - rig.rise, -1.2, 4.6)
	now.pitch += rig.slope
	now.roll = rig.tip + (if scene and scene.roll then scene.roll else 0)
	local parts = Mglets.solve(base, now, clock)
	now.drop, now.pitch = keep, pitch

	-- Кожа
	local inverse, worst = root.CFrame:Inverse(), 0
	for _, title in { "Skin", "Bones" } do
		local skin = model:FindFirstChild(title)
		if skin and not rig.skins[title] then
			local _, bones, found = Mglets.skin(skin)
			if found > 0 and found == skin:GetAttribute("Bones") then
				rig.skins[title] = bones
			end
		end
		for name, item in rig.skins[title] or {} do
			item.bone.Transform = item.before * (inverse * parts[name]) * item.after
			worst = math.max(worst, (item.bone.TransformedWorldCFrame.Position - parts[name].Position).Magnitude)
		end
	end
	if clock > rig.blink then
		rig.blink = clock + (if rig.shut then 2 + math.random() * 5 else 0.13)
		rig.shut = not rig.shut
	end
	for sign, part in rig.eyes do
		part.CFrame = parts[if sign < 0 then "JawL" else "JawR"] * CFrame.new(sign * 0.42 * SIZE, 0.17 * SIZE, -0.84 * SIZE)
		part.Transparency = if rig.shut then 1 else 0
	end
	rig.parts, rig.base = parts, base

	-- Жертва закреплена в лапах или пасти: её место считает каждое устройство, поэтому она не дрожит и не отстаёт
	local holder = model:FindFirstChild("Prey")
	local prey = holder and holder.Value
	local body = prey and prey:FindFirstChild("HumanoidRootPart")
	if body and scene and scene.prey then
		if rig.prey ~= prey then
			rig.prey, rig.preyFrom = prey, body.CFrame
			local spot = base * Mglets.LIE
			local hit = workspace:Raycast(spot + Vector3.new(0, 6, 0), Vector3.new(0, -14, 0), solid)
			rig.lift = if hit then hit.Position.Y - base.Y else 0
		end
		local place = if scene.prey.kind == "lie" then Mglets.lying(base, rig.lift) else Mglets.carried(parts.Head)
		body.CFrame = rig.preyFrom:Lerp(place, scene.prey.into)
		if scene.prey.into >= 1 then
			rig.preyFrom = place
		end
		thrash(prey, if scene.prey.kind == "lie" and seconds > 2.8 then 0.1 else 1)
		rig.held = math.round((body.Position - place.Position).Magnitude * 100) / 100
	elseif not body then
		rig.prey = nil
	end

	local voice = model:GetAttribute("Voice")
	if voice ~= rig.voice then
		rig.voice = voice
		local info = voice and VOICES[voice:match("^%a+")]
		if info then
			play(root, info[1][math.random(#info[1])], info[2], info[3] * (0.9 + math.random() * 0.2), info[4], info[5])
		end
	end
	rig.growl.Volume += ((if act == "still" or act == "peek" or act == "sneak" then 0.35 else 0.9) - rig.growl.Volume) * soft
	Gait.mglets = `сеток {(if rig.skins.Skin then 1 else 0) + (if rig.skins.Bones then 1 else 0)}, отстаёт {math.round(worst * 100) / 100}, скорость {math.round(rig.speed)}, дело {act}, сцена {clip or "-"}, шагов {rig.steps}, дальше всего от дома {math.round(rig.slide * 10) / 10}, жертва мимо {rig.held or "-"}, страх {Gait.fear or "-"}`
end
RunService.PreSimulation:Connect(function(delta)
	local model = workspace:FindFirstChild("Mglets")
	local root = model and model:FindFirstChild("Root")
	if not root then
		rig = nil
		return
	end
	local skip = { model, model:FindFirstChild("Prey") and model.Prey.Value }
	for _, other in Players:GetPlayers() do
		table.insert(skip, other.Character)
	end
	solid.FilterDescendantsInstances = skip
	animate(model, root, delta)
end)

-- СТРАХ. Чем ближе Мглец, тем громче сердце и темнее края; в лесу трещат ветки за спиной. Схваченный видит пасть перед собой
local gui = Instance.new("ScreenGui")
gui.Name, gui.IgnoreGuiInset, gui.ResetOnSpawn, gui.DisplayOrder, gui.Enabled = "MgletsFear", true, false, -5, false
local edges = {}
for _, info in { { 0, 0, 1, 0.42, 90 }, { 0, 0.58, 1, 0.42, -90 }, { 0, 0, 0.36, 1, 0 }, { 0.64, 0, 0.36, 1, 180 } } do
	local edge, shade = Instance.new("Frame"), Instance.new("UIGradient")
	edge.Position, edge.Size, edge.BorderSizePixel, edge.BackgroundColor3, edge.BackgroundTransparency = UDim2.fromScale(info[1], info[2]), UDim2.fromScale(info[3], info[4]), 0, Color3.new(), 1
	shade.Rotation, shade.Transparency, shade.Parent = info[5], NumberSequence.new({ NumberSequenceKeypoint.new(0, 0), NumberSequenceKeypoint.new(0.5, 0.62), NumberSequenceKeypoint.new(1, 1) }), edge
	edge.Parent = gui
	table.insert(edges, edge)
end
local veil = Instance.new("Frame")
veil.Size, veil.BorderSizePixel, veil.BackgroundColor3, veil.BackgroundTransparency, veil.Parent = UDim2.fromScale(1, 1), 0, Color3.fromRGB(70, 0, 4), 1, gui
gui.Parent = player:WaitForChild("PlayerGui")
local function loop(id, pitch)
	local sound = Instance.new("Sound")
	sound.Name, sound.SoundId, sound.Looped, sound.Volume, sound.PlaybackSpeed, sound.Parent = "MgletsFear", "rbxassetid://" .. id, true, 0, pitch, gui
	return sound
end
local heart, drone, forest = loop(9043365842, 0.8), loop(9043359885, 0.8), loop(9112781689, 0.75)
local fear, gore, nextCrack, seized = 0, 0, 0, 0
local function hush(sound, volume, delta)
	sound.Volume += (volume - sound.Volume) * (1 - math.exp(-delta * 1.6))
	if volume > 0.01 and not sound.Playing then
		sound:Play()
	elseif volume <= 0.01 and sound.Playing and sound.Volume < 0.02 then
		sound:Stop()
	end
end
RunService:BindToRenderStep("MgletsFear", Enum.RenderPriority.Camera.Value + 20, function(delta)
	local here = Land.valley()
	gui.Enabled = here or fear > 0.01
	if not here and fear <= 0.01 then
		for _, sound in { heart, drone, forest } do
			sound:Stop()
		end
		return
	end
	local camera = workspace.CurrentCamera
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	local night = (workspace:GetAttribute("MgletsOn") or 0) > 0
	local far = if rig and rig.model.Parent and root then (rig.at.Position - root.Position).Magnitude else 1e3
	local monster = player:GetAttribute("IsMonster")
	local goal = if monster or not here then 0 else math.clamp(1 - (far - 12) / 75, 0, 1)
	fear += (goal - fear) * (1 - math.exp(-delta * (if goal > fear then 2.2 else 0.6)))
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	local hurt = if humanoid and humanoid.MaxHealth > 0 then 1 - humanoid.Health / humanoid.MaxHealth else 0
	gore += (hurt - gore) * (1 - math.exp(-delta * 5))
	hush(heart, if fear > 0.08 then 0.25 + 1.5 * fear else 0, delta)
	heart.PlaybackSpeed = 0.75 + 0.75 * fear
	hush(drone, if here and night then 0.22 + 0.5 * fear else 0, delta)
	hush(forest, if here then 0.32 * (1 - fear) else 0, delta) -- рядом с ним лес замолкает
	local beat = 0.5 + 0.5 * math.sin(os.clock() * (4 + 6 * fear))
	for _, edge in edges do
		edge.BackgroundTransparency = 1 - math.clamp((if here and night then 0.34 else 0) + fear * (0.42 + 0.14 * beat) + gore * 0.3, 0, 0.95)
		edge.BackgroundColor3 = Color3.new():Lerp(Color3.fromRGB(96, 0, 5), math.clamp(gore * 1.1, 0, 0.9))
	end
	-- Ветка за спиной: то ли он, то ли показалось
	if here and night and root and os.clock() > nextCrack then
		if nextCrack > 0 and not monster then
			local spot = Instance.new("Attachment")
			spot.Parent = workspace.Terrain
			spot.WorldPosition = (camera.CFrame * CFrame.Angles(0, math.rad(180 + math.random(-60, 60)), 0) * CFrame.new(0, -2, -math.random(14, 34))).Position
			play(spot, STEP[math.random(#STEP)], 0.9, 0.7 + math.random() * 0.4, 80, 3)
			Debris:AddItem(spot, 4)
		end
		nextCrack = os.clock() + 12 + math.random() * 26
	end
	-- Схвачен
	local held = rig and rig.prey ~= nil and rig.prey == character and character and character:FindFirstChild("Head")
	seized = math.clamp(seized + (if held then delta * 7 else -delta * 4), 0, 1)
	if held and rig.parts then
		local clock = os.clock()
		local face = (rig.parts.JawL.Position + rig.parts.JawR.Position) / 2 + rig.parts.Head.LookVector * 0.7
		local from = held.Position + Vector3.new(0, 0.5, 0)
		if (face - from).Magnitude < 2.2 then
			from = face - (face - from).Unit * 2.2
		end
		local view = CFrame.lookAt(from, face, (camera.CFrame.UpVector + Vector3.yAxis).Unit)
		view *= CFrame.Angles(math.noise(clock * 6, 1) * 0.16, math.noise(clock * 6, 9) * 0.16, math.noise(clock * 4, 17) * 0.3)
		camera.CFrame = camera.CFrame:Lerp(view, seized)
		for _, item in character:GetDescendants() do -- своя голова не должна закрывать вид
			if item:IsA("BasePart") and (item.Name == "Head" or item.Parent:IsA("Accessory")) then
				item.LocalTransparencyModifier = 1
			end
		end
	end
	veil.BackgroundTransparency = 1 - 0.32 * seized * (0.6 + 0.4 * beat)
	Gait.fear = `{math.round(fear * 100)}%, сердце {heart.IsLoaded} {math.round(heart.Volume * 100) / 100}, гул {drone.IsLoaded}, лес {forest.IsLoaded}, схвачен {math.round(seized * 100)}%`
end)
