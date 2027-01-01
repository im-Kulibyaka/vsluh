-- Поля ввода живых меню: TextBox с атрибутом Form отдаёт текст в одноимённый RemoteEvent по Enter
-- или по кнопке рядом (атрибут Submit = имя поля). Атрибут Clear очищает поле после отправки.
-- Ниже - реплики, которые владелец озвучивает за персонажа (live/voice.luau): строка в чате и облачко, всегда с меткой 🎭.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TextChatService = game:GetService("TextChatService")

local Gait = require(script.Parent:WaitForChild("Gait")) :: any -- показания для Report
local remotes = ReplicatedStorage:WaitForChild("Remotes")
local gui = Players.LocalPlayer:WaitForChild("PlayerGui")
local last: { [TextBox]: number } = {}

local function submit(box: TextBox)
	local remote = remotes:FindFirstChild(box:GetAttribute("Form") :: string) :: RemoteEvent?
	if not remote or os.clock() - (last[box] or 0) < 0.4 then -- Enter и кнопка могут сработать вместе
		return
	end
	last[box] = os.clock()
	local with = box:GetAttribute("With") -- второе поле уходит вместе с первым
	local other = if with and box.Parent then box.Parent:FindFirstChild(with :: string) else nil
	remote:FireServer(box.Text, if other then (other :: TextBox).Text else nil)
	if box:GetAttribute("Clear") then
		box.Text = ""
	end
end
local function watch(item: Instance)
	if item:IsA("TextBox") and item:GetAttribute("Form") then
		item.FocusLost:Connect(function(enter)
			if enter and not item:GetAttribute("Quiet") then
				submit(item)
			end
		end)
		item:GetAttributeChangedSignal("Send"):Connect(function() -- проверка с сервера
			submit(item)
		end)
		item.Destroying:Once(function()
			last[item] = nil
		end)
	elseif item:IsA("GuiButton") and item:GetAttribute("Fill_Words") then -- готовый текст: заполняет поля карточки
		item.Activated:Connect(function()
			local card = item:FindFirstAncestor("Card")
			for name, value in item:GetAttributes() do
				local box = card and card:FindFirstChild(name:match("^Fill_(.+)") or "")
				if box and box:IsA("TextBox") then
					box.Text = tostring(value)
				end
			end
		end)
	elseif item:IsA("GuiButton") and item:GetAttribute("Submit") then
		item.Activated:Connect(function()
			local box = item.Parent and item.Parent:FindFirstChild(item:GetAttribute("Submit") :: string)
			if box then
				submit(box :: TextBox)
			end
		end)
	end
end
gui.DescendantAdded:Connect(function(item)
	task.defer(watch, item)
end)
for _, item in gui:GetDescendants() do
	watch(item)
end

local function escape(text: string): string
	return (text:gsub("[&<>\"']", { ["&"] = "&amp;", ["<"] = "&lt;", [">"] = "&gt;", ['"'] = "&quot;", ["'"] = "&apos;" }))
end
local function listen(remote: Instance)
	if remote.Name ~= "Talk" then
		return
	end
	(remote :: RemoteEvent).OnClientEvent:Connect(function(id: number, text: string)
		local speaker = Players:GetPlayerByUserId(id)
		if not speaker then
			return
		end
		local channels = TextChatService:FindFirstChild("TextChannels")
		local general = channels and channels:FindFirstChild("RBXGeneral")
		if general then
			local shown = (general :: TextChannel):DisplaySystemMessage(`<font color="#E8E9ED"><b>{escape(speaker.DisplayName)}</b> <font color="#A9ACB4">(роль)</font><b>:</b> {escape(text)}</font>`)
			Gait.said = `{shown.Status.Name}: {shown.Text}`
		end
		local head = speaker.Character and speaker.Character:FindFirstChild("Head")
		if head then
			TextChatService:DisplayBubble(head :: BasePart, `{text} (роль)`)
		end
	end)
end
remotes.ChildAdded:Connect(listen)
for _, item in remotes:GetChildren() do
	listen(item)
end
