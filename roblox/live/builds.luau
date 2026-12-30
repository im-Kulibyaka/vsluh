-- Постройки, сделанные в игре через F3X. Если такая деталь уже стоит, вторую не ставим.
local api = ...
local PARTS = {
	{ at = Vector3.new(367.86505, 94.4172, 454.34628), size = Vector3.new(4, 3, 3), color = "a3a2a5" },
	{ at = Vector3.new(182.11499, -0.67557, 52.39647), size = Vector3.new(29, 11, 2), color = "002060", texture = Enum.NormalId.Front },
}
local function standing(info)
	for _, item in workspace:GetChildren() do
		if item:IsA("Part") and item.Size == info.size and (item.Position - info.at).Magnitude < 0.05 then
			return true
		end
	end
	return false
end
local made = 0
for _, info in PARTS do
	if not standing(info) then
		local part = Instance.new("Part")
		part.Anchored, part.Size, part.Position = true, info.size, info.at
		part.Color, part.Material = Color3.fromHex(info.color), Enum.Material.Plastic
		part.TopSurface, part.BottomSurface = Enum.SurfaceType.Smooth, Enum.SurfaceType.Smooth
		if info.texture then
			local texture = Instance.new("Texture") -- картинка ещё не выбрана, поэтому пока прозрачная
			texture.Face, texture.Transparency = info.texture, 1
			texture.Parent = part
		end
		api.add(part, workspace)
		made += 1
	end
end
return `Построек: {#PARTS}, поставлено: {made}`
