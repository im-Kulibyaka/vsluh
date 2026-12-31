-- Заготовки леса: деревья, кусты, папоротники, камни и брёвна из «Forest Pack», набора самого Roblox.
-- Сервер один раз готовит их в ReplicatedStorage.WoodsKit, а расставляет каждый телефон вокруг своего игрока
-- (src/client/Woods): место каждого дерева считается по формуле, поэтому у всех лес одинаковый.
local api = ...
local PACK = 6432306802
-- вид -> { модели, размеры, посадка в землю }
local KINDS = {
	pine = { { "RedwoodTree-Var01", "Redwoodtree-LowLOD-Var01" }, { 0.55, 0.8, 1.05 }, 2 },
	leafy = { { "BeechwoodTree_Var01", "BroadLeafTree_Var01", "DogwoodTree_Var01", "MapleLeafTreeVar01" }, { 0.85, 1.15 }, 1.2 },
	young = { { "BeechwoodSapling_Var01", "BeechwoodTree_Var02" }, { 0.8, 1.2 }, 0.4 },
	bush = { { "MountainLaurelBush_Var01", "RhododendronVar01", "RhododendronVar02" }, { 1, 1.6 }, 0.3 },
	fern = { { "Fern_Var01", "FernTallVar01", "DyingFern01" }, { 0.45, 0.75 }, 0.2 },
	flower = { { "WildFlower01", "Wildflower02", "WildFlower03", "WildFlower04", "CloverPatch" }, { 1, 1.4 }, 0.1 },
	log = { { "FallenTree", "FallenTreeMossyVar01", "TreeStump", "BranchVar01" }, { 0.6, 0.9 }, 0.8 },
	stone = { { "MediumBoulderVar01", "MediumMossBoulder01", "LargeBoulder_Var01" }, { 0.5, 0.9, 1.3 }, 1.5 },
}
-- Густота: сторона клетки, дальность полной густоты, дальность и доля оставшихся вдали (из 100); 1 - деревья, 2 - подлесок
local LAYERS = {
	{ step = 13.5, near = 205, far = 600, sparse = 7 },
	{ step = 5, near = 52, far = 82, sparse = 40 },
}
local TALL = { pine = true, leafy = true, young = true }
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
kit.Name = "WoodsKit"
local count = 0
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
		if base then
			-- Точка посадки: низ ствола
			local at, size = base.CFrame, base.Size
			local half = (at.RightVector:Abs() * size.X + at.UpVector:Abs() * size.Y + at.LookVector:Abs() * size.Z) / 2
			model.PrimaryPart = nil
			model.WorldPivot = CFrame.new(at.X, at.Y - half.Y, at.Z)
			for _, scale in info[2] do
				local copy = model:Clone()
				copy:ScaleTo(scale)
				copy:PivotTo(CFrame.identity)
				copy:SetAttribute("Sink", info[3] * scale)
				copy.Parent = folder
				count += 1
			end
		end
		model:Destroy()
	end
	folder.Parent = kit
end
pack.Parent:Destroy()
kit:SetAttribute("Layers", game:GetService("HttpService"):JSONEncode(LAYERS))
kit:SetAttribute("Ready", count)
api.add(kit, game:GetService("ReplicatedStorage"))
return `Лес готов, заготовок {count}`
