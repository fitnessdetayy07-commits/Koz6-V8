"""Seamless fissured bark, moss and a needle canopy cutout, generated as material maps."""
import numpy as np
from scipy.ndimage import gaussian_filter
from scipy.spatial import cKDTree
from PIL import Image, ImageDraw
from math import pi, sin, cos
import random

def maps(g):
 rng=np.random.default_rng(9384)
 N=1024
 y,x=np.mgrid[:N,:N]/N
 def noise(w,h=None):
  f=gaussian_filter(rng.normal(size=(N,N)),(h or w,w),mode='wrap')
  return f/f.std()
 def cells(nx,ny,xx,yy):
  pts=rng.random((nx*ny,2))*[nx,ny]
  dist,index=cKDTree(pts,boxsize=[nx,ny]).query(np.c_[xx.ravel()%1*nx,yy.ravel()%1*ny],2)
  gap=(dist[:,1]-dist[:,0]).reshape(N,N)
  return gap,rng.normal(size=nx*ny)[index[:,0]].reshape(N,N)
 fine=noise(.5);mid=noise(3);wide=noise(14)
 xx=x+.011*noise(16,52)+.0038*noise(5,12)+.0016*mid+.00045*fine
 yy=y+.012*noise(14,24)+.0022*mid+.0008*fine
 seam,tiles=cells(22,6,xx,yy)
 crack,flakes=cells(47,15,xx,yy)
 groove=np.exp(-seam*17);splt=np.exp(-crack*27)
 grain=noise(.8,4)
 val=.84+.076*tiles+.052*flakes-.69*groove-.16*splt+.046*mid+.04*fine+.04*wide+.055*grain
 height=.55+.036*tiles-.26*groove-.09*splt+.014*fine+.026*grain+.015*mid
 def surface(name,light,relief,scale):
  g.material(name,None,.91)
  m=g.D['materials'][-1]
  m['pbrMetallicRoughness']['baseColorTexture']=g.tex(name+'_color',light)
  dx,dy=[(np.roll(relief,1,i)-np.roll(relief,-1,i))*scale for i in (1,0)]
  n=np.stack([dx,-dy,np.ones_like(dx)],-1)
  m['normalTexture']=g.tex(name+'_normal',.5+.5*n/np.linalg.norm(n,axis=2,keepdims=True))
 surface('ScotsBark',np.stack([val,val-.04+.043*tiles,val-.084+.052*flakes],-1),height,4.2)
 patch=np.clip(.45+noise(32)*.27+.1*wide+.09*mid+.07*fine,0,1)
 soil=(.84+.14*fine+.07*mid+.05*wide)[:,:,None]
 surface('PineLitter',soil*(np.array([.51,.323,.19])+patch[:,:,None]*[.035,.31,.026]),patch*.16+.077*mid+.053*fine,2.5)
 g.material('DryNeedle',None,.81)
 # Each spray carries individual tapered needles and ochre buds. Two UV variants.
 R=random.Random(481);u=R.uniform
 canvas=Image.new('RGBA',(2048,1024));draw=ImageDraw.Draw(canvas)
 def seg(a,b,w,c):
  d=b-a;v=np.array([-d[1],d[0]])*(w/max(1,np.linalg.norm(d)))
  draw.polygon([tuple(a-v),tuple(a+v),tuple(b+v*.14),tuple(b-v*.14)],fill=c)
 def bud(base,tip,radius):
  v=tip-base;angle=np.arctan2(v[1],v[0])
  seg(base,tip,9,(111,70,37,255))
  for k in range(164):
   t=u(.1,1);orig=base+t*v;ang=angle+u(-1,1)*(1.95-1.01*t)
   d=radius*u(.41,1.07)
   dest=orig+d*np.array([cos(ang),sin(ang)])
   f=u(.52,1.09)*(.56+.52*t);h=u(-7,8)
   seg(orig,dest,u(1.48,3.04),(int(118*f+h),int(139*f+h),int(95*f),255))
  seg(tip,tip+np.array([cos(angle),sin(angle)])*18,6,(181,117,61,255))
 for j in range(2):
  base=np.array([512+j*1024,1022])
  tip=base+[30, -851]
  seg(base,tip,16,(114,75,43,255))
  for i in range(9):
   side=1 if i%2 else -1
   t=i/10;root=base+(tip-base)*(.12+t*.69)
   end=root+np.array([side*u(236,342)*(1-.58*t),-u(161,254)])
   seg(root,end,8,(91,62,32,255))
   bud(end*.67+root*.33,end,u(90,136))
   p=root*.34+end*.66
   bud(p,p+[u(-48,48),-98],98)
  bud(base*.24+tip*.76,tip,137)
 g.M['PineTips']=len(g.M)
 g.D['materials'].append(dict(name='PineTips',doubleSided=True,alphaMode='MASK',alphaCutoff=.39,pbrMetallicRoughness=dict(baseColorTexture=g.tex('Tufts',np.asarray(canvas)/255.),metallicFactor=0,roughnessFactor=.9)))
