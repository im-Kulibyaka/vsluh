--!strict
-- Готовые шейдеры из Creator Store на экране. Наборы без скриптов лежат в ReplicatedStorage.ShaderPacks (live/shaders.luau), какие включены
-- у игрока - в его атрибуте Shaders ("vhs,crt"). Здесь они ставятся на место: эффекты в Lighting, картинки на экран под всеми кнопками.
-- Плёнка и помехи в наборах двигались своими скриптами, их заменяет короткий счёт внизу.
local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Gait = require(script.Parent:WaitForChild("Gait")) :: any
local player = Players.LocalPlayer
local home = player:WaitForChild("PlayerGui")

type Pack = { items: { Instance }, noise: { { item: GuiObject, at: UDim2, span: number } }, grains: { { GuiObject } } }
local NOISE: { [string]: number } = { static = 0.5, rgbstatic = 0.5, whitestat = 0.5, jitter = 0.5 } -- картинка вдвое больше экрана и скачет в этих пределах
local worn: { [string]: Pack } = {}
local random = Random.new()

local function put(source: Instance): Pack
	local pack: Pack = { items = {}, noise = {}, grains = {} }
	for _, origin in source:GetChildren() do
		local item = origin:Clone()
		table.insert(pack.items, item)
		if item:IsA("ScreenGui") then
			item.Name, item.DisplayOrder, item.ResetOnSpawn, item.Enabled = "Shader" .. source.Name, -100, false, true
			item.ScreenInsets = Enum.ScreenInsets.None -- весь экран телефона, вместе с вырезом камеры
			for _, part in item:GetDescendants() do
				if part:IsA("GuiObject") then
					part.Active, part.Interactable = false, false -- касания проходят насквозь
					if NOISE[part.Name] then
						table.insert(pack.noise, { item = part, at = part.Position, span = NOISE[part.Name] })
					end
				elseif part:IsA("Folder") then -- кадры зерна: виден один
					local frames: { GuiObject } = {}
					for _, frame in part:GetChildren() do
						if frame:IsA("GuiObject") then
							frame.Visible = false
							table.insert(frames, frame)
						end
					end
					if #frames > 0 then
						table.insert(pack.grains, frames)
					end
				end
			end
			item.Parent = home
		else
			item.Name = "Shader" .. item.Name
			item.Parent = Lighting
		end
	end
	return pack
end
local function drop(name: string)
	for _, item in worn[name].items do
		item:Destroy()
	end
	worn[name] = nil
end
-- Размытие вблизи закрыло бы всё вокруг игрока, а вдали в комнатах - сами комнаты: глубина резкости только под открытым небом и только вдали
local function suit()
	local open = Gait.sky ~= nil and Gait.sky ~= "закрыто"
	for _, pack in worn do
		for _, item in pack.items do
			if item:IsA("DepthOfFieldEffect") then
				item.NearIntensity, item.Enabled = 0, open
			elseif item:IsA("SunRaysEffect") then
				item.Enabled = open
			end
		end
	end
end
local function refresh()
	local want: { [string]: boolean } = {}
	local packs = ReplicatedStorage:FindFirstChild("ShaderPacks")
	for name in tostring(player:GetAttribute("Shaders") or ""):gmatch("%w+") do
		local source = packs and packs:FindFirstChild(name)
		if source and #source:GetChildren() >= (source:GetAttribute("Count") :: any or 1) then
			want[name] = true
			if not worn[name] then
				worn[name] = put(source)
			end
		end
	end
	for name in worn do
		if not want[name] then
			drop(name)
		end
	end
	suit()
	local list = {}
	for name, pack in worn do
		table.insert(list, `{name} {#pack.items}/{#pack.noise}/{#pack.grains}`)
	end
	Gait.shaders = table.concat(list, ", ")
end
player:GetAttributeChangedSignal("Shaders"):Connect(refresh)

local since, count = 0, 0
RunService.RenderStepped:Connect(function(delta: number)
	since += delta
	if since < 1 / 18 or next(worn) == nil then
		return
	end
	since = 0
	count += 1
	for _, pack in worn do
		for _, noise in pack.noise do
			if noise.item.Name == "jitter" then -- рваный край: едет только вверх-вниз
				noise.item.Position = UDim2.new(noise.at.X, UDim.new(-random:NextNumber(0, noise.span), 0))
			elseif noise.item.Name == "whitestat" then -- полосы плёнки медленно ползут вниз
				noise.item.Position = UDim2.fromScale(-0.5 + math.sin(count / 9) * 0.02, (count % 180) / 180 * 1.9 - 1)
			elseif noise.item.Name == "rgbstatic" then -- цветная кайма дрожит у верхнего края
				noise.item.Position = UDim2.fromScale(-random:NextNumber(0, noise.span), 0)
			else
				noise.item.Position = UDim2.fromScale(-random:NextNumber(0, noise.span * 2), -random:NextNumber(0, noise.span * 2))
			end
		end
		for _, frames in pack.grains do
			for index, frame in frames do
				frame.Visible = index == count % #frames + 1
			end
		end
	end
end)
while true do -- наборы приходят не сразу, а небо меняется
	refresh()
	task.wait(1)
end
