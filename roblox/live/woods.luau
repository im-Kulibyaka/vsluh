-- Заготовки леса: деревья, кусты, папоротники, камни и брёвна из «Forest Pack», набора самого Roblox.
-- Сервер один раз готовит их в ReplicatedStorage.ForestKit, а каждый телефон при входе сажает весь лес сразу на всю карту
-- (src/client/Woods): место каждого дерева считается по формуле, поэтому у всех лес одинаковый, и он больше не меняется.
-- Большие деревья: к стволу приделаны толстые твёрдые ветви. На деревья залезают (src/client/Climb), а сиденья ставит этот файл.
local api = ...
local PACK = 6432306802
-- вид -> { модели, размеры, посадка в землю }
local KINDS = {
	pine = { { "Redwoodtree-LowLOD-Var01" }, { 1.6, 1.9 }, 3.2 },
	leafy = { { "BeechwoodTreeLarge_Var01" }, { 2.1, 2.5 }, 13.8 },
	low = { { "BroadLeafTree_Var01", "DogwoodTree_Var01", "MapleLeafTreeVar01" }, { 1.2 }, 1.2 },
	young = { { "BeechwoodSapling_Var01", "BeechwoodTree_Var02" }, { 0.8, 1.2 }, 0.4 },
	fern = { { "Fern_Var01", "FernTallVar01", "DyingFern01" }, { 0.75, 1.1 }, 0.25 },
	flower = { { "CloverPatch", "DenseLeafPatch", "DyingFern01" }, { 1, 1.4 }, 0.1 }, -- цветов в лесу нет
	log = { { "FallenTree", "FallenTreeMossyVar01", "TreeStump", "BranchVar01" }, { 0.6, 0.9 }, 0.8 },
	stone = { { "MediumBoulderVar01", "MediumMossBoulder01", "LargeBoulder_Var01" }, { 0.5, 0.9, 1.3 }, 1.5 },
}
-- Модели, у которых ствол начинается выше кончиков корней или сучьев: сажаем глубже, иначе висят (у бука это 12 шагов, см. выше)
local DEEP = { MapleLeafTreeVar01 = 4.6, FallenTree = 3, FallenTreeMossyVar01 = 1.6 }
-- Ветви: ось ствола (в самой модели), высоты, длина и толщина. Ветвь - упавшее дерево из того же набора, толстый конец в стволе.
-- Ствол примерно вдвое толще ветви.
local LIMBS = {
	pine = { axis = Vector2.new(2, -1.2), at = { 13, 24, 36, 49, 63 }, long = 27, wide = 0.4 },
	leafy = { axis = Vector2.new(-0.5, -1), at = { 24, 33, 42, 51, 60 }, long = 21, wide = 0.28 },
}
-- Стороны клеток: в клетке не больше одного предмета; первая - большие деревья, вторая - всё остальное
local STEPS = { 84, 42 }
-- Без тумана: как далеко видно всё целиком и как далеко только стволы с кронами
local REACH = Vector2.new(260, 900)
local TALL = { pine = true, leafy = true, low = true, young = true }
local LEAF = { Color3.fromRGB(150, 162, 140), Color3.fromRGB(205, 210, 195) } -- тёмный лес: деревья и подлесок

local pack
for attempt = 1, 5 do
	local ok, result = pcall(function()
		return game:GetService("InsertService"):LoadAsset(PACK)
	end)
	if ok then
		pack = result:FindFirstChild("Forest Pack")
		break
	elseif attempt == 5 then
		error(`Forest Pack не загрузился: {result}`, 0)
	end
	task.wait(attempt)
end
local kit = Instance.new("Folder")
kit.Name = "ForestKit"
local count = 0
-- Монстры большие и застревали бы между деревьями, поэтому для них лес проходим. Камни и холмы нет.
local Physics = game:GetService("PhysicsService")
for _, group in { "Trees", "Beasts" } do
	if not Physics:IsCollisionGroupRegistered(group) then
		Physics:RegisterCollisionGroup(group)
	end
end
Physics:CollisionGroupSetCollidable("Trees", "Beasts", false)

local wood = pack:FindFirstChild("FallenTree"):FindFirstChildWhichIsA("MeshPart", true)
local function limbs(model, trunk, info)
	for index, high in info.at do
		local limb = wood:Clone()
		limb.Name, limb.Anchored, limb.CanTouch, limb.CanCollide, limb.CanQuery, limb.CastShadow = "Limb", true, false, true, true, false
		local size = wood.Size
		local long = info.long * (1 - (index - 1) * 0.07)
		limb.Size = Vector3.new(long, size.Y * info.wide, size.Z * info.wide)
		limb.CFrame = trunk.CFrame * CFrame.new(info.axis.X, high - trunk.Size.Y / 2, info.axis.Y)
			* CFrame.Angles(0, index * math.rad(137.5), 0) * CFrame.Angles(0, 0, 0.1) * CFrame.new(long / 2 - 1, 0, 0)
		limb.Parent = model
	end
end
local crown -- крона саженца для кустов: ниже набор разбирается на части
for _, part in pack:FindFirstChild("BeechwoodSapling_Var01"):GetDescendants() do
	crown = if part:IsA("MeshPart") and part.Name == "Leaves" then part:Clone() else crown
end
for kind, info in KINDS do
	local folder = Instance.new("Folder")
	folder.Name = kind
	for _, name in info[1] do
		local source = pack:FindFirstChild(name)
		local model = Instance.new("Model")
		model.Name = name
		local base
		for _, part in if source then source:GetDescendants() else {} do
			if part:IsA("MeshPart") and part.Name ~= "Soil" and part.Name ~= "InnerLeaves" then
				local leaf = part:FindFirstChildOfClass("SurfaceAppearance")
				leaf = leaf ~= nil and leaf.AlphaMode == Enum.AlphaMode.Transparency
				part.Anchored, part.CanTouch = true, false
				part.CanCollide = not leaf and (TALL[kind] or kind == "log" or kind == "stone") == true
				part.CanQuery = part.CanCollide
				if kind ~= "stone" then
					part.CollisionGroup = "Trees"
				end
				part.CastShadow = TALL[kind] == true or kind == "stone" or kind == "log"
				local skin = part:FindFirstChildOfClass("SurfaceAppearance")
				if skin and leaf then
					pcall(function()
						skin.Color = LEAF[if TALL[kind] then 1 else 2]
					end)
				end
				if not leaf or not base then
					base = part
				end
				part.Parent = model
			elseif part:IsA("MeshPart") then
				base = base or part
			end
		end
		if base and LIMBS[kind] then
			wood.CollisionGroup = "Trees"
			limbs(model, base, LIMBS[kind])
		end
		if base then
			-- Точка посадки: низ ствола
			local at, size = base.CFrame, base.Size
			local half = (at.RightVector:Abs() * size.X + at.UpVector:Abs() * size.Y + at.LookVector:Abs() * size.Z) / 2
			model.PrimaryPart = nil
			model.WorldPivot = CFrame.new(at.X, at.Y - half.Y, at.Z)
			for index, scale in info[2] do
				local copy = model:Clone()
				copy.Name = `{name} {index}` -- телефоны берут заготовки по порядку имён
				copy:ScaleTo(scale)
				copy:PivotTo(CFrame.identity)
				copy:SetAttribute("Sink", (DEEP[name] or info[3]) * scale)
				copy.Parent = folder
				count += 1
			end
		end
		model:Destroy()
	end
	folder.Parent = kit
end
-- Деревья «Мглистого лога»: готовые модели с настоящими ветками, список и размеры в Land.WOODS. Какая не загрузилась, ту заменяет сосна набора
local Land = require(game:GetService("ReplicatedStorage"):WaitForChild("Land"))
local Insert = game:GetService("InsertService")
local packs = {}
local function fetch(id)
	if packs[id] == nil then
		local ok, result = pcall(Insert.LoadAsset, Insert, id)
		packs[id] = ok and result
		if not ok then
			warn(`[Живое] дерево {id}: {result}`)
		end
	end
	return packs[id] or nil
end
local function grown(info) -- детали дерева: ствол твёрдый, ветви и хвоя нет
	local model = Instance.new("Model")
	local trunk
	if info.mesh then
		local ok, part = pcall(Insert.CreateMeshPartAsync, Insert, "rbxassetid://" .. info.mesh, Enum.CollisionFidelity.Default, Enum.RenderFidelity.Automatic)
		if ok then
			trunk, part.TextureID, part.Material, part.Color, part.Parent = part, "rbxassetid://" .. info.skin, Enum.Material.Wood, Color3.fromRGB(150, 146, 140), model
		end
	else
		local source = fetch(info.pack)
		for _, item in if source then source:GetDescendants() else {} do
			local solid = item:IsA("Model") and item:FindFirstChild("Trunk")
			if item:IsA("Model") and (item.Name == info.name or info.trunk and solid and math.abs(solid.Size.X - info.trunk) < 0.2) then
				for _, part in item:GetDescendants() do
					local skin = part:IsA("MeshPart") and part:FindFirstChildOfClass("SurfaceAppearance")
					if skin then
						local copy = part:Clone()
						for _, child in copy:GetChildren() do
							if not child:IsA("SurfaceAppearance") then
								child:Destroy()
							end
						end
						if skin.AlphaMode ~= Enum.AlphaMode.Transparency then
							trunk = copy
						end
						copy.Parent = model
					end
				end
				break
			end
		end
	end
	if not trunk then
		model:Destroy()
		return nil
	end
	local low = math.huge
	for _, part in model:GetChildren() do
		part.Name = if part == trunk then "Trunk" else "Crown"
		part.Anchored, part.CanTouch, part.CanCollide, part.CanQuery, part.CastShadow, part.CollisionGroup = true, false, part == trunk, part == trunk, part == trunk, "Trees"
		local at = part.CFrame
		low = math.min(low, at.Y - (math.abs(at.RightVector.Y) * part.Size.X + math.abs(at.UpVector.Y) * part.Size.Y + math.abs(at.LookVector.Y) * part.Size.Z) / 2)
	end
	local shift = info.shift or Vector2.zero
	model.WorldPivot = CFrame.new(trunk.Position.X + shift.X, low, trunk.Position.Z + shift.Y)
	return model
end
for kind, list in Land.WOODS or {} do
	local folder = Instance.new("Folder")
	folder.Name = kind
	for index, info in list do
		local model = grown(info)
		local scale = info.scale
		if not model then
			model, scale = kit.pine:GetChildren()[1]:Clone(), 1
			for _, part in model:GetChildren() do
				if part.Name == "Limb" then
					part:Destroy()
				end
			end
		end
		model.Name = `{index}`
		model:ScaleTo(model:GetScale() * scale)
		model:PivotTo(CFrame.identity)
		model:SetAttribute("Sink", info.sink or 1.2)
		model.Parent = folder
		count += 1
	end
	folder.Parent = kit
end
-- Кусты без цветов (в наборе все цветущие): густые из двух крон саженца бука и сухие голые из маленьких мёртвых деревьев.
-- Высота 8-12 шагов: в них прячется Мглец. Без твёрдости и тени, как прежние
do
	local folder = Instance.new("Folder")
	folder.Name = "bush"
	local function add(name, model, scales, sink)
		for _, part in model:GetChildren() do
			part.Anchored, part.CanTouch, part.CanCollide, part.CanQuery, part.CastShadow, part.CollisionGroup = true, false, false, false, false, "Trees"
		end
		for index, scale in scales do
			local copy = model:Clone()
			copy.Name = `{name} {index}`
			copy:ScaleTo(copy:GetScale() * scale)
			copy:PivotTo(CFrame.identity)
			copy:SetAttribute("Sink", sink * scale)
			copy.Parent = folder
			count += 1
		end
		model:Destroy()
	end
	if crown then
		local model = Instance.new("Model")
		for index, at in { CFrame.new(-0.9, 0, 0.5), CFrame.new(1.3, -0.7, -0.8) * CFrame.Angles(0, 1.9, 0) } do
			local part = crown:Clone()
			part.Name, part.Size = "Leaves" .. index, crown.Size * Vector3.new(1.1, 0.8, 1.1) -- ниже и шире, чем у деревца
			part.CFrame = at * CFrame.new(0, part.Size.Y / 2, 0)
			local skin = part:FindFirstChildOfClass("SurfaceAppearance")
			if skin then
				pcall(function()
					skin.Color = LEAF[1]
				end)
			end
			part.Parent = model
		end
		model.WorldPivot = CFrame.identity
		add("Green", model, { 1.3, 1.5, 1.75 }, 0.7)
	end
	for name, info in { Dry = { 3.79, { 0.95, 1.25 }, 1.1 }, Thorn = { 9.46, { 0.65, 0.85 }, 2.2 } } do
		local model = grown({ pack = 15113312104, trunk = info[1] })
		if model then
			add(name, model, info[2], info[3])
		end
	end
	folder.Parent = kit
end
for _, item in packs do
	if item then
		item:Destroy()
	end
end
pack.Parent:Destroy()
kit:SetAttribute("Steps", Vector2.new(STEPS[1], STEPS[2]))
kit:SetAttribute("Reach", REACH)
kit:SetAttribute("Ready", count)
api.add(kit, game:GetService("ReplicatedStorage"))

local function beast(player)
	local function paint()
		local character = player.Character
		if not character then
			return
		end
		local group = if player:GetAttribute("IsMonster") then "Beasts" else "Default"
		for _, part in character:GetDescendants() do
			if part:IsA("BasePart") and (part.CollisionGroup == "Default" or part.CollisionGroup == "Beasts") then
				part.CollisionGroup = group
			end
		end
	end
	local function watch(character)
		api.connect(character.DescendantAdded, function(part)
			if part:IsA("BasePart") and part.CollisionGroup == "Default" and player:GetAttribute("IsMonster") then
				part.CollisionGroup = "Beasts"
			end
		end)
		paint()
	end
	api.connect(player:GetAttributeChangedSignal("IsMonster"), paint)
	api.connect(player.CharacterAdded, watch)
	if player.Character then
		watch(player.Character)
	end
end
api.eachPlayer(beast)

-- Сесть там, где стоишь: невидимое сиденье живёт, пока на нём сидят. Встать - прыжок.
api.onInput(function(player, kind, _, position)
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if kind ~= "sit" or not position or not root or not humanoid or humanoid.Health <= 0 or humanoid.SeatPart or root.Anchored or player:GetAttribute("IsMonster") then
		return
	elseif (position - root.Position).Magnitude > 9 then
		return
	end
	local seat = Instance.new("Seat")
	seat.Name, seat.Anchored, seat.Transparency, seat.Size = "TreeSeat", true, 1, Vector3.new(2, 0.4, 2)
	seat.CanCollide, seat.CanQuery, seat.CanTouch = false, false, false
	local look = root.CFrame.LookVector * Vector3.new(1, 0, 1)
	seat.CFrame = CFrame.lookAlong(position, if look.Magnitude > 0.1 then look.Unit else Vector3.zAxis)
	api.add(seat, workspace)
	seat:Sit(humanoid)
	task.wait(0.5)
	while seat.Parent and seat.Occupant do
		seat:GetPropertyChangedSignal("Occupant"):Wait()
	end
	seat:Destroy()
end)
return `Лес готов, заготовок {count}`
