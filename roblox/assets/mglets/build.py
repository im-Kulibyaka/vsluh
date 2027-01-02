# Монстр «Мглец»: форма, веса, рельеф, краска и твёрдые части. Общая кухня (поле, кожа, шипы) - из assets/spider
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
B.clear(); B.update({k:dict(p=np.array(v[:3]),R=np.eye(3)) for k,v in D['bind'].items()}); DIR={k:np.array(v) for k,v in D['dir'].items()}; LEN=D['long']
prims.clear(); _f.HOLES.clear(); _f.LO,_f.HI=V(-4.9,-.35,-8.0),V(4.9,10.6,6.2)
P_=lambda b:B[b]['p'].copy(); unit=lambda v:v/(np.linalg.norm(v)+1e-9); UP=V(0,1,0); LEGS=('FL','FR','BL','BR'); SIDE={g:(-1 if g[1]=='L' else 1) for g in LEGS}
DIG={g:[k[4:] for k in BONES if k.startswith('Claw'+g)] for g in LEGS}
def frame(d,hint): y=unit(d); x=unit(np.cross(hint,y)); return np.stack([x,y,np.cross(x,y)],1) # столбцы: вбок, вдоль, к hint
# --- туловище: высокая холка, лопатки, рёбра под натянутой кожей, провал живота
ell('Chest',V(0,7.95,-.7),V(.78,.95,1.35),.3); ell('Chest',V(0,8.75,-.45),V(.5,.42,.95),.3); ell('Belly',V(0,7.5,1.05),V(.36,.44,1.05),.3); ell('Pelvis',V(0,6.85,2.45),V(.5,.46,.75),.3)
for s in(-1,1):
    a='Thigh'+('FL' if s<0 else 'FR'); z_='Thigh'+('BL' if s<0 else 'BR')
    R=frame(V(s*.15,-1,-.35),V(s,.25,0)); ell('Chest',V(s*.82,8.45,-.75),V(.42,.85,.13),.16,R); cap('Chest',V(s*.55,9.05,-.5),V(s*.95,8.0,-1.0),.1,.13,.1) # лопатка с гребнем
    cap('Chest',V(s*.25,8.55,-1.5),P_(a),.17,.3,.18); cap('Chest',V(s*.45,7.2,-1.45),P_(a)+V(0,-.25,0),.24,.2,.22) # ключица, грудная
    R=frame(V(s*.25,-1,.25),V(s,.3,0)); ell('Pelvis',V(s*.52,7.05,2.2),V(.38,.5,.14),.14,R); cap('Pelvis',V(s*.2,6.8,2.6),P_(z_),.3,.27,.2) # крыло таза
    for i in range(8): # рёбра - валиками сквозь кожу
        z=-1.75+.38*i; w=.92-.075*abs(i-1.8)-.02*i; y=8.55-.1*i; b='Chest' if i<5 else 'Belly'
        pts=[V(s*w*np.sin(q*2.6)**.75,y-1.75*q*(1-.07*i)+.1,z-.42*q) for q in np.linspace(.04,1,9)]
        for c,d in zip(pts,pts[1:]): cap(b,c,d,.1,.085,.045)
        if i<5: cap('Chest',pts[-1],V(0,6.68-.03*i,-2.0+.42*i),.075,.07,.06) # хрящи к грудине
    cap('Belly',V(s*.24,8.35,-.9),V(s*.2,7.35,2.3),.17,.15,.1); cap('Belly',V(s*.16,6.95,.2),V(s*.2,6.75,2.0),.07,.06,.1)
cap('Chest',V(0,6.75,-2.0),V(0,6.5,.1),.12,.08,.1)
for q in range(16): t=q/15; c=V(.05*np.sin(q*2),9.16-1.95*t**1.25,-1.55+4.3*t); b='Chest' if t<.45 else 'Belly' if t<.75 else 'Pelvis'; cap(b,c-V(0,.16,0),c+V(0,.15,.13),.13,.055,.07); [cap(b,c-V(0,.1,0),c+V(s*.24,-.02,.02),.07,.045,.06) for s in(-1,1)] # позвонки с отростками
# --- шея: гортань, жилы, позвонки
n,t_,h=P_('Neck'),P_('Throat'),P_('Head'); cap('Chest',V(0,8.45,-1.1),n,.42,.33,.25); cap('Neck',n,t_,.27,.22,.15); cap('Throat',t_,h,.22,.25,.15)
for b,a,c in(('Neck',n,t_),('Throat',t_,h)):
    d=unit(c-a); u=unit(UP-d*(UP@d))
    for s in(-1,1): cap(b,a+V(s*.24,0,0)-u*.1,c+V(s*.2,0,0)+u*.04,.075,.07,.06); cap(b,a+V(s*.13,0,0)+u*.24,c+V(s*.1,0,0)+u*.2,.08,.07,.06)
    for q in range(4): e=a+(c-a)*(q+.5)/4; cap(b,e+u*.18,e+u*.4+V(0,0,.08),.085,.035,.05); ell(b,e-u*.24,V(.11,.05,.05),.05) # остистые отростки и кольца гортани
# --- голова: длинный череп, расколотый сверху донизу; глазницы, скулы, дёсны
ell('Head',h+V(0,.02,.12),V(.36,.46,.42),.2)
for s,b in((-1,'JawL'),(1,'JawR')):
    j=P_(b); q=lambda x,y,z:j+V(s*x,y,z)
    ell(b,q(.24,.2,-.42),V(.24,.5,.62),.12); cap(b,q(.22,.32,-.4),q(.11,-.02,-2.1),.27,.1,.1); cap(b,q(.2,-.22,-.15),q(.1,-.3,-1.95),.19,.08,.1) # череп, верх морды, низ
    cap(b,q(.4,.36,-.55),q(.2,.3,-1.25),.1,.06,.06); cap(b,q(.42,.36,-.55),q(.36,.52,-.05),.1,.07,.06) # надбровье
    cap(b,q(.46,.0,-.35),q(.27,-.05,-1.3),.09,.06,.06); cap(b,q(.4,-.02,-.2),q(.3,-.34,-.1),.1,.1,.08) # скула, желвак
    for y0,y1 in((.06,-.1),(-.16,-.26)): cap(b,q(.1,y0,-.5),q(.06,y1,-2.0),.07,.05,.04)      # дёсны
    for k in range(3): cap(b,q(.36-.05*k,.5-.05*k,-.1-.28*k),q(.34-.05*k,.66-.06*k,.05-.28*k),.06,.025,.05)
    _f.HOLES.append((q(.5,.17,-.82),V(.12,.11,.15))); _f.HOLES.append((q(.24,.1,-1.62),V(.035,.05,.13)))
_f.HOLES.append((h+V(0,-.02,-1.35),V(.055,1.2,1.42))) # щель между половинами
# --- конечности: кость, обтянутая кожей, сухие мышцы, сухожилия, узлы суставов
def limb(g):
    f=1. if g[0]=='F' else .92; s=SIDE[g]; a,k,t=P_('Thigh'+g),P_('Shin'+g),P_('Foot'+g); out=unit(k-(a+t)/2)
    b='Thigh'+g; d=unit(k-a); L=np.linalg.norm(k-a); R=frame(d,out); q=lambda x,y,z:a+R@V(x,y*L,z)
    cap(b,a,k,.25*f,.15*f,.14); ell(b,q(0,.24,.1*f),V(.25*f,L*.27,.24*f),.12,R); ell(b,q(.1*f,.3,-.13*f),V(.17*f,L*.25,.17*f),.1,R); ell(b,q(-.13*f,.22,-.06*f),V(.16*f,L*.2,.17*f),.1,R)
    cap(b,q(0,.5,.16*f),q(0,.99,.2*f),.06*f,.075*f,.06); cap(b,q(.1*f,.5,-.12*f),q(.12*f,.97,-.05),.05*f,.05*f,.05); ell(b,a,V(.33,.33,.33)*f,.16)
    b='Shin'+g; ell(b,k,V(.235,.24,.235)*f,.1); cap(b,k-out*.02,k+out*.24*f-d*.02,.16*f,.07*f,.07); [ell(b,k+R[:,0]*w*.17*f,V(.11,.13,.13)*f,.06) for w in(-1,1)]
    d=unit(t-k); L=np.linalg.norm(t-k); R=frame(d,out); q=lambda x,y,z:k+R@V(x,y*L,z)
    cap(b,k,t,.17*f,.105*f,.1); ell(b,q(.05,.2,-.1*f),V(.15*f,L*.2,.16*f),.1,R); ell(b,q(-.07,.17,.05),V(.13*f,L*.17,.14*f),.09,R)
    for w in(-1,0,1): cap(b,q(w*.09,.3,.08*f),q(w*.11,.97,.06),.035,.04,.035) # сухожилия к пальцам
    cap(b,q(0,.35,-.1*f),q(0,.96,-.12),.045,.055,.045)
    b='Foot'+g; ell(b,t+V(0,.02,0),V(.2,.14,.21)*f,.08)
    for e in DIG[g]:
        c,n_='Claw'+e,'Nail'+e; p0,p1=P_(c),P_(n_); w=DIR[n_]; cap(b,t,p0,.13*f,.09*f,.07); cap(c,p0,p1,.085*f,.06*f,.05); ell(c,p0,V(.1,.1,.1)*f,.05); ell(n_,p1,V(.1,.095,.1)*f,.04); cap(n_,p1,p1+w*.52*B[n_]['len'],.064*f,.05*f,.04); ell(n_,p1+w*.5*B[n_]['len'],V(.07,.066,.07)*f,.03)
for g in LEGS:
    for e,dg in zip(DIG[g],LEN[g]): B['Nail'+e]['len']=dg
    limb(g)
_b.WARTS=[]
# --- веса
link=[('Pelvis','Belly'),('Belly','Chest'),('Chest','Neck'),('Neck','Throat'),('Throat','Head'),('Head','JawL'),('Head','JawR')]
for g in LEGS: link+=[('Chest' if g[0]=='F' else 'Pelvis','Thigh'+g),('Thigh'+g,'Shin'+g),('Shin'+g,'Foot'+g)]+[x for e in DIG[g] for x in(('Foot'+g,'Claw'+e),('Claw'+e,'Nail'+e))]
ADJ=np.eye(N,dtype=bool)
for a,b in link: ADJ[ID[a],ID[b]]=ADJ[ID[b],ID[a]]=True
for k,v in dict(B=B,BONES=BONES,ID=ID,N=N,ADJ=ADJ).items(): setattr(_b,k,v)
_b.LONG=[]; normals,noise,fbm,mix,C,cone,ball,horn,plate,graph,log,grp=_b.normals,_b.noise,_b.fbm,_b.mix,_b.C,_b.cone,_b.ball,_b.horn,_b.plate,_b.graph,_b.log,_b.grp
def weights(v,f,tau=.09,it=10): return _b.weights(v,f,tau,it)
LINES=[(a+g,a+g,c+g) for g in LEGS for a,c in(('Thigh','Shin'),('Shin','Foot'))]
HANDS=[x+e for g in LEGS for e in DIG[g] for x in('Claw','Nail')]+['Foot'+g for g in LEGS]
def wrinkles(v,W): # складки кожи поперёк сгибов
    w=np.zeros(len(v))
    for g in LEGS:
        for b,c in(('Shin'+g,P_('Shin'+g)),('Foot'+g,P_('Foot'+g))): r=np.linalg.norm(v-c,axis=1); d=unit(P_('Foot'+g)-P_('Shin'+g)); w+=np.exp(-(r/.34)**2)*np.sin(((v-c)@d)*46+noise(v*5,8)*2)
    return w
def detail(v,W): # кожа, высохшая до коры: борозды вдоль тела и конечностей, трещины, поры, коросты
    d=np.zeros(len(v)); fib=np.zeros(len(v))
    for b,p,q in LINES:
        w=W[:,ID[b]]; s=w>.03; a,c=P_(p),P_(q); y=unit(c-a); x=unit(np.cross(y,V(.3,.1,1))); z=np.cross(y,x); o=v[s]-a; t=o@y; an=np.arctan2(o@z,o@x)+t*.35
        g=np.stack([np.cos(an)*2.8,np.sin(an)*2.8,t*.75+ID[b]*5],1); m=noise(g,3)*.6+noise(g*V(2.3,2.3,2),5)*.45; fib[s]+=w[s]*(1-np.abs(m)*2.5)
    hands=grp(W,HANDS); rest=1-grp(W,[b for b,_,_ in LINES])-hands; m=noise(v*V(3.2,3.2,1.1),21)*.7+noise(v*V(7,7,2.4),23)*.4; fib+=np.clip(rest,0,1)*(1-np.abs(m)*2.4)
    d+=np.minimum(fib,0)*.034+np.maximum(fib,0)*.018; cr=np.abs(fbm(v*V(2.2,1.7,2.2),33)); crack=np.exp(-(cr/.03)**2)*(1-hands*.7); d-=crack*.035
    sc_=noise(v*V(6,3.5,6),91); scab=np.clip(sc_-.2,0,1); d+=scab*.05*(1-hands); d+=wrinkles(v,W)*.008
    pore=noise(v*17,51); d-=np.clip(pore-.25,0,1)*.014; d+=noise(v*9,52)*.005; detail.scab=scab; return d,fib,crack
def paint(v,W,fib,crack):
    n=fbm(v*1.1,61)*.5+.5; m=fbm(v*3.1,62)*.5+.5; c=mix(np.tile(C(92,88,80),(len(v),1)),C(128,122,110),n); c=mix(c,C(74,66,62),m*.55) # серая мёртвая кожа
    vein=np.exp(-(np.abs(fbm(v*V(1.7,1.3,1.7),35))/.022)**2); c=mix(c,C(52,44,56),vein*.45)
    c=mix(c,C(150,144,128),np.clip(fib,0,1)*.3); c=mix(c,C(30,27,26),np.clip(-fib,0,1)*.75); c=mix(c,C(16,12,12),crack*.85); c=mix(c,C(52,45,38),np.clip(detail.scab*3,0,1)*.7)
    back=np.clip((v[:,1]-7.4)/1.3,0,1)*np.clip(fbm(v*V(1.3,1.3,1.3),44)*2+.35,0,1)*(1-grp(W,['JawL','JawR','Head'])); c=mix(c,C(34,34,30),back*.8); c=mix(c,C(48,62,40),back*np.clip(fbm(v*3,45)*3,0,1)*.45)
    j=np.zeros(len(v))
    for g in LEGS:
        for b,r in(('Shin'+g,.38),('Foot'+g,.3),('Thigh'+g,.5)): j=np.maximum(j,np.exp(-(np.linalg.norm(v-P_(b),axis=1)/r)**2))
    c=mix(c,C(104,58,50),j*.5*(.5+.5*m)) # суставы стёрты докрасна
    hd=grp(W,['JawL','JawR','Head']); c=mix(c,C(164,154,134),hd*(.35+.35*n)*(1-crack)) # череп светлее
    eye=np.zeros(len(v)); jaw=grp(W,['JawL','JawR'])
    for s,b in((-1,'JawL'),(1,'JawR')): eye=np.maximum(eye,np.exp(-(np.linalg.norm((v-P_(b)-V(s*.44,.17,-.82))/V(.17,.17,.2),axis=1))**4)); eye=np.maximum(eye,np.exp(-(np.linalg.norm((v-P_(b)-V(s*.22,.1,-1.62))/V(.08,.08,.16),axis=1))**4))
    c=mix(c,C(10,8,8),eye*.95)
    inner=jaw*np.exp(-(np.abs(v[:,0])/.1)**4)*(v[:,2]<-4.95); st=np.sin(v[:,1]*31+v[:,2]*17+noise(v*4,95)*4)*.5+.5; flesh=mix(np.tile(C(92,14,16),(len(v),1)),C(150,52,48),st*.7); c=c*(1-inner[:,None])+flesh*inner[:,None] # мокрое мясо внутри
    low=grp(W,[b for b in HANDS if b[4]=='F']); gore=np.clip(fbm(v*1.9,78)*2.2+.35,0,1); blood=np.maximum(jaw*np.clip((-5.7-v[:,2])/.9,0,1)*gore,np.clip(low+np.clip((2.2-v[:,1])/2,0,1)*(v[:,2]<.4)*.5,0,1)*gore*.85); c=mix(c,C(64,6,8),blood*.85) # старая кровь на морде и руках
    mud=np.clip((1.9-v[:,1])/1.9,0,1)*(v[:,2]>.4); c=mix(c,C(30,24,19),mud*.75)
    paint.wet=np.clip(.25+inner*.7+blood*.6+mud*.3+np.clip(fib,0,1)*.1+eye*.4-back*.15,0,1); return np.clip(c,0,1)
# --- твёрдое: зубы, когти, обломанные сучья, мох прядями
def spike(a,d,n,L,r,b,k=1,sides=7,seg=10,bend=.15):
    T=np.linspace(0,1,seg); return (*cone([a-d*L*.12+d*t*L+n*(t**2)*L*bend for t in T],r*(1-T**1.5)*(1+.08*np.sin(T*23)*(1-T))+.003,sides,.07,.8),b,k)
def hard():
    rg=np.random.default_rng(11); out=[]
    for s,b in((-1,'JawL'),(1,'JawR')):
        j=P_(b); q=lambda x,y,z:j+V(s*x,y,z)
        for y0,y1,kk,lo in((.06,-.1,17,.2),(-.16,-.26,15,.17),(.3,.06,9,.13)): # три ряда тонких кривых зубов навстречу другой половине
            for i in range(kk): t=(i+.5)/kk; L=(lo+.16*rg.random()+(.16 if i in(kk-2,kk-3) else 0)); out.append(spike(q(.1-.04*t,y0+(y1-y0)*t+rg.uniform(-.03,.03),-.45-1.6*t),unit(V(-s,rg.uniform(-.35,.35),rg.uniform(-.1,.45))),V(0,0,1),L,.026+.05*L,b,1,6,7,.35))
        for i in range(3): out.append(spike(q(.05,-.02-.11*i,-2.06+.02*i),unit(V(-s*.25,-.35+.3*i,-1)),V(-s,0,.3),.3-.05*i,.045,b,1,6,7,.5)) # клыки на конце
        for i in range(5): out.append(spike(q(.36-.03*i,.6-.03*i,.12-.24*i),unit(V(s*.35,.7,.75)),V(0,.2,1),.34+.3*rg.random(),.035,b,2,5,6,.3)) # щетина сучков на затылке
    def twig(a,d,L,r,b,depth=1):
        T=np.linspace(0,1,10); w=V(*rg.uniform(-.4,.4,3)); way=[a+d*t*L+w*np.sin(t*3)*L*.2+V(0,-.28,.3)*t*t*L for t in T]; out.append((*cone(way,r*(1-.8*T)*(1+.12*np.sin(T*19))+.004,7,.09),b,2))
        if depth:
            for q in(4,7): e=unit(d+V(*rg.uniform(-.8,.8,3))); twig(way[q],e,L*.42,r*.45,b,depth-1)
    for x,z,L in((-.4,-1.2,1.0),(.34,-.9,1.35),(-.28,-.35,1.25),(.45,-1.6,.75),(-.6,-.7,.8),(.25,.15,.95),(-.2,.6,.6)): twig(V(x*.75,8.62-max(0,z+.3)*.8-abs(x)*.25,z),unit(V(x*.9,.95,.75)),L*1.25,.085,'Chest')
    for x,z in((-.2,2.0),(.22,2.35)): twig(V(x,6.95,z),unit(V(x,.9,.8)),.85,.055,'Pelvis',0)
    for g in LEGS:
        k=P_('Shin'+g); o=unit(k-(P_('Thigh'+g)+P_('Foot'+g))/2); out.append(spike(k+o*.16,unit(o+V(0,.35,0)),UP,.55,.075,'Shin'+g,2,7,9,.3)) # шпора локтя
        for e in DIG[g]: nb='Nail'+e; w=DIR[nb]; L=B[nb]['len']; flat=unit(V(w[0],0,w[2])); out.append(spike(P_(nb)+w*.46*L+V(0,.015,0),unit(w+flat*.42),unit(w-flat*.5),.62*L,.05,nb,3,8,8,.3)) # когти
        rows=[('Thigh'+g,P_('Thigh'+g),k,5),('Shin'+g,k,P_('Foot'+g),7)]
        for b,a,c,cnt in rows: # пряди мха и лоскуты свисают вниз
            for q in range(cnt): y=rg.uniform(.2,.85); p=a*(1-y)+c*y+V(rg.uniform(-.1,.1),-.1,rg.uniform(-.1,.1)); L=rg.uniform(.25,.75); T=np.linspace(0,1,5); out.append((*cone([p+V(.06*np.sin(t*4+q),-t*L,.05*np.cos(t*5+q)) for t in T],.028*(1-T*.85)+.003,4,0,.35),b,6))
    for q in range(16): z=rg.uniform(-1.6,2.3); b='Chest' if z<.2 else 'Belly' if z<1.7 else 'Pelvis'; s=rg.choice([-1,1]); p=V(s*rg.uniform(.2,.6),7.0-.1*z,z); L=rg.uniform(.4,1.2); T=np.linspace(0,1,6); out.append((*cone([p+V(.08*np.sin(t*4+q),-t*L,.06*np.cos(t*5+q)) for t in T],.035*(1-T*.85)+.003,4,0,.35),b,6))
    return out
def paint_hard(v,b,kind):
    t=np.arange(len(v))/max(len(v)-1,1); n=fbm(v*4.,71)*.5+.5
    if kind==6: return mix(np.tile(C(22,24,17),(len(v),1)),C(56,60,40),n)
    if kind==1: c=mix(np.tile(C(96,38,30),(len(v),1)),C(206,194,158),np.clip(t*3-.35,0,1)); return mix(c,C(120,70,46),n*.35)
    if kind==3: c=mix(np.tile(C(52,40,34),(len(v),1)),C(22,18,17),np.clip(t*1.6,0,1)); return mix(c,C(70,8,8),np.clip(n*1.5-.5,0,1)*(.7 if 'F' in b[4] else .1))
    return mix(mix(np.tile(C(24,23,21),(len(v),1)),C(60,55,46),n),C(112,104,88),np.clip(t*1.6-.9,0,1)*.6)
