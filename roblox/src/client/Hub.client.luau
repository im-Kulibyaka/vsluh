-- Управление скриптами из сборника (live/hub.luau): прицел, клавиши и удар. Скрипты идут на сервере, отсюда уходят только нажатия.
-- Кнопки появляются, пока на игроке есть атрибут HubKeys: [["z","Magic Missiles"], ["x",""]].
local ContextActionService = game:GetService("ContextActionService")
local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local player = Players.LocalPlayer
local remote = ReplicatedStorage:WaitForChild("Remotes"):WaitForChild("Hub") :: RemoteEvent
local TEXT, GREY = Color3.fromHex("#F0F1F4"), Color3.fromHex("#6B6E75")
local MOVES = { w = true, a = true, s = true, d = true }

local gui: ScreenGui? = nil
local held: { [string]: boolean } = {}
local lookAt: Vector2? = nil -- куда ткнули пальцем; иначе середина экрана

local function press(key: string, down: boolean)
	if (held[key] == true) ~= down then
		held[key] = down or nil :: any
		remote:FireServer(if down then "down" else "up", key)
	end
end

local function sendAim(at: Vector2?)
	local camera = workspace.CurrentCamera
	if not camera then
		return
	end
	local spot = at or camera.ViewportSize / 2
	local ray = camera:ViewportPointToRay(spot.X, spot.Y)
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = { player.Character :: any }
	local hit = workspace:Raycast(ray.Origin, ray.Direction * 1000, params)
	remote:FireServer("aim", ray.Origin, if hit then hit.Position else ray.Origin + ray.Direction * 1000, if hit then hit.Instance else nil)
end

local function round(parent: Instance, name: string, text: string, size: number, position: UDim2?): TextButton
	local item = Instance.new("TextButton")
	item.Name, item.Text, item.Size = name, text, UDim2.fromOffset(size, size)
	item.Font, item.TextColor3, item.BackgroundColor3, item.BackgroundTransparency = Enum.Font.GothamBold, TEXT, GREY, 0.5
	item.AnchorPoint, item.AutoButtonColor = Vector2.new(1, 1), true
	if position then
		item.Position = position
	end
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(1, 0)
	corner.Parent = item
	local stroke = Instance.new("UIStroke")
	stroke.ApplyStrokeMode, stroke.Color, stroke.Transparency, stroke.Thickness = Enum.ApplyStrokeMode.Border, Color3.fromHex("#C9CBD1"), 0.6, 1.5
	stroke.Parent = item
	item.Parent = parent
	return item
end

local function hold(item: TextButton, key: string)
	local finger: InputObject? = nil
	item.InputBegan:Connect(function(input)
		if not finger and (input.UserInputType == Enum.UserInputType.Touch or input.UserInputType == Enum.UserInputType.MouseButton1) then
			finger = input
			sendAim(lookAt)
			press(key, true)
		end
	end)
	local ended = UserInputService.InputEnded:Connect(function(input)
		if input == finger then
			finger = nil
			press(key, false)
		end
	end)
	item.Destroying:Connect(function()
		ended:Disconnect()
		press(key, false)
	end)
end

local function clear()
	if gui then
		gui:Destroy()
		gui = nil
	end
	for key in table.clone(held) do
		press(key, false)
	end
	ContextActionService:UnbindAction("HubSpace")
	lookAt = nil
end

local function build()
	clear()
	local data = player:GetAttribute("HubKeys")
	if type(data) ~= "string" then
		return
	end
	local keys = HttpService:JSONDecode(data)
	local screen = Instance.new("ScreenGui")
	screen.Name, screen.ResetOnSpawn, screen.DisplayOrder = "HubKeys", false, 4
	-- Точка прицела
	local dot = Instance.new("Frame")
	dot.Name, dot.AnchorPoint, dot.Position, dot.Size = "Aim", Vector2.new(0.5, 0.5), UDim2.fromScale(0.5, 0.5), UDim2.fromOffset(6, 6)
	dot.BackgroundColor3, dot.BackgroundTransparency, dot.BorderSizePixel = TEXT, 0.3, 0
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(1, 0)
	corner.Parent = dot
	dot.Parent = screen
	local strike = round(screen, "Fire", "УДАР", 72, UDim2.new(1, -108, 1, -14))
	strike.TextSize = 15
	hold(strike, "fire")
	-- Клавиши: справа над прыжком, лишние листаются. Ходьбу w, a, s, d и прыжок даёт обычное управление
	local area = Instance.new("ScrollingFrame")
	area.Name, area.AnchorPoint, area.Position, area.Size = "Keys", Vector2.new(1, 1), UDim2.new(1, -8, 1, -98), UDim2.fromOffset(212, 176)
	area.BackgroundTransparency, area.BorderSizePixel, area.ScrollBarThickness = 1, 0, 3
	area.AutomaticCanvasSize, area.CanvasSize, area.ScrollingDirection = Enum.AutomaticSize.Y, UDim2.new(), Enum.ScrollingDirection.Y
	local grid = Instance.new("UIGridLayout")
	grid.CellSize, grid.CellPadding = UDim2.fromOffset(48, 40), UDim2.fromOffset(4, 4)
	grid.HorizontalAlignment, grid.VerticalAlignment, grid.SortOrder = Enum.HorizontalAlignment.Right, Enum.VerticalAlignment.Bottom, Enum.SortOrder.LayoutOrder
	grid.Parent = area
	for order, entry in keys do
		local key, label = entry[1], entry[2]
		if not MOVES[key] then
			local name = if key == "0" then "SHIFT" else key:upper()
			local item = round(area, "Key" .. key, if label ~= "" then `{name}\n<font size="8">{label}</font>` else name, 40)
			item.RichText, item.TextSize, item.TextWrapped, item.LayoutOrder = true, if #name > 1 then 11 else 15, true, order
			;(item:FindFirstChildOfClass("UICorner") :: UICorner).CornerRadius = UDim.new(0, 10)
			hold(item, key)
		end
	end
	area.Parent = screen
	screen.Parent = player:WaitForChild("PlayerGui")
	gui = screen
	ContextActionService:BindAction("HubSpace", function(_, state)
		press(" ", state == Enum.UserInputState.Begin)
		return Enum.ContextActionResult.Pass
	end, false, Enum.KeyCode.Space)
end
player:GetAttributeChangedSignal("HubKeys"):Connect(build)
build()

-- Касание мира: скрипт целится и бьёт туда
UserInputService.TouchTapInWorld:Connect(function(position, handled)
	if gui and not handled then
		local camera = workspace.CurrentCamera :: Camera
		local ray = camera:ScreenPointToRay(position.X, position.Y)
		local point = camera:WorldToViewportPoint(ray.Origin + ray.Direction * 10)
		lookAt = Vector2.new(point.X, point.Y)
		sendAim(lookAt)
		press("fire", true)
		task.wait(0.15)
		press("fire", false)
		task.wait(1)
		lookAt = nil
	end
end)
-- Настоящие мышь и клавиатура тоже работают
UserInputService.InputBegan:Connect(function(input, handled)
	if gui and not handled then
		if input.UserInputType == Enum.UserInputType.MouseButton1 then
			press("fire", true)
		elseif input.UserInputType == Enum.UserInputType.Keyboard then
			local value = input.KeyCode.Value
			if value >= 97 and value <= 122 or value >= 48 and value <= 57 then
				press(string.char(value), true)
			end
		end
	end
end)
UserInputService.InputEnded:Connect(function(input)
	if input.UserInputType == Enum.UserInputType.MouseButton1 then
		press("fire", false)
	elseif input.UserInputType == Enum.UserInputType.Keyboard then
		local value = input.KeyCode.Value
		if value >= 97 and value <= 122 or value >= 48 and value <= 57 then
			press(string.char(value), false)
		end
	end
end)

local last = 0
RunService.Heartbeat:Connect(function()
	if not gui or os.clock() - last < 0.07 then
		return
	end
	last = os.clock()
	sendAim(lookAt or (if UserInputService.MouseEnabled and not UserInputService.TouchEnabled then UserInputService:GetMouseLocation() else nil))
	-- Джойстик как клавиши w, a, s, d: ими управляются машины
	local humanoid = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
	local camera = workspace.CurrentCamera
	if humanoid and camera and UserInputService.TouchEnabled then
		local move = camera.CFrame:VectorToObjectSpace(humanoid.MoveDirection)
		local flat = Vector2.new(move.X, move.Z)
		press("w", flat.Y < -0.35)
		press("s", flat.Y > 0.35)
		press("a", flat.X < -0.35)
		press("d", flat.X > 0.35)
		press(" ", humanoid.Jump)
	end
end)

-- Скрипт просит камеру следить за машиной или снова за игроком
remote.OnClientEvent:Connect(function(kind, subject)
	local camera = workspace.CurrentCamera
	if kind == "subject" and camera then
		local target = if typeof(subject) == "Instance" then subject else player.Character and player.Character:FindFirstChildOfClass("Humanoid")
		if target then
			camera.CameraSubject = target :: any
		end
	end
end)
