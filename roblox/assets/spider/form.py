# Слой формы (мышцы и кости) -> поле расстояний -> гладкая кожа поверх. Координаты как в игре: Y вверх, вперёд -Z
import json,sys,numpy as np
from skimage import measure
S=__import__('os').path.dirname(__import__('os').path.abspath(__file__))+'/'
P=json.load(open(S+'pose.json'))['bind']
B={k:dict(p=np.array(v[:3]),R=np.array(v[3:12]).reshape(3,3).T,s=np.array(v[12:])) for k,v in P.items()}
def at(b,x,y,z): return B[b]['p']+B[b]['R']@np.array([x,y,z],float)
prims=[] # (кость, вид, данные, смягчение)
def cap(bone,a,b,ra,rb,k=.22): prims.append((bone,'c',(np.array(a,float),np.array(b,float),ra,rb),k))
def ell(bone,c,r,k=.3,R=np.eye(3)): prims.append((bone,'e',(np.array(c,float),np.array(r,float),R),k))
V=lambda *a:np.array(a,float)
# --- туловище
ell('Chest',V(0,7.5,-1.35),V(1.3,1.18,1.55)); ell('Spine',V(0,7.5,.45),V(.7,.66,1.5)); ell('Hips',V(0,7.5,2.0),V(1.1,.84,1.0))
for s in(-1,1):
    for i in range(6): # рёбра
        z=-2.35+i*.47; w=1.36-.09*max(0,i-2)-.05*max(0,1-i)
        pts=[V(s*.25,8.62-.03*i,z+.28),V(s*w*.78,8.3,z+.16),V(s*w*1.0,7.62,z),V(s*w*.86,6.88,z-.16),V(s*.3,6.5+.07*i,z-.3)]
        for a,b in zip(pts,pts[1:]): cap('Chest' if z<-.6 else 'Spine',a,b,.13,.13,.07)
    cap('Chest',V(s*.35,6.5,-2.6),V(s*.75,6.75,-1.1),.34,.25) # грудные
    cap('Spine',V(s*.3,8.35,-1),V(s*.28,8.15,2.2),.27,.24,.15) # длинные мышцы спины
    cap('Hips',V(s*.55,8.1,1.6),V(s*.85,7.5,2.3),.38,.42) # таз
for i in range(11): # позвонки
    z=-2.5+i*.52; y=8.68-.012*(i-3)**2; b='Chest' if z<-.7 else 'Spine' if z<1.2 else 'Hips'
    cap(b,V(0,y-.1,z),V(0,y+.2,z+.14),.19,.06,.1)
# --- конечности
def limb(i):
    arm=i>4; f=.74 if arm else 1.0
    c,fe,ti=f'Coxa{i}',f'Femur{i}',f'Tibia{i}'
    C,F,T=B[c]['s'][1],B[fe]['s'][1],B[ti]['s'][1]
    body='Hips' if i in(3,4) else 'Chest'
    h=at(c,0,-C/2,0); inn=V(h[0]*.45,7.7,h[2]*.8)
    cap(body,inn,h,.72*f,.6*f,.4)
    cap(c,h,at(c,0,C/2,0),.58*f,.46*f,.3)
    # мышца сзади-сверху тянется от тела через сустав
    R=B[fe]['R']; up=R.T@V(0,1,0); up[1]=0; up/=np.linalg.norm(up)+1e-6; sd=np.cross(up,V(0,1,0))
    q=lambda b,y,o: at(b,*(o+V(0,y,0)))
    cap(fe,q(fe,-F/2,0*up),q(fe,F/2,0*up),.4*f,.26*f,.2)
    ell(fe,q(fe,-F*.17,up*.2*f),V(.4*f,F*.33,.42*f),.16,R)          # передняя
    ell(fe,q(fe,-F*.16,-up*.16*f+sd*.14*f),V(.25*f,F*.28,.25*f),.12,R) # задняя
    ell(fe,q(fe,-F*.14,-up*.1*f-sd*.22*f),V(.24*f,F*.26,.24*f),.12,R)
    cap(fe,q(fe,F*.12,up*.2*f),q(fe,F*.5,up*.24*f),.11*f,.13*f,.1)     # сухожилие к колену
    n=f'Knuckle{i}'; k=f'Knee{i}'; t=f'Toe{i}'
    ell(n,B[n]['p'],V(.43,.43,.43)*f,.2); cap(n,B[n]['p'],B[n]['p']+V(0,-.62*f,0),.2*f,.03,.1); ell(k,B[k]['p'],V(.36,.36,.36)*f,.18)
    cap(k,B[k]['p'],B[k]['p']+R@(up*.34*f),.22*f,.12*f,.1)             # чашечка
    R=B[ti]['R']; u2=R.T@V(0,1,0); u2[1]=0; u2=u2/(np.linalg.norm(u2)+1e-6); s2=np.cross(u2,V(0,1,0))
    cap(ti,q(ti,-T/2,0*up),q(ti,T/2,0*up),.27*f,.15*f,.18)
    ell(ti,q(ti,-T*.27,-u2*.15*f+s2*.08*f),V(.26*f,T*.2,.27*f),.14,R)  # икра
    ell(ti,q(ti,-T*.25,-u2*.1*f-s2*.14*f),V(.2*f,T*.18,.22*f),.12,R)
    cap(ti,q(ti,-T*.42,u2*.2*f),q(ti,T*.3,u2*.12*f),.1*f,.06*f,.08)    # кость голени
    cap(ti,q(ti,-T*.05,-u2*.16*f),q(ti,T*.5,-u2*.17*f),.07*f,.09*f,.08) # ахиллово
    ell(t,B[t]['p'],V(.27,.27,.27)*(.8 if arm else 1.1),.16)
    for g in(1,2,3):
        b=f'Finger{i}{g}'; L=B[b]['s'][1]
        cap(b,at(b,0,-L/2,0),at(b,0,-L*.02,0),.15 if arm else .2,.11 if arm else .15,.12)
        ell(b,at(b,0,-L*.06,0),V(.13,.13,.13) if arm else V(.18,.18,.18),.07)
for i in range(1,7): limb(i)
# --- верхняя рука
sh=B['Shoulder']['p']; ell('Shoulder',sh,V(.86,.82,.86),.35)
for x,z in((-.85,-1.0),(.85,-1.0),(-.8,1.5),(.8,1.5)): cap('Spine' if z>0 else 'Chest',V(x,8.0,z),sh+V(x*.3,.25,z*.15),.36,.42,.35)
U,F=B['Upper']['s'][1],B['Fore']['s'][1]
def up_arm():
    cap('Upper',at('Upper',0,-U/2,0),at('Upper',0,U/2,0),.56,.38,.25)
    R=B['Upper']['R']
    for a,y,l,r in((.3,-.14,.3,.42),(2.2,-.08,.3,.38),(4.2,-.18,.3,.4),(5.3,.02,.24,.3)):
        ell('Upper',at('Upper',np.cos(a)*.3,U*y,np.sin(a)*.3),V(r,U*l,r),.12,R)
    ell('Elbow',B['Elbow']['p'],V(.5,.5,.5),.2); cap('Elbow',B['Elbow']['p'],B['Elbow']['p']+V(0,.25,.6),.3,.1,.14)
    R=B['Fore']['R']; cap('Fore',at('Fore',0,-F/2,0),at('Fore',0,F/2,0),.4,.3,.2)
    for a,y,l,r in((.9,-.2,.24,.33),(2.9,-.17,.26,.34),(4.9,-.22,.22,.34)): ell('Fore',at('Fore',np.cos(a)*.24,F*y,np.sin(a)*.24),V(r,F*l,r),.12,R)
    for a in(0.4,2.5,4.6): cap('Fore',at('Fore',np.cos(a)*.3,F*-.05,np.sin(a)*.3),at('Fore',np.cos(a)*.36,F*.5,np.sin(a)*.36),.08,.1,.08) # сухожилия к шипу
up_arm()
ell('Wrist',B['Wrist']['p'],V(.62,.62,.62),.22)
way=sum(B[f'Prong{i}']['R'][:,1] for i in(1,2,3)); way/=np.linalg.norm(way)
for i in(1,2,3): # мясистые валики у основания долей и перепонки между ними
    b=f'Prong{i}'; cap(b,at(b,.5,-.25,0),at(b,.6,.95,0),.34,.13,.2)
    for s in(-1,1): cap(b,at(b,.42,-.1,s*.34),at(b,.42,.65,s*.46),.2,.08,.14)
# --- пасть
m=B['Maw']['p']; cap('Maw',V(0,7.45,-2.1),m+V(0,0,-.35),1.06,.92,.35)
for i in range(1,5): # каждая челюсть сама по себе: перепонок нет, сминаться нечему
    b,f=f'Jaw{i}',f'Fang{i}'; L=B[b]['s'][1]; out=B[b]['p']-m; out[2]=0; out/=np.linalg.norm(out); R=B[b]['R']; lo=R.T@out; lo[1]=0; lo/=np.linalg.norm(lo); sd=np.cross(lo,V(0,1,0)); J=lambda y,o: at(b,*(o+V(0,y*L,0)))
    root=J(-.5,0*lo); cap('Maw',m+out*.55+V(0,0,.1),root*.8+(m+out*.55)*.2,.44,.36,.25)
    cap(b,root,J(.5,0*lo),.34,.22,.16); ell(b,J(-.16,lo*.16),V(.27,L*.3,.25),.12,R)          # жевательная мышца
    for s in(-1,1):
        cap(b,J(-.42,sd*s*.2-lo*.06),J(.46,sd*s*.17-lo*.08),.15,.1,.08)                       # дёсны двумя валиками
        cap(b,J(-.35,lo*.26+sd*s*.14),J(.45,lo*.17+sd*s*.05),.06,.05,.06)                     # сухожилия снаружи
    cap(b,J(.3,lo*.16),J(.52,lo*.34),.13,.03,.08)                                             # костный отросток
    cap(f,at(f,0,-L/2,0),at(f,0,-L*.16,0),.3,.22,.14)
    for k in range(3): cap('Maw',m+out*(1.02-.02*k)+V(0,0,.55-.34*k),m+out*(1.1-.02*k)+V(0,0,.45-.34*k),.1,.05,.1)
for k in range(28): # складки губы вокруг глотки
    a=k/28*2*np.pi; d=V(np.cos(a),np.sin(a),0); cap('Maw',m+d*.72+V(0,0,-.72),m+d*1.0+V(0,0,-.2),.1,.07,.07)
rng=np.random.default_rng(7); WARTS=[]
for c,b,r,n in((V(0,8.0,2.2),'Hips',1.0,9),(V(.9,7.9,-.7),'Chest',.55,6),(V(-.95,7.6,-1.2),'Chest',.5,5),(V(.6,8.2,1.0),'Spine',.5,5)):
    for _ in range(n):
        d=rng.normal(size=3); d[1]=abs(d[1]); d/=np.linalg.norm(d); WARTS.append((c+d*r*np.array([.9,.62,1]),rng.uniform(.07,.17),b))
for i in range(1,7):
    for _ in range(4):
        y=rng.uniform(-.35,.25); a=rng.uniform(0,6.28); s=B[f'Femur{i}']['s'][1]; WARTS.append((at(f'Femur{i}',np.cos(a)*.42*(.74 if i>4 else 1),y*s,np.sin(a)*.42*(.74 if i>4 else 1)),rng.uniform(.06,.12),f'Femur{i}'))
for c,r,b in WARTS: ell(b,c,V(r,r,r),.08)
HOLES=[(m+V(0,0,-1.0),V(.66,.66,1.35))]
def dist(pr,X):
    _,kind,d,_=pr
    if kind=='c':
        a,b,ra,rb=d; ab=b-a; h=np.clip(((X-a)@ab)/(ab@ab),0,1); return np.linalg.norm(X-a-h[...,None]*ab,axis=-1)-(ra+(rb-ra)*h)
    c,r,R=d; q=(X-c)@R; k0=np.linalg.norm(q/r,axis=-1); k1=np.linalg.norm(q/(r*r),axis=-1); return k0*(k0-1)/np.maximum(k1,1e-6)
def box(pr):
    _,kind,d,_=pr
    if kind=='c': a,b,ra,rb=d; r=max(ra,rb); return np.minimum(a,b)-r,np.maximum(a,b)+r
    c,r,R=d; e=np.sqrt(((R*r)**2).sum(1)); return c-e,c+e
LO,HI=V(-10.4,-.9,-9.6),V(10.4,16.6,8.9)
def field(h):
    n=np.ceil((HI-LO)/h).astype(int); D=np.full(n,.6,np.float32); ax=[LO[i]+h*np.arange(n[i]) for i in range(3)]
    for pr in prims:
        k=pr[3]; l,u=box(pr); m=k+3*h+.05
        i0=np.maximum(((l-m-LO)/h).astype(int),0); i1=np.minimum(((u+m-LO)/h).astype(int)+2,n)
        sl=tuple(slice(a,b) for a,b in zip(i0,i1)); X=np.stack(np.meshgrid(*[ax[i][sl[i]] for i in range(3)],indexing='ij'),-1)
        d=dist(pr,X).astype(np.float32); o=D[sl]; e=np.maximum(k-np.abs(o-d),0)/k; D[sl]=np.minimum(o,d)-e*e*k*.25
    for c,r in HOLES:
        l,u=c-r-.4,c+r+.4; i0=np.maximum(((l-LO)/h).astype(int),0); i1=np.minimum(((u-LO)/h).astype(int)+2,n)
        sl=tuple(slice(a,b) for a,b in zip(i0,i1)); X=np.stack(np.meshgrid(*[ax[i][sl[i]] for i in range(3)],indexing='ij'),-1)
        d=-dist((0,'e',(c,r,np.eye(3)),0),X); o=D[sl]; e=np.maximum(.15-np.abs(o-d),0)/.15; D[sl]=np.maximum(o,d)+e*e*.15*.25
    return D
def skin(h,relax):
    from scipy import sparse
    from scipy.ndimage import gaussian_filter
    D=field(h); v,f,_,_=measure.marching_cubes(D,0,spacing=(h,)*3); v=v+LO
    if np.einsum('ij,ij->i',v[f[:,0]],np.cross(v[f[:,1]],v[f[:,2]])).sum()<0: f=f[:,::-1]
    # только один большой кусок
    from scipy.sparse.csgraph import connected_components
    n=len(v); e=np.concatenate([f[:,[0,1]],f[:,[1,2]],f[:,[2,0]]]); A=sparse.coo_matrix((np.ones(len(e)),(e[:,0],e[:,1])),(n,n)).tocsr(); A=((A+A.T)>0).astype(float)
    c,l=connected_components(A); cnt=np.bincount(l); print('куски',sorted(cnt)[-6:],'вершин',n,[v[l==q].mean(0).round(2).tolist() for q in np.argsort(-cnt)[1:3] if cnt[q]>200])
    keep=l==cnt.argmax(); idx=np.cumsum(keep)-1; f=idx[f[keep[f[:,0]]]]; v=v[keep]; A=A[keep][:,keep]
    W=sparse.diags(1/np.asarray(A.sum(1)).ravel())@A
    for _ in range(relax): # натяжение кожи без потери объёма
        v=v+.5*(W@v-v); v=v-.52*(W@v-v)
    return v,f
if __name__=='__main__':
    h=float(sys.argv[1]); v,f=skin(h,int(sys.argv[2])); np.savez(S+sys.argv[3],v=v.astype(np.float32),f=f.astype(np.int32)); print(len(v),len(f),v.min(0),v.max(0))
