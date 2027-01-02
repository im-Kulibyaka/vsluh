# снимки обеих сеток вместе: python shots.py <поза> ...
import sys; poses=sys.argv[1:]; sys.argv=['x']; from form import *
import bpy,view,json
from mathutils import Matrix,Vector
from PIL import Image
sc=view.scene(); D=json.load(open(S+'pose.json')); cv=np.array([[1,0,0],[0,0,-1],[0,1,0]],float); rigs=[]
for n in('skin','bones'):
    with bpy.data.libraries.load(S+n+'.blend') as (a,b): b.objects=[x for x in a.objects if x.startswith(('Rig','Spider'))]
    for o in b.objects: sc.collection.objects.link(o); rigs+= [o] if o.type=='ARMATURE' else []
CAM={'all':((13,13,-20),(0,8,-1),30),'maw':((2.6,8.6,-9.5),(0,7.5,-3),38),'side':((7,8.5,-8),(0,7.6,-3),48),'back':((9,13,9),(0,8.3,0),45),'low':((-9,3.5,-9),(-3,5,-2),36)}
for p in poses:
    pz,c=p.split(':')
    for r in rigs:
        for b in r.pose.bones: v=np.array(D[pz][b.name]); M=Matrix((cv@v[3:12].reshape(3,3).T).tolist()).to_4x4(); M.translation=Vector(cv@v[:3]); b.matrix_basis=b.bone.matrix_local.inverted()@M
    e,t,l=CAM[c]; view.shoot(sc,e,t,S+f's_{pz}_{c}.png',l)
im=[Image.open(S+'s_'+p.replace(':','_')+'.png').convert('RGB') for p in poses]; w=Image.new('RGB',(1800,700*((len(im)+1)//2)))
for i,x in enumerate(im): w.paste(x,(i%2*900,i//2*700))
w.save(S+'shots.png')
