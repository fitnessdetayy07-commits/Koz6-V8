"""Run in model_source. Requires numpy, scipy, Pillow and DejaVuSans-Bold.ttf."""
from pine_mesh import *
from PIL import ImageDraw,ImageFont
N=1024
y,x=np.mgrid[:N,:N]/N
def noise(h,w):
 f=blur(rng.normal(size=x.shape),(h,w),mode='wrap')
 return f/f.std()
coarse=noise(19,50);dust=noise(.35,.42)
warp=y+.007*coarse+.002*noise(4,25)
knot=np.zeros_like(x)
for j in range(19):
 u,v=U(.03,.97),U(.03,.97)
 d=((x-u)/U(.03,.09))**2+((y-v)/U(.01,.026))**2
 warp+=(y-v)*np.exp(-.52*d)*.78
 knot+=np.exp(-d)*(.16+.075*np.cos(d*17))
def fibre(h,w):
 return map_coordinates(noise(h,w),[warp*N,x*N],order=1,mode='grid-wrap')
fine=fibre(.48,18);grain=fibre(2,72);splits=np.clip((-fine-1.79)*.85,0,1)
h=.715+.042*coarse+.057*grain+.048*fine+.054*dust-.24*splits-knot+.025*noise(3,4)
label=Image.new('L',(1024,1024))
draw=ImageDraw.Draw(label)
font=ImageFont.truetype('DejaVuSans-Bold.ttf',40)
for j,line in enumerate(['SUPPLY','MALZEME']):draw.text((536,226+j*47),line,font=font,fill=255)
ink=np.clip(A(label)/255*(.78+.15*dust+.12*fine),0,1)
material('Oak',h*(1-ink),.88,bump=1.67)
material('Iron',(.72+.072*coarse+.064*dust+.08*noise(5,6))[::2,::2],.49,.74,1.05)
material('Hemp',.83+.07*dust[::3,::3]+.03*fine[::3,::3],.91,bump=1.6)
wood='Oak';iron='Iron';steel="826f64"
# Rounded plank edges. Project grain along the longest dimension.
def box(m,c,pos,size,b=.005,label=False):
 size=A(size);half=size/2;b=min(b,min(half)*.84)
 axis=np.argmax(size)
 offset=A([U(0,1),U(.36,.78)])
 for i in range(3):
  u=(i+1)%3;v=(i+2)%3
  for sign in [-1,1]:
   p=np.zeros((4,4,3));p[:,:,i]=half[i]*sign
   for a in [u,v]:
    t=half[a];vals=A([-t,-t+b,t-b,t])
    p[:,:,a]=vals if a==u else vals[:,None]
   p=p.reshape(-1,3);inner=p.clip(-half+b,half-b)
   d=p-inner;norm=d/np.linalg.norm(d,axis=1,keepdims=True)
   p=inner+b*norm
   s,t=(u,v) if v!=axis else (v,u)
   uv=p[:,[s,t]]*[.89,-1.03]+offset
   if m==wood:uv[:,1]=.65-.14*p[:,t]/size[t]+(offset[1]-.56)*.8
   if label and i==2 and sign==1:uv=np.stack([p[:,0]+.5,.27-p[:,1]],1)
   colors=col(c)*(1+(.105 if m==wood else .24)*(abs(norm[:,i:i+1])<.98))
   data['Lid' if lid else 'Chest'][m].append((p+pos,norm,uv,colors,grid(3,4,sign==1)))
def pin(p,i,r=.009):
 size=np.ones(3)*r;size[i]*=.6
 ball(iron,'ae9b88',p,size,8,.86)
def tube(pts,r,mat,c,n=7):
 pts=A(pts);t=np.gradient(pts,axis=0);t/=np.linalg.norm(t,axis=1)[:,None]
 a=np.cross(t,[1,0,0]);a/=np.linalg.norm(a,axis=1)[:,None];b=np.cross(t,a)
 ang=np.linspace(0,tau,n+1)
 p=pts[:,None,:]+r*(a[:,None,:]*np.cos(ang)[None,:,None]+b[:,None,:]*np.sin(ang)[None,:,None])
 uv=np.stack(np.meshgrid(ang/tau,np.linspace(0,1,len(pts))),-1)
 geo(mat,p,grid(n,len(pts),True),uv,c,n+1)
def plank():return R.choice(['bb916c','b18c6c','c69e79','b99676','bd9572'])
lid=False
start('Chest')
box(wood,'876747',[0,.046,0],[1,.047,.656])
for s in [-1,1]:
 for j in range(3):
  h=.151+j*.168
  box(wood,plank(),[0,h,s*.318],[1,.166,.049],.006,j==1 and s==1)
  box(wood,plank(),[s*.475,h,0],[.048,.166,.592],.005)
  for k in [-1,1]:
   for y0 in [-.04,.04]:pin([k*.476,h+y0,s*.343],2,.0075)
 for k in [-1,1]:
  box(wood,plank(),[s*.292,.29,k*.359],[.079,.558,.036])
  box(wood,plank(),[s*.51,.298,k*.266],[.028,.55,.077])
  for yy in [.071,.5]:
   box(iron,steel,[s*.292,yy,k*.382],[.066,.138,.015])
   for d in [-.036,.036]:pin([s*.292,yy+d,k*.392],2,.009)
  for yy,height in [(.066,.095),(.513,.057)]:
   box(iron,steel,[s*.453,yy,k*.35],[.112,height,.018])
   box(iron,steel,[s*.522,yy,k*.285],[.019,.9*height,.125])
   pin([s*.427,yy,k*.361],2)
   pin([s*.534,yy,k*.252],0)
  box(iron,'74675e',[s*.507,.402,k*.142],[.021,.132,.079])
  for y0 in [.354,.45]:pin([s*.52,y0,k*.142],0,.007)
  tube([[s*(.516+.034*sin(t)),.399+.031*cos(t),k*.142] for t in np.linspace(0,pi,14)],.009,iron,steel)
 for y0 in [.093,.526]:box(wood,plank(),[s*.508,y0,0],[.022,.084,.46])
 t=np.linspace(0,pi,92)
 center=np.stack([s*(.53+.049*np.sin(t)),.4-.147*np.sin(t),.142*np.cos(t)],1)
 for j in range(3):
  a=t*21+j*tau/3
  pts=center+.0095*np.stack([np.cos(a),np.sin(a)*np.sin(t),np.sin(a)*np.cos(t)],1)
  tube(pts,.0097,'Hemp',['d2b383','bda073','dec297'][j])
box(iron,steel,[0,.468,.351],[.174,.119,.021])
for s in [-1,1]:
 for k in [-1,1]:pin([s*.066,.468+k*.038,.365],2)
# Separate lid with straps and folding hasp
start('Lid');lid=True
for j in range(4):
 box(wood,plank(),[0,.681,(j-1.5)*.174],[1.012,.036,.172])
for s in [-1,1]:
 box(wood,plank(),[0,.619,s*.322],[1.008,.085,.048])
 box(wood,plank(),[s*.48,.619,0],[.047,.085,.596])
 box(iron,steel,[s*.292,.706,0],[.077,.018,.755])
 for z in np.linspace(-.29,.29,5):pin([s*.292,.716,z],1)
 for k in [-1,1]:
  box(iron,steel,[s*.292,.638,k*.369],[.076,.144,.022])
  pin([s*.292,.614,k*.383],2)
  box(iron,steel,[s*.461,.655,k*.347],[.104,.098,.023])
  box(iron,steel,[s*.505,.655,k*.3],[.023,.098,.104])
  box(iron,steel,[s*.464,.7,k*.301],[.1,.016,.095])
  pin([s*.462,.642,k*.36],2);pin([s*.518,.642,k*.292],0);pin([s*.46,.71,k*.295],1)
for x0 in [-.292,0,.292]:
 for k in [-1,1] if x0 else [1]:
  for j in range(3):
   x1=x0+(j-1.5)*.031
   rod(iron,'b3a599',[x1,.574,k*.384],[x1+.03,.574,k*.384],.014,n=12)
box(iron,steel,[0,.617,.36],[.109,.077,.023])
for s in [-1,1]:pin([s*.034,.627,.375],2)
box(iron,steel,[0,.498,.374],[.08,.162,.018])
box(iron,'302a24',[0,.463,.386],[.026,.071,.007])
tube([[0,.463+.029*cos(t),.388+.034*sin(t)] for t in np.linspace(0,pi,18)],.007,iron,'b2a293')
start('Ground')
material('Soil',(.67+.13*dust+.065*coarse+.09*noise(2,2))[::2,::2],.99,bump=1.45)
loft('Soil','90785e',(0,0,0),[(-.034,.81,.69),(.004,.734,.599),(.024,.58,.435),(.027,.395,.294)],64,rough=.066,tile=4)
for i in range(105):
 a=U(0,tau);r=U(.77,.97);p=A([.733*cos(a)*r,.011,.61*sin(a)*r])
 k=U(.004,.014) if i>10 else U(.017,.033)
 ball('Soil',R.choice(['c9bb9b','b79f81','e8dcc8']),p,(k,k*.72,k*.83),6,.77,[0,a,0],.15)
for a in [.28,1.07,2.7,3.5,4.7,5.62]:
 o=A([.62*cos(a),.014,.504*sin(a)])
 ball('Soil','939046',o,(.091,.013,.066),12,rough=.22)
 for j in range(27):
  b=U(0,tau);r=U(.025,.106);h=U(.052,.115)-r*.37
  d=A([cos(b),0,sin(b)]);u=A([-sin(b),0,cos(b)])*U(.001,.003)
  pts=[o+d*(.012+r*t*t)+[0,h*t,0]+u*l*(1.035-t) for t in [0,.38,.68,1] for l in [-1,1]]
  geo('Soil',pts,grid(1,4),np.zeros((8,2)),np.repeat([col(k) for k in ['4a411c','80843c','a8a950','d3c387']],2,0))
end('../art/supply.glb')
