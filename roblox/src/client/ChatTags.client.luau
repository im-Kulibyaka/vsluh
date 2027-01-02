-- Тег перед именем в чате, если живое изменение поставило игроку атрибуты Tag и TagColor ("#FF5D5D").
local Players = game:GetService("Players")
local TextChatService = game:GetService("TextChatService")

local function escape(text: string): string
	return (text:gsub("[&<>\"']", { ["&"] = "&amp;", ["<"] = "&lt;", [">"] = "&gt;", ['"'] = "&quot;", ["'"] = "&apos;" }))
end

TextChatService.OnIncomingMessage = function(message: TextChatMessage)
	local source = message.TextSource
	local player = source and Players:GetPlayerByUserId(source.UserId)
	local tag = player and player:GetAttribute("Tag")
	if not player or not tag then
		return nil
	end
	local properties = Instance.new("TextChatMessageProperties")
	properties.PrefixText = `<font color="{player:GetAttribute("TagColor") or "#FFFFFF"}"><b>[{escape(tag)}]</b></font> {message.PrefixText}`
	return properties
end
