-- Кнопка с атрибутом Invite (ставит live/invite.luau) открывает окно Roblox «Пригласить друзей».
-- Окно и список друзей показывает сам Roblox; если приглашать игроку нельзя, кнопка скрыта.
local Players = game:GetService("Players")
local SocialService = game:GetService("SocialService")

local player = Players.LocalPlayer
local gui = player:WaitForChild("PlayerGui")

local function allowed(): boolean
	for try = 1, 3 do
		local ok, can = pcall(function()
			return SocialService:CanSendGameInviteAsync(player)
		end)
		if ok then
			return can == true
		end
		task.wait(try * 2)
	end
	return false
end

local function watch(item: Instance)
	if not item:IsA("TextButton") or not item:GetAttribute("Invite") then
		return
	end
	local button = item :: TextButton
	local usual, busy = button.Text, false
	button.Activated:Connect(function()
		if busy then
			return
		end
		busy = true
		local ok, problem = pcall(function()
			SocialService:PromptGameInvite(player)
		end)
		if not ok then
			warn("[Приглашение]", problem)
			button.Text = "Не получилось"
			task.wait(2)
			button.Text = usual
		end
		task.wait(0.5)
		busy = false
	end)
	button.Visible = allowed()
end
gui.DescendantAdded:Connect(function(item)
	task.defer(watch, item) -- атрибут ставится сразу после создания
end)
for _, item in gui:GetDescendants() do
	task.spawn(watch, item)
end
