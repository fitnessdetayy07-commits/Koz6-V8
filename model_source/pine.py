"""Run from model_source to generate the game tree and its far mesh."""
from math import *
import numpy as np,random,sys
from scipy.interpolate import PchipInterpolator
import pine_mesh as g
from pine_surface import maps
from pine_mesh import geo,grid,col,start,ball,rod
R=random.Random(3567)
u=R.uniform
vec=np.asarray
Y=vec([0.,1.,0.])
far='--far' in sys.argv
if not far:maps(g)
else:
 for mat in ('ScotsBark','PineLitter','DryNeedle','PineTips'):g.material(mat)

def unit(x):return x/max(np.linalg.norm(x),1e-8)
def side(angle):return vec([cos(angle),0.,sin(angle)])
def tube(path,r,n=7,tint='976540',rough=.075,cap=False,bend=False):
 path=vec(path,float);r=vec(r,float)
 if far:n=max(3,n//2)
 if bend and not far:
  k=np.arange(len(path));steps=np.linspace(0,k[-1],len(k)*3-2)
  path=PchipInterpolator(k,path)(steps);r=PchipInterpolator(k,r)(steps)
 tangent=np.gradient(path,axis=0);tangent/=np.linalg.norm(tangent,axis=1)[:,None]
 a=np.linspace(0,tau,n+1)
 radial=unit(np.cross(tangent[0],[.1,.07,.97]))
 length=np.r_[0,np.cumsum(np.linalg.norm(np.diff(path,axis=0),axis=1))]
 rr=[];colors=[]
 for i,(p,t) in enumerate(zip(path,tangent)):
  radial=unit(radial-t*np.dot(t,radial));binorm=np.cross(radial,t)
  f=length[i];disp=1+rough*(.7*np.sin(5*a+f)+.44*np.cos(a*3-f*1.2)+.34*np.sin(a*13+f*3)+.17*np.sin(a*24-f))
  rr.append(p+(np.outer(np.cos(a),radial)+np.outer(np.sin(a),binorm))*(r[i]*disp[:,None]))
  tone=col(tint) if type(tint)==str else tint(p)
  colors.extend(tone*(1+.12*np.sin(4*a[:,None]+f)))
 uvs=np.stack([a[None,:]/tau*min(1,max(.16,3.3*max(r)))+0*length[:,None],length[:,None]/max(.42,6*max(r))+0*a],-1)
 geo('ScotsBark',rr,grid(n,len(path)),uvs,colors,n+1)
 if cap:
  ring=rr[-1];center=path[-1]+tangent[-1]*.002
  geo('DryNeedle',np.vstack([ring,center]),[[n+1,j+1,j] for j in range(n)],np.zeros((n+2,2)),'bc925e')

def foliage(pos,d,L,warm):
 # Bent crossed sprays grow away from the central twig.
 d=unit(d);v=unit(np.cross(d,vec([0.,.01,1.])));w=np.cross(d,v)
 for i in range(1 if far else 2):
  a=pi*i/2+.23
  right=(cos(a)*v+sin(a)*w)*L*.484
  mid=(i%2)*.5
  p=[];uv=[];colors=[]
  for k in range(2 if far else 3):
   t=k/(1 if far else 2)
   for j in [-1,1]:
    p.append(pos+right*j*(1-.17*t)+d*L*t+Y*(t*t*.16*L))
    uv.append([mid+.25+.249*j,1-t])
    colors.append(col('e2f0e1')*(.49+.58*t)*warm)
  geo('PineTips',p,grid(1,2 if far else 3),uv,colors)
def fan(root,d,size,sun):
 d=unit(d);perp=unit(np.cross(d,Y))
 for i in range(3 if far else 8):
  a=i*2.39996
  direction=unit(d+perp*1.23*sin(a)+Y*(.31+.78*cos(a)))
  reach=size*(.49+.45*abs(sin(1.78*i)))
  foliage(root,direction,reach,sun*(.87+.22*sin(i*1.67)))

start('Canopy')
axis=vec([[0,.035,0],[.01,.27,.01],[.041,.6,-.018],[.045,1.14,-.056],[-.014,1.62,-.065],[-.172,2.21,.05],[-.206,2.67,.079],[-.123,3.13,.046],[-.024,3.62,-.041],[.1,4.05,-.124],[.132,4.48,-.167],[.069,4.86,-.123],[-.107,5.29,.013],[-.091,5.57,.072],[-.011,5.94,.056],[.17,6.32,-.036],[.196,6.76,-.1],[.145,7.09,-.05],[.025,7.46,.07]])
def bark(p):
 t=min(1,max(0,(p[1]-2.03)*.28))
 return col('766454')*(1-t)+col('a66b44')*t
radius=[.534,.395,.334,.308,.31,.286,.267,.252,.236,.219,.201,.174,.152,.139,.128,.107,.084,.059,.026]
tube(axis,radius,26,bark,.093,bend=True)
stem=PchipInterpolator(axis[:,1],axis,axis=0)
# Branch break scars and dry forks.
for i,(h,angle,L) in enumerate([(2.06,.06,.84),(2.34,2.13,.53),(2.55,4.27,.64),(2.9,3.28,.61),(2.92,.65,.59),(3.26,5.13,.59),(3.57,.48,.54),(4.76,4.89,.44),(5.45,1.37,.57)]):
 p=stem(h);d=side(angle);s=p+d*L*.59+Y*.136
 tube([p,s,p+d*L+Y*(.32 if i==0 else .196)],[.119,.071,.039],10,bark,cap=True,bend=True)
 if i==0:
  tube([s,s+d*.112+Y*.296,s+d*.32+Y*.385],[.062,.046,.023],8,bark,cap=True)
  tube([s+d*.112+Y*.296,s+d*.051+Y*.41],[.032,.015],7,bark,cap=True)

# Angles, spread and rise follow the front view, with additional lateral scaffolds.
levels=[(3.71,.03,2.78,-.2),(3.81,3.19,2.66,-.08),(3.94,1.68,2.52,-.12),(4.15,4.58,2.31,-.13),
(4.25,2.83,2.52,.43),(4.44,5.96,2.36,.71),(4.69,1.01,2.06,.41),(4.96,3.95,2.28,.64),
(5.17,.23,2.18,.61),(5.43,2.29,1.92,.88),(5.53,4.91,1.75,.86),(5.72,3.37,1.84,.71),
(5.95,.85,1.52,.88),(6.16,4.14,1.41,.86),(6.43,2.91,1.1,.74),(6.67,.16,.83,.79),(6.91,1.76,.63,.58)]
for i,(h,a,L,lift) in enumerate(levels):
 d=side(a);w=side(a+pi/2);q=stem(h)
 path=vec([q,q+d*L*.17+Y*(.22+lift*.16), q+d*L*.36+Y*(.216+lift*.41)+w*.061,q+d*L*.565+Y*(.116+lift*.6)-w*.068,q+d*L*.77+Y*(.052+lift*.82)+w*.08,q+d*L+Y*lift])
 thick=min(.138,.034+L*.039)*(1 if i<12 else .67)
 tube(path,thick*vec([1,.81,.66,.43,.25,.081]),10,bark,bend=True)
 fan(path[-1]-.15*d,d+.58*Y,.78 if h<5.5 else .656,.9+.07*(h-4))
 for j in range(1,5):
  sign=1 if j%2 else -1
  s=path[j];f=unit(d*.54+w*sign*u(.47,.99)+Y*u(.143,.46))
  span=L*(.48-.061*j)
  m=s+f*.52*span+Y*.089;end=s+f*span+Y*(.14 if i>3 else -.043)
  tube([s,m,end],thick*vec([.54-.068*j,.235,.059]),7,bark,bend=True)
  fan(end-.123*f,f+.37*Y,.73 if i<11 else .584,.91+.08*(h-4))
  if not far:
   tip=m+unit(f*.3+d*.4+Y*.78)*span*.458
   tube([m,tip],[.024,.006],5,bark)
   foliage(m,tip-m,.674,1.04)
 if i<5:
  s=path[2];t=s+L*(.24*d+.12*w)-Y*.56;e=t+L*.2*d-Y*.374
  tube([s,t+Y*.24-d*.145,t,e],[.055,.033,.029,.009],7,bark,bend=True)
  fan(e,d-Y*.1,.58,.76)
  if not far:
   for r in [-1,1]:
    f=unit(d*.6+w*r*.75-Y*.3)
    tube([e-.1*d,e+f*.18,e+f*.34],[.02,.012,.003],5,bark)
    fan(e+f*.24,f,.49,.76)
  for k in range(4):
   fork=t+(e-t)*k*.235
   v=unit(d*u(-.4,.57)+w*(-1)**k*.57-Y)
   tube([fork,fork+v*.35,fork+v*.51+Y*.035],[.018,.009,.001],5,bark)
for j in range(5):
 d=side(j*2.4)
 fan(axis[-1]-.29*Y+.21*d,d*.43+Y,.645,1.2)

if not far:
 start('ForestFloor')
 # Tangled roots follow the slope of the moss bed.
 def floor(r):return .155-.037*r-.006*r*r
 for i in range(11):
  a=tau*(i+.18*sin(7*i))/11;d=side(a);w=side(a+pi/2)
  L=u(1.27,2.12);s=vec([0,.61,0])
  tube([s,d*.285+Y*.311,d*.553+Y*.213+w*.056,d*L*.588+Y*.165-w*.07,d*L*.83+Y*.102+w*.013,d*L+Y*floor(L)],[.218,.176,.129,.089,.046,.01],11,'796046',bend=True)
  q=d*L*.588+Y*.165-w*.07
  tube([q,q+d*.24+w*.21-Y*.014,q+d*.46+w*.37-Y*.071],[.064,.031,.004],7,'756048',bend=True)
 rings=11;steps=76;points=[];uv=[];c=[]
 for j in range(rings):
  for i in range(steps+1):
   a=tau*i/steps;r=(.008+2.73*j/(rings-1))*(1+.056*sin(5*a)+.07*sin(3*a))
   points.append(side(a)*r+Y*(floor(r)+.012*sin(11*a+r)*r+.013*sin(8*a-r*6)-max(0,j-8)*.058))
   uv.append([r*cos(a)*.51,r*sin(a)*.51]);c.append(col('ffffff')*(.76+.14*sin(3*a+r)))
 geo('PineLitter',points,grid(steps,rings),uv,c,steps+1)
 for i in range(42):
  a=u(0,tau);r=u(.6,2.14);p=side(a)*r+Y*floor(r)
  sz=u(.026,.099) if i>4 else u(.115,.237)
  ball('ScotsBark',R.choice(['959388','7c7b6a','9a9581']),p,(sz*1.29,sz*.76,sz),10,.81,rough=.36)
 for i in range(56):
  a=u(0,tau);r=u(.61,2.1);p=side(a)*r+Y*(floor(r)-.024)
  for j in range(12):
   b=j*2.4;d=side(b);w=side(b+pi/2)*.009;h=u(.092,.282)
   t=p+d*h*.71+Y*h*.79
   geo('DryNeedle',[p-w,p+w,t],[[0,1,2]],[(0,0),(1,0),(.5,1)],R.choice(['677236','5a602b','817d43']))
 for i in range(5):
  p=vec([-1.25+u(-.21,.21),.09,.37+u(-.11,.11)]);h=u(.09,.156)
  rod('DryNeedle','ddc59c',p,p+Y*h,.019,.014)
  ball('DryNeedle','ad7850',p+Y*h,(.063,.038,.06),12)
g.end('../art/pine_far.glb' if far else '../art/pine.glb')
