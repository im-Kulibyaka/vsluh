import sys; HARD=len(sys.argv)>1 and sys.argv[1]=='hard'; BUDGET=19400; SIZE=1024 if HARD else 2048; NAME='bones' if HARD else 'skin'
from build import *
import bpy,view
from mathutils import Matrix,Vector
T=view.T
sc=view.scene(); h=np.load(S+'high.npz'); mid=np.load(S+'mid.npz')
lo=view.mesh('lo',mid['v'],mid['f']); md=lo.modifiers.new('d','DECIMATE'); md.ratio=BUDGET/len(mid['f']); md.use_symmetry=False
if 'focus' in globals(): # важным местам - больше граней
    need=focus(mid['v'],weights(mid['v'],mid['f'],it=3)); vg=lo.vertex_groups.new(name='need'); [vg.add([int(i) for i in np.nonzero((need*20).astype(int)==k)[0]],k/20,'REPLACE') for k in range(21)]; md.vertex_group='need'; md.invert_vertex_group=True; md.vertex_group_factor=FOCUS
bpy.context.view_layer.objects.active=lo; lo.select_set(True); bpy.ops.object.modifier_apply(modifier='d')
m=lo.data; n=len(m.vertices); co=np.empty(n*3); m.vertices.foreach_get('co',co); co=co.reshape(-1,3); lv=np.stack([co[:,0],co[:,2],-co[:,1]],1); m.calc_loop_triangles(); lf=np.array([t.vertices[:] for t in m.loop_triangles])
W=weights(lv,lf,it=3); H=hard(); log('низкая',len(lf))
vs,fs,ws,o,hvs,hfs,hcs,ho=([],[],[],0,[],[],[],0) if HARD else ([lv],[lf],[W],n,[h['v']],[h['f']],[np.c_[h['c'],h['r']]],len(h['v']))
GLOSS={0:.35,1:.3,2:.45,3:.7,4:.15,5:.04,6:.6}
for v,f,b,k in H if HARD else []:
    vs.append(v);fs.append(f+o);w=np.zeros((len(v),N),np.float32);w[:,ID[b]]=1;ws.append(w);o+=len(v)
    hvs.append(v);hfs.append(f+ho);hcs.append(np.c_[paint_hard(v,b,k),np.full(len(v),GLOSS[k])]);ho+=len(v)
V0=np.concatenate(vs);F0=np.concatenate(fs);W0=np.concatenate(ws)
# не больше 4 костей на вершину
ix=np.argsort(-W0,1)[:,4:]; np.put_along_axis(W0,ix,0,1); W0[W0<.01]=0; W0/=W0.sum(1,keepdims=True)
bpy.data.objects.remove(lo); SPREAD='apart' in globals() and not HARD; g=view.mesh('Spider_'+NAME,apart(V0,W0) if SPREAD else V0,F0)
hi=view.mesh('hi',apart(h['v'],weights(h['v'],h['f'],it=12)) if SPREAD else np.concatenate(hvs),np.concatenate(hfs)); ca=hi.data.color_attributes.new('c','FLOAT_COLOR','POINT'); cc=np.concatenate(hcs); rr=cc[:,3]; cc=cc[:,:3]; cb=hi.data.color_attributes.new('r','FLOAT_COLOR','POINT'); cb.data.foreach_set('color',np.c_[np.zeros(len(rr)),rr,np.zeros(len(rr)),np.ones(len(rr))].ravel().astype(np.float32)); cl=np.where(cc<=.04045,cc/12.92,((cc+.055)/1.055)**2.4); ca.data.foreach_set('color',np.c_[cl,np.ones(len(cl))].ravel().astype(np.float32))
for o_ in (g,hi): # нормали наружу
    bpy.context.view_layer.objects.active=o_; bpy.ops.object.select_all(action='DESELECT'); o_.select_set(True); bpy.ops.object.mode_set(mode='EDIT'); bpy.ops.mesh.select_all(action='SELECT'); bpy.ops.mesh.normals_make_consistent(inside=False)
    if o_ is g: bpy.ops.uv.smart_project(angle_limit=1.15,island_margin=.002,area_weight=.3); 
    bpy.ops.object.mode_set(mode='OBJECT')
if HARD and 'zoom' in globals(): # мелким частям на виду - больше места на рисунке
    ul=g.data.uv_layers.active.data; big=zoom(H); o_=0
    for (v,f,b,k),z in zip(H,big):
        for p in range(o_,o_+len(f)):
            for i in g.data.polygons[p].loop_indices: ul[i].uv=ul[i].uv*z
        o_+=len(f)
    bpy.context.view_layer.objects.active=g; bpy.ops.object.select_all(action='DESELECT'); g.select_set(True); bpy.ops.object.mode_set(mode='EDIT'); bpy.ops.mesh.select_all(action='SELECT'); bpy.ops.uv.select_all(action='SELECT'); bpy.ops.uv.pack_islands(margin=.0015,rotate=True,shape_method='AABB'); bpy.ops.object.mode_set(mode='OBJECT')
log('развёртка')
mh=bpy.data.materials.new('h'); mh.use_nodes=True; nt=mh.node_tree; e=nt.nodes.new('ShaderNodeEmission'); a=nt.nodes.new('ShaderNodeVertexColor'); a.layer_name='c'; ao=nt.nodes.new('ShaderNodeAmbientOcclusion'); ao.inputs['Distance'].default_value=.7; ao.samples=6; mx=nt.nodes.new('ShaderNodeMixRGB'); mx.blend_type='MULTIPLY'; mx.inputs[0].default_value=.65
nt.links.new(a.outputs[0],mx.inputs[1]); nt.links.new(ao.outputs['AO'],mx.inputs[2]); nt.links.new(mx.outputs[0],e.inputs[0]); nt.links.new(e.outputs[0],nt.nodes['Material Output'].inputs[0]); hi.data.materials.append(mh)
ml=bpy.data.materials.new('Skin'); ml.use_nodes=True; nt=ml.node_tree; g.data.materials.append(ml); img={}
for k in('color','normal','rough'):
    im=bpy.data.images.new(k,SIZE,SIZE); im.colorspace_settings.name='sRGB' if k=='color' else 'Non-Color'; t=nt.nodes.new('ShaderNodeTexImage'); t.image=im; img[k]=t
bs=nt.nodes['Principled BSDF']; bs.inputs['Roughness'].default_value=.55
bpy.ops.object.select_all(action='DESELECT'); hi.select_set(True); g.select_set(True); bpy.context.view_layer.objects.active=g
if HARD: # твёрдое совпадает с образцом: рисуем прямо с него, без лучей - соседи в рисунок не попадают
    for k_ in 'cr':
        src=hi.data.color_attributes[k_].data; buf=np.empty(len(src)*4,np.float32); src.foreach_get('color',buf); g.data.color_attributes.new(k_,'FLOAT_COLOR','POINT').data.foreach_set('color',buf)
    g.data.materials[0]=mh; hi.hide_render=True; bpy.ops.object.select_all(action='DESELECT'); g.select_set(True)
sc.render.bake.use_selected_to_active=not HARD; sc.render.bake.cage_extrusion=.12; sc.render.bake.max_ray_distance=.3
sc.render.bake.margin=6
for k,t,s in(('color','EMIT',6),('normal','NORMAL',3),('rough','EMIT',1)):
    if k=='rough': mh.node_tree.links.new(a.outputs[0],e.inputs[0]); a.layer_name='r'
    if HARD: t_=mh.node_tree.nodes.new('ShaderNodeTexImage'); t_.image=img[k].image; mh.node_tree.nodes.active=t_
    nt.nodes.active=img[k]; sc.cycles.samples=s; bpy.ops.object.bake(type=t); img[k].image.filepath_raw=S+NAME+'_'+k+'.png'; img[k].image.file_format='PNG'; img[k].image.save(); log('запечено',k)
if HARD: g.data.materials[0]=ml
sr=nt.nodes.new('ShaderNodeSeparateColor'); nt.links.new(img['rough'].outputs[0],sr.inputs[0]); nt.links.new(sr.outputs[1],bs.inputs['Roughness']); nt.links.new(sr.outputs[2],bs.inputs['Metallic'])
nm=nt.nodes.new('ShaderNodeNormalMap'); nt.links.new(img['color'].outputs[0],bs.inputs['Base Color']); nt.links.new(img['normal'].outputs[0],nm.inputs['Color']); nt.links.new(nm.outputs[0],bs.inputs['Normal'])
bpy.data.objects.remove(hi)
if SPREAD: g.data.vertices.foreach_set('co',np.stack(T(V0),-1).ravel().astype(np.float32)); g.data.update()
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
bpy.ops.wm.save_as_mainfile(filepath=S+NAME+'.blend',check_existing=False)
bpy.ops.export_scene.gltf(filepath=S+NAME+'.glb',export_format='GLB',export_animations=False,export_yup=True,use_selection=False,export_cameras=False,export_lights=False)
log('готово',len(F0),len(V0),len(BONES))
