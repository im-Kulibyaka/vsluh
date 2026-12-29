-- Контроль чата: мут, закрытие чата и медленный режим.
local Players = game:GetService("Players")
local TextChatService = game:GetService("TextChatService")

local Data = require(script.Parent.Data)
local Perms = require(script.Parent.Perms)

local Chat = {}
local locked = false
local slowSeconds = 0
local lastSent: { [number]: { id: string, at: number, allowed: boolean } } = {}

local function refreshSource(source: TextSource)
	local player = Players:GetPlayerByUserId(source.UserId)
	if player then
		local staff = Perms.rank(player) >= 2
		source.CanSend = not Data.get(player).muted and (not locked or staff)
	end
end

function Chat.refresh()
	for _, item in TextChatService:GetDescendants() do
		if item:IsA("TextSource") then
			refreshSource(item)
		end
	end
end

function Chat.setLocked(value: boolean)
	locked = value
	Chat.refresh()
end

function Chat.setSlow(seconds: number)
	slowSeconds = seconds
end

function Chat.setMuted(player: Player, value: boolean)
	Data.get(player).muted = if value then true else nil
	Chat.refresh()
	task.spawn(Data.save, player)
end

-- Roblox спрашивает отдельно для каждого получателя, поэтому решение запоминаем по MessageId.
local function shouldDeliver(message: TextChatMessage, _target: TextSource): boolean
	local source = message.TextSource
	if not source or slowSeconds <= 0 then
		return true
	end
	local previous = lastSent[source.UserId]
	if previous and previous.id == message.MessageId then
		return previous.allowed
	end
	local player = Players:GetPlayerByUserId(source.UserId)
	if player and Perms.rank(player) >= 2 then
		return true
	end
	local now = os.clock()
	local allowed = not previous or now - previous.at >= slowSeconds
	lastSent[source.UserId] = {
		id = message.MessageId,
		at = if allowed or not previous then now else previous.at,
		allowed = allowed,
	}
	return allowed
end

local function watch(item: Instance)
	if item:IsA("TextSource") then
		refreshSource(item)
	elseif item:IsA("TextChannel") and item.Name ~= "RBXSystem" then
		item.ShouldDeliverCallback = shouldDeliver
	end
end

function Chat.start()
	TextChatService.DescendantAdded:Connect(watch)
	for _, item in TextChatService:GetDescendants() do
		watch(item)
	end
	Players.PlayerRemoving:Connect(function(player)
		lastSent[player.UserId] = nil
	end)
end

return Chat
