def panel(m,c,f,n,k,tile=(1,1)):
 v,u=np.mgrid[0:1:complex(k+1),0:1:complex(n+1)]
 geo(m,A([f(a,b) for a,b in zip(u.ravel(),v.ravel())]),grid(n,k+1),np.stack([u,v],2)*tile,c)
def stone(p,size,c='817b74',n=11):
 ball('granite',c,p,size,n,U(.59,.94),[U(-.36,.36),U(-1,1),U(-.2,.2)],.27)
def log(center,l,r,angle=0):
 center=A(center);d=A([cos(angle),0,sin(angle)])
 a=center-d*l*.5;b=center+d*l*.5
 rod('bark','835239',a,b,r,r*.91,n=16)
 for s,p in [(-1,a),(1,b)]:
  for i in range(5):rod('wood',['d7ac76','ad7447'][i%2],p+s*d*i*.001,p+s*d*(i+1)*.001,r*(.83-i*.16),n=15)
 for j in range(3):
  v=center+d*l*U(-.34,.34)
  rod('bark','61422a',v,v+A([.05,r*1.48,r*U(-.82,.82)]),r*.37,r*.23)
start('Tent')
block('cloth','373b31',(0,.065,0),(2.45,.103,2.74))
for s in [-1,1]:
 def roof(u,v):
  x=1.275*v-.09*sin(pi*v)+.013*sin(u*42+v*4)*sin(v*pi)
  return (s*x,1.795-1.706*v-.064*sin(u*pi)-sin(pi*v)*.038+sin(19*u+2*v)*.012,2.83*u-1.415)
 panel('cloth','bd7640',roof,40,18,(3,2))
 for i in [0,.045,.33,.67,.955,1]:
  line('cloth','624530' if i in (0,1) else 'de9254',[roof(i,j/10) for j in range(11)],.016 if i in (0,1) else .004)
 for t in [0,1]:line('hide','41372e',[roof(j/20,t) for j in range(21)],.017)
 for t in [-1,1]:
  rod('wood','75512c',(1.205*s,.024,1.369*t),(0,1.822,1.369*t),.032)
  stake=(1.459*s,.055,1.547*t)
  rod('steel',steel,(1.44*s,0,1.55*t),(1.48*s,.182,1.54*t),.014)
  rod('cloth','d9bd85',stake,(1.193*s,.168,1.36*t),.008)
 # Flaps frame open entrance
 panel('cloth','965633',lambda u,v:(s*v*(1.176-.574*u-.24*sin(pi*v)*u),1.74-1.63*v,1.36+.023*sin(17*u+v)),15,14)
 line('cloth',tan,[(s*v*(.602-.24*sin(pi*v)),1.74-1.63*v,1.383) for v in np.linspace(0,1,18)],.014)
 block('cloth','435654',(s*.496,.162,-.12),(.765,.12,1.87))
 for i in range(8):block('cloth','5a6863',(s*.496,.232,-.936+i*.223),(.698,.095,.252),n=20)
 block('cloth','d1b58a',(s*.496,.324,-.872),(.623,.17,.376),n=24)
panel('cloth','75432b',lambda u,v:((u*2-1)*v*1.213,1.76-v*1.665,-1.342+.02*sin(19*u)),18,15)
rod('wood','784f30',(0,1.753,-1.52),(0,1.753,1.53),.035)
rod('steel',dk,(0,1.75,1.478),(0,1.58,1.478),.008)
rod('lamp','fdd494',(0,1.355,1.478),(0,1.54,1.478),.072,n=16)
for i in range(6):
 x=.079*cos(i*pi/3);z=1.478+.079*sin(i*pi/3)
 rod('steel',dk,(x,1.35,z),(x,1.544,z),.006)
for y in [1.344,1.542]:rod('steel','52402b',(0,y,1.478),(0,y+.041,1.478),.101,.072,n=16)
block('granite','67402c',(0,.079,1.616),(1.41,.139,.394))
for s in [-1,1]:
 block('wood','916440',(0,.11,1.61+s*.182),(1.47,.19,.038))
 block('wood','976335',(s*.71,.115,1.61),(.046,.21,.38))
start('Hearth')
stone((0,.012,0),(.775,.065,.78),'39332f',19)
for i in range(13):
 a=i*tau/13
 stone((.681*cos(a),U(.08,.14),.681*sin(a)),(U(.142,.216),U(.126,.221),U(.165,.22)),R.choice(['77665c','686866','565250','918573']))
for i in range(4):log((0,.142+.075*i,0),1.05,.089,i*1.08)
for s in [-1,1]:
 rod('steel','423b32',(.535*s,.04,0),(.535*s,.795,0),.022)
 rod('steel','403831',(-.56,.751,.189*s),(.56,.751,.189*s),.013)
for j in range(13):rod('steel','585049',(-.534+j*.089,.756,-.202),(-.534+j*.089,.756,.202),.009,n=6)
start('Cinders')
for i in range(33):
 a=i*2.399;r=.505*sqrt(i/33)
 ball('fire','ff5b17',(r*cos(a),U(.088,.14),r*sin(a)),(.091,.054,.088),8,.66,rough=.39)
start('Ash')
for i in range(17):
 a=i*2.399;r=.462*sqrt(i/17)
 stone((r*cos(a),.093,r*sin(a)),(.163,.068,.123),'b7b1aa',8)
start('HotStone')
stone((0,0,0),(.159,.067,.15),'df7242')
start('Raw')
ball('silk','dfa077',(0,.096,0),(.345,.081,.211),22,.76,rough=.14)
ball('silk','ba3b30',(0,.113,0),(.322,.079,.202),23,.74,rough=.14)
for i in range(6):
 x=U(-.22,.22)
 line('silk','e59b78',[(x+sin(j)*.018,.186-.029*(x/.25)**2-.016*(j-3)**2*.1,-.116+j*.036) for j in range(7)],.003)
for stage,color in [('Roast','a04c21'),('Burnt','32241f')]:
 start(stage)
 ball('hide',color,(0,.105,0),(.299,.078,.175),23,.65,rough=.145)
 for j in range(6):
  x=-.2+j*.08
  line('hide','3e2518',[(x,.182-.026*(x/.23)**2-.026*(z/.148)**2,z) for z in np.linspace(-.111,.111,7)],.006)
