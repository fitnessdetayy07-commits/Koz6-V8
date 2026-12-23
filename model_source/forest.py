# Opacity mask of progressively forked sprays. Leaf positions follow each twig.
atlas=np.zeros((768,768,4),np.float32)
def stroke(a,b,r,c):
 x,y=a;u,v=b;ix=max(0,int(min(x,u)-r));iy=max(0,int(min(y,v)-r))
 h,w=atlas[iy:int(max(y,v)+r+1),ix:int(max(x,u)+r+1)].shape[:2]
 if h*w==0:return
 yy,xx=np.ogrid[iy:iy+h,ix:ix+w]
 t=np.clip(((xx-x)*(u-x)+(yy-y)*(v-y))/max(.01,(u-x)**2+(v-y)**2),0,1)
 mask=((xx-x-(u-x)*t)**2+(yy-y-(v-y)*t)**2)<(r*(1-.68*t))**2
 atlas[iy:iy+h,ix:ix+w][mask]=[*c,1]
def twig(p,a,l,d):
 q=p+np.array([sin(a),-cos(a)])*l
 stroke(p,q,[2.4,3.6,6][d],[.39,.37,.19])
 for s in [-1,1]:
  count=[12,8,18][d]
  for j in range(count):
   v=(j+U(.1,1))/count
   origin=p+(q-p)*v
   t=a+s*U(.49,1.1)
   if d:twig(origin,t,l*U(.34,.52)*(1-.68*v),d-1)
   else:
    tip=origin+np.array([sin(t),-cos(t)])*U(11,31)
    stroke(origin,tip,U(1.2,3.4),A([.68,1,.65])*U(.57,1.15))
twig(A([384.,764]),0,733,2)
M['needles']=len(M)
D['materials'].append(dict(name='needles',doubleSided=True,alphaMode='MASK',alphaCutoff=.37,pbrMetallicRoughness=dict(baseColorTexture=tex('needle_spray',atlas),metallicFactor=0,roughnessFactor=.93)))
start('Crown')
for j in range(30):
 t=j/30;a=2.399*j+U(-.28,.28)
 h=-.32+t*.73;l=(1-t*.83)*U(.82,1.17)
 direct=A([cos(a),0,sin(a)]);side=A([-sin(a),0,cos(a)])
 tilt=U(-.54,.54)
 def spray(u,v):
  f=1-v;return direct*(.015+l*f)+side*((u-.5)*l*.91)+A([0,h+(.22*t-.13)*f-.078*sin(pi*f)-.17*abs(u-.5)*l+tilt*(u-.5)*.34,0])
 panel('needles',col('ffffff')*(.58+.42*t),spray,2,3)
 if j<15:rod('bark','75573d',spray(.5,1),spray(.5,.48),.012,.003,5)
for i in range(3):
 a=i*pi/3
 panel('needles','ffffff',lambda u,v:((u-.5)*.37*cos(a),.55-v*.37,(u-.5)*.37*sin(a)),1,1)
start('Grasses')
for j in range(6):
 a=j*2.4;h=U(.51,1.09)
 panel('cloth','ffffff',lambda u,v:(cos(a)*(.31+.91*v*v)-sin(a)*(u-.5)*.45*(1-.985*v),-.5+v*h,sin(a)*(.31+.91*v*v)+cos(a)*(u-.5)*.45*(1-.985*v)),1,3)
start('Trunk')
loft('bark','795643',(0,0,0),[(0,.494,.46),(.28,.361,.37),(.89,.312,.299),(2.45,.251,.261),(4.6,.161,.15),(6.89,.055,.058),(7.4,.01,.01)],14,rough=.103,tile=(2,4))
for j in range(7):
 a=j*2.399;d=A([cos(a),0,sin(a)])
 rod('bark','69472e',d*.195+[0,U(.29,.7),0],d*U(.71,1.02)+[0,.019,0],.158,.017,7)
for i in range(14):
 a=i*2.4;y=U(1.36,4.1);d=A([cos(a),0,sin(a)])
 rod('bark','62422d',[0,y,0],d*U(.37,.898)+[0,y+U(-.37,.19),0],.053,.021,7)
start('Boulder')
stone((0,.491,0),(.956,.91,.878),'878885',18)
stone((.619,.26,.36),(.638,.521,.626),'9c9a89',14)
for i in range(9):
 a=i*2.399;stone((.832*cos(a),.103,.89*sin(a)),(.218,.224,.197),'77746a',8)
for i in range(12):
 a=i*2.399
 rod('granite','c4bba9',(.12*cos(a),1.37,.12*sin(a)),(.632*cos(a+.2),1.101,.642*sin(a+.2)),.035,.006,6)
start('Mountain')
loft('granite','747775',(0,0,0),[(-.5,1,1),(-.25,.82,.76),(.01,.541,.61),(.19,.41,.442),(.34,.238,.211),(.48,.061,.056),(.50,.021,.024)],24,rough=.38,tile=(4,2),tone=lambda v:np.where(v[:,:,1:2]+.055*np.sin(31*v[:,:,:1])>.33,3.8,1.))
start('Wood')
log((0,.151,0),1.052,.153)
start('Log')
log((0,.341,0),2.634,.339)
start('Stone')
for pt,s,c in [((.05,.17,0),(.36,.304,.309),'949690'),((-.233,.114,.141),(.23,.182,.24),'707477'),((.17,.071,.273),(.154,.128,.13),'aca8a3')]:stone(pt,s,c)
start('Crate')
for j in range(4):
 for s in [-1,1]:
  block('wood','9c6942',(0,.069+j*.113,.281*s),(.771,.108,.052))
  block('wood','885638',(.368*s,.069+j*.113,0),(.042,.108,.552))
 block('wood','be925d',(0,.464,-.23+j*.151),(.811,.044,.145))
for s in [-1,1]:
 x=s*.269
 block('steel','666660',(x,.484,0),(.059,.024,.66))
 for z in [-.314,.314]:
  block('steel','525455',(x,.253,z),(.061,.471,.023))
  for i in range(4):ball('steel',steel,(x,.069+i*.113,z*1.034),(.009,.01,.008),7)
 block('steel',brass,(0,.402,s*.328),(.115,.123,.024))
 block('steel',dk,(0,.395,s*.342),(.026,.044,.007))
start('Bottle')
loft('steel','619ba4',(0,0,0),[(0,.129,.083),(.035,.156,.098),(.088,.178,.105),(.326,.165,.096),(.382,.147,.094),(.422,.082,.071),(.446,.061,.059)],24,.73)
loft('hide','765139',(0,0,0),[(.088,.179,.108),(.12,.179,.109),(.27,.175,.104),(.311,.17,.102)],24,.74)
for j in range(15):
 x=.017*(j-7);rod('cloth','d8b780',(x,.135,-.104+.011*abs(x/.122)**3),(x+.01,.135,-.104+.011*abs(x/.122)**3),.002,n=5)
rod('steel',dk,(0,.439,0),(0,.516,0),.075,n=24)
for i in range(26):
 a=i*tau/26;x=.075*cos(a);z=.075*sin(a)
 rod('steel',steel,(x,.447,z),(x,.51,z),.004,n=5)
for flower in [True,False]:
 start('Herbs' if flower else 'Berries')
 for j in range(9):
  a=j*2.4;r=U(.09,.324);p=A([cos(a)*r,U(.31,.56),sin(a)*r])
  rod('wood','526a31',p*[.55,0,.55],p,.012,.006,6)
  for k in range(6):
   b=k*2.39+a
   def leaf(u,v):
    return p*(.42+.075*k)+A([cos(b)*.181*v-sin(b)*(u-.5)*.113*sin(v*pi),.08*v+.031*sin(v*pi)-abs(u-.5)*.048,sin(b)*.181*v+cos(b)*(u-.5)*.113*sin(v*pi)])
   panel('cloth',R.choice(['467331','648437','396133']),leaf,2,4)
  for i in range(5 if flower else 3):
   b=a+i*tau/(5 if flower else 3);pt=p+[.044*cos(b),.014*sin(i*4),.044*sin(b)]
   if flower:ball('silk','cb92df',pt,(.043,.021,.032),8,rot=[0,-b,0])
   else:ball('silk','c42432',pt,(.041,.045,.041),9)
  if flower:ball('silk','e6ba47',p+[0,.011,0],(.026,.022,.026),9)
