import sys; from build import *
v,f=skin(.055,5); n=normals(v,f); W=weights(v,f,it=14); log('высокая',len(v),len(f))
d,fib,vein=detail(v,W); paint.n=n; c=paint(v,W,fib,vein); hv=v+n*d[:,None]; np.savez(S+'high.npz',v=hv.astype(np.float32),f=f.astype(np.int32),c=c.astype(np.float32),r=(.62-.47*paint.wet).astype(np.float32)); log('рельеф')
v,f=skin(.1,10); np.savez(S+'mid.npz',v=v.astype(np.float32),f=f.astype(np.int32)); log('средняя',len(f))
H=hard(); print('твёрдые',sum(len(x[1]) for x in H))
