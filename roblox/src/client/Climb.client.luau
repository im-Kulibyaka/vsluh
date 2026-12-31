--!strict
-- Лазать по деревьям: идти прямо в ствол. Там, где игрок упёрся, встаёт невидимая лестница и едет вместе с ним,
-- поэтому залезть можно на любое дерево с любой стороны. Сквозь ветви над головой игрок проходит и встаёт на них сверху.
-- На ветвях, брёвнах и камнях появляется кнопка «Сесть» (сиденье ставит live/woods.luau), встать - прыжок.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Report = require(script.Parent:WaitForChild("Gait")) :: any
local player = Players.LocalPlayer
local remote = ReplicatedStorage:WaitForChild("Remotes"):WaitForChild("Input") :: RemoteEvent
local REACH = 3.2

local ladder = Instance.new("TrussPart")
ladder.Name, ladder.Size, ladder.Anchored, ladder.Transparency = "TreeLadder", Vector3.new(2, 14, 2), true, 1
ladder.CanTouch, ladder.CanQuery, ladder.CastShadow = false, false, false

local rays = RaycastParams.new()
rays.FilterType = Enum.RaycastFilterType.Include

local gui = Instance.new("ScreenGui")
gui.Name, gui.ResetOnSpawn, gui.Enabled = "SitButton", false, false
local button = Instance.new("TextButton")
button.Name, button.Text, button.Font, button.TextSize = "TreeSit", "Сесть", Enum.Font.GothamBold, 13
button.TextColor3, button.BackgroundColor3, button.BackgroundTransparency = Color3.fromHex("#F0F1F4"), Color3.fromHex("#5A5D65"), 0.45
button.AnchorPoint, button.Position, button.Size = Vector2.new(1, 1), UDim2.new(1, -26, 1, -112), UDim2.fromOffset(74, 34)
local corner = Instance.new("UICorner")
corner.CornerRadius = UDim.new(0, 10)
corner.Parent = button
button.Parent = gui
gui.Parent = player:WaitForChild("PlayerGui")

local spot: Vector3? = nil
button.Activated:Connect(function()
	if spot then
		remote:FireServer("sit", "", spot)
	end
end)

local open: { [BasePart]: boolean } = {} -- ветви, сквозь которые игрок сейчас лезет
local function pass(tree: Instance?, root: BasePart, feet: number, climbing: boolean)
	if climbing and tree then
		for _, limb in tree:GetChildren() do
			if limb.Name:find("Trunk") and limb:IsA("BasePart") and limb.CanCollide then
				limb.CanCollide = false -- мешают его собственные сучья; в сам ствол не пускает лестница
				open[limb] = true
			elseif limb.Name == "Limb" and limb:IsA("BasePart") and limb.CanCollide then
				local at = limb.CFrame:PointToObjectSpace(root.Position)
				if at.Y < limb.Size.Y / 2 + feet - 0.6 and math.abs(at.X) < limb.Size.X / 2 + 3 and math.abs(at.Z) < limb.Size.Z / 2 + 3 then
					limb.CanCollide = false
					open[limb] = true
				end
			end
		end
	end
	for limb in open do
		local at = limb.CFrame:PointToObjectSpace(root.Position)
		local half = limb.Size / 2
		local above = at.Y > half.Y + feet - 0.4
		local away = math.abs(at.X) > half.X + 1.5 or math.abs(at.Z) > half.Z + 1.5 or at.Y < -half.Y - 3
		if limb.Name:find("Trunk") then
			above, away = false, true
		end
		if above or away and not climbing then
			limb.CanCollide = true
			open[limb] = nil
		end
	end
end

local tree: Instance? = nil
RunService.Heartbeat:Connect(function()
	local woods = workspace:FindFirstChild("Woods")
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if not woods or not root or not humanoid or humanoid.Health <= 0 or player:GetAttribute("IsMonster") then
		ladder.Parent, gui.Enabled = nil, false
		return
	end
	rays.FilterDescendantsInstances = { woods }
	local feet = root.Size.Y / 2 + humanoid.HipHeight
	local climbing = humanoid:GetState() == Enum.HumanoidStateType.Climbing
	local ahead = root.CFrame.LookVector * Vector3.new(1, 0, 1)
	local moving = humanoid.MoveDirection.Magnitude > 0.1 or root.AssemblyLinearVelocity.Magnitude > 3
	local hit = nil
	if ahead.Magnitude > 0.1 and not humanoid.SeatPart then
		hit = workspace:Raycast(root.Position, ahead.Unit * REACH, rays) or workspace:Raycast(root.Position - Vector3.new(0, feet - 0.6, 0), ahead.Unit * REACH, rays)
	end
	if hit and hit.Instance.Name:find("Trunk") and (climbing or moving) then
		local out = hit.Normal * Vector3.new(1, 0, 1)
		out = if out.Magnitude > 0.2 then out.Unit else -ahead.Unit
		local at = Vector3.new(hit.Position.X, math.round((root.Position.Y + 2) / 2) * 2, hit.Position.Z) - out * 0.75
		if ladder.Parent ~= workspace or (ladder.Position - at).Magnitude > 0.35 then
			ladder.CFrame = CFrame.lookAlong(at, out)
		end
		ladder.Parent, tree = workspace, hit.Instance.Parent
	elseif not climbing or (ladder.Position - root.Position).Magnitude > 11 then
		ladder.Parent = nil
	end
	pass(tree, root, feet, climbing)

	local floor = if humanoid.SeatPart or climbing then nil else workspace:Raycast(root.Position, Vector3.new(0, -feet - 1.2, 0), rays)
	spot = if floor and floor.Normal.Y > 0.6 then floor.Position else nil
	gui.Enabled = spot ~= nil
	Report.climb = `{humanoid:GetState().Name}, высота {math.round(root.Position.Y)}, лестница {ladder.Parent ~= nil}, стоит на {if floor then floor.Instance.Name else "-"}, сидит {humanoid.SeatPart ~= nil}`
end)
