# Игла дальней атаки: тонкая, гладкая и длинная. python needle.py -> needle.glb. Остриё в нуле, игла вверх
import os,bpy,numpy as np,math
S=os.path.dirname(os.path.abspath(__file__))+'/'
bpy.ops.wm.read_factory_settings(use_empty=True); vs,fs=[],[]
def tube(path,rad,sides=8,flat=1.):
    path=np.array(path,float); tg=np.gradient(path,axis=0); tg/=np.linalg.norm(tg,axis=1,keepdims=True); r=np.array([1.,0,0]); o=len(vs)
    for p,t,q in zip(path,tg,rad):
        r=r-t*(r@t); r/=np.linalg.norm(r); u=np.cross(t,r)
        for s in range(sides): a=s/sides*2*math.pi; vs.append(p+r*math.cos(a)*q+u*math.sin(a)*q*flat)
    for i in range(len(path)-1):
        for s in range(sides): a,b=o+i*sides+s,o+i*sides+(s+1)%sides; fs.append((a,b,b+sides,a+sides))
    fs.append(tuple(o+s for s in reversed(range(sides)))); fs.append(tuple(o+(len(path)-1)*sides+s for s in range(sides)))
T=np.linspace(0,1,24)
tube([(0,0,32*t) for t in T],[.004+.125*min(1,(t/.45)**.8)*(1-max(0,(t-.6)/.4)**2*.95) for t in T],10)
m=bpy.data.meshes.new('Needle'); m.from_pydata([tuple(v) for v in vs],[],fs); m.update(); ob=bpy.data.objects.new('Needle',m); bpy.context.scene.collection.objects.link(ob)
bpy.context.view_layer.objects.active=ob; ob.select_set(True); bpy.ops.object.mode_set(mode='EDIT'); bpy.ops.mesh.select_all(action='SELECT'); bpy.ops.mesh.normals_make_consistent(inside=False); bpy.ops.uv.smart_project(); bpy.ops.object.mode_set(mode='OBJECT')
for p in m.polygons: p.use_smooth=True
bpy.ops.export_scene.gltf(filepath=S+'needle.glb',export_format='GLB',export_yup=True); print('треугольников',sum(len(p.vertices)-2 for p in m.polygons))
