--!nonstrict
-- Позы ударов поверх движения: src/client/Module (Organator) и src/client/Harken.
--   Pose на модели: JSON { angles = { Роль = {x, y, z, доля задержки} }, seconds, style }.
local HttpService = game:GetService("HttpService")
local TweenService = game:GetService("TweenService")
local Strike = {}

-- Поза удара: у каждой роли свой угол и вес, новая поза начинается с того, что видно сейчас
function Strike.read(rig, model)
	local text = model:GetAttribute("Pose")
	if text == rig.text then
		return
	end
	rig.text = text
	local ok, settings = pcall(HttpService.JSONDecode, HttpService, text or "{}")
	settings = if ok and type(settings) == "table" then settings else {}
	local angles = settings.angles or {}
	for role in angles do
		rig.pose[role] = rig.pose[role] or { now = { 0, 0, 0 }, weight = 0 }
	end
	for role, item in rig.pose do
		local goal = angles[role]
		item.from, item.fromWeight = table.clone(item.now), item.weight
		if goal and item.weight < 0.01 then
			item.from = { goal[1], goal[2], goal[3] }
		end
		item.goal, item.goalWeight = goal or item.from, if goal then 1 else 0
		item.delay = goal and goal[4] or 0
	end
	rig.start, rig.seconds = os.clock(), math.max(settings.seconds or 0.2, 0.01)
	local known, style = pcall(function()
		return (Enum.EasingStyle :: any)[settings.style or "Sine"]
	end)
	rig.style = if known then style else Enum.EasingStyle.Sine
end

function Strike.apply(rig, angles)
	local passed = (os.clock() - rig.start) / rig.seconds
	for role, item in rig.pose do
		local share = math.clamp((passed - item.delay) / (1 - item.delay), 0, 1)
		share = TweenService:GetValue(share, rig.style, Enum.EasingDirection.InOut)
		item.weight = item.fromWeight + (item.goalWeight - item.fromWeight) * share
		local base = angles[role] or { 0, 0, 0 }
		local result = {}
		for axis = 1, 3 do
			item.now[axis] = item.from[axis] + (item.goal[axis] - item.from[axis]) * share
			result[axis] = base[axis] + (item.now[axis] - base[axis]) * item.weight
		end
		angles[role] = result
	end
end

return Strike
