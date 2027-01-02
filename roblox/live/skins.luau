-- У всех, кроме владельца, самый первый скин Roblox: кубическое тело без одежды, круглая голова с улыбкой, жёлтые голова и руки,
-- синий торс, салатовые ноги.
-- Монстров не трогает: пока игрок монстр, тело своё, стандартное вернётся, когда он снова станет человеком.
local api = ...
local YELLOW, BLUE, LIME = Color3.fromRGB(245, 205, 48), Color3.fromRGB(13, 105, 172), Color3.fromRGB(164, 189, 71)
local look = Instance.new("HumanoidDescription")
look.HeadColor, look.LeftArmColor, look.RightArmColor = YELLOW, YELLOW, YELLOW
look.BodyTypeScale, look.ProportionScale = 0, 0 -- кубическое, как изначальный персонаж: сейчас Roblox сам чуть вытягивает
look.TorsoColor, look.LeftLegColor, look.RightLegColor = BLUE, LIME, LIME

-- Голову с улыбкой Roblox в новых телах заменил на другую: прячем её и ставим прежнюю. Лежит внутри Head, поэтому
-- от первого лица src/client/FirstBody убирает её вместе с головой
local function classic(character)
	local head = character:FindFirstChild("Head")
	if not head then
		return
	end
	local old = head:FindFirstChild("ClassicHead")
	if old then
		old:Destroy()
	end
	local part = Instance.new("Part")
	part.Name, part.Size, part.Color = "ClassicHead", Vector3.new(2, 1, 1), YELLOW
	part.CanCollide, part.CanTouch, part.CanQuery, part.Massless = false, false, false, true
	part.TopSurface, part.BottomSurface = Enum.SurfaceType.Smooth, Enum.SurfaceType.Smooth
	local mesh = Instance.new("SpecialMesh")
	mesh.MeshType, mesh.Scale, mesh.Parent = Enum.MeshType.Head, Vector3.one * 1.25, part
	local face = Instance.new("Decal")
	face.Name, face.Texture, face.Face, face.Parent = "face", "rbxasset://textures/face.png", Enum.NormalId.Front, part
	part.CFrame = head.CFrame
	local weld = Instance.new("Weld")
	weld.Part0, weld.Part1, weld.Parent = head, part, part
	part.Parent = head
	head.Transparency = 1
end

local function wear(player)
	local character = player.Character
	local humanoid = character and character:WaitForChild("Humanoid", 10)
	if not humanoid or player.UserId == game.CreatorId then
		return
	end
	local till = os.clock() + 15
	while not player:HasAppearanceLoaded() and os.clock() < till do -- иначе своя внешность ляжет поверх
		task.wait(0.1)
	end
	for attempt = 1, 4 do
		if player.Character ~= character or not character.Parent or player:GetAttribute("IsMonster") then
			return
		end
		local ok, problem = pcall(humanoid.ApplyDescriptionAsync, humanoid, look)
		if ok then
			classic(character)
			character:SetAttribute("UsualSkin", true)
			return
		elseif attempt == 4 then
			warn(`Скин {player.Name}: {problem}`)
		end
		task.wait(attempt)
	end
end
api.eachPlayer(function(player)
	api.connect(player.CharacterAdded, function()
		wear(player)
	end)
	api.connect(player:GetAttributeChangedSignal("IsMonster"), function()
		local head = player.Character and player.Character:FindFirstChild("Head")
		local smile = head and head:FindFirstChild("ClassicHead")
		if player:GetAttribute("IsMonster") and smile then -- у монстра своя голова
			smile:Destroy()
			if player:GetAttribute("MonsterKind") == "wendigo" then -- остальные прячут тело сами
				head.Transparency = 0
			end
		elseif not player:GetAttribute("IsMonster") then
			task.wait(1) -- monster.luau сначала возвращает прежний вид
			wear(player)
		end
	end)
	api.spawn(function()
		wear(player)
	end)
end)
return "Стандартный скин у всех, кроме владельца"
