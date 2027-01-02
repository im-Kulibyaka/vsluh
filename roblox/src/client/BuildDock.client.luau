-- Панель Building Tools (F3X) по умолчанию стоит столбиком справа и закрывает кнопку прыжка.
-- Здесь она раскладывается полосой в два ряда сверху по центру экрана.
-- Ещё здесь кнопка «Сброс» и отключено перетаскивание деталей пальцем: двигать их можно только стрелками.
local ContextActionService = game:GetService("ContextActionService")
local Players = game:GetService("Players")

local CELL, ROWS, TOP = 35, 2, 4
local SIDE = 196 -- столько слева занимает меню; если полоса не помещается, она уменьшается

local gui = Players.LocalPlayer:WaitForChild("PlayerGui")

-- Размер списков F3X при каждой смене инструмента задаёт заново, поэтому его не трогаем:
-- держим через ограничение размера, которое сильнее. Возвращает, сколько получилось столбцов.
local function pane(item: Instance, grid: any, changed: () -> ())
	local limit = item:WaitForChild("SizeConstraint") :: UISizeConstraint
	local columns = 1
	local function refresh()
		local count = 0
		for _, child in grid.Parent:GetChildren() do
			if child:IsA("GuiObject") then
				count += 1
			end
		end
		columns = math.max(math.ceil(count / ROWS), 1)
		local size = Vector2.new(columns, ROWS) * CELL
		grid.FillDirectionMaxCells = columns
		limit.MinSize, limit.MaxSize = Vector2.zero, size
		limit.MinSize = size
		changed()
	end
	grid.Parent.ChildAdded:Connect(refresh)
	grid.Parent.ChildRemoved:Connect(refresh)
	refresh()
	return function()
		return columns
	end
end

-- Сброс: снять выделение, выйти из открытых групп, вернуться к Move Tool. Сами постройки не меняются.
local function reset(tool: any)
	local ok, err = pcall(function()
		local core = (require :: any)(tool.Core)
		local move = (require :: any)(tool.Tools.Move)
		core.Selection.Clear(true)
		core.Targeting:SetScope(workspace)
		if core.ExplorerVisible then
			core.CloseExplorer()
		end
		core.EquipTool(move)
		move:SetAxes("Global")
	end)
	tool:SetAttribute("ResetResult", if ok then `сброшено {os.clock() // 1}` else tostring(err))
end

local function stopDragging(tool: any)
	local ok, err = pcall(function()
		local dragging = (require :: any)(tool.Tools.Move.FreeDragging)
		-- На телефоне это было перетаскивание пальцем, на компьютере — мышью; в том числе новой детали
		dragging.EnableDragging = function() end
		dragging.SetUpDragging = function() end
		ContextActionService:UnbindAction("BT: Start dragging")
		ContextActionService:UnbindAction("BT: Watch for dragging")
	end)
	tool:SetAttribute("Dragging", if ok then "выключено" else tostring(err))
end

local function prepare(selection: Instance)
	local body = Players.LocalPlayer.Character
	local tool: any = body and body:WaitForChild("Building Tools", 5)
	if not tool then
		return
	end
	stopDragging(tool)
	local button = Instance.new("TextButton")
	button.Name, button.LayoutOrder = "ResetButton", 6
	button.Text, button.Font, button.TextSize = "Сброс", Enum.Font.GothamBold, 10
	button.TextColor3, button.BackgroundTransparency = Color3.new(1, 1, 1), 1
	button.Parent = selection
	button.Activated:Connect(function()
		reset(tool)
	end)
	-- То же самое по просьбе с сервера
	tool:GetAttributeChangedSignal("ResetAsk"):Connect(function()
		reset(tool)
	end)
end

local function arrange(screen: Instance)
	local dock: any = screen:WaitForChild("Dock", 20)
	if not dock or dock:GetAttribute("Arranged") then
		return
	end
	dock:SetAttribute("Arranged", true)
	local tools, selection, about = dock:WaitForChild("ToolList", 10), dock:WaitForChild("SelectionPane", 10), dock:WaitForChild("AboutPane", 10)
	local list = tools and tools:WaitForChild("List", 10)
	if not (list and selection and about) then
		return
	end
	local scale = Instance.new("UIScale")
	local toolColumns, selectionColumns
	local function fit()
		if toolColumns and selectionColumns then
			local full = (toolColumns() + selectionColumns() + 2) * CELL + 2
			scale.Scale = math.clamp(((screen :: any).AbsoluteSize.X - SIDE * 2) / full, 0.7, 1)
		end
	end
	dock.AnchorPoint, dock.Position = Vector2.new(0.5, 0), UDim2.new(0.5, 0, 0, TOP)
	dock:WaitForChild("Layout").FillDirection = Enum.FillDirection.Horizontal;
	(about :: any).Size = UDim2.fromOffset(CELL * 2, ROWS * CELL)
	toolColumns = pane(tools, list:WaitForChild("Layout"), fit)
	selectionColumns = pane(selection, selection:WaitForChild("Layout"), fit)
	fit()
	scale.Parent = dock
	screen:GetPropertyChangedSignal("AbsoluteSize" :: any):Connect(fit)
	task.spawn(prepare, selection)
end

local function watch(item: Instance)
	if item:IsA("ScreenGui") and item.Name == "Building Tools by F3X (UI)" then
		task.spawn(arrange, item)
	end
end
gui.ChildAdded:Connect(watch)
for _, item in gui:GetChildren() do
	watch(item)
end
