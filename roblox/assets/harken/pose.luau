-- Позы монстра в файл для снимков: lune run assets/harken/pose.luau. Ход - из Gait, удары - из live/monster.luau и live/harken.luau
local R=require("@lune/roblox") local fs=require("@lune/fs") local serde=require("@lune/serde") local luau=require("@lune/luau")
local function load(text) return luau.load(luau.compile(text),{environment={Vector3=R.Vector3,CFrame=R.CFrame},injectGlobals=true})() end
local M,Gait=load(fs.readFile("src/shared/Harken.luau")),load(fs.readFile("src/client/Gait.luau"))
M.SIZE=1
local function cut(path,from,to) local text=fs.readFile(path) local a=assert(text:find(from,1,true),from) local b=assert(text:find(to,a,true),to) return text:sub(a,b-1) end
local P=load(cut("live/monster.luau","local function body(","-- Удары Locust")..cut("live/monster.luau","local ROAR_POSE","\nlocal function").." return {strikes=STRIKES,gather=GATHER,roar=ROAR_POSE,dash=DASH_POSE}")
local ARM=load(cut("live/harken.luau","local ARM = {","local function roar").." return ARM")
local I=R.CFrame.new()
local function pack(parts) local o={} for k,c in parts do o[k]={c.X,c.Y,c.Z,c.XVector.X,c.XVector.Y,c.XVector.Z,c.YVector.X,c.YVector.Y,c.YVector.Z,c.ZVector.X,c.ZVector.Y,c.ZVector.Z} end return o end
local out={bind={},dir={}} for k,p in M.BIND do out.bind[k]=pack({R.CFrame.new(p)})[1] end for k,d in M.DIR do out.dir[k]={d.X,d.Y,d.Z} end
local function shot(name,angles,mouth,grip,open) angles.Mouth,angles.Claw={mouth},{grip,open} out[name]=pack(M.solve(I,angles,{0,0,0},1)) end
local function over(pose,arm) local a=Gait.idle(1) for k,v in pose do a[k]=v end for k,v in arm or {} do a[k]=v end return a end
shot("idle",Gait.idle(1),8,0,0.15)
for i=0,7 do shot("walk"..i,Gait.run(i/8*math.pi*2,0,0),8,0,0.15) shot("run"..i,Gait.run(i/8*math.pi*2,1,0),20,0,0.15) end
shot("jump",Gait.air(1,0),8,0,0.6) shot("fall",Gait.air(-1,0),8,0,0.6)
for n,step in {swipe=P.strikes[1],back=P.strikes[2],pound=P.strikes[3]} do for _,k in {"back","hit","after"} do
	shot(n.."_"..k,over(step[k],n=="back" and ARM[k] or nil),k=="back" and 20 or 44,k=="back" and 0.2 or 0,k=="back" and 0.3 or 1) end end
shot("gather",over(P.gather),20,0.2,0.3) shot("roar",over(P.roar),62,0,1) shot("dash",over(P.dash),44,0,1)
fs.writeFile("assets/harken/pose.json",serde.encode("json",out))
