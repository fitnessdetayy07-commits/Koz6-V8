"""Procedural 4 m forest-floor tile. RGB channels store reflectance, moss, height."""
import numpy as np
from scipy.ndimage import gaussian_filter
from PIL import Image,ImageDraw
import random,math
R=random.Random(775)
U=R.uniform
rng=np.random.default_rng(131)
n=4096
def layer(k):
 a=rng.normal(size=(k,k)).astype('f')
 if k==n:return a
 scale=n//k
 tile=np.tile(a,(3,3))
 return np.array(Image.fromarray(tile).resize((n*3,n*3),Image.Resampling.BICUBIC).crop((n,n,n*2,n*2)),dtype='f')
def clip(a):return np.clip(a,0,1)
coarse=layer(8)*.49+layer(32)*.32+layer(128)*.22
fine=layer(512)*.49+layer(1024)*.4+layer(2048)*.36+layer(n)*.21
moss=clip((coarse+.225*fine+.27*layer(64)+.12*layer(256)-.12)*2.62)
grit=clip(.48+.155*fine+.068*layer(256)+.07*layer(64))
bump=Image.new('L',(n,n))
draw=ImageDraw.Draw(bump)
for j in range(15700):
 x,y=R.randrange(n),R.randrange(n)
 k=U(1,3.8)**2
 if j%11==0:k*=2.5
 if min(x,y,n-x,n-y)<2*k:continue
 a=U(0,math.tau)
 points=[]
 for i in range(8):
  r=k*U(.64,1.17);q=r*math.cos(i*math.pi/4);w=.67*r*math.sin(i*math.pi/4)
  points.append((x+q*math.cos(a)-w*math.sin(a),y+w*math.cos(a)+q*math.sin(a)))
 draw.polygon(points,R.randint(90,245))
stone=np.asarray(bump,dtype='f')/255
bump=Image.new('L',(n,n))
draw=ImageDraw.Draw(bump)
for j in range(16300):
 x,y=R.randrange(48,n-48),R.randrange(48,n-48)
 if moss[y,x]>.7 or stone[y,x]>.1:continue
 a=U(0,math.tau);l=U(13,47);v=l*math.cos(a);w=l*math.sin(a)
 draw.line([(x-v,y-w),(x-.08*w,y+.08*v),(x+v,y+w)],R.randint(120,255),R.randint(1,3))
needle=np.asarray(bump,dtype='f')/255
shadow=gaussian_filter(stone+needle,2,mode='wrap')
moss*=1-clip(stone+needle)
height=clip(grit*.48+gaussian_filter(stone,1.75)*.57+needle*.19+.16*moss+.055*fine)
tone=clip(grit*.83+.08+.055*coarse-.53*shadow+.65*stone+.53*needle+.056*layer(n))
Image.fromarray((np.stack([tone,moss,height],2)*255).astype('uint8')).save('art/Understory.png',compress_level=2)
