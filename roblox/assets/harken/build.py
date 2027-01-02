# Монстр «Harken»: форма, веса, рельеф, краска и твёрдые части. Общая кухня (поле, кожа, шипы) - из assets/spider
import json,os,sys,importlib.util
S=os.path.dirname(os.path.abspath(__file__))+'/'; K=S+'../spider/'; sys.path.append(K)
argv=sys.argv; sys.argv=['x']
def load(n):
    sp=importlib.util.spec_from_file_location(n,K+n+'.py'); m=importlib.util.module_from_spec(sp); sys.modules[n]=m; sp.loader.exec_module(m); return m
me=sys.modules.pop('build',None); _f=load('form'); _b=load('build'); sys.argv=argv
if me: sys.modules['build']=me
from form import *
S=os.path.dirname(os.path.abspath(__file__))+'/'
D=json.load(open(S+'pose.json')); BONES=sorted(D['bind']); ID={b:i for i,b in enumerate(BONES)}; N=len(BONES)
B.clear(); B.update({k:dict(p=np.array(v[:3]),R=np.eye(3)) for k,v in D['bind'].items()}); DIR={k:np.array(v) for k,v in D['dir'].items()}
prims.clear(); _f.HOLES.clear(); _f.LO,_f.HI=V(-4.2,-.4,-3.2),V(5.4,16.2,3.0)
P_=lambda b:B[b]['p'].copy(); unit=lambda v:v/(np.linalg.norm(v)+1e-9)
UP=V(0,1,0)
# --- таз, кривая тонкая талия, грудь
ell('Pelvis',V(0,8.45,0),V(.52,.36,.36),.25)
for s in(-1,1): cap('Pelvis',V(s*.15,8.5,0),V(s*.5,8.25,0),.3,.27,.2); cap('Pelvis',V(s*.3,8.55,.05),V(s*.62,9.0,.12),.19,.08,.15)
way=[V(0,8.6,0),V(-.16,9.0,.12),V(.06,9.45,.2),V(.15,9.9,.05),V(0,10.4,-.05)]
for i,(a,b) in enumerate(zip(way,way[1:])): cap('Pelvis' if i<1 else 'Belly',a,b,.27-.02*i,.25-.02*i,.14)
for a,b in zip(way[1:],way[2:]): cap('Belly',a+V(.16,0,-.1),b+V(-.14,0,-.1),.09,.1,.09); cap('Belly',a+V(-.14,0,.12),b+V(.12,0,.14),.1,.09,.09) # жилы винтом
ell('Chest',V(0,11.35,-.05),V(.86,.85,.62),.28); ell('Chest',V(0,10.65,-.1),V(.5,.6,.45),.3)
for s in(-1,1):
    for i in range(5): # рёбра
        y=11.85-.27*i; w=.84-.07*max(0,i-1); pts=[V(s*.08,y+.12,.52),V(s*w*.8,y+.1,.42),V(s*w,y-.05,0),V(s*w*.75,y-.2,-.5),V(s*.12,y-.3,-.64)]
        for a,b in zip(pts,pts[1:]): cap('Chest',a,b,.085,.08,.05)
    cap('Chest',V(s*.1,12.0,-.2),V(s*1.0,11.85,0),.24,.3,.25); cap('Chest',V(s*.25,12.1,.15),V(s*.12,12.9,-.15),.17,.12,.2)
for s,b in((1,'Shoulder'),(-1,'Stub')): ell(b,V(s*1.1,11.8,0),V(.42,.42,.42),.22)
# --- шея и затылок: лицо отдельно, твёрдое
n0,n1=P_('Neck'),P_('Head'); cap('Chest',V(0,12.0,0),n0,.3,.24,.2); cap('Neck',n0,n0*.45+n1*.55+V(.07,0,.06),.22,.18,.14); cap('Neck',n0*.45+n1*.55+V(.07,0,.06),n1+V(0,-.02,.05),.18,.2,.14)
for a in(.6,2.6,4.3): o=V(np.cos(a),0,np.sin(a)); cap('Neck',n0+o*.18,n1+o*.13,.07,.06,.07)
ell('Head',V(0,14.6,-.38),V(.4,.5,.4),.15); cap('Head',n1,V(0,14.25,-.34),.2,.25,.15); cap('Head',V(-.5,15.05,-.45),V(.5,15.05,-.45),.17,.17,.2)
# --- конечности
def bone(b,a,c,r0,r1,bulge,fib=1.):
    cap(b,a,c,r0,r1,.1); d=unit(c-a); L=np.linalg.norm(c-a); x=unit(np.cross(d,V(.3,.1,1))); z=np.cross(d,x)
    R=np.stack([x,d,z],1)
    for an,y,l in bulge: o=x*np.cos(an)+z*np.sin(an); ell(b,a+d*L*y+o*r0*.45,V(r0*.8,L*l,r0*.8),.1,R)
    for an in(1.2,3.3,5.4): o=x*np.cos(an)+z*np.sin(an); cap(b,a+d*L*.1+o*r0*.85,a+d*L*.93-o*.0+o*r1*.8,.045*fib,.04*fib,.05) # жилы
for s,n in((-1,'L'),(1,'R')):
    h,k,t=P_('Thigh'+n),P_('Knee'+n),P_('Toe'+n)
    bone('Thigh'+n,h,k,.27,.15,((.5,.27,.2),(3.4,.22,.18))); ell('Knee'+n,k,V(.25,.3,.27),.12); cap('Knee'+n,k,k+V(0,.05,-.2),.17,.1,.1)
    bone('Shin'+n,k,t-DIR['Shin'+n]*.45,.15,.08,((1.8,.26,.16),(4.4,.24,.14))); cap('Toe'+n,t+DIR['Shin'+n]*-.6,t+DIR['Shin'+n]*-.3,.09,.06,.06)
a,e,w=P_('Shoulder'),P_('Elbow'),P_('Hand')
bone('Upper',a,e,.27,.14,((.8,.2,.16),(4,.17,.14))); ell('Elbow',e,V(.23,.27,.25),.12); cap('Elbow',e,e+V(.02,.1,.26),.15,.07,.1)
bone('Fore',e,w,.17,.1,((1.1,.2,.15),(4.2,.17,.13))); ell('Hand',w+DIR['Hand']*.1,V(.24,.3,.22),.12)
for i in range(1,6):
    c,t=P_(f'Claw{i}'),P_(f'Talon{i}'); cap(f'Claw{i}',c,t,.1,.075,.06); ell(f'Talon{i}',t,V(.1,.1,.1),.05); cap(f'Talon{i}',t,t+DIR[f'Talon{i}']*.5,.08,.05,.05)
c,t=P_('Stub'),P_('Rag'); bone('Stub',c,t,.3,.2,((1,.3,.2),)); ell('Rag',t,V(.24,.26,.22),.15); cap('Rag',t,t+DIR['Rag']*.5,.2,.14,.12)
RAGS=[(t+V(x,-.3-.05*(q%2),z),unit(V(x*.55,-1,z*.5)),l) for q,(x,z,l) in enumerate(((-.17,.02,1.5),(-.06,-.12,1.15),(.06,-.1,1.7),(.16,.02,1.25),(.05,.13,1.45),(-.09,.13,1.0)))]
for o,d,l in RAGS: cap('Rag',o-d*.25,o+d*.3,.09,.06,.06)
_b.WARTS=[]
# --- веса
link=[('Pelvis','Belly'),('Belly','Chest'),('Chest','Neck'),('Neck','Head'),('Head','Jaw'),('Chest','Shoulder'),('Chest','Stub'),('Shoulder','Upper'),('Chest','Upper'),('Upper','Elbow'),('Upper','Fore'),('Elbow','Fore'),('Fore','Hand'),('Stub','Rag')]
for n in 'LR': link+=[('Pelvis','Thigh'+n),('Thigh'+n,'Knee'+n),('Thigh'+n,'Shin'+n),('Knee'+n,'Shin'+n),('Shin'+n,'Toe'+n)]
for i in range(1,6): link+=[('Hand',f'Claw{i}'),(f'Claw{i}',f'Talon{i}')]
ADJ=np.eye(N,dtype=bool)
for a,b in link: ADJ[ID[a],ID[b]]=ADJ[ID[b],ID[a]]=True
for k,v in dict(B=B,BONES=BONES,ID=ID,N=N,ADJ=ADJ).items(): setattr(_b,k,v)
_b.LONG=[]; normals,noise,fbm,mix,C,cone,ball,horn,plate,graph,log,grp=_b.normals,_b.noise,_b.fbm,_b.mix,_b.C,_b.cone,_b.ball,_b.horn,_b.plate,_b.graph,_b.log,_b.grp
def weights(v,f,tau=.11,it=10): return _b.weights(v,f,tau,it)
LINES=[('Upper','Shoulder','Elbow'),('Fore','Elbow','Hand')]+[(a+n,a+n,c+n) for n in 'LR' for a,c in(('Thigh','Knee'),('Shin','Toe'))]
def detail(v,W): # высохшая кора: продольные волокна, трещины, складки у суставов
    d=np.zeros(len(v)); fib=np.zeros(len(v))
    for b,p,q in LINES:
        w=W[:,ID[b]]; s=w>.03; a,c=P_(p),P_(q); y=unit(c-a); x=unit(np.cross(y,V(.3,.1,1))); z=np.cross(y,x); o=v[s]-a; t=o@y; an=np.arctan2(o@z,o@x)
        g=np.stack([np.cos(an)*3.4,np.sin(an)*3.4,t*.55+ID[b]*5],1); n=noise(g,3)*.6+noise(g*V(2.3,2.3,1.6),5)*.4; fib[s]+=w[s]*(1-np.abs(n)*2)
        L=np.linalg.norm(c-a); k=np.minimum(t,L-t); d[s]+=w[s]*np.sin(t*24+noise(g*2,9)*2)*np.exp(-(k/.35)**2)*.012
    rest=1-grp(W,[b for b,_,_ in LINES]); q=v*V(4,1.1,4); n=noise(q,21); fib+=rest*(1-np.abs(n)*2)
    d+=np.minimum(fib,0)*.03+np.maximum(fib,0)*.014; cr=np.abs(fbm(v*V(2.2,1.2,2.2),33)); crack=np.exp(-(cr/.035)**2); d-=crack*.022
    d+=noise(v*13,51)*.005; detail.crack=crack; return d,fib,crack
def paint(v,W,fib,crack):
    n=fbm(v*1.3,61)*.5+.5; c=mix(np.tile(C(24,22,25),(len(v),1)),C(44,40,44),n); c=mix(c,C(74,69,72),np.clip(fib,0,1)*.38); c=mix(c,C(10,9,11),np.clip(-fib,0,1)*.8); c=mix(c,C(8,6,8),crack*.8)
    dust=np.clip(fbm(v*V(2.6,1.1,2.6),77)*2.4-.45,0,1); c=mix(c,C(128,121,118),dust*.4) # седой налёт
    c=mix(c,C(74,20,20),np.clip(1-np.linalg.norm((v-V(0,13.95,-.75))*V(1,1.1,1),axis=1)/.42,0,1)*1.6) # глотка
    paint.wet=np.clip(.35+np.clip(fib,0,1)*.35-dust*.4,0,1); return np.clip(c,0,1)
# --- твёрдое: рога, шипы, лицо, челюсть, когти
def face(): # лицо-маска: вытянутый череп, вырезанные глазницы и нос
    A,E=34,40; vs=[]; c=V(0,14.45,-.42)
    for i in range(E+1):
        for j in range(A+1):
            y=1-2*i/E; x=-1+2*j/A; wide=.47*(1-.12*max(0,-y)**2-.34*max(0,-y)**1.2)*np.sqrt(max(0,1-abs(y)**3.2)+.02); X=x*wide; Y=y*.66; z=.56*np.sqrt(max(0,1-abs(x)**2.6))*(1-.16*y*y)
            def dent(cx,cy,rx,ry,h): return h*np.exp(-(((X-cx)/rx)**2+((Y-cy)/ry)**2)**1.5)
            z-=dent(.18,.06,.115,.1,.24)+dent(-.18,.06,.115,.1,.24)+dent(.045,-.235,.035,.06,.09)+dent(-.045,-.235,.035,.06,.09)
            z+=dent(0,-.06,.05,.2,.07)+dent(.2,.2,.16,.05,.05)+dent(-.2,.2,.16,.05,.05)+dent(.29,-.16,.1,.07,.05)+dent(-.29,-.16,.1,.07,.05)-dent(.27,-.38,.09,.14,.08)-dent(-.27,-.38,.09,.14,.08)+dent(0,-.45,.2,.08,.05)
            vs.append(c+V(X,Y,-z))
    vs=np.array(vs); fs=[]
    for i in range(E):
        for j in range(A): p=i*(A+1)+j; fs+=[(p,p+1,p+A+2),(p,p+A+2,p+A+1)]
    n=len(vs); back=vs*1.; back[:,2]=np.maximum(back[:,2]+.07,-.95); fs=np.array(fs); f2=fs[:,::-1]+n; rim=[i*(A+1) for i in range(E+1)]+[E*(A+1)+j for j in range(1,A+1)]+[i*(A+1)+A for i in range(E-1,-1,-1)]+[j for j in range(A-1,0,-1)]
    side=[]
    for a,b in zip(rim,rim[1:]+rim[:1]): side+=[(a,b,b+n),(a,b+n,a+n)]
    return np.r_[vs,back],np.r_[fs,f2,np.array(side)],'Head',1
def hard():
    rg=np.random.default_rng(5); out=[face()]
    T=np.linspace(-1,1,25); out.append((*cone([V(t*2.35,15.1+.1*np.sin(abs(t)*3.1)-.42*abs(t)**1.7,-.5+.16*abs(t)) for t in T],np.array([.25*(1-abs(t)**1.25)+.008 for t in T]),10,.05,.72),'Head',0))
    for s in(-1,1): # рог-кирка поперёк головы, концы чуть вниз
        for q in range(5): x=.35+.36*q; out.append(horn(V(s*x,15.24-.05*q,-.45),V(s*.5,.8,.2),V(s,0,0),.2+.1*rg.random(),.04,'Head',0,5,4))
    out.append(horn(V(0,15.2,-.35),V(0,1,.25),V(0,-.2,1),.55,.13,'Head',0,7,5))
    T=np.linspace(-1,1,15) # челюсть подковой и губа
    def arch(r,f,y): return [V(np.sin(t*1.35)*r,y-.07*np.cos(t*1.35),-.5-np.cos(t*1.35)*f) for t in T]
    out.append((*cone(arch(.33,.46,13.62),np.array([.05+.065*np.sqrt(max(0,1-t*t*.8)) for t in T]),8),'Jaw',2))
    for s in(-1,1): out.append((*cone([V(s*.33,13.63,-.58),V(s*.37,13.8,-.45),V(s*.33,13.98,-.35)],np.array([.085,.09,.05]),7),'Jaw',2))
    out.append((*ball(V(0,13.63,-.72),1.,'Jaw',4,V(.27,.05,.24))[:2],'Jaw',4))
    for t in np.linspace(-.95,.95,12): p=V(np.sin(t*1.35)*.32,13.67-.07*np.cos(t*1.35),-.5-np.cos(t*1.35)*.45); out.append(horn(p,V(0,1,.05),V(0,0,1),.15+.05*rg.random(),.034,'Jaw',3,5,4,.1))
    for t in np.linspace(-.9,.9,11): out.append(horn(V(np.sin(t*1.25)*.27,13.96-.02*np.cos(t),-.56-np.cos(t*1.25)*.43),V(0,-1,0),V(0,0,1),.2+.06*rg.random(),.038,'Head',3,5,4,.1))
    for s in(-1,1): out.append(ball(V(s*.18,14.5,-.84),.045,'Head',5)) # зрачки в глубине глазниц
    for q in range(9): # шея: тонкие загнутые иглы
        a=q*2.4; y=.08+.8*q/9; p=P_('Neck')*(1-y)+P_('Head')*y+V(.06,0,.04)*np.sin(y*3); o=V(np.cos(a),0,abs(np.sin(a))*.8); o=unit(o); out.append(horn(p+o*.15,unit(o+V(0,.35,0)),V(0,1,0),.42+.25*rg.random(),.05,'Neck',0,6,6,.45))
    for s in(-1,1): # веера шипов на плечах
        b='Shoulder' if s>0 else 'Stub'; c=V(s*1.1,11.85,0)
        for an,el,l,r in((5,.35,1.75,.17),(38,.1,1.9,.18),(68,.3,1.55,.16),(-28,-.1,1.35,.15),(20,1.0,1.3,.14),(52,.95,1.35,.14),(14,-.8,1.0,.13),(58,-.75,1.0,.12),(-10,.75,.95,.12)):
            a=np.radians(an+rg.uniform(-5,5)); d=unit(V(s*np.cos(a)*np.cos(el),np.sin(a),np.sin(el))); out.append(horn(c+d*.25,d,V(0,-.35,.2),l*rg.uniform(.92,1.08),r,b,0,8,7,.1))
        for z,l in((.1,1.2),(.4,.95)): d=unit(V(s*.35,1,z)); out.append(horn(V(s*.55,12.1,.05),d,V(0,0,.5),l,.13,'Chest',0,7,6,.15))
        out.append(horn(V(s*.45,8.85,.08),unit(V(s*.62,1,.15)),V(s*.3,0,.3),.85,.12,'Pelvis',0,8,6,.2)) # рожки таза
    for q in range(9): y=12.2-.33*q; b='Chest' if y>10.5 else 'Belly'; out.append(horn(V(.12*np.sin(y*3.4),y,.5 if y>10.9 else .28),unit(V(0,.25,1)),V(0,-.5,0),(.8-.05*q),.08,b,0,6,5,.35)) # хребет
    for q in range(12): x=-.62+1.24*q/11; out.append(horn(V(x,10.75-.35*np.cos(x*2)+.1*rg.random(),-.35+.25*rg.random()),V(x*.15,-1,-.05),V(0,0,1),.45+.45*rg.random(),.045,'Chest',0,5,4,.05)) # лохмотья рёбер
    for i in range(1,6):
        b=f'Talon{i}'; p=P_(b); d=DIR[b]; inn=unit(DIR['Hand']*1.-d*(DIR['Hand']@d)) ; out.append(horn(p+d*.25,d,-inn*-1,1.15+.15*(i%2),.085,b,0,8,7,.12)); out.append(horn(p-d*.05,unit(-inn+d*.3),d,.3,.05,b,0,5,4))
    out.append(horn(P_('Hand')+V(.12,.1,.1),unit(V(.5,.5,.7)),UP,.5,.07,'Hand',0,6,5,.3))
    for o,d,l in RAGS: out.append(horn(o+d*.1,d,V(.1,0,-.3),l,.085,'Rag',0,6,6,.08))
    for n in 'LR':
        k=P_('Knee'+n); out.append(horn(k+V(0,.02,-.2),unit(V(0,.45,-1)),UP,.5,.1,'Knee'+n,0,7,5,.3)); t=P_('Toe'+n); d=DIR['Shin'+n]; out.append((*cone([t-d*.55+d*.55*q for q in np.linspace(0,1,5)],np.array([.12,.1,.075,.045,.006]),8),'Toe'+n,0))
        for b,a,c,r in(('Thigh'+n,'Thigh'+n,'Knee'+n,.2),('Shin'+n,'Knee'+n,'Toe'+n,.13)):
            for q in range(5): y=.14+.15*q; d=unit(P_(c)-P_(a)); an=rg.uniform(0,6.28); o=V(np.cos(an),0,np.sin(an)); out.append(horn(P_(a)*(1-y)+P_(c)*y+o*(r-.07*y),unit(o-d*.8),-d,.22+.2*rg.random(),.035,b,0,4,4))
    e=P_('Elbow'); out.append(horn(e+V(.03,.1,.2),unit(V(.1,.35,1)),UP,.85,.12,'Elbow',0,8,6,.3))
    for b,a,c,r in(('Upper','Shoulder','Elbow',.22),('Fore','Elbow','Hand',.15)):
        for q in range(7): y=.2+.1*q; d=unit(P_(c)-P_(a)); an=rg.uniform(0,6.28); o=V(np.cos(an),0,np.sin(an)); out.append(horn(P_(a)*(1-y)+P_(c)*y+o*(r-.06*y),unit(o-d*.8),-d,.25+.22*rg.random(),.04,b,0,4,4))
    return out
def paint_hard(v,b,kind):
    n=fbm(v*4.,71)*.5+.5
    if kind==0: return mix(mix(np.tile(C(20,18,21),(len(v),1)),C(52,48,51),n),C(120,114,110),np.clip(fbm(v*3.3,87)*2.5-.7,0,1)*.35)
    if kind==1:
        q=v-V(0,14.45,-.42); c=mix(np.tile(C(214,207,192),(len(v),1)),C(176,164,144),n*.9); c=mix(c,C(96,82,70),np.exp(-(np.abs(fbm(v*3.1,93))/.022)**2)*.7)
        for s in(-1,1): c=mix(c,C(9,7,8),np.clip(1.5-(((q[:,0]-s*.18)/.115)**2+((q[:,1]-.06)/.1)**2)*1.1,0,1)); c=mix(c,C(14,10,10),np.clip(1.4-(((q[:,0]-s*.045)/.035)**2+((q[:,1]+.235)/.06)**2),0,1)*.9); c=mix(c,C(44,24,22),np.exp(-((q[:,0]-s*.2)/.03)**2)*np.clip(-q[:,1]*2.4,0,1)*(q[:,1]>-.55)*.55) # потёки из глаз
        return c
    if kind==2: return mix(np.tile(C(122,52,40),(len(v),1)),C(70,24,20),n*1.1)
    if kind==3: return mix(np.tile(C(206,192,160),(len(v),1)),C(120,90,66),n)
    if kind==4: return mix(np.tile(C(98,26,28),(len(v),1)),C(50,10,12),n)
    return np.tile(C(235,228,205),(len(v),1))
def zoom(H): return [(.05 if k==1 else 1 if k==0 and b!='Head' else 1.6 if k==0 else 3.2) for v,f,b,k in H]
SIDE=2*2*(40+34)
def face_uv(n): # сетка 41 на 35: лицо слева, изнанка справа
    r=[]
    for q in range(n): s_,k=divmod(q,n//2); i,j=divmod(k,35); r.append((.01+.48*j/34+.5*s_,.99-.285*i/40))
    return r
