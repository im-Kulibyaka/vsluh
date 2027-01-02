import sys; BUDGET=14800; SIZE=1024
from build import *
import bpy,view
from mathutils import Matrix,Vector
T=view.T
sc=view.scene(); h=np.load(S+'high.npz'); mid=np.load(S+'mid.npz')
lo=view.mesh('lo',mid['v'],mid['f']); md=lo.modifiers.new('d','DECIMATE'); md.ratio=BUDGET/len(mid['f']); md.use_symmetry=False
bpy.context.view_layer.objects.active=lo; lo.select_set(True); bpy.ops.object.modifier_apply(modifier='d')
m=lo.data; n=len(m.vertices); co=np.empty(n*3); m.vertices.foreach_get('co',co); co=co.reshape(-1,3); lv=np.stack([co[:,0],co[:,2],-co[:,1]],1); m.calc_loop_triangles(); lf=np.array([t.vertices[:] for t in m.loop_triangles])
W=weights(lv,lf,it=3); H=hard(); log('низкая',len(lf))
vs=[lv];fs=[lf];ws=[W]; o=n; hvs=[h['v']];hfs=[h['f']];hcs=[h['c']];ho=len(h['v'])
for v,f,b,k in H:
    vs.append(v);fs.append(f+o);w=np.zeros((len(v),N),np.float32);w[:,ID[b]]=1;ws.append(w);o+=len(v)
    hvs.append(v);hfs.append(f+ho);hcs.append(paint_hard(v,b,k));ho+=len(v)
V0=np.concatenate(vs);F0=np.concatenate(fs);W0=np.concatenate(ws)
# не больше 4 костей на вершину
ix=np.argsort(-W0,1)[:,4:]; np.put_along_axis(W0,ix,0,1); W0[W0<.01]=0; W0/=W0.sum(1,keepdims=True)
bpy.data.objects.remove(lo); g=view.mesh('SpiderSkin',V0,F0)
hi=view.mesh('hi',np.concatenate(hvs),np.concatenate(hfs)); ca=hi.data.color_attributes.new('c','FLOAT_COLOR','POINT'); cc=np.concatenate(hcs); cl=np.where(cc<=.04045,cc/12.92,((cc+.055)/1.055)**2.4); ca.data.foreach_set('color',np.c_[cl,np.ones(len(cl))].ravel().astype(np.float32))
for o_ in (g,hi): # нормали наружу
    bpy.context.view_layer.objects.active=o_; bpy.ops.object.select_all(action='DESELECT'); o_.select_set(True); bpy.ops.object.mode_set(mode='EDIT'); bpy.ops.mesh.select_all(action='SELECT'); bpy.ops.mesh.normals_make_consistent(inside=False)
    if o_ is g: bpy.ops.uv.smart_project(angle_limit=1.15,island_margin=.002,area_weight=.3); 
    bpy.ops.object.mode_set(mode='OBJECT')
log('развёртка')
mh=bpy.data.materials.new('h'); mh.use_nodes=True; nt=mh.node_tree; e=nt.nodes.new('ShaderNodeEmission'); a=nt.nodes.new('ShaderNodeVertexColor'); a.layer_name='c'; ao=nt.nodes.new('ShaderNodeAmbientOcclusion'); ao.inputs['Distance'].default_value=.7; ao.samples=6; mx=nt.nodes.new('ShaderNodeMixRGB'); mx.blend_type='MULTIPLY'; mx.inputs[0].default_value=.65
nt.links.new(a.outputs[0],mx.inputs[1]); nt.links.new(ao.outputs['AO'],mx.inputs[2]); nt.links.new(mx.outputs[0],e.inputs[0]); nt.links.new(e.outputs[0],nt.nodes['Material Output'].inputs[0]); hi.data.materials.append(mh)
ml=bpy.data.materials.new('Skin'); ml.use_nodes=True; nt=ml.node_tree; g.data.materials.append(ml); img={}
for k in('color','normal'):
    im=bpy.data.images.new(k,SIZE,SIZE); im.colorspace_settings.name='sRGB' if k=='color' else 'Non-Color'; t=nt.nodes.new('ShaderNodeTexImage'); t.image=im; img[k]=t
bs=nt.nodes['Principled BSDF']; bs.inputs['Roughness'].default_value=.55
bpy.ops.object.select_all(action='DESELECT'); hi.select_set(True); g.select_set(True); bpy.context.view_layer.objects.active=g
sc.render.bake.use_selected_to_active=True; sc.render.bake.cage_extrusion=.12; sc.render.bake.max_ray_distance=.3; sc.render.bake.margin=6
for k,t,s in(('color','EMIT',8),('normal','NORMAL',4)):
    nt.nodes.active=img[k]; sc.cycles.samples=s; bpy.ops.object.bake(type=t); img[k].image.filepath_raw=S+k+'.png'; img[k].image.file_format='PNG'; img[k].image.save(); log('запечено',k)
nm=nt.nodes.new('ShaderNodeNormalMap'); nt.links.new(img['color'].outputs[0],bs.inputs['Base Color']); nt.links.new(img['normal'].outputs[0],nm.inputs['Color']); nt.links.new(nm.outputs[0],bs.inputs['Normal'])
bpy.data.objects.remove(hi)
# кости: каждая точно на своей палке
ar=bpy.data.armatures.new('Rig'); ro=bpy.data.objects.new('Rig',ar); sc.collection.objects.link(ro); bpy.context.view_layer.objects.active=ro; bpy.ops.object.mode_set(mode='EDIT')
cv=np.array([[1,0,0],[0,0,-1],[0,1,0]],float)
for b in BONES:
    eb=ar.edit_bones.new(b); eb.head=(0,0,0); eb.tail=(0,.5,0); M=Matrix((cv@B[b]['R']).tolist()).to_4x4(); M.translation=Vector(cv@B[b]['p']); eb.matrix=M
bpy.ops.object.mode_set(mode='OBJECT')
for b in BONES:
    vg=g.vertex_groups.new(name=b); w=W0[:,ID[b]]
    for i in np.nonzero(w)[0]: vg.add([int(i)],float(w[i]),'REPLACE')
g.parent=ro; md=g.modifiers.new('a','ARMATURE'); md.object=ro
bpy.ops.wm.save_as_mainfile(filepath=S+'spider.blend',check_existing=False)
bpy.ops.export_scene.gltf(filepath=S+'spider.glb',export_format='GLB',export_animations=False,export_yup=True,use_selection=False,export_cameras=False,export_lights=False)
log('готово',len(F0),len(V0),len(BONES))
# снимки: в исходной позе и в спокойной (кожа тянется)
import json
I=json.load(open(S+'pose.json'))['idle']
def pose(P2):
    for b in BONES:
        v=np.array(P2[b]); M=Matrix((cv@v[3:12].reshape(3,3).T).tolist()).to_4x4(); M.translation=Vector(cv@v[:3]); ro.pose.bones[b].matrix_basis=ar.bones[b].matrix_local.inverted()@M
sc.cycles.samples=14
pose(I)
view.shoot(sc,(13,13,-20),(0,8,-1),S+'b1.png',30); view.shoot(sc,(3,10,-13),(0,8.2,-2),S+'b2.png',42); view.shoot(sc,(11,14,11),(0,8.5,0),S+'b3.png',45); view.shoot(sc,(-9,2.5,-10),(-4,3.5,-3),S+'b4.png',42)
from PIL import Image
w=Image.new('RGB',(1800,1400))
for k in range(4): w.paste(Image.open(S+f'b{k+1}.png').convert('RGB'),(k%2*900,k//2*700))
w.save(S+'b.png'); log('снимки')
