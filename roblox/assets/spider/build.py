import sys,numpy as np,time
sys.argv=['x']; from form import *
from scipy import sparse; from scipy.spatial import cKDTree
t0=time.time(); log=lambda *a:print(round(time.time()-t0,1),*a,flush=True)
BONES=[b for b in ['Hips','Spine','Chest','Maw','Shoulder','Upper','Elbow','Fore','Wrist','Prong1','Prong2','Prong3']]+[f'{n}{i}' for i in range(1,5) for n in('Jaw','Fang')]+[f'{n}{i}' for i in range(1,7) for n in('Coxa','Knuckle','Femur','Knee','Tibia','Toe')]+[f'Finger{i}{g}' for i in range(1,7) for g in(1,2,3)]
ID={b:i for i,b in enumerate(BONES)}; N=len(BONES)
link=[('Hips','Spine'),('Spine','Chest'),('Chest','Maw'),('Spine','Shoulder'),('Chest','Shoulder'),('Shoulder','Upper'),('Upper','Elbow'),('Elbow','Fore'),('Fore','Wrist'),('Hips','Chest')]
for i in(1,2,3): link+=[('Wrist',f'Prong{i}'),('Fore',f'Prong{i}')]
for i in range(1,5): link+=[('Maw',f'Jaw{i}'),(f'Jaw{i}',f'Fang{i}'),('Maw',f'Maw')]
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
    d+=noise(v*9,51)*.006+(1-np.abs(noise(v*5.5,53))*2)*.007
    # рваные места: кожа разошлась, под ней мышца
    t=fbm(v*np.array([.95,.95,.8])+3.7,91); op=np.clip(grp(W,['Hips','Spine','Chest','Shoulder','Upper','Fore']+[f'{n}{i}' for n in('Femur','Coxa') for i in range(1,7)]),0,1)
    tear=np.clip((t-.31)/.05,0,1)*op; rim=np.exp(-((t-.29)/.03)**2)*op; st=np.sin(v[:,0]*19+v[:,2]*23+v[:,1]*9+noise(v*3,95)*3)
    d+=-tear*.05+rim*.04+tear*st*.016; detail.tear,detail.rim=tear,rim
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
    st=np.sin(v[:,0]*19+v[:,2]*23+v[:,1]*9+noise(v*3,95)*3)*.5+.5; c=mix(c,mix(np.tile(C(58,12,14),(len(v),1)),C(116,40,36),st),detail.tear); c=mix(c,C(112,58,54),detail.rim*.7)
    wart=np.zeros(len(v))
    for cc,r_,_ in WARTS: wart=np.maximum(wart,np.exp(-(np.linalg.norm(v-cc,axis=1)/(r_*1.25))**4))
    c=mix(c,C(196,170,104),wart*.75); paint.wart=wart
    sp=np.clip(noise(v*6.5,63)*3-1.1,0,1); c=mix(c,C(104,82,74),sp*.5)
    m=B['Maw']['p']; r=np.linalg.norm((v-m)*V(1,1,0),axis=1); jaw=grp(W,['Maw']+[f'Jaw{i}' for i in range(1,5)]+[f'Fang{i}' for i in range(1,5)])
    front=np.zeros(len(v)); nn=paint.n; cen=(m+V(0,0,-2.6)-v); cen/=np.linalg.norm(cen,axis=1,keepdims=True); front=np.clip((nn*cen).sum(1)*1.4-.15,0,1)
    for i in range(1,5):
        o=B[f'Jaw{i}']['p']-m; o[2]=0; o/=np.linalg.norm(o); w=W[:,ID[f'Jaw{i}']]+W[:,ID[f'Fang{i}']]; front=np.maximum(front*(1-w),np.clip(.35-(nn@o)*1.2,0,1)*w)
    c=mix(c,C(126,30,32),front*jaw*.95); hole=np.clip((.85-r)/.25,0,1)*(v[:,2]<-2.0); c=mix(c,C(46,8,10),hole*jaw)
    paint.wet=np.clip(front*jaw+hole*jaw+detail.tear*.45+wart*.6,0,1); pr=grp(W,['Wrist','Prong1','Prong2','Prong3']); c=mix(c,C(132,40,36),pr*.7); return np.clip(c,0,1)
# --- твёрдые части: когти, клыки, зубы, доли шипа
def cone(path,rad,sides=8,groove=0,flat=1.):
    path=np.array(path); k=len(path); tg=np.gradient(path,axis=0); tg/=np.linalg.norm(tg,axis=1,keepdims=True); r=np.cross(tg[0],V(.31,.52,.79)); r/=np.linalg.norm(r); vs=[];fs=[]
    for i in range(k):
        r=r-tg[i]*(r@tg[i]); r/=np.linalg.norm(r); u=np.cross(tg[i],r)
        for s in range(sides): a=s/sides*2*np.pi; q=rad[i]*(1+groove*np.cos(a*3)); vs.append(path[i]+r*np.cos(a)*q+u*np.sin(a)*q*flat)
    for i in range(k-1):
        for s in range(sides): a,b,c,d=i*sides+s,i*sides+(s+1)%sides,(i+1)*sides+(s+1)%sides,(i+1)*sides+s; fs+=[(a,b,c),(a,c,d)]
    return np.array(vs),np.array(fs)
def ball(c,r,b,k,sq=V(1,1,1)):
    vs=[];fs=[];A,E=8,6
    for e in range(E+1):
        for a in range(A): p=e/E*np.pi; q=a/A*2*np.pi; vs.append(c+r*sq*V(np.sin(p)*np.cos(q),np.cos(p),np.sin(p)*np.sin(q)))
    for e in range(E):
        for a in range(A): p,q,s,t=e*A+a,e*A+(a+1)%A,(e+1)*A+(a+1)%A,(e+1)*A+a; fs+=[(p,q,s),(p,s,t)]
    vs=np.array(vs); fs=np.array(fs); ok=[len({tuple(np.round(vs[i],5)) for i in f})==3 for f in fs]; return vs,fs[ok],b,k
def horn(a,d,n,L,r,b,k,sides=6,seg=5,bend=.25): # шип из точки a вдоль d, загнут к n
    T=np.linspace(0,1,seg); return (*cone([a-d*L*.12+d*t*L+n*(t**2)*L*bend for t in T],r*(1-T**1.3)+.006,sides),b,k)
def plate(c,R,r,b,k): # костяная пластина: купол с ребром и рваным краем. R: столбцы - вбок, вдоль, наружу
    vs=[c+R@V(0,0,r[2])];fs=[];A=12
    for j,q in enumerate((.35,.7,1.,.93)):
        for a in range(A):
            t=a/A*2*np.pi; x,y=np.cos(t),np.sin(t); e=q*(1+(.09*(a%2) if j>1 else 0)); h=r[2]*(1-q*q*.95)*(1 if j<3 else -.1)+.05*np.exp(-(x*5)**2)*(j<2); vs.append(c+R@V(x*e*r[0],y*e*r[1],h-(.07 if j==3 else 0)))
    for a in range(A): fs.append((0,1+a,1+(a+1)%A))
    for j in range(3):
        for a in range(A): p,q,s,t=1+j*A+a,1+j*A+(a+1)%A,1+(j+1)*A+(a+1)%A,1+(j+1)*A+a; fs+=[(p,t,s),(p,s,q)]
    return np.array(vs),np.array(fs),b,k
def perp(b,way): u=B[b]['R'].T@way; u[1]=0; return u/(np.linalg.norm(u)+1e-6)
def hard():
    rg=np.random.default_rng(3); out=[]; UP=V(0,1,0)
    for i in range(1,7):
        f=.74 if i>4 else 1
        for g in(1,2,3):
            b=f'Finger{i}{g}'; L=B[b]['s'][1]; down=perp(b,UP); T=np.linspace(0,1,7); r0=.1 if i>4 else .15
            out.append((*cone([at(b,*(down*(np.sin(t*np.pi)*.16*(1 if i<5 else .7))+V(0,-L*.1+t*L*.61,0))) for t in T],r0*(1-T**1.6)+.008),b,0))
            out.append(horn(at(b,*(down*r0*.8+V(0,-L*.3,0))),B[b]['R']@down,-B[b]['R'][:,1],.2,.05,b,0,4,3))
        fe,ti,k=f'Femur{i}',f'Tibia{i}',f'Knee{i}'; U=perp(fe,UP); O=B[fe]['R']@U; Y=B[fe]['R'][:,1]
        X=np.cross(Y,O); n=O*.8+Y*.6; n/=np.linalg.norm(n); ax=np.cross(n,X); out.append(plate(B[k]['p']+n*.25*f,np.stack([X,ax,n],1),(.36*f,.46*f,.2*f),k,3)) # наколенник
        out.append(horn(B[k]['p']+n*.36*f,n,-Y,.75*f,.13*f,k,0,7,6,.35))
        L=B[fe]['s'][1]; out.append(plate(at(fe,*(U*.42*f+V(0,L*.03,0))),np.stack([X,Y,O],1),(.24*f,.62*f,.12*f),fe,3))
        for b,cnt,r in((fe,7,.4),(ti,11,.22)): # жёсткие шипики вдоль ног
            L=B[b]['s'][1]; u0=perp(b,UP if b==fe else O); s0=np.cross(u0,UP)
            for q in range(cnt):
                y=-.34+.72*(q+.5)/cnt; a=rg.uniform(-1.3,1.3); d=u0*np.cos(a)+s0*np.sin(a); w=(r-.16*(y+.3) if b==fe else r-.1*(y+.3))*f; out.append(horn(at(b,*(d*w+V(0,y*L,0))),B[b]['R']@(d*.8+V(0,.6,0)),B[b]['R'][:,1],rg.uniform(.22,.46)*f,.04,b,0,4,4))
    for i in range(13): # гребень
        z=-2.35+i*.45; y=8.72-.016*(i-4)**2; b='Chest' if z<-.7 else 'Spine' if z<1.2 else 'Hips'
        if -.35<z<1.6 and i%2: continue
        h=.55+.45*np.sin(i/12*np.pi) if not -.5<z<1.4 else .3
        out.append(horn(V(0,y,z),V(0,.86,.5),V(0,-.3,1),h,.13,b,3,7,6,.4))
        for s in(-1,1): out.append(horn(V(s*.42,y-.16,z+.1),V(s*.6,.7,.4),V(0,0,1),h*.45,.07,b,3,5,4,.3))
    for s in(-1,1):
        for z,b in((-1.5,'Chest'),(-.75,'Chest'),(1.9,'Hips')): n=V(s*.75,.66,0); out.append(plate(V(s*.93,8.13,z)+n*.02,np.stack([V(0,0,1),np.cross(n,V(0,0,1)),n],1),(.36,.42,.13),b,3))
    e=B['Elbow']['p']; n=V(0,.35,.94); out.append(plate(e+n*.36,np.stack([V(1,0,0),np.cross(n,V(1,0,0)),n],1),(.42,.5,.24),'Elbow',3)); out.append(horn(e+n*.5,n,V(0,-1,0),1.2,.18,'Elbow',0,8,7,.3))
    for b in('Upper','Fore'):
        L=B[b]['s'][1]
        for q in range(9): a=rg.uniform(0,6.28); d=V(np.cos(a),0,np.sin(a)); y=rg.uniform(-.3,.36); out.append(horn(at(b,*(d*(.5-.2*y if b=='Upper' else .4-.1*y)+V(0,y*L,0))),B[b]['R']@(d*.8+V(0,.6,0)),B[b]['R'][:,1],rg.uniform(.25,.5),.05,b,0,4,4))
    m=B['Maw']['p']
    for i in range(1,5):
        b=f'Fang{i}'; L=B[b]['s'][1]; inn=perp(b,m-B[b]['p']); T=np.linspace(0,1,10)
        out.append((*cone([at(b,*(-inn*np.sin(t*np.pi)*.18+V(0,-L*.48+t*L*1.08,0))) for t in T],.2*(1-T**1.5)+.008,10),b,1))
        j=f'Jaw{i}'; J=B[j]['s'][1]; o_=m-B[j]['p']; o_[2]=0; o=perp(j,o_); sd=np.cross(o,UP)
        for q in range(7):
            y=-.34+.13*q
            for s in(-1,1): h=rg.uniform(.26,.5)*(1-.25*abs(q-3)/3); T=np.linspace(0,1,5); out.append((*cone([at(j,*(o*(.1+t*h)+sd*s*(.17+.09*t)+V(0,J*y+(.02*s-.14*t),0))) for t in T],.07*(1-T**1.4)+.006,6),j,1))
        d=-B[j]['R']@o; out.append(horn(at(j,*(-o*.3+V(0,J*.44,0))),d,B[j]['R'][:,1],.5,.1,j,0,6,5,.3))
    for ring,(n,r,z,h) in enumerate(((18,.72,-.9,.42),(14,.64,-.5,.34),(11,.58,-.1,.28))): # три круга зубов вглубь глотки
        for k in range(n): a=(k+.5*ring)/n*2*np.pi; d=V(np.cos(a),np.sin(a),0); T=np.linspace(0,1,5); out.append((*cone([m+d*(r+.05-t*h)+V(0,0,z+.14*(k%2)+t*t*.16) for t in T],.08*(1-T**1.4)+.006,6),'Maw',1))
    T=np.linspace(0,1,12); out.append((*cone([m+V(.06*np.sin(t*9),-.28-.12*np.sin(t*3),.35-t*1.75) for t in T],np.array([.26,.27,.27,.26,.24,.22,.2,.17,.14,.11,.07,.01]),9,0,.6),'Maw',4)) # язык
    for s in(-1,1): # глаза: чёрные грозди по бокам над пастью
        for x,y,z,r in((.42,1.06,-.15,.17),(.74,.86,-.1,.13),(.3,1.13,.24,.12),(.66,1.0,.22,.15),(.95,.68,.12,.1),(.9,.82,.4,.09),(.5,1.14,.52,.08)):
            out.append(ball(m+V(s*x,y,z),r,'Maw',5))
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
    if kind==3: return mix(mix(np.tile(C(176,160,130),(len(v),1)),C(96,72,58),n*1.2),C(70,40,34),np.clip(noise(v*7,73)*2,0,1)*.6)
    if kind==4: return mix(np.tile(C(150,44,50),(len(v),1)),C(92,22,34),n)
    if kind==5: return np.tile(C(14,6,8),(len(v),1))
    if kind==1: return mix(mix(np.tile(C(112,70,48),(len(v),1)),C(222,208,176),t*1.8 if 'Fang' in b else n+.2),C(150,120,90),n*.4)
    t=np.clip(q[:,1]/6,0,1); st=noise(np.stack([np.arctan2(q[:,2],q[:,0])*5,q[:,1]*.5,q[:,1]*0],1),81)*.5+.5
    c=mix(np.tile(C(118,54,42),(len(v),1)),C(214,200,168),t*5-.15); c=mix(c,C(120,92,70),st*.55); inner=(np.hypot(q[:,0],q[:,2])<.3*(1-t)); return mix(c,C(120,34,30),inner*.7)
