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
    cap('Chest',V(s*.1,12.0,-.2),V(1.0,11.85,0) if s>0 else V(-.5,11.72,-.03),.24,.3,.25); cap('Chest',V(s*.25,12.1,.15),V(s*.12,12.9,-.15),.17,.12,.2)
ell('Shoulder',V(1.1,11.8,0),V(.42,.42,.42),.22); # левой руки и плеча нет: гладкий бок
# --- шея
n0,n1=P_('Neck'),P_('Head'); cap('Chest',V(0,12.0,0),n0,.3,.24,.2); cap('Neck',n0,n0*.45+n1*.55+V(.07,0,.06),.22,.18,.14); cap('Neck',n0*.45+n1*.55+V(.07,0,.06),n1+V(0,-.02,.05),.18,.2,.14)
for a in(.6,2.6,4.3): o=V(np.cos(a),0,np.sin(a)); cap('Neck',n0+o*.18,n1+o*.13,.07,.06,.07)
cap('Head',n1,V(0,14.5,-.46),.2,.17,.2); cap('Head',V(0,14.5,-.46),V(0,15.02,-.5),.17,.22,.2); cap('Head',V(-.6,15.08,-.5),V(.6,15.08,-.5),.15,.15,.25) # головы нет: шея вливается в кирку
for a in(.5,2.5,4.6): o=V(np.cos(a),0,np.sin(a)); cap('Head',n1+o*.12,V(0,15.0,-.5)+o*V(.22,0,.14),.07,.06,.08)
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
_b.WARTS=[]
# --- веса
link=[('Pelvis','Belly'),('Belly','Chest'),('Chest','Neck'),('Neck','Head'),('Head','Jaw'),('Chest','Shoulder'),('Shoulder','Upper'),('Chest','Upper'),('Upper','Elbow'),('Upper','Fore'),('Elbow','Fore'),('Fore','Hand')]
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
    paint.wet=np.clip(.35+np.clip(fib,0,1)*.35-dust*.4,0,1); return np.clip(c,0,1)
# --- твёрдое: кирка, шипы, когти
def hard():
    rg=np.random.default_rng(5); out=[]
    T=np.linspace(-1,1,25); out.append((*cone([V(t*2.35,15.1+.1*np.sin(abs(t)*3.1)-.42*abs(t)**1.7,-.5+.16*abs(t)) for t in T],np.array([.33*(1-abs(t)**1.15)+.008 for t in T]),12,.05,.72),'Head',0))
    for s in(-1,1): # рог-кирка поперёк головы, концы чуть вниз
        for q in range(5): x=.35+.36*q; out.append(horn(V(s*x,15.24-.05*q,-.45),V(s*.5,.8,.2),V(s,0,0),.2+.1*rg.random(),.04,'Head',0,5,4))
    out.append(horn(V(0,15.2,-.35),V(0,1,.25),V(0,-.2,1),.55,.13,'Head',0,7,5))
    for q in range(9): # шея: тонкие загнутые иглы
        a=q*2.4; y=.08+.8*q/9; p=P_('Neck')*(1-y)+P_('Head')*y+V(.06,0,.04)*np.sin(y*3); o=V(np.cos(a),0,abs(np.sin(a))*.8); o=unit(o); out.append(horn(p+o*.15,unit(o+V(0,.35,0)),V(0,1,0),.42+.25*rg.random(),.05,'Neck',0,6,6,.45))
    for s in(-1,1): # веер шипов на правом плече; слева случайные числа тоже берутся, чтобы остальное не изменилось
        c=V(1.1,11.85,0)
        for an,el,l,r in((5,.35,1.75,.17),(38,.1,1.9,.18),(68,.3,1.55,.16),(-28,-.1,1.35,.15),(20,1.0,1.3,.14),(52,.95,1.35,.14),(14,-.8,1.0,.13),(58,-.75,1.0,.12),(-10,.75,.95,.12)):
            a=np.radians(an+rg.uniform(-5,5)); d=unit(V(s*np.cos(a)*np.cos(el),np.sin(a),np.sin(el))); l*=rg.uniform(.92,1.08); out+=[horn(c+d*.25,d,V(0,-.35,.2),l,r,'Shoulder',0,8,7,.1)] if s>0 else []
        for z,l in((.1,1.2),(.4,.95)): d=unit(V(s*.35,1,z)); out+=[horn(V(s*.55,12.1,.05),d,V(0,0,.5),l,.13,'Chest',0,7,6,.15)] if s>0 else []
        out.append(horn(V(s*.45,8.85,.08),unit(V(s*.62,1,.15)),V(s*.3,0,.3),.85,.12,'Pelvis',0,8,6,.2)) # рожки таза
    for q in range(9): y=12.2-.33*q; b='Chest' if y>10.5 else 'Belly'; out.append(horn(V(.12*np.sin(y*3.4),y,.5 if y>10.9 else .28),unit(V(0,.25,1)),V(0,-.5,0),(.8-.05*q),.08,b,0,6,5,.35)) # хребет
    for q in range(12): x=-.62+1.24*q/11; out.append(horn(V(x,10.75-.35*np.cos(x*2)+.1*rg.random(),-.35+.25*rg.random()),V(x*.15,-1,-.05),V(0,0,1),.45+.45*rg.random(),.045,'Chest',0,5,4,.05)) # лохмотья рёбер
    for i in range(1,6):
        b=f'Talon{i}'; p=P_(b); d=DIR[b]; inn=unit(DIR['Hand']*1.-d*(DIR['Hand']@d)) ; out.append(horn(p+d*.25,d,-inn*-1,1.15+.15*(i%2),.085,b,0,8,7,.12)); out.append(horn(p-d*.05,unit(-inn+d*.3),d,.3,.05,b,0,5,4))
    out.append(horn(P_('Hand')+V(.12,.1,.1),unit(V(.5,.5,.7)),UP,.5,.07,'Hand',0,6,5,.3))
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
    return mix(mix(np.tile(C(20,18,21),(len(v),1)),C(52,48,51),n),C(120,114,110),np.clip(fbm(v*3.3,87)*2.5-.7,0,1)*.35)
def zoom(H): return [1.6 if b=='Head' else 1 for v,f,b,k in H]
