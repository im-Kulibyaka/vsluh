-- Avatar Panel (zabujca0, 17028157955): проба на закрытом сервере. Стенд стоит в пещере у стены.
local api = ...
if game.PrivateServerId == "" then
	return "Пробую только на закрытом сервере"
end
local model = game:GetService("InsertService"):LoadAsset(17028157955)
local kit = model.ClothingPanel
local out = {}
for _, item in kit:GetChildren() do
	if item:IsA("BasePart") then
		item.Anchored = true
		-- верх пола пещеры 10; лицо стенда (сторона SurfaceGui) поворачиваем к костру
		local gui = item:FindFirstChildOfClass("SurfaceGui")
		local face = if gui then Vector3.FromNormalId(gui.Face) else Vector3.new(0, 0, -1)
		local at = Vector3.new(16, 10.2 + item.Size.Y / 2, 0)
		item.CFrame = CFrame.lookAt(at, at + Vector3.new(-1, 0, 0)) * CFrame.lookAt(Vector3.zero, face):Inverse()
		table.insert(out, `{item.Name} {item.Size} сторона {gui and gui.Face.Name} дальность {gui and gui.MaxDistance} {item.CFrame.UpVector}`)
	else
		table.insert(out, `{item.ClassName}:{item.Name}`)
	end
end
api.add(kit, workspace)
model:Destroy()
return table.concat(out, " | ")
