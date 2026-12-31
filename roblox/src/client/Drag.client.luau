-- Перетаскивание карточек с атрибутом Drag: тянуть за заголовок или край. Значение атрибута - имя соседней кнопки,
-- которая стоит на том же месте (свёрнутое меню). За экран карточка не уходит.
local Players = game:GetService("Players")
local UserInputService = game:GetService("UserInputService")

local gui = Players.LocalPlayer:WaitForChild("PlayerGui")

local function watch(item: Instance)
	if not item:IsA("GuiObject") or not item:GetAttribute("Drag") then
		return
	end
	local card = item :: GuiObject
	local layer = card.Parent :: ScreenGui
	local function put(x: number, y: number)
		local free = layer.AbsoluteSize - card.AbsoluteSize
		local place = UDim2.fromOffset(math.clamp(x, 0, math.max(free.X, 0)), math.clamp(y, 0, math.max(free.Y, 0)))
		if place == card.Position then
			return
		end
		card.Position = place
		local twin = layer:FindFirstChild(card:GetAttribute("Drag") :: string)
		if twin then
			(twin :: GuiObject).Position = place
		end
	end
	local finger: InputObject? = nil
	local from, start = Vector2.zero, Vector2.zero
	card.InputBegan:Connect(function(input)
		if finger or input.UserInputType ~= Enum.UserInputType.Touch and input.UserInputType ~= Enum.UserInputType.MouseButton1 then
			return
		end
		-- Строки и ползунки нажимаются как обычно: карточку двигает только палец на заголовке или на полях
		for _, other in card:GetDescendants() do
			if other:IsA("GuiButton") and other.Visible then
				local near = Vector2.new(input.Position.X, input.Position.Y) - other.AbsolutePosition
				if near.X >= 0 and near.Y >= 0 and near.X <= other.AbsoluteSize.X and near.Y <= other.AbsoluteSize.Y then
					return
				end
			end
		end
		finger, from = input, Vector2.new(input.Position.X, input.Position.Y)
		start = Vector2.new(card.Position.X.Offset, card.Position.Y.Offset)
	end)
	local moved = UserInputService.InputChanged:Connect(function(input)
		local held = finger
		if held and (input == held or held.UserInputType == Enum.UserInputType.MouseButton1 and input.UserInputType == Enum.UserInputType.MouseMovement) then
			put(start.X + input.Position.X - from.X, start.Y + input.Position.Y - from.Y)
		end
	end)
	local ended = UserInputService.InputEnded:Connect(function(input)
		if input == finger then
			finger = nil
		end
	end)
	-- Меню стало выше (появилась строка ESP) или сменился размер экрана: снова помещаем целиком
	card:GetPropertyChangedSignal("AbsoluteSize"):Connect(function()
		put(card.Position.X.Offset, card.Position.Y.Offset)
	end)
	-- Проверка с сервера: MoveTo = Vector2
	card:GetAttributeChangedSignal("MoveTo"):Connect(function()
		local to = card:GetAttribute("MoveTo")
		if typeof(to) == "Vector2" then
			put(to.X, to.Y)
		end
	end)
	card.Destroying:Once(function()
		moved:Disconnect()
		ended:Disconnect()
	end)
end
gui.DescendantAdded:Connect(function(item)
	task.defer(watch, item) -- атрибут ставится сразу после создания
end)
for _, item in gui:GetDescendants() do
	watch(item)
end
