--!strict
-- Скример: готовая картинка бросается на весь экран с криком. Команду (номер в списке) и сам список шлёт live/scare.luau.
-- Картинка не мигает: одно появление и плавное исчезновение.
local ContentProvider = game:GetService("ContentProvider")
local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Report = require(script.Parent:WaitForChild("Gait")) :: any
local remotes = ReplicatedStorage:WaitForChild("Remotes")
local gui: ScreenGui? = nil
local shows: { { image: ImageLabel, scream: Sound } } = {}
local busy = false

local function prepare(list: string)
	if gui then
		gui:Destroy()
	end
	local screen = Instance.new("ScreenGui")
	screen.Name, screen.DisplayOrder, screen.IgnoreGuiInset, screen.ResetOnSpawn, screen.Enabled = "ScareShow", 500, true, false, false
	local back = Instance.new("Frame")
	back.Name, back.Size, back.BackgroundColor3, back.BorderSizePixel = "Back", UDim2.fromScale(1, 1), Color3.new(), 0
	back.Parent = screen
	shows = {}
	local wanted: { Instance } = {}
	for index, info in HttpService:JSONDecode(list) do
		local image = Instance.new("ImageLabel")
		image.Image, image.BackgroundTransparency, image.ScaleType = info[1], 1, Enum.ScaleType.Fit
		image.AnchorPoint, image.Position, image.Visible = Vector2.new(0.5, 0.5), UDim2.fromScale(0.5, 0.5), false
		image.Parent = back
		local scream = Instance.new("Sound")
		scream.SoundId, scream.Volume = info[2], 1.6
		scream.Parent = screen
		shows[index] = { image = image, scream = scream }
		table.insert(wanted, image)
		table.insert(wanted, scream)
	end
	gui, screen.Parent = screen, Players.LocalPlayer:WaitForChild("PlayerGui")
	local lost: { [string]: boolean } = {}
	for attempt = 1, 4 do -- картинки приходят не всегда с первого раза
		local good = 0
		table.clear(lost)
		ContentProvider:PreloadAsync(wanted, function(id, status)
			if status == Enum.AssetFetchStatus.Success then
				good += 1
			else
				lost[id:match("%d+") or id] = true
			end
		end)
		local bad = {}
		for id in lost do
			table.insert(bad, id)
		end
		Report.scare = `готово {good}, не загрузилось: {table.concat(bad, " ")}, попытка {attempt}`
		if #bad == 0 or screen ~= gui then
			break
		end
		task.wait(attempt * 8)
	end
	local quiet = {}
	for _, show in shows do
		if show.scream.TimeLength == 0 then
			table.insert(quiet, show.scream.SoundId:match("%d+") or "?")
		end
	end
	Report.scare = `{Report.scare}; без звука: {table.concat(quiet, " ")}`
end

local function play(index: number, silent: boolean?)
	local show, screen = shows[index], gui
	if busy or not show or not screen then
		return
	end
	busy = true
	local image, back = show.image, screen:FindFirstChild("Back") :: Frame
	image.Visible, screen.Enabled = true, true
	if not silent then
		show.scream.TimePosition = 0
		show.scream:Play()
	end
	local began = os.clock()
	while true do
		local now = os.clock() - began
		if now > 2.2 or not screen.Parent then
			break
		end
		local rush = 1 - (1 - math.clamp(now / 0.2, 0, 1)) ^ 3
		local size = 0.25 + 0.95 * rush + 0.12 * math.min(now, 1.7)
		local shake = 0.028 * (1 - math.clamp(now / 1.7, 0, 1))
		image.Size = UDim2.fromScale(size, size)
		image.Position = UDim2.fromScale(0.5 + math.noise(now * 21, 1) * shake, 0.5 + math.noise(now * 21, 9) * shake * 2)
		image.Rotation = math.noise(now * 12, 4) * shake * 260
		local fade = math.clamp((now - 1.7) / 0.5, 0, 1)
		image.ImageTransparency, back.BackgroundTransparency = fade, fade
		show.scream.Volume = 1.6 * (1 - fade)
		RunService.RenderStepped:Wait()
	end
	show.scream:Stop()
	show.scream.Volume = 1.6
	image.Visible, screen.Enabled, busy = false, false, false
end
local function listen(item: Instance)
	if item.Name == "Scare" and item:IsA("RemoteEvent") then
		item.OnClientEvent:Connect(play)
		task.spawn(function()
			while item.Parent and not item:GetAttribute("List") do
				task.wait(0.2)
			end
			local list = item:GetAttribute("List")
			if type(list) == "string" then
				prepare(list)
			end
		end)
	end
end
remotes.ChildAdded:Connect(listen)
for _, item in remotes:GetChildren() do
	listen(item)
end
