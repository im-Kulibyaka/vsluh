import bpy,sys,numpy as np,math
from mathutils import Vector
S=__import__('os').path.dirname(__import__('os').path.abspath(__file__))+'/'
def scene(res=(900,700)):
    bpy.ops.wm.read_factory_settings(use_empty=True); sc=bpy.context.scene; sc.render.engine='CYCLES'; sc.cycles.samples=14; sc.cycles.use_denoising=False; sc.cycles.max_bounces=2; sc.cycles.device='CPU'
    sc.render.resolution_x,sc.render.resolution_y=res; w=bpy.data.worlds.new('w'); sc.world=w; w.use_nodes=True; w.node_tree.nodes['Background'].inputs[0].default_value=(.55,.52,.42,1); w.node_tree.nodes['Background'].inputs[1].default_value=.55
    l=bpy.data.lights.new('s','SUN'); l.energy=3; l.angle=.2; o=bpy.data.objects.new('s',l); o.rotation_euler=(.6,.5,.3); sc.collection.objects.link(o); return sc
T=lambda p:(p[...,0],-p[...,2],p[...,1])
def mesh(name,v,f,smooth=True):
    m=bpy.data.meshes.new(name); m.from_pydata(np.stack(T(v),-1).tolist(),[],f.tolist()); m.update()
    if smooth: m.polygons.foreach_set('use_smooth',[True]*len(m.polygons))
    o=bpy.data.objects.new(name,m); bpy.context.scene.collection.objects.link(o); return o
def shoot(sc,eye,to,out,lens=40):
    c=bpy.data.cameras.new('c'); c.lens=lens; o=bpy.data.objects.new('c',c); sc.collection.objects.link(o)
    e,t=Vector(T(np.array(eye,float))),Vector(T(np.array(to,float))); o.location=e; o.rotation_euler=(t-e).to_track_quat('-Z','Y').to_euler(); sc.camera=o; sc.render.filepath=out; bpy.ops.render.render(write_still=True)
if __name__=='__main__':
    d=np.load(S+sys.argv[1]); sc=scene(); o=mesh('a',d['v'],d['f']); m=bpy.data.materials.new('m'); m.use_nodes=True; m.node_tree.nodes['Principled BSDF'].inputs['Base Color'].default_value=(.62,.5,.44,1); m.node_tree.nodes['Principled BSDF'].inputs['Roughness'].default_value=.5; o.data.materials.append(m)
    shoot(sc,(13,13,-20),(0,7,-1),S+'a1.png'); shoot(sc,(3,9.5,-12),(0,7.8,-2),S+'a2.png',45); shoot(sc,(11,14,11),(0,8,0),S+'a3.png',50)
