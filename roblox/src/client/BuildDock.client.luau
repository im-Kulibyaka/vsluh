-- Панель Building Tools (F3X) по умолчанию стоит столбиком справа и закрывает кнопку прыжка.
-- Здесь она раскладывается полосой в два ряда сверху по центру экрана.
local Players = game:GetService("Players")

local CELL, ROWS, TOP = 35, 2, 4
local SIDE = 196 -- столько слева занимает меню; если полоса не помещается, она уменьшается

local gui = Players.LocalPlayer:WaitForChild("PlayerGui")

-- F3X сам пересчитывает размеры, поэтому своё значение возвращаем после каждого изменения
local function hold(item: any, property: string, value: () -> any)
	local function fix()
		local wanted = value()
		if item[property] ~= wanted then
			item[property] = wanted
		end
	end
	item:GetPropertyChangedSignal(property):Connect(function()
		task.defer(fix)
	end)
	fix()
	return fix
end

local function pane(item: Instance, grid: Instance)
	local function columns()
		local count = 0
		for _, child in (grid.Parent :: Instance):GetChildren() do
			if child:IsA("GuiObject") then
				count += 1
			end
		end
		return math.max(math.ceil(count / ROWS), 1)
	end
	local cells = hold(grid, "FillDirectionMaxCells", columns)
	local size = hold(item, "Size", function()
		return UDim2.fromOffset(columns() * CELL, ROWS * CELL)
	end)
	local function refresh()
		task.defer(function()
			cells()
			size()
		end)
	end
	(grid.Parent :: Instance).ChildAdded:Connect(refresh);
	(grid.Parent :: Instance).ChildRemoved:Connect(refresh)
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
	hold(dock, "AnchorPoint", function()
		return Vector2.new(0.5, 0)
	end)
	hold(dock, "Position", function()
		return UDim2.new(0.5, 0, 0, TOP)
	end)
	dock:WaitForChild("Layout").FillDirection = Enum.FillDirection.Horizontal
	pane(tools, list:WaitForChild("Layout"))
	pane(selection, selection:WaitForChild("Layout"))
	hold(about, "Size", function()
		return UDim2.fromOffset(70, ROWS * CELL)
	end)
	local scale = Instance.new("UIScale")
	local function fit()
		local width = (screen :: any).AbsoluteSize.X
		local full = tools.Size.X.Offset + selection.Size.X.Offset + 72
		scale.Scale = math.clamp((width - SIDE * 2) / full, 0.7, 1)
	end
	fit()
	scale.Parent = dock
	screen:GetPropertyChangedSignal("AbsoluteSize" :: any):Connect(fit)
	tools:GetPropertyChangedSignal("Size"):Connect(fit)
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
