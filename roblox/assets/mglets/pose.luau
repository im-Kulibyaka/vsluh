-- lune run assets/mglets/pose.luau: позы для build.py из того же счёта, что и в игре
local fs, serde, luau, roblox = require("@lune/fs"), require("@lune/serde"), require("@lune/luau"), require("@lune/roblox")
local Mglets = luau.load(luau.compile(fs.readFile("src/shared/Mglets.luau")), { environment = { Vector3 = roblox.Vector3, CFrame = roblox.CFrame } })()
Mglets.SIZE = 1
local function pose(change)
	local now = Mglets.still()
	for name, value in change do
		now[name] = value
	end
	local out = {}
	for name, place in Mglets.solve(roblox.CFrame.new(), now, 0.4) do
		out[name] = { place:GetComponents() }
	end
	return out
end
local function put(list) -- куда ставить кисти и ступни; пусто - где стояли
	local feet = {}
	for index, leg in Mglets.LEGS do
		feet[index] = list[index] or roblox.CFrame.new(leg.foot)
	end
	return feet
end
local C, A, V = roblox.CFrame.new, roblox.CFrame.Angles, roblox.Vector3.new
local out = {
	bind = {}, dir = {}, idle = pose({}), run = pose({ moving = 1, pace = 1, phase = 0.15, stride = 7, look = { 0.25, 0 } }), sneak = pose({ drop = 2.4, moving = 1, phase = 0.4, stride = 3 }),
	rear = pose({ rear = 1, mouth = 1, look = { 0.3, 0 } }),
	maul = pose({ drop = 3, pitch = -0.38, mouth = 0.8, biting = 1, bite = V(0, 1.2, -7), feet = put({ C(-1.1, 1.3, -5.4) * A(-0.2, -0.3, 0), C(1.1, 1.3, -5.4) * A(-0.2, 0.3, 0) }), curl = { 0.7, 0.7, 0, 0 } }),
	swipe = pose({ pitch = 0.15, mouth = 1, twist = 0.5, feet = put({ [2] = C(2.6, 8.4, -4.6) * A(0.8, 0.2, 0.3) }), curl = { 0, -0.5, 0, 0 } }),
}
for name, at in Mglets.BIND do
	out.bind[name] = { at.X, at.Y, at.Z }
end
for name, way in Mglets.DIR do
	out.dir[name] = { way.X, way.Y, way.Z }
end
out.long = {}
for _, leg in Mglets.LEGS do
	local list = {}
	for index, finger in leg.fingers do
		list[index] = finger.long
	end
	out.long[leg.name] = list
end
fs.writeFile("assets/mglets/pose.json", serde.encode("json", out))
print("позы готовы")
