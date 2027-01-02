# python run.py make - кожа; game [hard] - сетка, рисунок и кости для Roblox; shots поза:камера ... - снимки
# Вместо pose.json можно взять позы из файла в POSES, тогда камера eye - глаза жертвы (_cam в той же позе); OUT - куда класть снимок
import os,runpy,sys
H=os.path.dirname(os.path.abspath(__file__))+'/'; sys.path[0]=H; what=sys.argv.pop(1)
if what=='make':
    from build import *
    v,f=skin(.034,3); n=normals(v,f); W=weights(v,f,it=12); log('высокая',len(v),len(f))
    d,fib,cr=detail(v,W); c=paint(v,W,fib,cr); np.savez(S+'high.npz',v=(v+n*d[:,None]).astype(np.float32),f=f.astype(np.int32),c=c.astype(np.float32),r=(.8-.6*paint.wet).astype(np.float32))
    v,f=skin(.05,3); np.savez(S+'mid.npz',v=v.astype(np.float32),f=f.astype(np.int32)); log('средняя',len(f),'твёрдые',sum(len(x[1]) for x in hard()))
elif what=='game': runpy.run_path(H+'../spider/game.py')
else:
    poses=sys.argv[1:]; sys.argv=['x']
    from build import *
    import bpy,view
    from mathutils import Matrix,Vector
    from PIL import Image
    import json
    if 'POSES' in os.environ: D=json.load(open(os.environ['POSES']))
    O=os.environ.get('OUT',S+'shots.png')
    sc=view.scene((620,620)); cv=np.array([[1,0,0],[0,0,-1],[0,1,0]],float); rigs=[]
    for n in('skin','bones'):
        with bpy.data.libraries.load(S+n+'.blend') as (a,b): b.objects=[x for x in a.objects if x.startswith(('Rig','Spider'))]
        for o in b.objects: sc.collection.objects.link(o); rigs+=[o] if o.type=='ARMATURE' else []
    CAM={'all':((13,9,-18),(0,5.2,-.8),46),'front':((2,6,-22),(0,5.3,0),50),'side':((24,6,-1),(0,5.2,-.6),46),'face':((3.5,8.6,-12),(0,7.4,-4.6),62),'back':((-12,12,15),(0,5.5,0),46),'hand':((5.5,3.2,-6.5),(1.7,.6,-2.5),58),'prey':((.0,6.3,-6.0),(0,6.9,-4.2),24),'maw':((1.2,7.6,-12),(0,7.3,-5.6),62)}
    lamp=None
    if 'DARK' in os.environ: # как в игре ночью: чёрный фон и слабый свет от глаз
        sc.world.node_tree.nodes['Background'].inputs[1].default_value=.004; [bpy.data.objects.remove(x) for x in list(bpy.data.objects) if x.type=='LIGHT']
        l=bpy.data.lights.new('f','POINT'); l.shadow_soft_size=.05; lamp=bpy.data.objects.new('f',l); sc.collection.objects.link(lamp)
    im=[]
    for p in poses:
        pz,c=p.split(':')
        for r in rigs:
            for b in r.pose.bones: v=np.array(D[pz][b.name]); M=Matrix((cv@v[3:12].reshape(3,3).T@cv.T).tolist()).to_4x4() if False else Matrix((cv@v[3:12].reshape(3,3)).tolist()).to_4x4(); M.translation=Vector(cv@v[:3]); b.matrix_basis=b.bone.matrix_local.inverted()@M
        e,t,l=(D[pz]['_cam'][:3],D[pz]['_cam'][3:6],22) if c=='eye' else CAM[c]
        if lamp: q=np.array(e,float)+(np.array(t,float)-np.array(e,float))*.12+np.array([.3,.6,0]); lamp.location=Vector(cv@q); lamp.data.energy=float(os.environ['DARK'])*max(np.linalg.norm(np.array(t)-np.array(e)),2)**2
        view.shoot(sc,e,t,O+'.part.png',l); im.append(Image.open(O+'.part.png').convert('RGB'))
    w=Image.new('RGB',(620*min(len(im),3),620*((len(im)+2)//3)))
    for i,x in enumerate(im): w.paste(x,(i%3*620,i//3*620))
    os.remove(O+'.part.png'); w.save(O)
