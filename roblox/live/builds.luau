-- Постройки, сделанные в игре через F3X. Если такая деталь уже стоит, вторую не ставим.
local api = ...
local PARTS = {
	{ at = Vector3.new(367.86505, 94.4172, 454.34628), size = Vector3.new(4, 3, 3), color = "a3a2a5" },
	{ at = Vector3.new(182.11499, -0.67557, 52.39647), size = Vector3.new(29, 11, 2), color = "002060", texture = Enum.NormalId.Front },
	{ at = Vector3.new(1.50857, 3, -105.71884), size = Vector3.new(2, 2, 2), color = "a3a2a5" },
	{
		class = "WedgePart", at = Vector3.new(5.71806, -23.5, 2.36586), turn = CFrame.Angles(math.rad(90), 0, 0),
		size = Vector3.new(4, 1, 11), color = "a3a2a5", light = { Range = 16, Angle = 90, Brightness = 100, Face = Enum.NormalId.Front },
	},
}
local function standing(info)
	for _, item in workspace:GetChildren() do
		if item.ClassName == (info.class or "Part") and item.Size == info.size and (item.Position - info.at).Magnitude < 0.05 then
			item:SetAttribute("Forest", true) -- стоит только на карте с лесом: grass.luau
			return true
		end
	end
	return false
end
local made = 0
for _, info in PARTS do
	if not standing(info) then
		local part = Instance.new(info.class or "Part")
		part.Anchored, part.Size, part.CFrame = true, info.size, CFrame.new(info.at) * (info.turn or CFrame.identity)
		part.Color, part.Material = Color3.fromHex(info.color), Enum.Material.Plastic
		part.TopSurface, part.BottomSurface = Enum.SurfaceType.Smooth, Enum.SurfaceType.Smooth
		if info.texture then
			local texture = Instance.new("Texture") -- картинка ещё не выбрана, поэтому пока прозрачная
			texture.Face, texture.Transparency = info.texture, 1
			texture.Parent = part
		end
		if info.light then
			local light = Instance.new("SpotLight")
			for name, value in info.light do
				light[name] = value
			end
			light.Parent = part
		end
		part:SetAttribute("Forest", true)
		api.add(part, workspace)
		made += 1
	end
end
return `Построек: {#PARTS}, поставлено: {made}`
