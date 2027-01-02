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
# --- голова: почти человеческое лицо, расколотое сверху донизу. Закрытое - бледная маска с провалами глаз и швом из зубов
ell('Head',h+V(0,.16,.1),V(.4,.52,.5),.2); ell('Head',h+V(0,.34,.42),V(.34,.36,.44),.2)
SOCKET,NOSE=V(.285,.1,-1.0),V(.07,-.17,-1.13)
for s,b in((-1,'JawL'),(1,'JawR')):
    j=P_(b); q=lambda x,y,z:j+V(s*x,y,z)
    ell(b,q(.2,.34,-.34),V(.3,.46,.56),.14); ell(b,q(.17,.5,-.62),V(.24,.3,.32),.12) # свод черепа, лоб
    cap(b,q(.46,.24,-.62),q(.1,.25,-1.05),.1,.075,.06); cap(b,q(.47,-.04,-.4),q(.25,-.16,-.98),.095,.085,.06) # надбровье, скула
    cap(b,q(.07,.16,-1.04),q(.07,-.1,-1.13),.075,.05,.05); cap(b,q(.14,-.2,-.9),q(.08,-.4,-1.02),.13,.1,.07) # переносица, верхняя челюсть
    cap(b,q(.4,-.1,-.15),q(.34,-.5,-.42),.1,.09,.07); cap(b,q(.34,-.5,-.42),q(.09,-.83,-.9),.09,.1,.06); ell(b,q(.1,-.82,-.88),V(.12,.12,.13),.05) # угол и край нижней челюсти, подбородок
    for x in(.3,.2): cap(b,q(x+.08,-.1,-.62),q(x,-.58,-.72),.035,.03,.05) # жилы в провале щеки
    cap(b,q(.05,.42,-1.0),q(.05,-.8,-.98),.055,.055,.05) # рваный край разреза
    cap(b,q(.1,.56,-.84),q(.1,.3,-.95),.1,.085,.07) # лоб сходится с краем разреза без щели
    _f.HOLES.append((j+SOCKET*V(s,1,1),V(.135,.125,.2))); _f.HOLES.append((j+NOSE*V(s,1,1),V(.04,.1,.13))); _f.HOLES.append((q(.34,-.33,-.78),V(.09,.13,.1)))
    for dp,r_,x_ in((.2,.07,.12),(.42,.085,.15)): # дёсны под внутренними рядами зубов
        g_=[q(x_,.36-1.16*t,-1.03-.09*np.sin(t*3.)+.1*t*t+dp+.05) for t in np.linspace(.02,1,9)]; [cap(b,c,d,r_,r_,.05) for c,d in zip(g_,g_[1:])]
    _f.HOLES.append((j+V(0,.14,-.34),V(.19,.38,.33))) # нёбо: половины внутри вогнутые
_f.HOLES.append((h+V(0,-.1,-.85),V(.042,1.15,.98))) # щель между половинами
_f.HOLES.append((V(-.34,7.15,.9),V(.13,.2,.36))) # рваная рана на боку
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
    pore=noise(v*17,51); d-=np.clip(pore-.25,0,1)*.014; d+=noise(v*9,52)*.005; nb_=grp(W,['JawL','JawR'])*np.exp(-(np.abs(v[:,0])/.2)**4)*(v[:,2]<-4.95); d+=nb_*np.sin((v[:,2]*.8+v[:,1]*.55)*44+noise(v*4,95)*2.5)*.012; detail.scab=scab; return d,fib,crack
def paint(v,W,fib,crack):
    n=fbm(v*1.1,61)*.5+.5; m=fbm(v*3.1,62)*.5+.5; c=mix(np.tile(C(92,88,80),(len(v),1)),C(128,122,110),n); c=mix(c,C(74,66,62),m*.55) # серая мёртвая кожа
    vein=np.exp(-(np.abs(fbm(v*V(1.7,1.3,1.7),35))/.022)**2); c=mix(c,C(52,44,56),vein*.45)
    c=mix(c,C(150,144,128),np.clip(fib,0,1)*.3); c=mix(c,C(30,27,26),np.clip(-fib,0,1)*.75); c=mix(c,C(16,12,12),crack*.85); c=mix(c,C(52,45,38),np.clip(detail.scab*3,0,1)*.7)
    back=np.clip((v[:,1]-7.4)/1.3,0,1)*np.clip(fbm(v*V(1.3,1.3,1.3),44)*2+.35,0,1)*(1-grp(W,['JawL','JawR','Head'])); c=mix(c,C(34,34,30),back*.8); c=mix(c,C(48,62,40),back*np.clip(fbm(v*3,45)*3,0,1)*.45)
    j=np.zeros(len(v))
    for g in LEGS:
        for b,r in(('Shin'+g,.38),('Foot'+g,.3),('Thigh'+g,.5)): j=np.maximum(j,np.exp(-(np.linalg.norm(v-P_(b),axis=1)/r)**2))
    c=mix(c,C(104,58,50),j*.5*(.5+.5*m)) # суставы стёрты докрасна
    hd=grp(W,['JawL','JawR','Head']); c=mix(c,C(186,178,164),hd*(.5+.35*n)*(1-crack*.6)) # лицо бледнее тела
    eye=np.zeros(len(v)); jaw=grp(W,['JawL','JawR']); red=np.zeros(len(v))
    for s,b in((-1,'JawL'),(1,'JawR')):
        q=P_(b)
        for w,r in((SOCKET+V(0,0,.05),V(.165,.155,.34)),(NOSE,V(.06,.12,.18))): eye=np.maximum(eye,np.exp(-(np.linalg.norm((v-q-w*V(s,1,1))/r,axis=1))**4))
        red=np.maximum(red,np.exp(-(np.linalg.norm((v-q-SOCKET*V(s,1,1))/V(.27,.24,.3),axis=1))**4))
    c=mix(c,C(104,48,44),red*hd*.55); tear=hd*np.exp(-((np.abs(v[:,0])-.3-.03*np.sin(v[:,1]*9))/.05)**2)*(v[:,1]<7.5)*(v[:,2]<-5.5)*np.clip((v[:,1]-6.5)/.9,0,1); c=mix(c,C(34,10,12),tear*.8) # воспалённые веки, тёмные потёки из глаз
    c=mix(c,C(5,4,4),eye*.99)
    hol=np.zeros(len(v))
    for b in('JawL','JawR'): hol=np.maximum(hol,np.exp(-(np.linalg.norm((v-P_(b)-V(0,.14,-.34))/V(.26,.47,.42),axis=1))**6))
    hol=np.maximum(hol,np.exp(-(np.linalg.norm((v-h-V(0,-.03,-.2))/V(.3,.5,.5),axis=1))**6))
    inner=np.maximum(jaw*np.exp(-(np.abs(v[:,0])/.085)**4)*(v[:,2]<-4.95),hol*hd); wound=np.exp(-(np.linalg.norm((v-V(-.34,7.15,.9))/V(.24,.3,.48),axis=1))**4); inner=np.maximum(inner,wound)
    st=np.sin((v[:,2]*.8+v[:,1]*.55)*44+noise(v*4,95)*2.5)*.5+.5; flesh=mix(np.tile(C(38,13,14),(len(v),1)),C(92,48,44),st*.6); flesh=mix(flesh,C(7,5,6),np.clip(hol*1.15,0,1)**2*.93); c=c*(1-inner[:,None])+flesh*inner[:,None] # внутри темно: складки нёба и чёрный провал
    low=grp(W,[b for b in HANDS if b[4]=='F']); gore=np.clip(fbm(v*1.9,78)*2.2+.35,0,1); seam=jaw*np.exp(-(np.abs(v[:,0])/.2)**2)*(v[:,2]<-5.3)*np.clip((7.75-v[:,1])/.8,0,1); blood=np.maximum(np.maximum(seam*(.45+.55*gore),wound*.5),np.clip(low+np.clip((2.2-v[:,1])/2,0,1)*(v[:,2]<.4)*.5,0,1)*gore*.9); c=mix(c,C(64,6,8),blood*.9) # старая кровь на пасти и руках
    mud=np.clip((1.9-v[:,1])/1.9,0,1)*(v[:,2]>.4); c=mix(c,C(30,24,19),mud*.75)
    paint.wet=np.clip(.25+inner*.7+blood*.6+mud*.3+np.clip(fib,0,1)*.1+eye*.4-back*.15,0,1); return np.clip(c,0,1)
FOCUS=6.
def focus(v,W): return np.clip(grp(W,['JawL','JawR','Head'])+grp(W,HANDS)*.35,0,1) # где сетка нужна гуще: лицо видно в упор
def apart(v,W): o=v.copy(); o[:,0]+=1.3*(W[:,ID['JawR']]-W[:,ID['JawL']]); return o # половины лица врозь, иначе при запекании одна попадает в рисунок другой
# --- твёрдое: зубы, когти, обломанные сучья, мох прядями
def spike(a,d,n,L,r,b,k=1,sides=7,seg=10,bend=.15):
    T=np.linspace(0,1,seg); return (*cone([a-d*L*.12+d*t*L+n*(t**2)*L*bend for t in T],r*(1-T**1.5)*(1+.08*np.sin(T*23)*(1-T))+.003,sides,.07,.8),b,k)
def hard():
    rg=np.random.default_rng(11); out=[]
    for s,b in((-1,'JawL'),(1,'JawR')):
        j=P_(b); q=lambda x,y,z:j+V(s*x,y,z); arc=lambda t:(.36-1.16*t,-1.03-.09*np.sin(t*3.)+.1*t*t) # край разреза: высота и глубина
        for row,(kk,deep,lo) in enumerate(((19,0,.13),(13,.2,.18),(9,.42,.2))): # зубы сходятся, как застёжка; в глубине ещё два ряда
            for i in range(kk):
                t=(i+(.5 if s>0 else .0)+.1)/kk; y,z=arc(t); L=lo+.1*rg.random()+(.09 if row==0 and i in(9,13) else 0)
                out.append(spike(q(.075+.03*row,y+rg.uniform(-.012,.012),z+deep+.03),unit(V(-s,rg.uniform(-.2,.12),rg.uniform(-.22,.12))),V(0,-.5,1),L,.02+.06*L,b,1,6,7,.3))
    for i in range(44): # мокрые космы с темени и затылка
        an=rg.uniform(-2.3,2.3); r0=rg.uniform(.15,.95); p=h+V(.37*np.sin(an)*r0,.72-.3*r0**2,.18+.42*np.cos(an)*r0); side_=1 if p[0]>0 else -1; L=rg.uniform(.9,2.1); T=np.linspace(0,1,8); w=rg.uniform(0,6)
        out.append((*cone([p+V(side_*.3*min(t*3,1)+.07*np.sin(t*5+w),-t*t*L*1.05-.08*t,.16*t+.07*np.cos(t*4+w)) for t in T],.026*(1-T*.8)+.003,4,0,.4),'Head',6))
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
    for q in range(30): z=rg.uniform(-1.5,2.4); b='Chest' if z<.2 else 'Belly' if z<1.7 else 'Pelvis'; p=V(rg.uniform(-.16,.16),9.1-.42*(z+1.5)**1.1,z); e=rg.choice([-1,1]); L=rg.uniform(.7,1.7); T=np.linspace(0,1,7); out.append((*cone([p+V(e*(.5*min(t*2.5,1)*(.8+.3*np.sin(q)))+.05*np.sin(t*5+q),-t*t*L,.12*t) for t in T],.026*(1-T*.8)+.003,4,0,.4),b,6)) # грива вдоль хребта
    for q in range(16): z=rg.uniform(-1.6,2.3); b='Chest' if z<.2 else 'Belly' if z<1.7 else 'Pelvis'; s=rg.choice([-1,1]); p=V(s*rg.uniform(.2,.6),7.0-.1*z,z); L=rg.uniform(.4,1.2); T=np.linspace(0,1,6); out.append((*cone([p+V(.08*np.sin(t*4+q),-t*L,.06*np.cos(t*5+q)) for t in T],.035*(1-T*.85)+.003,4,0,.35),b,6))
    return out
def paint_hard(v,b,kind):
    t=np.arange(len(v))/max(len(v)-1,1); n=fbm(v*4.,71)*.5+.5
    if kind==6: return mix(np.tile(C(12,12,11),(len(v),1)),C(40,38,32),n*.8)
    if kind==1: c=mix(np.tile(C(96,38,30),(len(v),1)),C(206,194,158),np.clip(t*3-.35,0,1)); return mix(c,C(120,70,46),n*.35)
    if kind==3: c=mix(np.tile(C(52,40,34),(len(v),1)),C(22,18,17),np.clip(t*1.6,0,1)); return mix(c,C(70,8,8),np.clip(n*1.5-.5,0,1)*(.7 if 'F' in b[4] else .1))
    return mix(mix(np.tile(C(24,23,21),(len(v),1)),C(60,55,46),n),C(112,104,88),np.clip(t*1.6-.9,0,1)*.6)
