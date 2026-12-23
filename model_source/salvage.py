"""Original first-person equipment, trail fixtures and bunker parts. Run in model_source."""
from pine_mesh import *
N=512
y,x=np.mgrid[:N,:N]
def grain(s):
 h=blur(rng.normal(size=(N,N)),s,mode='wrap')
 return h/h.std()
fleck=grain(.5)
pit=grain(2)
bleed=grain(10)
rub=grain([.55,9])
material('Forged',.82+.05*pit+.044*fleck+.046*rub+.046*bleed,.39,.71,1.25)
material('Oiled',.8+.068*fleck+.04*pit+.046*bleed,.62,.08,1.8)
material('Canvas',.83+.06*fleck+.061*np.sin((x+y)*1.57)+.043*bleed,.9,0,1.2)
material('Hickory',.8+.04*fleck+.057*grain([15,.92])+.06*bleed,.71,0,.95)
material('Signal',glow=[1,.38,.06])
material('Lume',glow=[.41,.81,.64])
paint=(bleed+.68*pit+.52*fleck+.75*rub>1.65)| (np.abs(rub)>2.32)
material('OxideRed',.84+.058*pit+.07*rub+.035*fleck-.135*paint,.48,.31,1.4)
D['materials'][-1]['pbrMetallicRoughness']['baseColorTexture']=tex('chipped',np.where(paint[:,:,None],np.array([.51,.46,.37]),np.array([.84,.19,.065]))*(1+.13*pit+.1*fleck+.085*bleed)[:,:,None])
dk='282a2a';silver='c4b8a2'; brass='d9a659'; trim='99663f'; F='Forged'; L='Oiled'; C='Canvas'; W='Hickory'; red='OxideRed'
def wheel(m,c,p,r,depth,n=32):
 a=A(p)
 rod(m,c,a-[0,depth/2,0],a+[0,depth/2,0],r,n=n)
def screw(p,r,axis):
 p=A(p);d=A(axis)*r
 rod(F,dk,p,p+d*.22,r,n=14)
 rod(F,silver,p+d*.2,p+d*.56,r*.76,n=6)
 rod(F,'564739',p+d*.55,p+d*.61,r*.34,n=6)
start('Breaker')
loft(W,'b57843',(0,0,0),[(-.22,.029,.031,-.015),(-.2,.03,.032,-.017),(-.15,.023,.024,-.007),(.018,.019,.023),(.115,.021,.026,.009),(.245,.024,.031,.005),(.425,.022,.03)],28,.83)
for j in range(11):
 z=.007
 loft(C,'544832' if j%3 else '9c7849',(0,.125+.011*j,z),[(-.007,.024,.03),(.004,.026,.033),(.007,.025,.031)],24,.77,[.18*sin(j*.6),0,.06],.04)
for side in [-1,1]:
 block(F,'525050',(.026*side,.257,.004),(.007,.09,.039),[.05,0,0])
 for y0 in [.228,.267]:screw((.029*side,y0,.005),.007,(side,0,0))
# Bearded head with a worn steel bevel and ribbed striking poll
def head(m,c,rows):
 loft(m,c,(0,.351,0),rows,32,.34,[pi/2,0,0],.018)
head(red,'ffffff',[(-.195,.010,.087,.012),(-.171,.014,.077,.004),(-.135,.018,.06,-.008),(-.101,.023,.047,-.014),(-.073,.034,.06,-.005),(-.046,.039,.066),(.044,.039,.064),(.057,.036,.061)])
head(F,'adaeab',[(-.229,.001,.101,.024),(-.223,.004,.098,.022),(-.194,.011,.088,.012),(-.184,.012,.081,.009)])
head(F,'eef0ef',[(-.232,.0006,.102,.024),(-.225,.0038,.100,.023),(-.221,.0046,.098,.022)])
head(F,'494543',[(.047,.035,.058),(.061,.039,.062),(.085,.039,.062),(.088,.034,.057)])
for j in range(6):block(F,'837e72',(0,.303+j*.019,.088),(.069,.009,.006))
for sign in [-1,1]:
 block(F,'383f42',(sign*.039,.352,-.012),(.006,.082,.077),n=18)
 for yy in [.328,.377]:
  screw((sign*.041,yy,-.012),.012,(sign,0,0))
 for z0 in [-.094,-.112]:
  block(F,brass,(sign*(.025 if z0>-.1 else .022),.369,z0),(.003,.068,.006),[-.38,0,0])
for j in range(3):wheel(F,'4c453e',(0,.181+.015*j,.005),.035,.005)
start('Lanyard')
line(L,'91522d',[(0,0,0),(.018,-.056,.014),(.009,-.111,.013),(0,-.134,0),(-.011,-.117,.003),(-.016,-.062,-.005),(0,0,0)],.0033)
for j in range(3):wheel(F,brass,(0,-.018-j*.006,0),.013,.004,12)
block(F,'ce975b',(0,-.147,0),(.033,.048,.006),n=22)
block(F,'433832',(0,-.149,.003),(.018,.023,.002))
for j in [-1,1]:block(F,silver,(0,-.149,.005),(.003,.019,.001),[0,0,j*.61])
for s,letter in [(-1,'L'),(1,'R')]:
 start('Arm'+letter)
 # Compressed folds, ripstop seam and leather protection
 rows=[]
 for j in range(76):
  z0=j*.005-.026
  r=.078+.096*z0+.005*sin(j*.53)+.002*cos(j*.94)
  rows.append([z0,r,r*.89,0,.004*sin(.32*j)])
 loft(C,'697056',(0,0,0),rows,46,.92,[pi/2,0,0],.08,(2,1),lambda v:(.84+.16*np.sin((v[:,:,1]+.026)*106))[:,:,None])
 for j in range(21):
  z0=.034+.011*j
  def point(t):return (s*.04,.064+.085*t+.005*sin((t+.026)*106),t)
  rod(C,'bdad83',point(z0),point(z0+.007),.0015,n=5)
 start('Sleeve'+letter)
 for z0 in [-.066,-.047,-.026,.014,.024]:
  r=.081 if z0<0 else .085
  rod(L,'443831' if z0<.01 else '383433',(0,0,z0-.011),(0,0,z0+.011),r,n=32)
  rod(C,'a58053',(0,0,z0+.008),(0,0,z0+.0095),r+.0008,n=36)
 for xx in [-1,1]:
  block(F,'856849',(xx*.068,.038,-.033),(.018,.043,.055),[0,0,xx*-.5])
  screw((xx*.077,.044,-.034),.007,(xx,.5,0))
 ball(L,'62452e',(0,0,-.118),(.062,.052,.068),26,.72)
 block(L,'332e2a',(0,.05,-.127),(.093,.018,.076))
 for j in range(4):
  xx=(j-1.5)*.024
  block(L,'594232',(xx,.061,-.137),(.021,.012,.036),[0,0,-xx*6])
  for q in range(3):block(L,'211f1d',(xx,.067,-.144+.009*q),(.017,.005,.004))
 for i in range(9):
  rod(C,'cca272',(-.044+i*.01,.060,-.099),(-.038+i*.01,.060,-.099),.0012,n=5)
 ball(L,'795339',(-s*.05,.0,-.14),(.024,.033,.055),20,.8,[0,-s*.41,0])
 if s>0:
  block(L,'2d2521',(0,.076,-.026),(.105,.023,.077))
  for i in range(4):
   block(F,'9d8159' if i==1 else '60554a',(0,.089,-.054+.018*i),(.089,.011,.013))
  for u in [-1,1]:screw((u*.034,.094,-.037),.006,(0,1,0))
start('Digit')
loft(L,'795437',(0,0,0),[(0,.012,.016),(.009,.014,.017),(.031,.013,.014),(.04,.012,.012)],16,.82,[-pi/2,0,0])
for j in range(3):
 block(L,'362d26',(0,.014,-.01-j*.008),(.023,.005,.005))
start('Tip')
ball(L,'61412d',(0,0,-.018),(.0128,.014,.026),16,.83)
block(L,'322c25',(0,-.013,-.02),(.019,.006,.024))
start('Dial')
for r,yy,h0,c in [(.057,.0,.018,dk),(.054,.01,.009,brass),(.051,.015,.01,'484943'),(.046,.021,.002,'171e1d')]:
 wheel(F,c,(0,yy,0),r,h0,52)
for j in range(48):
 a=j*tau/48
 h0=.011 if j%4==0 else .005
 block('Lume' if j%4==0 else F,'d9d2bc',(.041*sin(a),.023,.041*cos(a)),(.003 if j%4==0 else .0013,.002,h0),[0,a,0])
for j in range(4):
 a=j*pi/2+pi/4
 screw((.051*sin(a),.019,.051*cos(a)),.004,(0,1,0))
start('North')
for s in [-1,1]:
 rod('Signal' if s<0 else F,'e54421' if s<0 else silver,(0,.026,0),(0,.026,s*.035),.008,.0002,n=4)
wheel(F,brass,(0,.032,0),.005,.005)
start('Recurve')
for s in [-1,1]:
 pts=[(0,s*yy,zz) for yy,zz in [(0,0),(.114,.0),(.175,-.038),(.24,-.05),(.29,-.043),(.38,-.011),(.48,.054),(.56,.125),(.625,.163),(.69,.14)]]
 for j,(a,b) in enumerate(zip(pts,pts[1:])):
  rod(W,'b37847',a,b,.023-j*.0019,.0211-j*.0019,18)
  for side in [-1,1]:
   rod(F,dk,A(a)+[side*(.021-j*.0019),0,0],A(b)+[side*(.0191-j*.0019),0,0],.003,n=8)
 for j in range(6):
  wheel(L,'49342a',(0,s*(.017*j),0),.026,.016,18)
 for j in range(5):wheel(F,brass,(0,s*(.22+j*.007),-.049),.021,.003,16)
wheel(F,dk,(0,.073,0),.032,.02)
start('Broadhead')
rod(W,'d9a563',(0,0,.0),(0,0,-.79),.005,n=12)
rod(F,silver,(0,0,-.775),(0,0,-.849),.022,.0005,4)
for j in range(3):
 a=j*tau/3
 block('OxideRed' if j==0 else C,'ede3b8',(.013*sin(a),.013*cos(a),-.099),(.002,.021,.129),[0,0,-a])
for j in range(4):rod(C,'3e302a',(0,0,-.164-.009*j),(0,0,-.169-.009*j),.006,n=9)
start('Flask')
loft(F,'669396',(0,0,0),[(0,.127,.082),(.036,.157,.10),(.09,.17,.105),(.315,.162,.098),(.373,.145,.094),(.421,.084,.07),(.449,.059,.059),(.489,.059,.059),(.492,.046,.046),(.434,.045,.045)],32,.8,cap=False)
wheel(L,'141713',(0,.436,0),.046,.003,28)
for j in range(4):wheel(F,'a1a6a5',(0,.438+j*.011,0),.062,.005,28)
loft(L,'814c32',(0,0,0),[(.085,.174,.109),(.315,.17,.106)],28,.74,cap=False)
for j in range(18):
 x0=.014*(j-8.5)
 for y0 in [.115,.293]:
  rod(C,'deb97c',(x0,y0,.108-.015*abs(x0/.121)**3),(x0+.008,y0,.108-.015*abs(x0/.121)**3),.0021,n=6)
for xx,yy in [(.11,.031),(.031,.11)]:block(C,'c9ac77',(0,.205,.108),(xx,yy,.007))
start('Trail')
for s in [-1,1]:
 block(W,'795338',(s*.667,1.38,0),(.148,3.04+.12*s,.147),[0,0,-.019*s])
 for i in range(8):wheel(L,'49342a',(s*.654,.39+i*.029,0),.116,.026,14)
 for i in range(4):
  a=i*pi/2
  rod(W,'75563f',(.667*s+.22*sin(a),0,.27*cos(a)),(.667*s,.82,0),.046,.052)
block(W,'624332',(0,2.66,0),(1.95,.143,.17))
block(F,'45372c',(0,2.82,0),(2.16,.077,.49),[.13,0,0])
for j in range(17):block(F,'815942',(-1.023+.126*j,2.855,0),(.04,.03,.48),[.13,0,0])
for j in range(6):
 block(W,['97613b','7e4c2d','65402b'][j%3],(0,1.14+.199*j,.086),(U(1.75,1.95),.196,.088),[0,0,U(-.022,.018)])
 for s in [-1,1]:screw((s*.677,1.14+.199*j,.139),.022,(0,0,1))
block(F,'233134',(0,1.943,.146),(1.59,.389,.027))
for s in [-1,1]:block(F,'bf8842',(0,1.943+.169*s,.161),(1.55,.017,.011))
block(red,'ffffff',(0,1.272,.146),(1.67,.306,.026),[0,0,-.045])
for s in [-1,1]:
 block(F,'282623',(s*.72,2.64,.166),(.067,.085,.41))
 rod(F,'504841',(s*.72,2.63,.33),(s*.72,2.25,.33),.017)
 for yy,r in [(2.39,.111),(2.155,.088),(2.116,.093)]:wheel(F,dk,(s*.72,yy,.33),r,.039,18)
 wheel('Signal','fff692',(s*.72,2.274,.33),.055,.207)
 for j in range(6):
  a=j*tau/6
  rod(F,dk,(s*.72+.071*sin(a),2.155,.33+.071*cos(a)),(s*.72+.071*sin(a),2.381,.33+.071*cos(a)),.006)
start('Utility')
rod(W,'725036',(0,-.55,0),(0,9.46,0),.186,.116,14)
for h in [8.89,7.99]:
 block(W,'795337',(0,h,0),(3.85,.18,.165))
 for s in [-1,1]:
  rod(F,dk,(0,h-.84,0),(s*1.19,h,0),.04)
  for j in [1.12,1.72]:
   for k in range(4):wheel(F,'789186',(s*j,h+.1+k*.06,0),.089,.046,10)
for j in range(3):
 wheel(red,'ffffff',(0,1.42+j*.22,0),.177,.1,14)
wheel(F,'515652',(.432,6.44,0),.276,1.06,18)
for j in range(8):wheel(F,'373b3e',(.432,6.+j*.13,0),.303,.025,16)
line(L,dk,[(.43,7.,0),(.53,7.48,0),(1.26,8.23,0)],.028)
start('Vent')
for j in range(9):
 a=j*tau/9
 block(F,'88857c',(.47*sin(a),.47*cos(a),0),(.264,.76,.053),[.43,.03,-a],12)
rod(F,dk,(0,0,-.13),(0,0,.146),.217,n=24)
rod(red,'ffffff',(0,0,.143),(0,0,.187),.152,n=18)
start('Hatch')
for s in [-1,1]:
 block(F,'4e554f',(s*1.16,1.65,0),(2.294,3.28,.225))
 block(F,dk,(s*2.41,1.73,.12),(.26,3.53,.42))
 for j in range(12):
  block(F,'737570',(s*1.16,.15+.256*j,.133),(2.21,.214,.067))
  for xx in [.25,2.05]:screw((s*xx,.15+.256*j,.16),.039,(0,0,1))
 for j in range(8):
  block(F,'efb531',(s*2.406,.25+j*.38,.339),(.262,.141,.02),[0,0,-s*.41])
 block(red,'ffffff',(s*1.16,1.636,.185),(2.3,.418,.031))
 block(F,dk,(s*.13,1.59,.212),(.19,3.17,.078))
block(F,'443e35',(0,3.49,.0),(5.38,.44,.52))
for i in range(4):block('Signal','ffd966',((i-1.5)*1.1,3.48,.28),(.92,.067,.048))
start('Rack')
block(F,'151e20',(0,1.,0),(1.12,2.,.13))
for s in [-1,1]:block(F,'777573',(s*.535,1,.095),(.061,2.,.13))
for j in range(8):
 y0=.15+.234*j
 block(F,'384544',(0,y0,.11),(.964,.212,.11))
 for i in range(10):
  block(F,dk,(-.385+.054*i,y0,.172),(.032,.155,.027))
 for i in range(4):
  block('Signal' if (j+i)%3==0 else 'Lume','ffb652' if i%2 else '99c4ad',(.226+.062*i,y0+.029,.173),(.028,.026,.017))
 block(F,'16191b',(.312,y0-.041,.173),(.249,.045,.017))
for j in range(3):
 line(L,'342625' if j else 'be5126',[(.23+j*.07,1.746,.18),(.26+j*.07,1.35,.32),(.14+j*.07,1.14,.37),(-.23,.88-j*.17,.33),(-.29,.85-j*.17,.19)],.012)
start('Bank')
for s in [-1,1]:
 for j in range(3):
  px=5.99*s
  yy=2.64+.441*j
  r=.188 if j==1 else .108
  rod(red if j==1 else F,'ffffff' if j==1 else '859091',(px,yy,-7.7),(px,yy,7.71),r,n=15)
  for i in range(8):
   z0=2*i-7.3
   rod(F,'343d43',(px,yy,z0),(px,yy,z0+.131),r+.048,n=14)
   rod(F,'c5a34a',(px,yy,z0+.026),(px,yy,z0+.067),r+.052,n=14)
 for i in range(7):
  z0=-6.81+i*2.16
  block(F,'575c5d',(s*6.533,2.,z0),(.38,4.,.247))
  block(F,'454a4d',(s*3.329,3.909,z0),(6.55,.126,.19))
  block(F,'333e40',(s*2.,3.76,z0),(.07,.27,.2))
  block(F,'434340',(s*5.9,2.364,z0),(1.69,.132,.14))
  rod(F,dk,(s*5.25,2.31,z0),(s*5.25,3.933,z0),.039)
 for j in range(4):
  xx=s*(1.835+j*.127)
  rod(F,'aa6331' if j==1 else '2b363c',(xx,3.695,-7.732),(xx,3.695,7.857),.055,n=12)
 for j in range(3):
  pts=[(s*(2.062+1.35*t/14),3.72-(.62+.153*j)*sin(pi*t/14),-4.+4.32*t/14+.081*j) for t in range(15)]
  line(L,'231e16',pts,.029)
 for j in range(15):
  z0=-7.+j
  block(F,'141d1d',(s*1.956,.045,z0),(.345,.019,.994))
  for i in range(9):block(F,'5f6261',(s*1.956,.056,z0-.44+i*.11),(.345,.009,.051),n=6)
 for j in range(2):
  xx=4.65*s; yy=1.41+1.542*j
  block(F,'20282b',(xx,yy,-7.69),(2.61,1.396,.3))
  for i in range(9):block(F,'6f7b78',(xx,yy-.56+i*.14,-7.48),(2.49,.09,.138),[.35,0,0])
# Shared, low-poly woodland clusters. Vertex colour from root to tip.
start('Reeds')
for i in range(42):
 a=U(0,tau); r=U(0,.52)
 x0,z0=r*cos(a),r*sin(a)
 h0=U(.27,.66)*(1-r*.72); w0=U(.008,.021)
 shade=col(R.choice(['bc9855','a78b4f','ad9053','9a954e','868640','cfb777']))
 pts=[];uv=[];cc=[]
 for t in [0,.57,1.]:
  for sign in [-1,1]:
   pts.append([x0+.19*t*t*cos(a)+w0*sign*(1-.96*t)*sin(a),h0*t-.031,z0+.19*t*t*sin(a)-w0*sign*(1-.96*t)*cos(a)])
   uv.append([.5+.5*sign,t]);cc.append(shade*(.16+t))
 geo(C,pts,grid(1,3),uv,cc)
start('Litter')
for j in range(37):
 a=U(0,tau);x0,z0=U(-.65,.65),U(-.42,.42);d=U(.04,.136)
 verts=[[x0+cos(a)*d*t-sin(a)*d*u,.013+.022*v,z0+sin(a)*d*t+cos(a)*d*u] for t,u,v in [(-1,0,.39),(0,.38,.61),(0,-.4,.48),(0,0,0),(1,.1,1)]]
 geo(L,verts,[[0,1,3],[0,3,2],[3,1,4],[3,4,2]],[[0,0],[1,0],[0,1],[.5,.5],[1,1]],R.choice(['b38244','72452b','956e42','c39754','664632']))
end('../art/salvage.glb')
