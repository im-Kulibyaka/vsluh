-- Ползунки, которые сервер положил в PlayerGui: кнопка с атрибутом Slider = "Имя" и Value = 0..100,
-- (Max - сколько процентов писать в самом конце, обычно 100), внутри Bar { Fill, Knob } и надпись Amount. Пока палец ведёт, на сервер уходит "button", "Имя=57".
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")

local remote = ReplicatedStorage:WaitForChild("Remotes"):WaitForChild("Input") :: RemoteEvent
local gui = Players.LocalPlayer:WaitForChild("PlayerGui")

local function watch(item: Instance)
	if not item:IsA("GuiButton") or not item:GetAttribute("Slider") then
		return
	end
	local bar: any = item:WaitForChild("Bar", 10)
	local label: any = item:WaitForChild("Amount", 10)
	local fill = bar and bar:WaitForChild("Fill", 10)
	local knob = bar and bar:WaitForChild("Knob", 10)
	if not (fill and knob and label) then
		return
	end
	local finger: InputObject? = nil
	local shown, sent, sentAt = 0, -1, 0
	local function draw(value: number)
		shown = value
		fill.Size = UDim2.fromScale(value / 100, 1)
		knob.Position = UDim2.fromScale(value / 100, 0.5)
		local low, top = item:GetAttribute("Low"), item:GetAttribute("Top")
		if item:GetAttribute("Clock") then -- время суток
			local minutes = math.round(value / 100 * 1440) % 1440
			label.Text = string.format("%02d:%02d", minutes // 60, minutes % 60)
			return
		end
		-- Обычно проценты; с Low и Top - само число, каждый шаг во столько же раз больше
		label.Text = if type(low) == "number" and type(top) == "number" then tostring(math.round(low * (top / low) ^ (value / 100))) else `{math.round(value * ((item:GetAttribute("Max") :: any or 100) / 100))}%`
	end
	local function send()
		if shown ~= sent then
			sent, sentAt = shown, os.clock()
			remote:FireServer("button", `{item:GetAttribute("Slider")}={math.round(shown * 1000) / 1000}`)
		end
	end
	local function follow(input: InputObject)
		local share = (input.Position.X - bar.AbsolutePosition.X) / math.max(bar.AbsoluteSize.X, 1)
		local steps = item:GetAttribute("Steps") :: any or 100 -- сколько делений на всю длину
		draw(math.round(math.clamp(share, 0, 1) * steps) / steps * 100)
		if os.clock() - sentAt > 0.12 then
			send()
		end
	end
	local moved = UserInputService.InputChanged:Connect(function(input)
		if finger and (input == finger or (finger.UserInputType == Enum.UserInputType.MouseButton1 and input.UserInputType == Enum.UserInputType.MouseMovement)) then
			follow(input)
		end
	end)
	local ended = UserInputService.InputEnded:Connect(function(input)
		if input == finger then
			finger = nil
			send()
		end
	end)
	item.InputBegan:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.Touch or input.UserInputType == Enum.UserInputType.MouseButton1 then
			finger = input
			follow(input)
		end
	end)
	item:GetAttributeChangedSignal("Value"):Connect(function()
		if not finger then -- пока ведёт палец, эхо сервера не мешает
			draw(item:GetAttribute("Value") :: number)
		end
	end)
	item.Destroying:Once(function()
		moved:Disconnect()
		ended:Disconnect()
	end)
	draw((item:GetAttribute("Value") or 0) :: number)
end
gui.DescendantAdded:Connect(function(item)
	task.spawn(watch, item)
end)
for _, item in gui:GetDescendants() do
	task.spawn(watch, item)
end
