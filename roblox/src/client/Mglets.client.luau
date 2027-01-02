--!nonstrict
-- Мглец из «Мглистого лога»: движения, голос и страх на каждом устройстве. Сервер (live/mglets.luau) двигает только корень и пишет, что
-- монстр делает (Act), куда смотрит (Aim), за какой ствол держится (Trunk: x, радиус, z; на нём ли он сам - Cling), какая сцена идёт (Clip: имя
-- и время начала) и кого держит (Prey). Здесь ступни и кисти по-настоящему стоят: опора не едет, пока тело проходит над ней.
local ReplicatedStorage, RunService, Debris, Players = game:GetService("ReplicatedStorage"), game:GetService("RunService"), game:GetService("Debris"), game:GetService("Players")
local TweenService = game:GetService("TweenService")
local Mglets = require(ReplicatedStorage:WaitForChild("Mglets")) :: any
local Land = require(ReplicatedStorage:WaitForChild("Land")) :: any
local Gait = require(script.Parent:WaitForChild("Gait")) :: any
local STAND, SIZE, WRIST = Mglets.STAND, Mglets.SIZE, Mglets.WRIST
local FLAT = Vector3.new(1, 0, 1)
local player = Players.LocalPlayer
-- Звуки из лицензированной библиотеки Roblox; вид -> { слышно до, сколько секунд, слои { номера, громкость, высота } ... }
local VOICES = {
	call = { 560, 10, { { 9113980507, 9113980319 }, 2.6, 0.5 }, { { 9113123369 }, 0.8, 0.5 } }, hiss = { 120, 4, { { 9125475729, 9125476001 }, 1.8, 0.8 } },
	scream = { 380, 6, { { 9114038247, 9114038441 }, 2.6, 0.74 }, { { 9125474863, 9125474518 }, 2, 0.62 } },
	shriek = { 300, 6, { { 9114038441 }, 3, 1.1 }, { { 9116893519, 9116893690 }, 1, 1.7 }, { { 9113985604, 9113985717 }, 2.6, 0.85 } },
	growl = { 110, 3, { { 9125467848, 9113980480 }, 2, 0.7 } }, breath = { 46, 6, { { 9116300504 }, 1.6, 0.85 } }, rustle = { 90, 3, { { 9114518233 }, 2.4, 0.85 }, { { 9119232904 }, 0.8, 0.9 } },
	creak = { 130, 4, { { 9113542645, 9113542363, 9119232904, 9119232293 }, 1.3, 0.6 } }, thump = { 170, 4, { { 9113469691 }, 2.6, 0.7 } }, scratch = { 110, 7, { { 9116908825 }, 1.3, 0.75 } },
	strike = { 150, 2, { { 9113734643, 9113734648 }, 2.2, 0.8 } }, tear = { 190, 3, { { 9114487557, 9114487556 }, 2.6, 0.85 }, { { 9113540587, 9113542694, 9113538757 }, 1.6, 0.7 } },
}
local KNOCK, SHOUT = 9114140374, 9125652443 -- стук в дверь; крик схваченного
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
-- Поза для каждого дела: drop - присел, pitch - наклон, rear - на дыбах, hang - руки висят, mouth - раскрыта пасть, lean - выглядывает вбок,
-- tilt - голова набок, quiet - его не слышно
local ACTS = {
	walk = { drop = 0.5 }, sneak = { drop = 2.3, pitch = -0.05, quiet = true }, still = { drop = 1.7, tilt = 0.75, quiet = true }, stand = { drop = 0.3 }, run = { drop = 0.9, mouth = 0.22 },
	tall = { rear = 1.5, hang = true, drop = -0.3, tilt = 0.8 }, hide = { drop = 2.6, tilt = 0.2, quiet = true }, peek = { drop = 1.5, lean = 1, tilt = -0.55, quiet = true },
	bush = { drop = 4.2, pitch = 0.05, tilt = 0.3, quiet = true }, crawl = { drop = 3.5, tilt = 0.7, mouth = 0.08 }, window = { drop = 1.1, pitch = 0.06, tilt = 0.6, quiet = true },
	climb = { drop = 3 }, perch = { drop = 3.3, tilt = 0.5, quiet = true }, crouch = { drop = 4, mouth = 0.6 }, leap = { drop = 1.2, mouth = 0.25 }, drop = { mouth = 1, rear = 0.45 },
}
local jolt = 0 -- тряска экрана: его крик или тяжёлый удар рядом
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
		if joint and (joint:IsA("Motor6D") or joint:IsA("AnimationConstraint")) then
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
	local hop = model:GetAttribute("Hop")
	if hop ~= rig.hop then -- сервер перенёс его, пока никто не видел: новая сцена
		rig.hop, rig.settle, rig.tell = hop, clock + 0.35, Random.new(hop or 0):NextNumber()
	end
	if rig.settle and clock < rig.settle then
		rig.at, rig.feet, rig.prey = root.CFrame, {}, nil
	end
	local now = rig.now
	local act = model:GetAttribute("Act") or "walk"
	local goal = ACTS[act] or {}
	local soft, quick = 1 - math.exp(-delta * 6), 1 - math.exp(-delta * 14)
	local last = rig.at
	local flying = act == "leap" or act == "drop"
	local slant = model:GetAttribute("Lean") or 1
	rig.hush = goal.quiet and (rig.tell or 1) < 0.55 -- в половине сцен он подбирается совсем без звука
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
			rig.scene, rig.seconds = name, seconds
		end
	end
	if not scene then
		rig.scene = nil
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
	local twist = if scene then scene.twist or 0 else (goal.tilt or 0) * slant + rig.jerk
	now.twist += (twist - now.twist) * (if scene or math.abs(rig.jerk) > 0.35 then 1 - math.exp(-delta * 24) else soft * 0.5)
	rig.lean += ((goal.lean or 0) * slant - rig.lean) * soft
	local base = rig.at * CFrame.new(0, -STAND, 0)
	-- Смотрит всегда на того, у кого этот экран: где бы игрок ни стоял, взгляд приходится на него
	local mine = player.Character and player.Character:FindFirstChild("Head")
	local aim = if mine and not player:GetAttribute("IsMonster") and (mine.Position - root.Position).Magnitude < 130 then mine.Position else model:GetAttribute("Aim")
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
		elseif index <= 2 and goal.hang and not (scene and scene.feet) then -- стоит в рост, руки свисают
			held = { base * (CFrame.new(Vector3.new(leg.side * 1.9, 2.6 + math.sin(clock * 0.9 + index) * 0.07, -1.2) * SIZE) * CFrame.Angles(-1.45, 0, 0)), 0.25 }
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
					if near and not rig.hush and (now.moving > 0.3 or math.random() < 0.3) then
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
	if count >= 2 and not trunkHere and not goal.hang then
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
	local apart = (eye - rig.eyes[1].Position).Magnitude -- издали отблеск чуть крупнее, чем должен быть: иначе его не разглядеть
	for _, part in rig.eyes do
		part.Size = Vector3.one * 0.17 * math.clamp(apart / 26, 1, 2.4)
	end

	-- Жертва закреплена в лапах или пасти: её место считает каждое устройство, поэтому она не дрожит и не отстаёт
	local holder = model:FindFirstChild("Prey")
	local prey = holder and holder.Value
	local body = prey and prey:FindFirstChild("HumanoidRootPart")
	if body and scene and scene.prey then
		if rig.prey ~= prey then
			rig.prey, rig.preyFrom = prey, body.CFrame
			play(body, SHOUT, 1.6, 0.9 + math.random() * 0.15, 240, 2)
			local spot = base * Mglets.LIE
			local hit = workspace:Raycast(spot + Vector3.new(0, 6, 0), Vector3.new(0, -14, 0), solid)
			rig.lift = if hit then hit.Position.Y - base.Y else 0
		end
		local kind = scene.prey.kind
		local place = if kind == "lie" then Mglets.lying(base, rig.lift) elseif kind == "hold" then Mglets.lifted(base, scene.prey) else Mglets.carried(parts.Head)
		body.CFrame = rig.preyFrom:Lerp(place, scene.prey.into)
		rig.hold = { body = body, at = body.CFrame } -- к кадру ставится ещё раз: между ними могло прийти место с сервера
		if scene.prey.into >= 1 then
			rig.preyFrom = place
		end
		thrash(prey, if rig.scene == "face" and seconds < Mglets.FACE.scream then 0.35 else 1)
		rig.held = math.round((body.Position - place.Position).Magnitude * 100) / 100
	else
		rig.hold = nil
		if not body then
			rig.prey = nil
		end
	end

	local voice = model:GetAttribute("Voice")
	if voice ~= rig.voice then
		rig.voice = voice
		local kind = voice and voice:match("^%a+")
		if kind == "knock" then
			for _, at in Mglets.KNOCKS do
				task.delay(at, play, root, KNOCK, 1.5, 1.05 + math.random() * 0.06, 150, 3)
			end
		end
		for index, layer in VOICES[kind] or {} do
			if index > 2 then
				play(root, layer[1][math.random(#layer[1])], layer[2], layer[3] * (0.92 + math.random() * 0.16), VOICES[kind][1], VOICES[kind][2])
			end
		end
		local loud = if kind == "shriek" then 1.3 elseif kind == "scream" then 0.9 elseif kind == "thump" then 0.5 else 0
		jolt = math.max(jolt, loud * math.clamp(1.25 - (eye - root.Position).Magnitude / 60, 0, 1))
	end
	rig.growl.Volume += ((if rig.hush then 0 elseif goal.quiet then 0.3 else 0.9) - rig.growl.Volume) * soft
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

-- СТРАХ. Чем ближе Мглец, тем громче сердце и темнее края, но к тому, кто подбирается без звука, сердце не готово. В лесу всё время что-то
-- есть: ветки за спиной, шаги, которые замирают вслед за твоими, шёпот, чужие глаза в темноте. Схваченный видит всё от первого лица
local gui = Instance.new("ScreenGui")
gui.Name, gui.ScreenInsets, gui.ResetOnSpawn, gui.DisplayOrder, gui.Enabled = "MgletsFear", Enum.ScreenInsets.None, false, -5, false -- весь экран, вместе с вырезом камеры
local function sheet(color)
	local item = Instance.new("Frame")
	item.Size, item.BorderSizePixel, item.BackgroundColor3, item.BackgroundTransparency, item.Parent = UDim2.fromScale(1, 1), 0, color, 1, gui
	return item
end
local edges = {}
for _, info in { { 0, 0, 1, 0.42, 90 }, { 0, 0.58, 1, 0.42, -90 }, { 0, 0, 0.36, 1, 0 }, { 0.64, 0, 0.36, 1, 180 } } do
	local edge, shade = sheet(Color3.new()), Instance.new("UIGradient")
	edge.Position, edge.Size = UDim2.fromScale(info[1], info[2]), UDim2.fromScale(info[3], info[4])
	shade.Rotation, shade.Transparency, shade.Parent = info[5], NumberSequence.new({ NumberSequenceKeypoint.new(0, 0), NumberSequenceKeypoint.new(0.5, 0.62), NumberSequenceKeypoint.new(1, 1) }), edge
	table.insert(edges, edge)
end
local veil, drops, dark = sheet(Color3.fromRGB(70, 0, 4)), sheet(Color3.new()), sheet(Color3.new())
gui.Parent = player:WaitForChild("PlayerGui")
-- Кровь на глазах: круглые капли разной величины, из крупных стекают дорожки
local function spatter(count)
	local high = gui.AbsoluteSize.Y
	for _ = 1, count do
		local x, y, wide, life = math.random(), math.random() ^ 1.3, high * (0.03 + math.random() ^ 3 * 0.17), 4 + math.random() * 4
		local color = Color3.fromRGB(80 + math.random(0, 34), 0, 4)
		local function drop(dx, dy, a, b, clear)
			local item, round = Instance.new("Frame"), Instance.new("UICorner")
			item.AnchorPoint, item.Position, item.Size, item.Rotation = Vector2.new(0.5, 0.5), UDim2.new(x, dx, y, dy), UDim2.fromOffset(a, b), math.random(0, 360)
			item.BackgroundColor3, item.BackgroundTransparency, item.BorderSizePixel, item.Parent = color, clear, 0, drops
			round.CornerRadius, round.Parent = UDim.new(1, 0), item
			TweenService:Create(item, TweenInfo.new(life * 0.6, Enum.EasingStyle.Sine, Enum.EasingDirection.In, 0, false, life * 0.4), { BackgroundTransparency = 1 }):Play()
			Debris:AddItem(item, life)
			return item
		end
		drop(0, 0, wide, wide * (0.72 + math.random() * 0.28), 0.12)
		for _ = 1, math.random(3, 7) do -- брызги вокруг
			local turn, far, small = math.random() * 6.28, wide * (0.5 + math.random() * 0.9), wide * (0.08 + math.random() * 0.24)
			drop(math.cos(turn) * far, math.sin(turn) * far, small, small * (1 + math.random() * 0.8), 0.15)
		end
		if wide > high * 0.07 then
			local thin, long = wide * (0.1 + math.random() * 0.1), high * (0.12 + math.random() * 0.3)
			local trail = drop((math.random() - 0.5) * wide * 0.5, 0, thin, thin, 0.15)
			trail.Rotation, trail.AnchorPoint = 0, Vector2.new(0.5, 0)
			TweenService:Create(trail, TweenInfo.new(1.4 + math.random() * 1.6, Enum.EasingStyle.Sine, Enum.EasingDirection.Out), { Size = UDim2.fromOffset(thin, long) }):Play()
		end
	end
end

local function loop(id, pitch)
	local sound = Instance.new("Sound")
	sound.Name, sound.SoundId, sound.Looped, sound.Volume, sound.PlaybackSpeed, sound.Parent = "MgletsFear", "rbxassetid://" .. id, true, 0, pitch, gui
	return sound
end
local heart, drone, forest, wind, presence = loop(9043365842, 0.8), loop(9043359885, 0.8), loop(9112781689, 0.75), loop(9114228832, 0.9), loop(9112775612, 0.8)
local LOOPS = { heart, drone, forest, wind, presence }
local function hush(sound, volume, delta)
	sound.Volume += (volume - sound.Volume) * (1 - math.exp(-delta * 1.6))
	if volume > 0.01 and not sound.Playing then
		sound:Play()
	elseif volume <= 0.01 and sound.Playing and sound.Volume < 0.02 then
		sound:Stop()
	end
end

-- СТРАННОСТИ. Случаются сами по себе, есть он рядом или нет: отличить нельзя
local night = false
local function spot(turn, far, high) -- место вокруг игрока: turn градусов от взгляда
	local camera = workspace.CurrentCamera.CFrame
	local look = camera.LookVector * FLAT
	look = CFrame.Angles(0, math.rad(turn), 0) * (if look.Magnitude > 0.05 then look.Unit else Vector3.zAxis)
	return camera.Position + look * far + Vector3.new(0, high or -3, 0)
end
local function sound(at, id, volume, pitch, far, long)
	local point = Instance.new("Attachment")
	point.Parent = workspace.Terrain
	point.WorldPosition = at
	Debris:AddItem(point, long or 6)
	return play(point, id, volume, pitch, far, long or 6)
end
local function any(list)
	return list[math.random(#list)]
end
local function step(at, volume)
	sound(at, any(STEP), volume, 0.55 + math.random() * 0.25, 90, 3)
end
local function aside() -- за спиной или сбоку
	return (if math.random() < 0.5 then -1 else 1) * math.random(100, 180)
end
local function pace()
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	return if root then (root.AssemblyLinearVelocity * FLAT).Magnitude else 0
end
local ODD = {
	crack = { 4, function()
		local turn, far = aside(), math.random(13, 36)
		for _ = 1, math.random(1, 3) do
			step(spot(turn, far), 1)
			task.wait(0.15 + math.random() * 0.7)
		end
	end },
	follow = { 3, function() -- чьи-то шаги в такт твоим: остановишься - сделают ещё один и тоже замрут
		local turn, far, till = aside(), math.random(15, 26), os.clock() + 7 + math.random() * 8
		local still = 0
		while os.clock() < till and still < 2 and night do
			local speed = pace()
			still = if speed < 2 then still + 1 else 0
			step(spot(turn, far), 0.75)
			far = math.max(far - 0.5, 9)
			task.wait(if speed < 2 then 0.55 + math.random() * 0.4 else 0.42)
		end
	end },
	run = { 2, function() -- пробежал по лесу и затих
		local turn, side, far = aside(), if math.random() < 0.5 then -1 else 1, math.random(26, 46)
		for _ = 1, math.random(8, 15) do
			turn += side * 7
			step(spot(turn, far), 1.1)
			task.wait(0.15)
		end
	end },
	whisper = { 2, function()
		local voice = sound(spot(any({ -90, 90, 150, -150 }), 6, 0), any({ 9125440141, 9125440130 }), 0.55, 0.85, 40, 7)
		voice.TimePosition = math.random() * 9
		task.wait(3.5)
		TweenService:Create(voice, TweenInfo.new(2.5), { Volume = 0 }):Play()
	end },
	breath = { 1, function()
		sound(spot(180, 5, 0), 9116300504, 0.9, 1.05, 30, 7)
	end },
	wail = { 1.6, function()
		sound(spot(math.random(0, 360), 150, 10), any({ 9113123369, 9113980319, 9113987603 }), 1, 0.48 + math.random() * 0.1, 420, 12)
	end },
	knock = { 1.4, function() -- стучат по дереву, которого не видно
		local at = spot(aside(), math.random(28, 60), 2)
		for _ = 1, math.random(2, 4) do
			sound(at, KNOCK, 1.1, 0.95, 170, 3)
			task.wait(0.42)
		end
	end },
	groan = { 2, function()
		sound(spot(math.random(0, 360), math.random(14, 40), 22), any({ 9113542645, 9113542363, 9126263691 }), 1, 0.5 + math.random() * 0.15, 120, 6)
	end },
	scrape = { 1, function()
		sound(spot(math.random(0, 360), 110, 4), any({ 9116893690, 9116893787 }), 0.8, 0.45, 300, 12)
	end },
	eyes = { 4, function() -- кто-то смотрит с границы света. Повернёшься к нему - и там темнота
		for _ = 1, 6 do
			local way = (if math.random() < 0.5 then -1 else 1) * math.random(22, 70)
			local at = spot(way, math.random(36, 62))
			at = Vector3.new(at.X, Land.height(at.X, at.Z) + math.random(55, 105) / 10, at.Z)
			local from = workspace.CurrentCamera.CFrame.Position
			if at.Y > Land.WATER + 6 and not workspace:Raycast(from, at - from, solid) then
				local pair, across = {}, (at - from):Cross(Vector3.yAxis).Unit
				for side = -1, 1, 2 do
					local eye = Instance.new("Part")
					eye.Shape, eye.Size, eye.Material, eye.Color = Enum.PartType.Ball, Vector3.one * 0.3, Enum.Material.Neon, Color3.fromRGB(206, 226, 214)
					eye.Anchored, eye.CanCollide, eye.CanQuery, eye.CanTouch, eye.CastShadow = true, false, false, false, false
					eye.Position, eye.Parent = at + across * side * 0.42, workspace.Terrain
					Debris:AddItem(eye, 20)
					table.insert(pair, eye)
				end
				local noticed, patience, till, blink = 0, 0.25 + math.random() * 0.8, os.clock() + 6 + math.random() * 9, os.clock() + 1.5
				while os.clock() < till and noticed < patience and night do
					local delta = task.wait()
					local camera = workspace.CurrentCamera.CFrame
					noticed += if camera.LookVector:Dot((at - camera.Position).Unit) > 0.94 then delta elseif (at - camera.Position).Magnitude < 27 then 1 else 0
					local shut = os.clock() > blink
					if os.clock() > blink + 0.12 then
						blink = os.clock() + 1 + math.random() * 4
					end
					for _, eye in pair do
						eye.Transparency = if shut then 1 else 0
					end
				end
				for _, eye in pair do
					eye:Destroy()
				end
				return
			end
		end
	end },
}
local nextOdd, lastOdd, odd = 0, "", 0
local function strange()
	if workspace:GetAttribute("MgletsHush") then
		nextOdd = math.max(nextOdd, os.clock() + 2 + math.random() * 12)
	end
	if os.clock() < nextOdd then
		return
	elseif nextOdd > 0 then
		local best, most = nil, 0
		for name, info in ODD do
			local value = info[1] * math.random() * (if name == lastOdd then 0.1 else 1)
			if value > most then
				best, most = name, value
			end
		end
		if best then
			lastOdd = best
			odd += 1
			task.spawn(ODD[best][2])
		end
	end
	nextOdd = os.clock() + 5 + math.random() ^ 1.6 * 24
end

-- РАСПРАВА ОТ ПЕРВОГО ЛИЦА. Держит - глаза жертвы смотрят ему в лицо; потом она падает и видит темноту
local CUES = { face = { Mglets.FACE.bite, Mglets.FACE.bite + 0.35, Mglets.FACE.bite + 0.75 }, maul = Mglets.BITES, shake = Mglets.SHAKES } -- когда летит кровь
local fear, gore, seized, black = 0, 0, 0, 0
local mine -- { character, cue, dead - когда умер }
local zoom
local lamp = Instance.new("PointLight") -- слабый холодный свет: чтобы лицо было видно
lamp.Range, lamp.Color, lamp.Shadows, lamp.Brightness, lamp.Enabled = 13, Color3.fromRGB(196, 214, 226), false, 0, false
local stand = Instance.new("Attachment") -- подставка света одна навсегда: с удалённой он пропал бы сам
lamp.Parent, stand.Parent = stand, workspace.Terrain
local function unzoom(camera)
	if zoom then
		camera.FieldOfView, zoom = zoom, nil
	end
end
local function look(camera, delta)
	local clock = os.clock()
	local character = player.Character
	local head = character and character:FindFirstChild("Head")
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	local held = rig and rig.parts and rig.prey ~= nil and rig.prey == character and head ~= nil and humanoid.Health > 0
	if held and (not mine or mine.character ~= character) then
		mine = { character = character, cue = 0 }
		zoom = zoom or camera.FieldOfView
	end
	if not mine then
		black = math.max(black - delta / 2.4, 0) -- после смерти глаза открываются не сразу
		seized = 0
		return
	end
	if mine.character ~= character then -- появился заново
		mine = nil
		unzoom(camera)
		return
	end
	local dead = humanoid == nil or humanoid.Health <= 0
	if dead and not mine.dead then
		mine.dead = clock
		spatter(9)
	elseif not held and not dead and seized <= 0 then -- отпустил живым
		mine = nil
		unzoom(camera)
		return
	end
	seized = math.clamp(seized + (if held or dead then delta * 8 else -delta * 3), 0, 1)
	for _, item in character:GetDescendants() do -- своя голова не должна закрывать вид
		if item:IsA("BasePart") and (item.Name == "Head" or item.Parent:IsA("Accessory")) then
			item.LocalTransparencyModifier = 1
		end
	end
	local wild, field = 0.1, zoom
	local view = mine.view or camera.CFrame
	if rig and rig.parts and head then
		local parts = rig.parts
		local face = (parts.JawL.Position + parts.JawR.Position) / 2 + parts.Head.LookVector * 0.7
		local from = head.Position + Vector3.new(0, 0.35, 0)
		lamp.Brightness = 0.7
		if dead then -- лежит и видит, как он стоит над ней
			local part = clock - mine.dead
			view = CFrame.lookAt(from, if (face - from).Magnitude < 45 then face else from + head.CFrame.LookVector) * CFrame.Angles(0, 0, 0.55)
			wild, field = 0.03, zoom - 8 * math.min(part / 3, 1)
			black = math.clamp((part - 1.1) / 2, 0, 1)
		elseif held then
			if (face - from).Magnitude < 2.2 then
				from = face - (face - from).Unit * 2.2
			end
			local aim = face
			if rig.scene == "carry" then -- то в пасть, то назад, туда, откуда уносят
				aim = face:Lerp(from - rig.base.LookVector * 14, 0.5 + 0.5 * math.sin(clock * 1.3))
				wild = 0.24
			elseif rig.scene == "face" then
				local seconds = rig.seconds or 0
				wild = if seconds < Mglets.FACE.scream then 0.05 elseif seconds < Mglets.FACE.bite then 0.2 else 0.42
				field = if seconds < Mglets.FACE.scream then zoom - 16 * math.clamp(seconds / Mglets.FACE.scream, 0, 1) else zoom + 16
				lamp.Brightness = if seconds < Mglets.FACE.scream then 0.5 else 1.7
			else
				wild = 0.3
			end
			view = CFrame.lookAt(from, aim, (camera.CFrame.UpVector + Vector3.yAxis).Unit)
			local cues = CUES[rig.scene] or {}
			local passed = 0
			for _, at in cues do
				passed += if (rig.seconds or 0) >= at then 1 else 0
			end
			if passed > mine.cue then
				spatter(6)
				jolt = 1
			end
			mine.cue = passed
		end
		stand.WorldPosition = from:Lerp(face, 0.35) + Vector3.new(0, 0.9, 0)
	end
	mine.view = view
	view *= CFrame.Angles(math.noise(clock * 6, 1) * wild, math.noise(clock * 6, 9) * wild, math.noise(clock * 4, 17) * wild * 1.8)
	camera.CFrame = camera.CFrame:Lerp(view, seized)
	camera.FieldOfView += ((field or 70) - camera.FieldOfView) * (1 - math.exp(-delta * (if (field or 70) > (zoom or 70) then 26 else 4)))
end
RunService:BindToRenderStep("MgletsFear", Enum.RenderPriority.Camera.Value + 20, function(delta)
	local here = Land.valley()
	gui.Enabled = here or fear > 0.01
	night = here and (workspace:GetAttribute("MgletsOn") or 0) > 0
	local camera = workspace.CurrentCamera
	if not here and fear <= 0.01 then
		if mine then
			mine, seized = nil, 0
			unzoom(camera)
		end
		for _, item in LOOPS do
			item:Stop()
		end
		return
	end
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	local far = if rig and rig.model.Parent and root and not rig.hush then (rig.at.Position - root.Position).Magnitude else 1e3
	local monster = player:GetAttribute("IsMonster")
	local goal = if monster or not here then 0 else math.clamp(1 - (far - 12) / 75, 0, 1)
	fear += (goal - fear) * (1 - math.exp(-delta * (if goal > fear then 2.2 else 0.5)))
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	local hurt = if humanoid and humanoid.MaxHealth > 0 then 1 - humanoid.Health / humanoid.MaxHealth else 0
	gore += (hurt - gore) * (1 - math.exp(-delta * 5))
	if rig and rig.hold and rig.hold.body.Parent then
		rig.hold.body.CFrame = rig.hold.at
	end
	look(camera, delta)
	Gait.seized = mine ~= nil and not mine.dead or nil
	-- Фонарь рядом с ним тускнеет: плавно, без мигания
	local weak = if night and not monster then math.clamp((math.noise(os.clock() * 0.55, 77) + 0.5) * 1.7 * math.clamp(fear * 1.5, 0, 1) - 0.25, 0, 1) else 0
	Gait.dim = (Gait.dim or 0) + (weak - (Gait.dim or 0)) * (1 - math.exp(-delta * 3))
	lamp.Enabled = mine ~= nil
	local fading = if mine and mine.dead then math.clamp(1 - (os.clock() - mine.dead) / 3, 0, 1) else 1
	hush(heart, (if fear > 0.08 then 0.25 + 1.5 * fear else 0) * fading, delta)
	heart.PlaybackSpeed = (0.75 + 0.75 * fear) * (0.45 + 0.55 * fading)
	local mute = if workspace:GetAttribute("MgletsHush") then 0 else 1 -- лес замолчал весь
	hush(drone, if night then 0.2 * mute + 0.5 * fear else 0, delta)
	hush(wind, if here then 0.3 * (1 - fear * 0.6) * mute else 0, delta)
	hush(presence, if night then (0.16 + 0.1 * math.sin(os.clock() * 0.07)) * mute else 0, delta) -- то громче, то почти пропадает
	hush(forest, if here then 0.3 * (1 - fear) * mute else 0, delta) -- рядом с ним лес замолкает
	local beat = 0.5 + 0.5 * math.sin(os.clock() * (4 + 6 * fear))
	for _, edge in edges do
		edge.BackgroundTransparency = 1 - math.clamp((if night then 0.34 else 0) + fear * (0.42 + 0.14 * beat) + gore * 0.3, 0, 0.95)
		edge.BackgroundColor3 = Color3.new():Lerp(Color3.fromRGB(96, 0, 5), math.clamp(gore * 1.1, 0, 0.9))
	end
	if night and root and not monster and not mine then
		strange()
	end
	jolt *= math.exp(-delta * 2.2)
	if jolt > 0.02 and not monster then
		local clock = os.clock()
		camera.CFrame *= CFrame.Angles(math.noise(clock * 13, 3) * 0.07 * jolt, math.noise(clock * 13, 31) * 0.07 * jolt, math.noise(clock * 11, 53) * 0.09 * jolt)
	end
	veil.BackgroundTransparency = 1 - 0.3 * seized * (if mine and mine.cue > 0 then 1 else 0.35)
	dark.BackgroundTransparency = 1 - black
	Gait.fear = `{math.round(fear * 100)}%, сердце {heart.IsLoaded} {math.round(heart.Volume * 100) / 100}, гул {drone.IsLoaded}, лес {forest.IsLoaded}, ветер {wind.IsLoaded}, {presence.IsLoaded}, странного {odd} ({lastOdd}), схвачен {math.round(seized * 100)}%, темно {math.round(black * 100)}%`
end)
