# Кровь для экрана и стен: брызги, потёки, мазок руки. Рисуется полем из капель, с бликом и тёмным краем. -> blood_*.png
import numpy as np,os
from PIL import Image,ImageFilter
S=os.path.dirname(os.path.abspath(__file__))+'/'
def grid(w,h): y,x=np.mgrid[0:h,0:w].astype(np.float32); return x,y
def wob(w,h,cell,seed):
    r=np.random.default_rng(seed); g=r.random((h//cell+3,w//cell+3)).astype(np.float32); return np.asarray(Image.fromarray(g).resize((w,h),Image.BICUBIC))
def save(f,name,seed): # f>1 - кровь; толщина даёт блик и насыщенность
    h,w=f.shape; a=np.clip((f-1)*7,0,1); t=np.clip((f-1)/1.6,0,1)**.6
    hgt=np.asarray(Image.fromarray((t*255).astype(np.uint8)).filter(ImageFilter.GaussianBlur(3)),np.float32)/255; gy,gx=np.gradient(hgt*14); sp=np.clip((-gx-gy*1.3)/np.sqrt(1+gx**2+gy**2)-.35,0,1)**2*a
    n=wob(w,h,40,seed)*.5+wob(w,h,9,seed+1)*.5; c=np.stack([.17+.3*(1-t)+.1*n,.008+.014*n,.012+.016*n],-1); c=np.clip(c+sp[...,None]*np.array([1.1,.55,.5]),0,1)
    al=a*(.72+.28*t); Image.fromarray((np.dstack([c,al])*255).astype(np.uint8),'RGBA').save(S+f'blood_{name}.png')
def drops(f,x,y,list_):
    for cx,cy,r,ax,ay in list_: # капля: центр, радиус, вытянутость
        R=max(abs(ax),abs(ay),1)*r*5; x0,x1,y0,y1=int(max(cx-R,0)),int(min(cx+R,f.shape[1])),int(max(cy-R,0)),int(min(cy+R,f.shape[0]))
        if x1<=x0 or y1<=y0: continue
        u,v=x[y0:y1,x0:x1]-cx,y[y0:y1,x0:x1]-cy; L=np.hypot(ax,ay); d=(u*ax+v*ay)/L if L>0 else u; q=(-u*ay+v*ax)/L if L>0 else v; f[y0:y1,x0:x1]+=r*r/((d/max(L,1))**2+q*q+r*r*.12)*.62
rg=np.random.default_rng(5)
w,h=1024,512; x,y=grid(w,h); f=np.zeros((h,w),np.float32) # брызги на весь экран: к краям гуще, середина редкая
l=[]
for _ in range(16):
    an=rg.uniform(0,6.28); cx,cy=w/2+np.cos(an)*w*rg.uniform(.36,.52),h/2+np.sin(an)*h*rg.uniform(.34,.52); l.append((cx,cy,rg.uniform(16,44),1,0))
    for _ in range(26): e=rg.uniform(0,6.28); k=rg.exponential(75)+18; r=rg.uniform(1.4,9)*np.exp(-k/190); l.append((cx+np.cos(e)*k,cy+np.sin(e)*k,r,np.cos(e)*rg.uniform(1,3.2),np.sin(e)*rg.uniform(1,3.2)))
for _ in range(240): l.append((rg.uniform(0,w),rg.uniform(0,h),rg.uniform(.7,3.6),1,0))
drops(f,x,y,l); save(f*(.8+.5*wob(w,h,34,1)),'splat',1)
f=np.zeros((h,w),np.float32); xs=np.arange(w); top=70*wob(w,8,90,4)[0]+40*wob(w,8,22,5)[0]; f+=np.clip(1.9-(y/np.maximum(top,1))**2,0,3) # потёки сверху
for _ in range(58):
    cx=rg.uniform(0,w); L=rg.exponential(120)+30; r=rg.uniform(2,6.5); yy=np.clip(y/L,0,1); d=np.abs(x-cx-6*np.sin(y/37+cx)); f+=np.clip(1.5-(d/(r*(1-.45*yy)))**2,0,1.5)*(y<L)+1.6*r*r*2/((x-cx-6*np.sin(L/37+cx))**2+(y-L)**2+r*r*.5)*.5
save(f*(.8+.4*wob(w,h,30,7)),'drip',7)
w=h=512; x,y=grid(w,h); f=np.zeros((h,w),np.float32) # мазок пятернёй, уезжающий вниз
for i,(px,py,L) in enumerate(((150,190,120),(215,140,150),(285,135,160),(350,175,140),(105,300,70))):
    for q in range(3): u=np.clip((y-py)/(330-20*i),0,1); cx=px+(x[0,0])+18*np.sin(y/90+i)*u+(q-1)*8; f+=np.clip(1.25-((x-cx)/(15-4*u))**2,0,1.2)*(y>py)*(1-u)**.55*(.55+.9*wob(w,h,7,20+i*3+q))
    f+=2.2*18*18/((x-px)**2+((y-py)/1.5)**2+160)*.6
f+=1.7*np.clip(1.3-((x-240)/95)**2-((y-310)/70)**2,0,1)*(.5+.8*wob(w,h,11,50)); save(f,'hand',9)
print([os.path.getsize(S+f'blood_{n}.png')//1024 for n in('splat','drip','hand')])
