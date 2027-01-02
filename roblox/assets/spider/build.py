import sys,numpy as np,time
sys.argv=['x']; from form import *
from scipy import sparse; from scipy.spatial import cKDTree
t0=time.time(); log=lambda *a:print(round(time.time()-t0,1),*a,flush=True)
BONES=[b for b in ['Hips','Spine','Chest','Maw','Shoulder','Upper','Elbow','Fore','Wrist','Prong1','Prong2','Prong3']]+[f'{n}{i}' for i in range(1,5) for n in('Jaw','Fang')]+[f'{n}{i}' for i in range(1,7) for n in('Coxa','Knuckle','Femur','Knee','Tibia','Toe')]+[f'Finger{i}{g}' for i in range(1,7) for g in(1,2,3)]
ID={b:i for i,b in enumerate(BONES)}; N=len(BONES)
link=[('Hips','Spine'),('Spine','Chest'),('Chest','Maw'),('Spine','Shoulder'),('Chest','Shoulder'),('Shoulder','Upper'),('Upper','Elbow'),('Elbow','Fore'),('Fore','Wrist'),('Hips','Chest')]
for i in(1,2,3): link+=[('Wrist',f'Prong{i}'),(f'Prong{i}',f'Prong{i%3+1}'),('Fore',f'Prong{i}')]
for i in range(1,5): link+=[('Maw',f'Jaw{i}'),(f'Jaw{i}',f'Fang{i}'),(f'Jaw{i}',f'Jaw{i%4+1}'),('Chest',f'Jaw{i}')]
for i in range(1,7):
    b='Hips' if i in(3,4) else 'Chest'
    link+=[(b,f'Coxa{i}'),('Spine',f'Coxa{i}'),(f'Coxa{i}',f'Knuckle{i}'),(f'Knuckle{i}',f'Femur{i}'),(f'Coxa{i}',f'Femur{i}'),(f'Femur{i}',f'Knee{i}'),(f'Knee{i}',f'Tibia{i}'),(f'Femur{i}',f'Tibia{i}'),(f'Tibia{i}',f'Toe{i}')]
    link+=[(f'Toe{i}',f'Finger{i}{g}') for g in(1,2,3)]+[(f'Tibia{i}',f'Finger{i}{g}') for g in(1,2,3)]
ADJ=np.eye(N,dtype=bool)
for a,b in link: ADJ[ID[a],ID[b]]=ADJ[ID[b],ID[a]]=True
def graph(n,f):
    e=np.concatenate([f[:,[0,1]],f[:,[1,2]],f[:,[2,0]]]); A=sparse.coo_matrix((np.ones(len(e)),(e[:,0],e[:,1])),(n,n)).tocsr(); A=((A+A.T)>0).astype(np.float32); return sparse.diags(1/np.maximum(np.asarray(A.sum(1)).ravel(),1))@A
def weights(v,f,tau=.2,it=10):
    D=np.full((len(v),N),9.,np.float32)
    for pr in prims:
        l,u=box(pr); s=np.all((v>l-1.2)&(v<u+1.2),1); j=ID[pr[0]]; D[s,j]=np.minimum(D[s,j],dist(pr,v[s]))
    b=D.argmin(1); m=D.min(1,keepdims=True); W=np.exp(-(D-m)/tau)*ADJ[b]; W/=W.sum(1,keepdims=True)
    G=graph(len(v),f)
    for _ in range(it): W=.5*W+.5*(G@W)
    return W.astype(np.float32)
def hashn(p,seed):
    p=p.astype(np.int64); h=(p[...,0]*374761393+p[...,1]*668265263+p[...,2]*2147483647+seed*1274126177)&0xffffffff; h=((h^(h>>13))*1274126177)&0xffffffff; return ((h^(h>>16))&0xffff)/65535.
def noise(x,seed=0):
    i=np.floor(x); u=x-i; u=u*u*(3-2*u); r=0
    for a in(0,1):
        for b in(0,1):
            for c in(0,1): r=r+hashn(i+np.array([a,b,c]),seed)*(u[:,0] if a else 1-u[:,0])*(u[:,1] if b else 1-u[:,1])*(u[:,2] if c else 1-u[:,2])
    return r*2-1
def fbm(x,s=0): return noise(x,s)*.55+noise(x*2.1,s+7)*.3+noise(x*4.3,s+13)*.15
def local(v,b): return (v-B[b]['p'])@B[b]['R']
LONG=['Upper','Fore']+[f'{n}{i}' for n in('Femur','Tibia') for i in range(1,7)]
def grp(W,names): return W[:,[ID[n] for n in names]].sum(1)
def detail(v,W): # рельеф: волокна мышц, складки натянутой кожи у суставов, вены
    d=np.zeros(len(v)); fib=np.zeros(len(v))
    for b in LONG:
        w=W[:,ID[b]]; s=w>.03; q=local(v[s],b); L=B[b]['s'][1]
        a=np.arctan2(q[:,2],q[:,0]); x=np.stack([np.cos(a)*4.2,np.sin(a)*4.2,q[:,1]*.42+ID[b]*9],1)
        n=noise(x,3)*.6+noise(x*np.array([2.2,2.2,1.5]),5)*.4; fib[s]+=w[s]*(1-np.abs(n)*2)
        t=np.abs(q[:,1])/(L/2); fold=np.sin(q[:,1]*15+noise(q*2.2,9)*2.4)*np.exp(-((t-1)/.13)**2); d[s]+=w[s]*fold*.022
    d+=-np.maximum(-fib,0)*.035+np.maximum(fib,0)*.018
    body=grp(W,['Hips','Spine','Chest','Maw','Shoulder']); q=v*np.array([1.2,1.6,5.5]); d+=body*(1-np.abs(noise(q,21))*2)*.02
    ve=np.abs(fbm(v*.85+noise(v*1.7,31)[:,None]*.35,33)); vein=np.exp(-(ve/.035)**2)*np.clip(fbm(v*.5,41)*2+.7,0,1); d+=vein*.035
    d+=noise(v*9,51)*.006
    return d,fib,vein
def normals(v,f):
    n=np.cross(v[f[:,1]]-v[f[:,0]],v[f[:,2]]-v[f[:,0]]); o=np.zeros_like(v)
    for k in range(3): np.add.at(o,f[:,k],n)
    return o/np.maximum(np.linalg.norm(o,axis=1,keepdims=True),1e-9)
C=lambda r,g,b:np.array([r,g,b])/255.
def mix(a,b,t): t=np.clip(t,0,1)[:,None]; return a*(1-t)+b*t
def paint(v,W,fib,vein):
    n=fbm(v*.7,61)*.5+.5; c=mix(np.tile(C(198,176,156),(len(v),1)),C(158,140,130),n*1.1); c=mix(c,C(126,88,84),np.clip(-fib,0,1)*.5); c=mix(c,C(214,196,176),np.clip(fib,0,1)*.25)
    c=mix(c,C(150,84,78),grp(W,['Shoulder','Elbow']+[f'{n}{i}' for n in('Knuckle','Knee') for i in range(1,7)])*.55*(.6+.6*n))
    c=mix(c,C(104,62,84),vein*.75); c=mix(c,C(120,96,92),np.clip((7.3-v[:,1])/1.2,0,1)*grp(W,['Hips','Spine','Chest'])*.6)
    for i in range(1,7):
        q=local(v,f'Tibia{i}')[:,1]/B[f'Tibia{i}']['s'][1]; w=W[:,ID[f'Tibia{i}']]+grp(W,[f'Toe{i}']+[f'Finger{i}{g}' for g in(1,2,3)]); c=mix(c,C(58,42,42),w*np.clip((q+.12)/.55,0,1)*.9)
    m=B['Maw']['p']; r=np.linalg.norm((v-m)*V(1,1,0),axis=1); jaw=grp(W,['Maw']+[f'Jaw{i}' for i in range(1,5)]+[f'Fang{i}' for i in range(1,5)])
    front=np.zeros(len(v)); nn=paint.n; cen=(m+V(0,0,-2.6)-v); cen/=np.linalg.norm(cen,axis=1,keepdims=True); front=np.clip((nn*cen).sum(1)*1.4-.15,0,1)
    c=mix(c,C(122,30,30),front*jaw*.95); hole=np.clip((.85-r)/.25,0,1)*(v[:,2]<-2.0); c=mix(c,C(46,8,10),hole*jaw)
    pr=grp(W,['Wrist','Prong1','Prong2','Prong3']); c=mix(c,C(132,40,36),pr*.7); return np.clip(c,0,1)
# --- твёрдые части: когти, клыки, зубы, доли шипа
def cone(path,rad,sides=8,groove=0,flat=1.):
    path=np.array(path); k=len(path); tg=np.gradient(path,axis=0); tg/=np.linalg.norm(tg,axis=1,keepdims=True); r=np.cross(tg[0],V(.31,.52,.79)); r/=np.linalg.norm(r); vs=[];fs=[]
    for i in range(k):
        r=r-tg[i]*(r@tg[i]); r/=np.linalg.norm(r); u=np.cross(tg[i],r)
        for s in range(sides): a=s/sides*2*np.pi; q=rad[i]*(1+groove*np.cos(a*3)); vs.append(path[i]+r*np.cos(a)*q+u*np.sin(a)*q*flat)
    for i in range(k-1):
        for s in range(sides): a,b,c,d=i*sides+s,i*sides+(s+1)%sides,(i+1)*sides+(s+1)%sides,(i+1)*sides+s; fs+=[(a,b,c),(a,c,d)]
    return np.array(vs),np.array(fs)
def hard():
    out=[] # v,f,кость,вид
    for i in range(1,7):
        for g in(1,2,3):
            b=f'Finger{i}{g}'; L=B[b]['s'][1]; down=B[b]['R'].T@V(0,1,0); down[1]=0; down/=np.linalg.norm(down)+1e-6; T=np.linspace(0,1,6); r0=.1 if i>4 else .15
            out.append((*cone([at(b,*(down*(np.sin(t*np.pi)*.16*(1 if i<5 else .7))+V(0,-L*.1+t*L*.61,0))) for t in T],r0*(1-T**1.6)+.008),b,0))
    m=B['Maw']['p']
    for i in range(1,5):
        b=f'Fang{i}'; L=B[b]['s'][1]; inn=B[b]['R'].T@(m-B[b]['p']); inn[1]=0; inn/=np.linalg.norm(inn); T=np.linspace(0,1,9)
        out.append((*cone([at(b,*(-inn*np.sin(t*np.pi)*.18+V(0,-L*.48+t*L*1.02,0))) for t in T],.2*(1-T**1.5)+.008,10),b,1))
        j=f'Jaw{i}'; J=B[j]['s'][1]; o=B[j]['R'].T@(m-B[j]['p']); o[1]=0; o/=np.linalg.norm(o); sd=np.cross(o,V(0,1,0))
        for y,s,h in((-.2,.17,.34),(-.2,-.17,.34),(.1,.14,.42),(.1,-.14,.42),(.36,.1,.36),(.36,-.1,.36)): T=np.linspace(0,1,4); out.append((*cone([at(j,*(o*(.14+t*h)+sd*s*(1+t*.4)+V(0,J*y-t*.1,0))) for t in T],.075*(1-T)+.006,6),j,1))
    for k in range(16): a=(k+.5)/16*2*np.pi; d=V(np.cos(a),np.sin(a),0); T=np.linspace(0,1,4); out.append((*cone([m+d*(.72-t*.36)+V(0,0,-.95-t*.1+.12*(k%2)) for t in T],.085*(1-T)+.006,6),'Maw',1))
    for i in(1,2,3): # доля конуса: снаружи ребристая, внутри два плоских среза
        b=f'Prong{i}'; L=6.; ys=np.array([0,.35,.8,1.5,2.4,3.4,4.4,5.3,6.]); rr=.66*np.array([.92,1,.98,.86,.7,.51,.32,.15,.012]); A=np.radians(np.linspace(-58,58,9)); vs=[];fs=[]; n=len(A)+1
        for y,r in zip(ys,rr):
            for q,a in enumerate(A): z=r*(1-.07*(q%2)); vs.append(at(b,z*np.cos(a),y,z*np.sin(a)))
            vs.append(at(b,r*.03,y,0))
        for y in range(len(ys)-1):
            for s in range(n): a_,b_,c_,d_=y*n+s,y*n+(s+1)%n,(y+1)*n+(s+1)%n,(y+1)*n+s; fs+=[(a_,c_,b_),(a_,d_,c_)]
        for s in range(1,n-1): fs.append((0,s,s+1))
        out.append((np.array(vs),np.array(fs),b,2))
    return out
def paint_hard(v,b,kind):
    q=local(v,b); L=B[b]['s'][1]; t=np.clip(q[:,1]/L+.5,0,1); n=fbm(v*3.,71)*.5+.5
    if kind==0: return mix(np.tile(C(44,34,32),(len(v),1)),C(12,10,10),t)*(.8+.5*n[:,None])
    if kind==1: return mix(mix(np.tile(C(112,70,48),(len(v),1)),C(222,208,176),t*1.8 if 'Fang' in b else n+.2),C(150,120,90),n*.4)
    t=np.clip(q[:,1]/6,0,1); st=noise(np.stack([np.arctan2(q[:,2],q[:,0])*5,q[:,1]*.5,q[:,1]*0],1),81)*.5+.5
    c=mix(np.tile(C(118,54,42),(len(v),1)),C(214,200,168),t*5-.15); c=mix(c,C(120,92,70),st*.55); inner=(np.hypot(q[:,0],q[:,2])<.3*(1-t)); return mix(c,C(120,34,30),inner*.7)
