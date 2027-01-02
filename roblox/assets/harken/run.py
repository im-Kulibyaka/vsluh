# python run.py make - кожа; game [hard] - сетка, рисунок и кости для Roblox; shots поза:камера ... - снимки
import os,runpy,sys
H=os.path.dirname(os.path.abspath(__file__))+'/'; sys.path[0]=H; what=sys.argv.pop(1)
if what=='make':
    from build import *
    v,f=skin(.036,4); n=normals(v,f); W=weights(v,f,it=12); log('высокая',len(v),len(f))
    d,fib,cr=detail(v,W); c=paint(v,W,fib,cr); np.savez(S+'high.npz',v=(v+n*d[:,None]).astype(np.float32),f=f.astype(np.int32),c=c.astype(np.float32),r=(.66-.34*paint.wet).astype(np.float32))
    v,f=skin(.055,5); np.savez(S+'mid.npz',v=v.astype(np.float32),f=f.astype(np.int32)); log('средняя',len(f),'твёрдые',sum(len(x[1]) for x in hard()))
elif what=='game': runpy.run_path(H+'../spider/game.py')
else:
    poses=sys.argv[1:]; sys.argv=['x']
    from build import *
    import bpy,view
    from mathutils import Matrix,Vector
    from PIL import Image
    sc=view.scene((600,760)); cv=np.array([[1,0,0],[0,0,-1],[0,1,0]],float); rigs=[]
    for n in('skin','bones'):
        with bpy.data.libraries.load(S+n+'.blend') as (a,b): b.objects=[x for x in a.objects if x.startswith(('Rig','Spider'))]
        for o in b.objects: sc.collection.objects.link(o); rigs+=[o] if o.type=='ARMATURE' else []
    CAM={'all':((9,9,-26),(0,7.6,-1),42),'front':((0,8,-30),(0,7.7,0),48),'top':((3,13.5,-9),(0,12.6,0),50),'face':((2.5,15.2,-7.5),(0,14,-1.6),50),'side':((28,8,-4),(0,7.4,-2),44),'back':((-7,13,10),(0,11.5,0),48),'leg':((7,3.4,-10),(.5,2.6,0),46),'hand':((6,4.5,-7),(2.7,2.4,-1),48)}
    im=[]
    for p in poses:
        pz,c=p.split(':')
        for r in rigs:
            for b in r.pose.bones: v=np.array(D[pz][b.name]); M=Matrix((cv@v[3:12].reshape(3,3).T).tolist()).to_4x4(); M.translation=Vector(cv@v[:3]); b.matrix_basis=b.bone.matrix_local.inverted()@M
        e,t,l=CAM[c]; view.shoot(sc,e,t,S+'s_.png',l); im.append(Image.open(S+'s_.png').convert('RGB'))
    w=Image.new('RGB',(600*min(len(im),4),760*((len(im)+3)//4)))
    for i,x in enumerate(im): w.paste(x,(i%4*600,i//4*760))
    w.save(S+'shots.png')
