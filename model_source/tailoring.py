"""Raised cuff seams, overlapping canvas folds, leather watch strap and rivets."""
from pine_mesh import *
fabric=rng.normal(.83,.069,(384,384))
y,x=np.mgrid[:384,:384]
material('Twill',fabric+.072*np.sin((x+y)*pi*.5),.95,bump=.7)
material('Buckskin',blur(fabric,.67),.81,bump=1.55)
material('Stitch',None,.87)
material('Fitting',fabric,.35,.78,bump=.4)
for sign in (-1,1):
 start('CuffL' if sign<0 else 'CuffR')
 for z,r,sz in [(.009,.084,.008),(.072,.089,.013),(.15,.096,.009),(.208,.099,.016),(.279,.108,.012)]:
  rows=[]
  for i in range(11):
   a=pi*i/10
   q=r+sz*.46*sin(a)
   rows.append([z-sz*cos(a),q,q*.916,0,.004*cos(a)*sign])
  loft('Twill','485545',(0,0,0),rows,42,.97,[pi/2,0,0],.024,(3,1))
 for z in [-.075,-.033]:
  rod('Buckskin','4c3a2b',(0,0,z-.004),(0,0,z+.004),.077,n=40)
  for j in range(40):
   a=j*tau/40
   rod('Stitch','ae8962',(.077*cos(a),.077*sin(a),z),(.077*cos(a+.087),.077*sin(a+.087),z),.00089,n=4)
 for angle in [1.55,1.69]:
  for j in range(29):
   z=.016+j*.01
   def seam(v):
    r=.072+v*.089+.002*sin(v*42)
    return [cos(angle)*r,r,v]
   rod('Stitch','9a9270',seam(z),seam(z+.005),.001,n=5)
 for x in [-.024,.024]:
  ball('Fitting','b09262',(x,.071,-.055),(.004,.0045,.004),9)
 block('Buckskin','5a422e',(0,.073,-.054),(.04,.006,.035))
 for dz in [-.013,.013]:
  rod('Fitting','736957',(-.018,.078,-.054+dz),(.018,.078,-.054+dz),.002)
 for k in range(8):
  rod('Stitch','c29c73',(-.03+k*.008,.059,-.142),(-.026+k*.008,.059,-.142),.00095,n=5)
end('../art/tailoring.glb')
