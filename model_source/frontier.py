from pine_mesh import *
n=512
g=rng.normal(0,1,(n,n))
material('Cedar',.79+.12*g+.36*blur(g,(12,.8))+.9*blur(g,(34,2)),.9,bump=1.1)
material('Oxide',.79+.08*g+.54*blur(g,3)+2*blur(g,12),.54,.64,.8)
material('Tyre',.75+.09*g,.94)
material('Shard',None,.13,.49)
material('Wool',.83+.08*g,.94)
material('Lens',None,.21,.23,glow=[1,.62,.24])
material('Fern',.85+.07*g,.83)
wood='Cedar';iron='Oxide';rub='Tyre';dk='302e2a';steel='aaa297';paint='b46038'
def plank(pos,sz,rot=None):block(wood,R.choice(['987354','805d43','90694c','997d5c','785844']),pos,sz,rot)
start('Wreck')
# Crushed chassis, seats, exposed windshield frame and grille. Nose +Z.
block(iron,dk,(0,.51,0),(1.78,.31,4.24))
block(iron,paint,(0,.87,-.32),(1.96,.64,3.63))
block(iron,'643920',(0,.87,1.77),(1.83,.47,.91),[.09,0,.085])
block(iron,paint,(0,1.187,1.61),(1.91,.113,1.23),[.16,.07,-.105])
block(iron,dk,(0,.86,2.227),(1.26,.424,.1))
for i in range(-6,7):block(iron,steel,(i*.087,.86,2.29),(.028,.334,.04),[0,0,.07*sin(i)])
block(iron,'645f52',(-.03,.547,2.31),(2.08,.155,.18),[0,-.16,-.096])
block(iron,'dac79f',(-.12,.55,2.435),(.52,.125,.015),[0,-.16,-.096])
for i in range(8):block(rub,dk,(-.32+.05*i,.55,2.457+i*.008),(.027,.074,.012))
block(iron,'b6a584',(0,1.98,-.49),(2.027,.145,2.91),[.028,.015,.045])
for s in [-1,1]:
 x=s*.937
 for z in [-1.87,-.84,.22,1.17]:rod(iron,paint,(x,1.12,z),(x*.954,1.98,z-max(0,z*.32)),.058)
 block(iron,steel,(x,1.065,-.32),(.09,.036,3.1))
 block(iron,dk,(x*1.1,.55,-.08),(.23,.08,2.42))
 for z in [-.72,.37]:
  block(iron,dk,(x*1.063,1.034,z),(.064,.048,.19))
  block(rub,'4b4033',(s*.48,1.36,z-.42),(.625,.61,.19),[-.15,0,0])
  block(rub,dk,(s*.48,1.72,z-.42),(.34,.18,.15))
 for z in [-1.41,1.45]:
  y=.47
  rod(rub,'232326',(x*.78,y,z),(x*1.23,y,z),.46,n=32)
  rod(iron,steel,(x*1.23,y,z),(x*1.245,y,z),.272,n=24)
  rod(iron,dk,(x*1.245,y,z),(x*1.26,y,z),.155,n=16)
  for i in range(26):
   t=i*tau/26
   block(rub,'323236',(x*1.046,y+.46*cos(t),z+.46*sin(t)),(.346,.049,.081),[t,.1,0],n=6)
  for i in range(6):
   t=i*tau/6;ball(iron,steel,(x*1.27,y+.11*cos(t),z+.11*sin(t)),(.022,)*3,7)
 rod(iron,dk,(s*.738,.91,2.13),(s*.738,.91,2.28),.197,n=22)
 rod('Shard','c7b58d',(s*.738,.91,2.28),(s*.738,.91,2.3),.154,n=22)
 rod(iron,dk,(x*.94,2.075,-1.77),(x*.94,2.075,.76),.038)
 for t in [-1.44,-.45,.5]:rod(iron,dk,(x*.94,2.075,t),(0,2.075,t),.035)
for i in range(38):
 x=U(-.86,.86)
 ball('Shard','bcd3cf',(x,1.24,1.1),(.07,U(.05,.23),.021),5,rot=[-.36,0,U(-.46,.46)])
for i in range(60):
 ball('Shard','c0d6cf',(U(-1.7,1.7),.029,U(2.4,3.73)),(U(.02,.113),.013,U(.027,.133)),5,rot=[0,U(0,6),0])
start('Lamps')
for s in [-1,1]:rod('Lens','ffc46b',(s*.738,.91,2.30),(s*.738,.91,2.317),.145,n=18)
start('Lodge')
# opening on south face +Z, split rafters, side windows
for i in range(22):
 y=.086+.159*i
 plank((0,y,-3),(8.24,.16,.195))
 for s in [-1,1]:
  if 6<=i<14:
   for xx in [1.12,3.54]: plank((s*xx,y,3),(.985,.159,.19))
  elif i<14:plank((s*2.34,y,3),(3.39,.159,.19))
  elif s==1:plank((0,y,3),(8.1,.159,.19))
  if 6<=i<14:
   for j in [-1,1]:plank((s*4,y,j*1.936),(.19,.16,2.184))
  else:plank((s*4,y,0),(.19,.16,6.22))
for i in range(25):plank((0,.014,i*.249-2.98),(8,.056,.248))
for s in [-1,1]:
 for z in [-3,3]:plank((4*s,1.78,z),(.32,3.76,.32))
 for i in range(11):plank((0,3.55+i*.17,3*s),(8.21-i*.723,.17,.18))
 for i in range(18):
  x=.246*i+.12
  block(iron,R.choice(['53483f','554e46','63564b']),(s*x,5.48-.465*x,0),(.29,.143,7.3),[0,0,-s*.435])
 for z in [-3.45,-2,-.5,1,2.4,3.46]:plank((s*2.18,4.29,z),(4.97,.21,.155),[0,0,-s*.435])
 for z in [-.87,0,.87]:plank((s*4,1.586,z),(.23,1.39,.066))
 plank((s*4,.94,0),(.39,.082,1.98))
 plank((s*.68,1.12,3),(.156,2.31,.32))
 for yy in [.95,1.61,2.23]:plank((s*2.33,yy,3), (1.62,.082,.28))
 for xx in [1.59,2.34,3.06]:plank((s*xx,1.59,3),(.084,1.32,.27))
 for z in [2.97,3.11]:
  plank((s*2.33,.922,z),(1.744,.088,.37))
 for i in range(3 if s<0 else 1): plank((s*2.32,1.26+i*.29,3.17),(1.753,.185,.071),[0,0,U(-.29,.29)])
 for i in range(4):
  x=s*(.91+i*.338)
  rod(wood,'755538',(x,.05,3.44),(x,.05,4.39),.061,n=9)
plank((0,2.64,3.149),(2.15,.47,.145))
for x in [-.962,.962]:ball(iron,steel,(x,2.64,3.23),(.032,)*3)
# Bunk, desk, stove and wardrobe
plank((-3.26,.303,-1.39),(1.25,.37,2.48))
block('Wool','a29779',(-3.26,.565,-1.39),(1.23,.235,2.4))
block('Wool','c3bda0',(-3.26,.746,-2.21),(.92,.166,.51))
block('Wool','516757',(-3.26,.726,-.813),(1.28,.143,1.347))
for x in [-.99,.99]:
 for z in [-2.68,-1.99]:plank((x,.45,z),(.097,.86,.099))
plank((0,.9,-2.345),(2.32,.105,1.02))
plank((0,.648,-2.62),(2.1,.4,.315))
for x in [1.92,3.34]:plank((x,1.11,-2.51),(.147,2.21,.76))
for y in [.15,.76,1.43,2.17]:plank((2.63,y,-2.51),(1.47,.11,.75))
for i in range(12):plank((2.027+.11*i,1.16,-2.115),(.11,2.076,.082))
block(iron,'433934',(2.86,.57,1.58),(.87,1,.814))
rod(iron,'353236',(2.86,1,1.58),(2.86,4.86,1.58),.135,n=18)
block(iron,dk,(2.86,.63,1.148),(.62,.588,.114))
for i in range(6):block(iron,steel,(2.61+i*.097,.428,1.081),(.028,.085,.022))
start('Door')
for i in range(9):plank((.073+i*.14,1.123,0),(.14,2.19,.101))
for y in [.33,1.89]:plank((.63,y,.07),(1.23,.134,.081))
plank((.63,1.12,.07),(1.781,.135,.087),[0,0,.94])
for s in [-1,1]:ball(iron,'b48c4e',(1.13,1.1,s*.11),(.076,.067,.078))
start('Drawer')
plank((0,0,0),(.956,.318,.098))
plank((0,-.138,-.295),(.93,.05,.562))
for s in [-1,1]:plank((s*.45,0,-.305),(.046,.29,.55))
rod(iron,steel,(-.162,0,.088),(.162,0,.088),.029)
start('Mushroom')
for i in range(4):
 x=U(-.21,.21);z=U(-.2,.2);h=U(.102,.23)
 rod('Wool','d6c5a7',(x,0,z),(x,h,z),.024,.017)
 ball('Wool','b35a2e',(x,h,z),(.084,.042,.086),9)
start('FernPlant')
for i in range(7):
 t=2.4*i;d=A([cos(t),0,sin(t)]);b=A([-sin(t),0,cos(t)]);h=U(.31,.71)
 for j in range(9):
  f=j/9;p=d*.53*f+[0,h*sin(f*2.12),0];q=d*.53*(f+1/9)+[0,h*sin((f+1/9)*2.12),0]
  rod('Fern','708644',p,q,.006,n=4)
  for s in [-1,1]:
   tip=q+b*s*(.139-.102*f)
   geo('Fern',A([p,q,tip]),A([[0,1,2]]),A([[0,0],[1,0],[1,1]]),'638138')
start('Stump')
rod(wood,'533922',(0,-.07,0),(0,.49,0),.337,.239,14)
rod(wood,'cf9e63',(0,.49,0),(0,.5,0),.223,n=14)
for i in range(6):rod(wood,'543e2b',(0,.32,0),(.641*cos(i),0,.641*sin(i)),.144,.042)
end('../art/frontier.glb')
