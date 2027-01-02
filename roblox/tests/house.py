# Снимки дома «Мглистого лога» без игры: WORLD=мир.json lune run tests/mglets.luau 0.1, потом
#   python -B tests/house.py мир.json снимок.png [day] ex,ey,ez:tx,ty,tz ...   (откуда и куда смотрим, 0 - середина пола)
# Свет как в игре: слабый фонарь у глаз и почти чёрная ночь; day - обычный свет. Нужен bpy, как для assets/spider
import bpy,json,sys,math,os,numpy as np
from mathutils import Vector,Matrix
d=json.load(open(sys.argv[1])); out=sys.argv[2]; day='day' in sys.argv; shots=[a for a in sys.argv[3:] if ':' in a]
sys.path.insert(0,os.path.join(os.path.dirname(os.path.abspath(__file__)),'../assets/spider')); import view
sc=view.scene((820,404)); sc.cycles.samples=20
for o in list(bpy.data.objects): bpy.data.objects.remove(o)
bg=sc.world.node_tree.nodes['Background']; bg.inputs[0].default_value=(.5,.56,.7,1); bg.inputs[1].default_value=.7 if day else .012
conv=np.array([[1,0,0,0],[0,0,-1,0],[0,1,0,0],[0,0,0,1]],float)
mats={}
def mat(c,rough):
    k=(tuple(round(x,2) for x in c),rough)
    if k not in mats:
        m=bpy.data.materials.new('m'); m.use_nodes=True; b=m.node_tree.nodes['Principled BSDF']; b.inputs['Base Color'].default_value=[x**2.2 for x in c]+[1]; b.inputs['Roughness'].default_value=rough; mats[k]=m
    return mats[k]
box=bpy.data.meshes.new('box'); box.from_pydata([(x,y,z) for x in(-.5,.5) for y in(-.5,.5) for z in(-.5,.5)],[],[(0,1,3,2),(4,6,7,5),(0,4,5,1),(2,3,7,6),(0,2,6,4),(1,5,7,3)])
cyl=bpy.data.meshes.new('cyl'); n=20; vs=[(x,.5*math.cos(a),.5*math.sin(a)) for x in(-.5,.5) for a in np.linspace(0,2*math.pi,n,endpoint=False)]
cyl.from_pydata(vs,[],[tuple(range(n)),tuple(range(2*n-1,n-1,-1))]+[(i,(i+1)%n,n+(i+1)%n,n+i) for i in range(n)])
def M(c):
    m=np.eye(4); m[:3,3]=c[:3]; m[:3,:3]=np.array(c[3:]).reshape(3,3); return m
for p in d['parts']:
    if p['m']=='Glass': continue
    me=(cyl if p['round'] else box).copy(); me.materials.append(mat(p['k'],.35 if p['n']=='OldBlood' else .85)); o=bpy.data.objects.new('p',me); o.matrix_world=Matrix(conv@M(p['c'])@np.diag(p['s']+[1])); sc.collection.objects.link(o)
g=np.array(d['ground']); nx=len(np.unique(g[:,0])); nz=len(np.unique(g[:,2])); idx=np.arange(nx*nz).reshape(nx,nz)
f=np.stack([idx[:-1,:-1],idx[:-1,1:],idx[1:,1:],idx[1:,:-1]],-1).reshape(-1,4); gr=view.mesh('g',g,f); gr.data.materials.append(mat((.2,.19,.14),.95))
for x,y,z,w in d['trees']:
    me=box.copy(); me.materials.append(mat((.2,.17,.14),.9)); o=bpy.data.objects.new('t',me); o.matrix_world=Matrix(conv@M([x,y+18,z,1,0,0,0,1,0,0,0,1])@np.diag([w,44,w,1])); sc.collection.objects.link(o)
H=np.eye(4); a=math.radians(205); H[:3,:3]=[[math.cos(a),0,math.sin(a)],[0,1,0],[-math.sin(a),0,math.cos(a)]]; H[:3,3]=[84,29.6,-62]
def W(p): return (H@np.array(list(p)+[1.]))[:3]
if day: l=bpy.data.lights.new('s','SUN'); l.energy=2.5; o=bpy.data.objects.new('s',l); o.rotation_euler=(.7,.4,.5); sc.collection.objects.link(o)
im=[]
for i,q in enumerate(shots):
    e,t=[W([float(x) for x in a.split(',')]) for a in q.split(':')]
    if not day:
        [bpy.data.objects.remove(x) for x in list(bpy.data.objects) if x.type=='LIGHT']
        l=bpy.data.lights.new('f','SPOT'); l.spot_size=math.radians(62); l.spot_blend=.9; l.energy=2600; l.shadow_soft_size=.1; l.color=(1,.9,.74); o=bpy.data.objects.new('f',l)
        v=Vector(view.T(np.array(t-e))); o.location=Vector(view.T(e))+Vector((0,0,-.3)); o.rotation_euler=v.to_track_quat('-Z','Y').to_euler(); sc.collection.objects.link(o)
    fn=f'{out}.{i}.png'; view.shoot(sc,e,t,fn,26); im.append(fn)
from PIL import Image
I=[Image.open(f).convert('RGB') for f in im]; w,h=I[0].size; cols=2; R=Image.new('RGB',(w*cols,h*((len(I)+1)//cols)))
for i,x in enumerate(I): R.paste(x,((i%cols)*w,(i//cols)*h)); os.remove(im[i])
R.save(out)
