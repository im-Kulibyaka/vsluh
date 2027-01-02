-- позы паука в файл: положение каждой палки
local R=require("@lune/roblox") local fs=require("@lune/fs") local serde=require("@lune/serde") local luau=require("@lune/luau")
local M=luau.load(luau.compile(fs.readFile("src/shared/Spider.luau")),{debugName="Spider",environment={Vector3=R.Vector3,CFrame=R.CFrame,Color3=R.Color3},injectGlobals=true})()
local V=R.Vector3.new
local rest={} for i,l in M.LIMBS do rest[i]=l.rest+V(0,.75,0) end
local function pack(parts) local o={} for _,s in M.STICKS do local c=parts[s[1]] o[s[1]]={c.X,c.Y,c.Z,c.XVector.X,c.XVector.Y,c.XVector.Z,c.YVector.X,c.YVector.Y,c.YVector.Z,c.ZVector.X,c.ZVector.Y,c.ZVector.Z,s[2].X,s[2].Y,s[2].Z} end return o end
local out={}
local b=M.clip("idle",0) b.flare=0.45 b.open=0.25 out.bind=pack((M.solve(R.CFrame.new(),rest,b,0)))
local i=M.clip("idle",0) out.idle=pack((M.solve(R.CFrame.new(),rest,i,0)))
for n,f in {shut=-0.25,wide=1.1} do local c=M.clip('idle',0) c.flare=f c.open=n=='wide' and 1.5 or 0 out[n]=pack((M.solve(R.CFrame.new(),rest,c,0))) end
fs.writeFile("assets/spider/pose.json",serde.encode("json",out))
for _,n in {"Hips","Spine","Chest","Maw","Coxa1","Femur1","Tibia1","Coxa5","Femur5","Tibia5","Finger11","Upper","Fore","Wrist","Prong1","Jaw1","Fang1"} do local a=out.bind[n] print(n,("%.2f %.2f %.2f | Y %.2f %.2f %.2f"):format(a[1],a[2],a[3],a[7],a[8],a[9])) end
