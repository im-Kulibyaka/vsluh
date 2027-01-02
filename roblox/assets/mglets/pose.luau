-- lune run assets/mglets/pose.luau: позы для build.py из того же счёта, что и в игре
local fs, serde, luau, roblox = require("@lune/fs"), require("@lune/serde"), require("@lune/luau"), require("@lune/roblox")
-- В lune CFrame.lookAt отражает и транспонирует поворот, поэтому здесь свой
local frames = setmetatable({
	lookAt = function(from, to, up)
		local back = (from - to).Unit
		local right = (up or roblox.Vector3.yAxis):Cross(back).Unit
		local top = back:Cross(right)
		return roblox.CFrame.new(from.X, from.Y, from.Z, right.X, top.X, back.X, right.Y, top.Y, back.Y, right.Z, top.Z, back.Z)
	end,
}, { __index = roblox.CFrame })
local Mglets = luau.load(luau.compile(fs.readFile("src/shared/Mglets.luau")), { environment = { Vector3 = roblox.Vector3, CFrame = frames } })()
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
	tall = pose({ rear = 1.5, drop = -0.3, twist = 0.5, look = { 0.3, 0 }, feet = put({ C(-1.9, 2.6, -1.2) * A(-1.45, 0, 0), C(1.9, 2.6, -1.2) * A(-1.45, 0, 0) }), curl = { 0.25, 0.25, 0, 0 } }),
	bush = pose({ drop = 4.3, pitch = 0.05, look = { 0.1, 0 } }), crawl = pose({ drop = 3.7, moving = 1, phase = 0.3, stride = 3, twist = 0.7 }),
}
for name, info in { stare = { "face", 0.9 }, scream = { "face", 1.25 }, bite = { "face", 1.5 }, ram = { "ram", 0.3 }, knock = { "knock", 0.62 } } do
	local now = Mglets.clip(info[1], info[2], 0) :: any
	local feet, curl = put({}), { 0, 0, 0, 0 }
	for index, hand in now.feet do
		feet[index] = feet[index]:Lerp(hand[1], hand[2])
		curl[index] = now.curl or now.grip or 0
	end
	now.feet, now.curl = feet, curl
	out[name] = pose(now)
end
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
