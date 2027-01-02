-- Меню скримеров: кнопки появляются у всех игроков, и скример видят и слышат тоже все. Картинки и звуки из оригинала
local Players = game:GetService("Players")
local LIST = {
	{ "mr.bean", 93391787729175, 85271883712040, 3 }, { "Ronaldo sui", 17326887131, 18287220285, 3 },
	{ "scary", 7057923071, 6201427049, 4 }, { "one eyes", 17230097309, 133358860191747, 2 },
}
local busy = false
local function scare(info)
	if busy then -- следующий только после предыдущего, иначе картинки и крики наложатся
		return
	end
	busy = true
	local shown = {}
	for _, player in Players:GetPlayers() do
		local gui = player:FindFirstChildOfClass("PlayerGui")
		if gui then
			local screen = Instance.new("ScreenGui")
			screen.Name, screen.ResetOnSpawn, screen.IgnoreGuiInset, screen.DisplayOrder = "HubScare", false, true, 100
			local image = Instance.new("ImageLabel", screen)
			image.Size, image.Image, image.BackgroundColor3, image.BorderSizePixel = UDim2.fromScale(1, 1), "rbxassetid://" .. info[2], Color3.new(), 0
			local sound = Instance.new("Sound", screen)
			sound.SoundId, sound.Volume = "rbxassetid://" .. info[3], 3
			screen.Parent = gui
			sound:Play()
			table.insert(shown, screen)
		end
	end
	wait(info[4])
	for _, screen in shown do
		screen:Destroy()
	end
	wait(1)
	busy = false
end
local function give(player)
	local gui = player:WaitForChild("PlayerGui", 10)
	if not gui then
		return
	end
	local screen = Instance.new("ScreenGui")
	screen.Name, screen.ResetOnSpawn = "HubScareMenu", false
	for index, info in LIST do
		local button = Instance.new("TextButton", screen)
		button.Name, button.Text, button.Font, button.TextSize = "HubScare" .. index, info[1], Enum.Font.GothamBold, 12
		button.TextColor3, button.BackgroundColor3, button.BackgroundTransparency = Color3.fromHex("#F0F1F4"), Color3.fromHex("#5E6169"), 0.35
		button.AnchorPoint, button.Size = Vector2.new(0.5, 0), UDim2.fromOffset(92, 30)
		button.Position = UDim2.new(0.5, (index - 2.5) * 98, 0, 6)
		Instance.new("UICorner", button).CornerRadius = UDim.new(0, 9)
		button:SetAttribute("Live", true) -- нажатие присылает src/client/Bridge
	end
	screen.Parent = gui
end
HUB_CLICK:Connect(function(name)
	scare(LIST[tonumber(name:match("%d"))])
end)
Players.PlayerAdded:Connect(give)
for _, player in Players:GetPlayers() do
	task.spawn(give, player)
end
