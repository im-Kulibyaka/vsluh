-- Монстр «Голова VR»: большая голова парит вместо тела, рядом две тонкие иглы - руки. Превращает monster.luau (вид "head").
-- Голову и иглы двигает устройство владельца (src/client/VrHead), оно же замечает уколы и присылает, куда вошла игла.
-- Здесь: детали, поля управления, урон по месту укола, наколотые жертвы.
local api = ...
local Players = game:GetService("Players")
local HEAD, FACE, TALL = "rbxassetid://14241642133", "rbxassetid://14241642302", 9 -- модель, рисунок, высота головы
local LENGTH = 15 -- длина иглы, как в src/client/VrHead
local DAMAGE = { head = 1000, body = 35, limb = 15 }
local FULL, HOLD, FAR = 3, 20, 110 -- жертв на одной игле, сколько секунд держит, дальше этого укол не засчитываем
local TEXT, GREY, LINE = Color3.fromHex("#F0F1F4"), Color3.fromHex("#6B6E75"), Color3.fromHex("#C9CBD1")
local now -- { player, character, model, needles = { R, L }, held = { [жертва] = данные } }

local template = game:GetService("AssetService"):CreateMeshPartAsync(HEAD, { CollisionFidelity = Enum.CollisionFidelity.Box })
template.TextureID = FACE
template.Size = template.MeshSize * (TALL / template.MeshSize.Y)
api.onStop(function()
	template:Destroy()
end)

local remotes = game:GetService("ReplicatedStorage"):WaitForChild("Remotes")
local old = remotes:FindFirstChild("VrHand")
if old then
	old:Destroy()
end
local remote = Instance.new("RemoteEvent")
remote.Name = "VrHand"
api.add(remote, remotes)

local function fx()
	return shared.MonsterFx
end
local function say(parent, id, volume)
	if fx() and parent and parent.Parent then
		fx().sound(parent, id, volume)
	end
end

local function make(class, parent, properties)
	local item = Instance.new(class)
	for name, value in properties do
		item[name] = value
	end
	item.Parent = parent
	return item
end
local function refresh()
	if now then
		now.gui.HeadDrop.Visible = next(now.held) ~= nil
	end
end

-- Поле для пальца: тянуть - вести руку, коснуться - укол. Полоска сбоку двигает руку вперёд и назад.
local function panel(player)
	local gui = make("ScreenGui", nil, { Name = "HeadPanel", ResetOnSpawn = false })
	local function pad(name, text, x, width, size)
		local item = make("TextButton", nil, {
			Name = name, Text = text, Font = Enum.Font.GothamBold, TextSize = size, TextColor3 = TEXT, TextTransparency = 0.25, AutoButtonColor = false,
			BackgroundColor3 = GREY, BackgroundTransparency = 0.6, AnchorPoint = Vector2.new(0, 1), Position = UDim2.new(x.X, x.Y, 1, -10), Size = UDim2.fromOffset(width, 112),
		})
		make("UICorner", item, { CornerRadius = UDim.new(0, 16) })
		make("UIStroke", item, { Color = LINE, Transparency = 0.6, Thickness = 2, ApplyStrokeMode = Enum.ApplyStrokeMode.Border })
		item.Parent = gui
	end
	pad("HandL", "ЛЕВАЯ\nтяни · тап = укол", Vector2.new(0, 206), 112, 10)
	pad("DeepL", "↑\n\n↓", Vector2.new(0, 172), 30, 14)
	pad("HandR", "ПРАВАЯ\nтяни · тап = укол", Vector2.new(1, -216), 112, 10)
	pad("DeepR", "↑\n\n↓", Vector2.new(1, -250), 30, 14)
	local drop = make("TextButton", nil, {
		Name = "HeadDrop", Text = "СБРОСИТЬ", Font = Enum.Font.GothamBold, TextSize = 9, TextColor3 = TEXT, Visible = false,
		BackgroundColor3 = GREY, BackgroundTransparency = 0.5, AnchorPoint = Vector2.new(1, 1), Position = UDim2.new(1, -124, 1, -132), Size = UDim2.fromOffset(58, 54),
	})
	drop:SetAttribute("Live", true)
	make("UICorner", drop, { CornerRadius = UDim.new(1, 0) })
	make("UIStroke", drop, { Color = LINE, Transparency = 0.6, Thickness = 2, ApplyStrokeMode = Enum.ApplyStrokeMode.Border })
	drop.Parent = gui
	return api.add(gui, player:WaitForChild("PlayerGui"))
end

-- Снять жертву с иглы; push - с какой скоростью отлетает
local function drop(model, push)
	local held = now and now.held[model]
	if not held then
		return
	end
	now.held[model] = nil
	held.weld:Destroy()
	for part in held.light do
		part.Massless = false
	end
	local root, humanoid = held.root, held.humanoid
	if root:IsDescendantOf(workspace) and humanoid.Parent then
		local owner = Players:GetPlayerFromCharacter(model)
		if not root.Anchored then
			root:SetNetworkOwner(nil) -- пока летит, движение считает сервер
		end
		root.AssemblyLinearVelocity, root.AssemblyAngularVelocity = push or Vector3.zero, Vector3.zero
		task.delay(if push then 1.1 else 0.15, function()
			if humanoid.Parent and root:IsDescendantOf(workspace) and humanoid.Health > 0 then
				humanoid.PlatformStand = false
				humanoid:ChangeState(Enum.HumanoidStateType.GettingUp)
				if not root.Anchored then
					if owner and owner.Parent then
						root:SetNetworkOwner(owner)
					else
						root:SetNetworkOwnershipAuto()
					end
				end
			end
		end)
	end
	refresh()
end
local function own(needle)
	if needle:IsDescendantOf(workspace) and now then
		needle:SetNetworkOwner(now.player)
	end
end
-- Наколоть: жертва держится за иглу там, куда та вошла. place - где тело относительно иглы (прислало устройство)
local function impale(needle, model, humanoid, root, place)
	local held = { needle = needle, root = root, humanoid = humanoid, light = {} }
	for _, part in model:GetDescendants() do
		if part:IsA("BasePart") and not part.Massless then
			part.Massless = true
			held.light[part] = true
		end
	end
	humanoid.Sit, humanoid.PlatformStand = false, true
	held.weld = Instance.new("Weld")
	held.weld.Name = "NeedleGrip"
	held.weld.Part0, held.weld.Part1, held.weld.C0 = needle, root, place
	held.weld.Parent = needle
	own(needle)
	now.held[model] = held
	refresh()
	local session, limit = now, os.clock() + HOLD
	task.spawn(function() -- погиб, вышел из игры или провисел слишком долго
		while now == session and now.held[model] == held do
			if humanoid.Health <= 0 or not root:IsDescendantOf(workspace) or os.clock() > limit then
				drop(model)
			end
			task.wait(0.1)
		end
	end)
end

local function zone(name)
	if name == "Head" then
		return "head"
	end
	return if name:find("Torso") or name == "HumanoidRootPart" then "body" else "limb"
end
local function pierce(side, model, name, place)
	local needle = now.needles[side]
	local humanoid = model:FindFirstChildOfClass("Humanoid")
	local root, part = model:FindFirstChild("HumanoidRootPart"), model:FindFirstChild(name)
	local mine = now.character:FindFirstChild("HumanoidRootPart")
	if not needle or not humanoid or humanoid.Health <= 0 or not root or not part or not part:IsA("BasePart") or not mine or model == now.character then
		return
	end
	if model.Parent ~= workspace or model:FindFirstChildOfClass("ForceField") or (root.Position - mine.Position).Magnitude > FAR then
		return
	end
	local held = now.held[model]
	if held and held.needle == needle or place ~= place or place.Position.Magnitude > LENGTH + 8 then
		return
	end
	local where = zone(name)
	needle:SetAttribute("Last", `{where} {name}`)
	if fx() then
		fx().bleed(part, if where == "limb" then 25 else 60)
		say(part, fx().splat(), 2)
		say(root, fx().growl(), 1.1)
	end
	if where == "head" then
		if fx() then
			fx().headBurst(model, part)
		end
		api.camera(now.player, { Shake = 2.5 })
		humanoid.Health = 0
		return
	end
	api.camera(now.player, { Shake = if where == "body" then 1.2 else 0.6 })
	humanoid:TakeDamage(DAMAGE[where])
	if humanoid.Health > 0 and not held then
		local count = 0
		for _, other in now.held do
			count += if other.needle == needle then 1 else 0
		end
		if count < FULL then
			impale(needle, model, humanoid, root, place)
		end
	end
end
api.connect(remote.OnServerEvent, function(player, kind, side, model, name, place)
	if not now or player ~= now.player or side ~= "R" and side ~= "L" then
		return
	end
	if kind == "swing" then
		say(now.needles[side], "rbxasset://sounds/swordslash.wav", 0.7)
	elseif kind == "hit" and typeof(model) == "Instance" and model:IsA("Model") and type(name) == "string" and typeof(place) == "CFrame" then
		pierce(side, model, name, place)
	end
end)
local function dropAll(push)
	for model, held in table.clone(now.held) do
		drop(model, if push then held.needle.CFrame.UpVector * 90 + Vector3.new(0, 40, 0) else nil)
	end
end
api.onInput(function(player, kind, value)
	if now and player == now.player and kind == "button" and value == "HeadDrop" then
		say(now.needles.R, fx() and fx().growl(), 1.4)
		dropAll(true)
	end
end)

local function finish()
	if now then
		dropAll()
		now.gui:Destroy()
		now.model:Destroy()
		now = nil
	end
end
local function start(player)
	finish()
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	if not root then
		return
	end
	local model = Instance.new("Model")
	model.Name = "VrHead"
	model:SetAttribute("MonsterPart", true) -- monster.luau уберёт вместе с превращением
	local function piece(item, name, at)
		item.Name, item.CFrame, item.Anchored = name, at, false
		item.CanCollide, item.CanTouch, item.CanQuery, item.RootPriority = false, false, false, 127
		item.Parent = model
		return item
	end
	local skull = piece(template:Clone(), "Skull", root.CFrame)
	local light = Instance.new("PointLight") -- в темноте лицо видно
	light.Color, light.Range, light.Brightness = Color3.fromRGB(255, 226, 205), 16, 1.1
	light:SetAttribute("MonsterPart", true)
	local front = Instance.new("Attachment")
	front.Name, front.Position, front.Parent = "Front", Vector3.new(0, 1, -8), skull
	light.Parent = front
	local needles = {}
	for side, x in { R = 7, L = -7 } do
		local needle = Instance.new("Part")
		needle.Size, needle.Color, needle.Material = Vector3.new(0.3, LENGTH, 0.3), Color3.fromRGB(96, 92, 98), Enum.Material.Metal
		local mesh = Instance.new("SpecialMesh")
		mesh.MeshType, mesh.MeshId, mesh.Scale = Enum.MeshType.FileMesh, "rbxassetid://1033714", Vector3.new(0.26, LENGTH / 0.75, 0.26)
		mesh.Parent = needle
		needles[side] = piece(needle, "Needle" .. side, root.CFrame * CFrame.new(x, 0, -8) * CFrame.Angles(-math.pi / 2, 0, 0))
	end
	model.Parent = character
	now = { player = player, character = character, model = model, needles = needles, held = {}, gui = panel(player) }
	for _, item in { skull, needles.R, needles.L } do
		own(item)
	end
	-- Владение могло сброситься (игрок сворачивал игру): возвращаем
	local session = now
	task.spawn(function()
		while now == session and model:IsDescendantOf(workspace) do
			for _, item in { skull, needles.R, needles.L } do
				if item:IsDescendantOf(workspace) and item:GetNetworkOwner() ~= player then
					own(item)
				end
			end
			task.wait(1)
		end
		if now == session then
			finish()
		end
	end)
end

api.eachPlayer(function(player)
	local function check()
		if player:GetAttribute("MonsterKind") == "head" then
			if not now or now.character ~= player.Character then
				start(player)
			end
		elseif now and now.player == player then
			finish()
		end
	end
	api.connect(player:GetAttributeChangedSignal("MonsterKind"), check)
	check()
end)
api.connect(Players.PlayerRemoving, function(player)
	if now and now.player == player then
		finish()
	end
end)
api.onStop(finish)
return "Голова VR готова"
