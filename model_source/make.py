"""KÖZ procedural mesh source. Run in this directory with Python, NumPy, SciPy, Pillow."""
import numpy as np,json,struct,io,random,sys
from math import *
from PIL import Image
from scipy.ndimage import gaussian_filter as blur, map_coordinates
from scipy.spatial.transform import Rotation
from collections import defaultdict
A=np.asarray
R=random.Random(32)
U=R.uniform
rng=np.random.default_rng(573)
D={k:[] for k in 'meshes nodes materials textures images accessors bufferViews'.split()}
D.update(asset={'version':'2.0','generator':'KOZ Field models'},scene=0,scenes=[{'nodes':[]}])
buf=bytearray()
def view(b):
 buf.extend(b'\0'*(-len(buf)%4));i=len(D['bufferViews']);D['bufferViews'].append(dict(buffer=0,byteOffset=len(buf),byteLength=len(b)));buf.extend(b);return i
def acc(a,ix=False):
 a=A(a,'<u4' if ix else '<f4')
 rec=dict(bufferView=view(a.tobytes()),componentType=5125 if ix else 5126,count=len(a),type='SCALAR' if ix else 'VEC'+str(a.shape[1]))
 if not ix:rec.update(min=a.min(0).tolist(),max=a.max(0).tolist())
 D['accessors'].append(rec);return len(D['accessors'])-1
def tex(name,a):
 out=io.BytesIO();Image.fromarray(np.clip(a*255,0,255).astype('uint8')).save(out,format='PNG')
 i=len(D['images']);D['images'].append(dict(name=name,bufferView=view(out.getvalue()),mimeType='image/png'));D['textures'].append(dict(source=i));return dict(index=i)
M={}
def material(name,h=None,rough=.8,metal=0,bump=1,glow=None):
 p=dict(roughnessFactor=rough,metallicFactor=metal)
 m=dict(name=name,pbrMetallicRoughness=p,doubleSided=True)
 if glow:m.update(emissiveFactor=glow)
 if h is not None:
  h=h.clip(.14,1.0)
  p['baseColorTexture']=tex(name+'_grain',np.stack([h,h,h],-1))
  dx,dy=[(np.roll(h,1,i)-np.roll(h,-1,i))*bump for i in (1,0)]
  n=np.stack([dx,-dy,np.ones_like(h)],-1)
  m['normalTexture']=tex(name+'_relief',.5+.5*n/np.linalg.norm(n,axis=2,keepdims=True))
 M[name]=len(M);D['materials'].append(m)
n=512
Y,X=np.mgrid[:n,:n]/n
def noise(x,y=None):
 a=blur(rng.normal(size=X.shape),[y or x,x],mode='wrap');return (a-a.mean())/a.std()
def warp(a,w):return map_coordinates(a,[Y*n,(X+w)*n],mode='grid-wrap',order=1)
fine=noise(.47);mid=noise(2);wide=noise(12);macro=noise(37)
w=macro*.01+noise(6)*.003
material('hide',.85+.045*mid+.046*fine+.04*wide-.12*np.exp(-abs(mid)*9),.63,0,1.15)
material('cloth',.87+.05*mid+.028*wide+.03*fine+.052*np.cos(2*pi*X*116)*np.sin(2*pi*Y*119),.92,0,1.7)
material('fur',.82+.054*wide+.03*macro+.045*fine+warp(.125*noise(.48,7)+.054*noise(1.7,17),w*.27),.97,0,1.3)
material('bark',.82+.043*fine+.08*mid+warp(.115*noise(4,30)-.37*(noise(1.5,17)<-1.25)+.055*noise(.6,9),w),.93,0,1.6)
material('wood',.87+.05*noise(.9,20)+.028*fine+.065*np.sin(tau*(X+w)*48+noise(5,29)),.7,0,.9)
material('granite',.82+.087*mid+.08*fine+.08*wide+.045*macro+.125*np.exp(-abs(wide+.31*mid)*9),.9,0,1.55)
material('steel',.88+.038*mid+.044*noise(.5,14)+.03*wide,.34,.82,.39)
material('silk',.91+.032*mid+.022*fine,.44,0,.33)
material('eye',None,.19)
material('lamp',None,.4,0,1,[1,.48,.11])
material('fire',None,.65,0,1,[1,.115,.004])
def col(h):return (A(list(bytes.fromhex(h)))/255.)**2.2 if isinstance(h,str) else A(h)
data=defaultdict(lambda:defaultdict(list))
def start(k,org=(0,0,0)):
 global name,o
 name=k;o=A(org)
def geo(m,p,idx,uv,c,seam=0):
 p=A(p,float).reshape(-1,3)-o; idx=A(idx).reshape(-1,3)
 norm=np.zeros_like(p);a,b,d=p[idx].transpose(1,0,2)
 cross=np.cross(b-a,d-a)
 for j in range(3):np.add.at(norm,idx[:,j],cross)
 if seam:
  norm[::seam]+=norm[seam-1::seam];norm[seam-1::seam]=norm[::seam]
 norm/=np.maximum(np.linalg.norm(norm,axis=1,keepdims=True),1e-10)
 colors=np.broadcast_to(col(c),p.shape)
 data[name][m].append((p,norm,A(uv).reshape(-1,2),colors,idx))
def grid(n,k,flip=False):
 a=(np.arange(k-1)[:,None]*(n+1)+np.arange(n)).ravel()
 idx=np.stack([a,a+n+1,a+1,a+1,a+n+1,a+n+2],1).reshape(-1,3)
 return idx[:,::-1] if flip else idx
def turn(v,rot):
 return v if rot is None else Rotation.from_rotvec(rot).apply(v)
def powr(a,e):return np.sign(a)*abs(a)**e
def loft(m,c,pos,rows,n=16,e=1,rot=None,rough=0,tile=1,tone=None,cap=True):
 # sections y, horizontal radius, depth, centre depth, centre x
 rows=A([list(r)+[0]*(5-len(r)) for r in rows],float)
 if cap:
  rows=np.vstack([rows[0],rows,rows[-1]]);rows[[0,-1],1:3]=.00008
 y,x,z,d,h=rows.T[:,:,None];a=np.linspace(0,tau,n+1)
 rr=1+rough*(.49*np.sin(3*a+5*y)+.35*np.cos(7*a-9*y)+.16*np.sin(13*a-12*y))
 v=np.stack([h+x*powr(np.cos(a),e)*rr,y+0*a,d+z*powr(np.sin(a),e)*rr],2)
 tint=col(c)*np.ones_like(v)
 if tone is not None:tint*=tone(v)
 p=turn(v.reshape(-1,3),rot)+pos
 t=(y-y.min())/max(.001,np.ptp(y));uv=np.stack([a/tau+0*y,1-t+0*a],2)*tile
 geo(m,p,grid(n,len(rows)),uv,tint.reshape(-1,3),n+1)
def ball(m,c,pos,size,n=12,e=1,rot=None,rough=0,tone=None):
 a,b,d=size
 loft(m,c,pos,[(b*sin(u),a*cos(u),d*cos(u)) for u in np.linspace(-1.552,1.552,max(6,int(n*.57)))],n,e,rot,rough,tone=tone)
def block(m,c,pos,size,rot=None,n=12):
 x,y,z=A(size)/2;b=min(x,y,z)*.25
 loft(m,c,pos,[(-y,x-b,z-b),(-y+b,x,z),(y-b,x,z),(y,x-b,z-b)],n,.17,rot)
def rod(m,c,a,b,r,s=None,n=9):
 a=A(a);b=A(b);d=b-a;length=np.linalg.norm(d);d=d/length
 axis=np.cross([0,1,0],d);rot=axis/max(1e-9,np.linalg.norm(axis))*acos(np.clip(d[1],-1,1))
 if d[1]<-.99999999:rot=[pi,0,0]
 if s is None:s=r
 loft(m,c,a,[(0,r,r),(length,s,s)],n,rot=rot)
def line(m,c,pts,r,n=7):
 for a,b in zip(pts,pts[1:]):rod(m,c,a,b,r,n=n)
def end():
 for obj,parts in data.items():
  prim=[]
  for mat,ls in parts.items():
   p,no,uv,co,idx=zip(*ls)
   off=np.cumsum([0]+[len(x) for x in p])
   ii=np.concatenate([i+off[j] for j,i in enumerate(idx)]).ravel()
   attrs={k:acc(np.concatenate(v)) for k,v in zip(['POSITION','NORMAL','TEXCOORD_0','COLOR_0'],[p,no,uv,co])}
   prim.append(dict(attributes=attrs,indices=acc(ii,True),material=M[mat]))
  D['scenes'][0]['nodes'].append(len(D['nodes']));D['nodes'].append(dict(name=obj,mesh=len(D['meshes'])));D['meshes'].append(dict(name=obj,primitives=prim))
 buf.extend(b'\0'*(-len(buf)%4));D['buffers']=[dict(byteLength=len(buf))]
 j=json.dumps(D,separators=(',',':')).encode();j+=b' '*(-len(j)%4)
 with open('../art/field.glb','wb') as f:
  f.write(struct.pack('<4sII',b'glTF',2,len(j)+len(buf)+28)+struct.pack('<I4s',len(j),b'JSON')+j+struct.pack('<I4s',len(buf),b'BIN\0')+buf)
 print(len(data),len(buf))
for script in ('hiker','wolf','camp','forest','equipment'):
 import os
 if os.path.exists(script+'.py'):exec(open(script+'.py').read())
end()
