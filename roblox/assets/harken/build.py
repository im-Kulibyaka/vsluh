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
for s in(-1,1): cap('Pelvis',V(s*.15,8.5,0),V(s*.5,8.25,0),.3,.27,.2); cap('Pelvis',V(s*.25,8.5,.1),V(s*.66,9.0,.12),.17,.07,.12); cap('Pelvis',V(s*.55,8.8,.1),V(s*.36,8.45,-.22),.12,.1,.12); cap('Pelvis',V(s*.5,8.3,-.2),V(s*.08,8.1,-.3),.1,.07,.1)
way=[V(0,8.6,0),V(-.16,9.0,.12),V(.06,9.45,.2),V(.15,9.9,.05),V(0,10.4,-.05)]
for i,(a,b) in enumerate(zip(way,way[1:])): cap('Pelvis' if i<1 else 'Belly',a,b,.27-.02*i,.25-.02*i,.14)
for a,b in zip(way[1:],way[2:]): cap('Belly',a+V(.16,0,-.1),b+V(-.14,0,-.1),.09,.1,.09); cap('Belly',a+V(-.14,0,.12),b+V(.12,0,.14),.1,.09,.09) # жилы винтом
ell('Chest',V(0,11.45,-.02),V(.8,.78,.53),.25); ell('Chest',V(0,10.85,-.05),V(.6,.62,.45),.28); ell('Chest',V(0,10.4,-.05),V(.3,.5,.3),.25) # впалое нутро: рёбра торчат
for s in(-1,1):
    for i in range(6): # рёбра дугой от хребта к груди, между ними глубокие провалы
        y=11.86-.25*i; w=.8-.07*max(0,i-2)-(.14 if i==0 else 0); a=np.linspace(0,1,9); pts=[V(s*(.07+w*np.sin(q*np.pi)**.75),y+.16-.52*q-.05*i*q,.56*np.cos(q*np.pi)-(.1 if q>.5 else 0)*(1-i*.12)) for q in a]
        for u,(c,d) in enumerate(zip(pts,pts[1:])): k=.09-.015*abs(u-3.5)/3.5; cap('Chest',c,d,k,k,.05)
    cap('Chest',V(s*.1,12.0,-.2),V(1.0,11.85,0) if s>0 else V(-.5,11.72,-.03),.2,.27 if s>0 else .2,.2); cap('Chest',V(s*.25,12.1,.15),V(s*.12,12.9,-.15),.15,.1,.18)
    cap('Chest',V(s*.1,12.02,-.42),V(s*.62,12.08 if s>0 else 11.9,-.3),.07,.08,.07) # ключицы
    cap('Chest',V(s*.3,11.9,.5),V(s*.42,11.1,.56),.12,.05,.1) # лопатки
    for q in range(3): cap('Chest',V(s*(.18+.1*q),10.7-.1*q,-.3+.1*q),V(s*.06,10.0-.1*q,-.2+.12*q),.05,.035,.06) # жилы от рёбер к талии
cap('Chest',V(0,11.95,-.5),V(0,10.75,-.5),.1,.07,.08) # грудина
for q in range(6): ell('Chest',V(0,11.9-.22*q,-.57+.02*q),V(.1,.08,.06),.06)
for q in range(12): y=12.0-.3*q; ell('Chest' if y>10.5 else 'Belly',V(.1*np.sin(y*3.4),y,.58 if y>11 else .58-.3*min(1,(11-y)/.8)),V(.12,.11,.15),.1) # позвонки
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
    bone('Thigh'+n,h,k,.23,.12,((.5,.3,.2),(3.4,.24,.17),(1.9,.42,.13))); ell('Knee'+n,k,V(.2,.27,.23),.09); cap('Knee'+n,k+V(0,.12,-.12),k+V(0,-.16,-.14),.11,.07,.07)
    for s_ in(-1,1): cap('Knee'+n,k+V(s_*.16,.05,.02),k+V(s_*.07,-.42,.02),.06,.04,.05)
    bone('Shin'+n,k,t-DIR['Shin'+n]*1.5,.13,.07,((1.6,.24,.17),(4.5,.3,.14),(3.1,.2,.12))); cap('Toe'+n,t-DIR['Shin'+n]*1.7,t-DIR['Shin'+n]*1.2,.075,.05,.06)
a,e,w=P_('Shoulder'),P_('Elbow'),P_('Hand')
bone('Upper',a,e,.24,.115,((.8,.22,.17),(4,.18,.14),(2.4,.42,.1))); ell('Elbow',e,V(.19,.24,.21),.1); cap('Elbow',e,e+V(.02,.1,.26),.15,.07,.1)
bone('Fore',e,w,.14,.08,((1.1,.2,.16),(4.2,.24,.13),(2.6,.16,.11))); ell('Hand',w+DIR['Hand']*.1,V(.2,.28,.17),.1)
for i in range(1,6): cap('Hand',w,P_(f'Claw{i}'),.06,.07,.05) # пясть
for i in range(1,6):
    c,t=P_(f'Claw{i}'),P_(f'Talon{i}'); ell(f'Claw{i}',c,V(.1,.1,.1),.05); cap(f'Claw{i}',c,t,.07,.055,.05); ell(f'Talon{i}',t,V(.1,.1,.1),.05); cap(f'Talon{i}',t,t+DIR[f'Talon{i}']*.5,.08,.05,.05)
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
    d+=np.minimum(fib,0)*.042+np.maximum(fib,0)*.02; cr=np.abs(fbm(v*V(2.2,1.2,2.2),33)); crack=np.exp(-(cr/.035)**2); d-=crack*.03; pore=noise(v*V(7,3.5,7),91); d+=np.maximum(pore-.25,0)*.03
    d+=noise(v*13,51)*.005; detail.crack=crack; return d,fib,crack
def paint(v,W,fib,crack):
    n=fbm(v*1.3,61)*.5+.5; c=mix(np.tile(C(36,32,35),(len(v),1)),C(70,62,64),n); c=mix(c,C(138,126,120),np.clip(fib,0,1)*.6); c=mix(c,C(8,6,8),np.clip(-fib,0,1)*.85)
    raw=np.clip(fbm(v*V(1.7,.8,1.7),44)*2.2-.35,0,1); c=mix(c,C(84,34,32),raw*.5*np.clip(.6-fib,0,1)) # тёмно-бурое в складках
    c=mix(c,C(7,4,6),crack*.85); dust=np.clip(fbm(v*V(2.6,1.1,2.6),77)*2.4-.45,0,1)*np.clip(.5+fib,.15,1); c=mix(c,C(176,166,154),dust*.5) # седой налёт на выступах
    paint.wet=np.clip(.3+np.clip(fib,0,1)*.3+raw*.3-dust*.45,0,1); return np.clip(c,0,1)
# --- твёрдое: кирка, шипы, когти
def spike(a,d,n,L,r,b,sides=9,seg=15,bend=.15,ring=.07,flat=.8): # ребристый шип: годовые кольца у основания, гладкое остриё
    T=np.linspace(0,1,seg); w=r*(1-T**1.25)*(1+ring*np.sin(T*38)*(1-T)**.7)+.004; w[0]*=1.15
    return (*cone([a-d*L*.14+d*t*L+n*(t**2)*L*bend for t in T],w,sides,.07,flat),b,1)
def hard():
    rg=np.random.default_rng(5); out=[]
    T=np.linspace(-1,1,61); top=lambda t:V(t*2.95,15.13+.1*np.sin(abs(t)*3.1)-.62*abs(t)**1.8,-.5+.22*abs(t)**1.5) # кирка: гранёная, с зарубками, концы как острия
    R_=np.array([.37*(1-abs(t)**1.1)**.9*(1+.05*np.sin(abs(t)*55)*(abs(t)>.2)*(1-abs(t)))+.004 for t in T]); out.append((*cone([top(t) for t in T],R_,10,.1,.6),'Head',2))
    for q in range(3): # обхват: жилы, которыми шея вросла в кирку
        x=(-.24,0,.24)[q]; A=np.linspace(0,2*np.pi,15); out.append((*cone([V(x+.05*np.sin(a*2),15.13,-.5)+V(0,np.sin(a)*.37,np.cos(a)*.3) for a in A],np.full(15,.055),6),'Head',0))
    for s in(-1,1):
        for q in range(6): t=.16+.125*q; out.append(spike(top(s*t)+V(0,.3*(1-t),0),unit(V(s*.55,.8,.15)),V(s,0,0),(.34-.03*q)*(1+.25*rg.random()),.065-.005*q,'Head',6,7,.5))
        for q in range(4): t=.3+.15*q; out.append(spike(top(s*t)-V(0,.22*(1-t),0),unit(V(s*.35,-1,0)),V(s,0,0),.24-.03*q,.045,'Head',5,6,.5)) # зазубрины снизу
    out.append(spike(V(0,15.3,-.42),V(0,1,.25),V(0,-.2,1),.7,.13,'Head',9,14))
    for q in range(9): # шея: тонкие загнутые иглы
        a=q*2.4; y=.08+.8*q/9; p=P_('Neck')*(1-y)+P_('Head')*y+V(.06,0,.04)*np.sin(y*3); o=V(np.cos(a),0,abs(np.sin(a))*.8); o=unit(o); out.append(spike(p+o*.14,unit(o+V(0,.35,0)),V(0,1,0),.5+.3*rg.random(),.055,'Neck',7,10,.45))
    for s in(-1,1): # веер шипов на правом плече; слева случайные числа тоже берутся, чтобы остальное не изменилось
        c=V(1.1,11.85,0)
        for an,el,l,r in((5,.35,1.75,.17),(38,.1,1.9,.18),(68,.3,1.55,.16),(-28,-.1,1.35,.15),(20,1.0,1.3,.14),(52,.95,1.35,.14),(14,-.8,1.0,.13),(58,-.75,1.0,.12),(-10,.75,.95,.12)):
            a=np.radians(an+rg.uniform(-5,5)); d=unit(V(s*np.cos(a)*np.cos(el),np.sin(a),np.sin(el))); l*=rg.uniform(.92,1.08); out+=[spike(c+d*.22,d,V(0,-.35,.2),l*1.12,r,'Shoulder',10,22,.1)] if s>0 else []
        for an,el in((20,.5),(50,.6),(0,.3),(75,-.3),(-20,.5),(35,-.5),(85,.5)) if s>0 else (): # мелкая поросль между большими
            a=np.radians(an); d=unit(V(np.cos(a)*np.cos(el),np.sin(a),np.sin(el))); out.append(spike(c+d*.3,d,V(0,-.3,.2),.35+.2*(an%3)/2,.06,'Shoulder',6,8,.3))
        for z,l in((.1,1.2),(.4,.95)): d=unit(V(s*.35,1,z)); out+=[spike(V(s*.55,12.02,.05),d,V(0,0,.5),l,.12,'Chest',9,16,.15)] if s>0 else []
        out.append(spike(V(s*.58,8.92,.1),unit(V(s*.62,1,.15)),V(s*.3,0,.3),.95,.1,'Pelvis',9,14,.2)) # рожки таза
    for q in range(9): y=12.2-.33*q; b='Chest' if y>10.5 else 'Belly'; out.append(spike(V(.1*np.sin(y*3.4),y,.62 if y>11 else .62-.3*min(1,(11-y)/.8)),unit(V(0,.25,1)),V(0,-.5,0),(.85-.05*q),.075,b,8,11,.35)) # хребет
    for q in range(21): # лохмотья высохшей кожи, свисают с рёбер
        x=-.7+1.4*((q*.618)%1); z=-.42+.75*((q*.382)%1); L=.45+.95*rg.random()*(1-abs(x)*.5); o=V(x,10.95-.3*np.cos(x*2)+.25*rg.random(),z*(1-abs(x)*.5)); T=np.linspace(0,1,9); w=rg.uniform(2,5); out.append((*cone([o+V(x*.1*t+.05*np.sin(t*w),-t*L,.05*np.cos(t*w)-.05*t) for t in T],(.055+.03*rg.random())*(1-T**1.6)+.004,5,0,.35),'Chest',0))
    for i in range(1,6):
        b=f'Talon{i}'; p=P_(b); d=DIR[b]; inn=unit(DIR['Hand']*1.-d*(DIR['Hand']@d)) ; out.append(spike(p+d*.2,d,inn,1.25+.15*(i%2),.09,b,9,18,.2,.05)); out.append(spike(p-d*.02,unit(-inn+d*.3),d,.34,.05,b,6,7)); c=P_(f'Claw{i}'); out.append(spike(c,unit(-inn+d*.2),d,.26,.05,f'Claw{i}',6,7))
    out.append(horn(P_('Hand')+V(.12,.1,.1),unit(V(.5,.5,.7)),UP,.5,.07,'Hand',0,6,5,.3))
    for n in 'LR':
        k=P_('Knee'+n); out.append(spike(k+V(0,.02,-.16),unit(V(0,.45,-1)),UP,.6,.1,'Knee'+n,9,13,.3)); t=P_('Toe'+n); d=DIR['Shin'+n]; TT=np.linspace(0,1,26); out.append((*cone([t-d*2.3+d*2.3*q for q in TT],.15*np.minimum(1,.45+TT*3.2)*(1-TT**1.15)*(1+.05*np.sin(TT*42)*(1-TT))+.002,10,.16,.62),'Toe'+n,1)) # нога - длинный гранёный клинок до самой земли
        for s_ in(-1,1): out.append(spike(t-d*2.0+V(s_*.08,0,0),unit(V(s_*.5,0,.1)+d*.9),d,.75,.055,'Toe'+n,7,11,.1)) # боковые лезвия
        for b,a,c,r in(('Thigh'+n,'Thigh'+n,'Knee'+n,.2),('Shin'+n,'Knee'+n,'Toe'+n,.13)):
            for q in range(5): y=.14+.15*q; d=unit(P_(c)-P_(a)); an=rg.uniform(0,6.28); o=V(np.cos(an),0,np.sin(an)); out.append(spike(P_(a)*(1-y)+P_(c)*y+o*(r-.03-.07*y),unit(o-d*.8),-d,.24+.26*rg.random(),.04,b,6,7,.4))
    e=P_('Elbow'); out.append(spike(e+V(.03,.1,.16),unit(V(.1,.35,1)),UP,1.05,.12,'Elbow',10,17,.3))
    for b,a,c,r in(('Upper','Shoulder','Elbow',.22),('Fore','Elbow','Hand',.15)):
        for q in range(7): y=.2+.1*q; d=unit(P_(c)-P_(a)); an=rg.uniform(0,6.28); o=V(np.cos(an),0,np.sin(an)); out.append(spike(P_(a)*(1-y)+P_(c)*y+o*(r-.03-.06*y),unit(o-d*.8),-d,.26+.28*rg.random(),.045,b,6,7,.4))
    return out
def paint_hard(v,b,kind): # основание тёмное, остриё стёрто до кости; кольца, царапины вдоль, седой налёт
    t=np.arange(len(v))/max(len(v)-1,1); t=np.abs(2*t-1)**1.3 if kind==2 else t; n=fbm(v*4.,71)*.5+.5; line=np.clip(noise(v*V(9,2.5,9),17)*2-.5,0,1)
    c=mix(np.tile(C(27,24,27),(len(v),1)),C(66,59,60),n)
    if kind: c=mix(c,C(172,156,134),np.clip(t*1.6-.5,0,1)*(.55+.4*n)); c=mix(c,C(9,7,9),np.clip(np.sin(t*38),0,1)*np.clip(1-t*1.3,0,1)*.5); c=mix(c,C(150,142,132),line*.3)
    else: c=mix(c,C(64,34,32),np.clip(1-n*1.4,0,1)*.4)
    return mix(c,C(128,121,116),np.clip(fbm(v*3.3,87)*2.5-.7,0,1)*.35)
def zoom(H): return [1.6 if b=='Head' else 1 for v,f,b,k in H]
