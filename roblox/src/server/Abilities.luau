-- Способности хранятся атрибутами игрока и накладываются заново после возрождения.
-- Полёт и проход сквозь стены исполняет клиент (src/client/Abilities.client.luau).
local InsertService = game:GetService("InsertService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Config = require(ReplicatedStorage.Shared.Config)

local Abilities = {}
Abilities.List = { "Fly", "Noclip", "God", "Invisible", "Frozen", "Speed", "Jump", "Size", "Effect" }

local function setInvisible(character: Model, hidden: boolean)
	for _, item in character:GetDescendants() do
		if (item:IsA("BasePart") or item:IsA("Decal")) and item.Name ~= "HumanoidRootPart" then
			local original = item:GetAttribute("ShownTransparency")
			if hidden then
				if original == nil then
					item:SetAttribute("ShownTransparency", item.Transparency)
				end
				item.Transparency = 1
			elseif original ~= nil then
				item.Transparency = original
				item:SetAttribute("ShownTransparency", nil)
			end
		end
	end
end

local function setEffect(root: BasePart, name: string?)
	local old = root:FindFirstChild("AbilityEffect")
	if old then
		old:Destroy()
	end
	if name then
		local effect = Instance.new(name)
		effect.Name = "AbilityEffect"
		effect.Parent = root
	end
end

local function setTag(player: Player, character: Model)
	local head = character:FindFirstChild("Head")
	if not head then
		return
	end
	local old = head:FindFirstChild("TagGui")
	if old then
		old:Destroy()
	end
	local text = player:GetAttribute("Tag")
	if not text or player:GetAttribute("Invisible") then
		return
	end
	local gui = Instance.new("BillboardGui")
	gui.Name = "TagGui"
	gui.Size = UDim2.fromOffset(200, 26)
	gui.StudsOffset = Vector3.new(0, 3.2, 0)
	gui.MaxDistance = 80
	local label = Instance.new("TextLabel")
	label.Size = UDim2.fromScale(1, 1)
	label.BackgroundTransparency = 1
	label.Font = Enum.Font.GothamBold
	label.TextSize = 18
	label.TextStrokeTransparency = 0.4
	label.TextColor3 = Color3.fromHex((player:GetAttribute("TagColor") or "#FFFFFF") :: string)
	label.Text = text :: string
	label.Parent = gui
	gui.Parent = head
end

function Abilities.apply(player: Player)
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not character or not humanoid or not root then
		return
	end
	humanoid.WalkSpeed = player:GetAttribute("Speed") or 16
	humanoid.UseJumpPower = true
	humanoid.JumpPower = player:GetAttribute("Jump") or 50

	if player:GetAttribute("God") then
		humanoid.MaxHealth = math.huge
		humanoid.Health = math.huge
	elseif humanoid.MaxHealth == math.huge then
		humanoid.MaxHealth = 100
		humanoid.Health = 100
	end

	local size = player:GetAttribute("Size") or 1
	if math.abs(character:GetScale() - size) > 0.01 then
		character:ScaleTo(size)
	end
	root.Anchored = player:GetAttribute("Frozen") == true
	setInvisible(character, player:GetAttribute("Invisible") == true)
	setEffect(root, player:GetAttribute("Effect") :: string?)
	setTag(player, character)
end

function Abilities.set(player: Player, name: string, value: any)
	player:SetAttribute(name, value)
	Abilities.apply(player)
end

-- on/off из команды; без слова — переключение
function Abilities.toggle(player: Player, name: string, word: string?): boolean
	local value: boolean
	if word == "on" or word == "вкл" then
		value = true
	elseif word == "off" or word == "выкл" then
		value = false
	else
		value = not player:GetAttribute(name)
	end
	Abilities.set(player, name, if value then true else nil)
	return value
end

function Abilities.reset(player: Player)
	for _, name in Abilities.List do
		player:SetAttribute(name, nil)
	end
	Abilities.apply(player)
end

-- Предметы создаются кодом, чтобы не зависеть от чужих моделей.
local function tool(name: string, size: Vector3, color: string): (Tool, Part)
	local item = Instance.new("Tool")
	item.Name = name
	item.CanBeDropped = false
	local handle = Instance.new("Part")
	handle.Name = "Handle"
	handle.Size = size
	handle.Color = Color3.fromHex(color)
	handle.Material = Enum.Material.Neon
	handle.Massless = true
	handle.CanCollide = false
	handle.Parent = item
	return item, handle
end

local function holderOf(item: Tool): (Player?, Humanoid?)
	local character = item.Parent
	if not character then
		return nil, nil
	end
	return Players:GetPlayerFromCharacter(character), character:FindFirstChildOfClass("Humanoid")
end

Abilities.Items = {
	sword = function(): Tool
		local item, handle = tool("Меч", Vector3.new(0.3, 0.8, 4), Config.Colors.cyan)
		item.Grip = CFrame.fromMatrix(Vector3.new(0, 0, -1.5), Vector3.yAxis, Vector3.zAxis, Vector3.xAxis)
		local swingEnds = 0
		local hit: { [Humanoid]: boolean } = {}
		item.Activated:Connect(function()
			if os.clock() < swingEnds then
				return
			end
			swingEnds = os.clock() + 0.5
			table.clear(hit)
			local animation = Instance.new("StringValue") -- стандартная анимация взмаха
			animation.Name = "toolanim"
			animation.Value = "Slash"
			animation.Parent = item
		end)
		handle.Touched:Connect(function(part)
			if os.clock() > swingEnds then
				return
			end
			local holder, own = holderOf(item)
			local model = part:FindFirstAncestorOfClass("Model")
			local target = model and model:FindFirstChildOfClass("Humanoid")
			if holder and own and own.Health > 0 and target and target ~= own and not hit[target] then
				hit[target] = true
				target:SetAttribute("LastHitBy", holder.UserId)
				target:TakeDamage(25)
			end
		end)
		return item
	end,
	speedcoil = function(): Tool
		local item, handle = tool("Катушка скорости", Vector3.new(1, 2, 1), Config.Colors.orange)
		local humanoid: Humanoid?
		local owner: Player?
		item.Equipped:Connect(function()
			owner, humanoid = holderOf(item)
			if humanoid then
				humanoid.WalkSpeed = 40
			end
		end)
		item.Unequipped:Connect(function()
			if humanoid then
				humanoid.WalkSpeed = ((owner and owner:GetAttribute("Speed")) or 16) :: number
			end
		end)
		handle.Shape = Enum.PartType.Cylinder
		return item
	end,
	jumpcoil = function(): Tool
		local item, handle = tool("Катушка прыжка", Vector3.new(1, 2, 1), Config.Colors.green)
		local humanoid: Humanoid?
		local owner: Player?
		item.Equipped:Connect(function()
			owner, humanoid = holderOf(item)
			if humanoid then
				humanoid.JumpPower = 110
			end
		end)
		item.Unequipped:Connect(function()
			if humanoid then
				humanoid.JumpPower = ((owner and owner:GetAttribute("Jump")) or 50) :: number
			end
		end)
		handle.Shape = Enum.PartType.Cylinder
		return item
	end,
} :: { [string]: () -> Tool }

function Abilities.give(player: Player, itemName: string): Tool?
	local backpack = player:FindFirstChildOfClass("Backpack")
	local create = Abilities.Items[itemName]
	if not backpack or not create then
		return nil
	end
	local item = create()
	item.Parent = backpack
	return item
end

-- Gear из каталога. Roblox загружает только предметы, созданные Roblox или создателем игры.
function Abilities.giveGear(targets: { Player }, id: number): (boolean, string?)
	local ok, result = pcall(function()
		return InsertService:LoadAsset(id)
	end)
	if not ok then
		return false, tostring(result)
	end
	local model = result :: Model
	local found = false
	for _, gear in model:GetDescendants() do
		if gear:IsA("Tool") then
			found = true
			for _, target in targets do
				local backpack = target:FindFirstChildOfClass("Backpack")
				local starter = target:FindFirstChildOfClass("StarterGear")
				if backpack then
					gear:Clone().Parent = backpack
				end
				if starter then
					gear:Clone().Parent = starter -- вернётся после возрождения
				end
			end
		end
	end
	model:Destroy()
	return found, if found then nil else "это не предмет, который можно взять в руки"
end

function Abilities.takeItems(player: Player)
	for _, place in { player:FindFirstChildOfClass("Backpack"), player:FindFirstChildOfClass("StarterGear"), player.Character } :: { any } do
		for _, item in place:GetChildren() do
			if item:IsA("Tool") then
				item:Destroy()
			end
		end
	end
end

function Abilities.start(player: Player)
	local function onCharacter(character: Model)
		character:WaitForChild("Humanoid", 10)
		character:WaitForChild("HumanoidRootPart", 10)
		character:WaitForChild("Head", 10)
		-- Одежда и аксессуары приходят чуть позже тела.
		if not player:HasAppearanceLoaded() then
			player.CharacterAppearanceLoaded:Once(function()
				Abilities.apply(player)
			end)
		end
		Abilities.apply(player)
	end
	player.CharacterAdded:Connect(onCharacter)
	if player.Character then
		task.spawn(onCharacter, player.Character)
	end
end

return Abilities
