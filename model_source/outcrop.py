"""Run python outcrop.py with NumPy, SciPy, Pillow and VTK 9.3."""
import vtk
from vtk.util.numpy_support import numpy_to_vtk,vtk_to_numpy
from scipy.spatial import cKDTree
from pine_mesh import *

def noise(coords,f):
 a=rng.standard_normal((f,)*len(coords)).astype('f')
 return map_coordinates(a,coords*(f/2),mode='grid-wrap',order=1)
def sat(x):return x.clip(0,1)
def blend(c,d,w):return c+(d-c)*sat(w)[...,None]
def granite():
 N=1024
 q=np.mgrid[:N,:N].astype('f')*2/N
 def cloud(f):return noise(q,f)
 dust=cloud(930); grit=cloud(418);grain=cloud(160)
 vein=cloud(31)+.62*cloud(60)+.21*grain
 warp=q+.026*rng.normal(size=(2,1,1))*vein+.006*grain+.002*grit
 pts=rng.random((76,2))*2
 dist,ix=cKDTree(pts,boxsize=2).query(warp.reshape(2,-1).T%2,2)
 seam=(dist[:,1]-dist[:,0]).reshape(N,N)
 cracks=np.exp(-seam*228)*sat(.48+.7*cloud(8))
 bank=rng.normal(size=len(pts))[ix[:,0]].reshape(N,N)
 stain=cloud(7)+.58*cloud(18)
 albedo=(.505+.045*bank+.054*vein+.044*stain+.058*grain+.075*grit+.105*dust-.32*cracks)
 c=albedo[...,None]*[1,.965,.895]+stain[...,None]*[.018,0,-.03]
 bloom=cloud(12)+.45*cloud(43)+.25*grain+.11*grit
 lichen=sat((bloom-1.04)*9)
 c=blend(c,(.78+.085*grit+.07*dust)[...,None]*[.96,1,.84],lichen*.84)
 yellow=sat((cloud(11)+.48*vein+.21*grit-1.09)*5)
 c=blend(c,(.445+.15*dust+.11*grain)[...,None]*[1,.92,.43],yellow*.76)
 h=.046*bank+.064*vein+.036*grain+.027*grit+.018*dust-.13*cracks+.044*lichen
 material('Granite',None,.94)
 mat=D['materials'][-1]
 mat['pbrMetallicRoughness']['baseColorTexture']=tex('Lichen',c)
 dx,dy=[(np.roll(h,1,i)-np.roll(h,-1,i))*3.6 for i in (1,0)]
 n=np.stack([dx,-dy,np.ones_like(h)],-1)
 mat['normalTexture']=tex('Schist',.5+.5*n/np.linalg.norm(n,axis=2,keepdims=True))
 return albedo
N=112
q=np.mgrid[-1:1:complex(N),-1:1:complex(N),-1:1:complex(N)].astype('f')
w=q.copy()
for i in range(3):
 for f,a in [(4,.034),(10,.019),(24,.012),(52,.006)]:w[i]+=a*noise(q,f)
x,y,z=w
# Clipped granite mass with sloping bedding planes
s=np.maximum.reduce([x+.12*y-.82,-x+.2*y-.78,y-.26*x-.81,y+.99*x-.986,-y-.88,
 z-.12*x+.22*y-.77,-z+.1*y-.716,.76*x+.72*z-.924,-.84*x+.54*z-.844,
 .7*x-.72*z-.92,-.59*x-.84*z-.894,.78*y+.55*z-.854,.69*y-.78*z-.834,
 -.66*y+.73*z-.885,-.7*y-.61*z-.836,-.8*y-.68*x-.824,-.8*y+.66*x-.86])
seeds=A([[-.28,.024,.6],[.272,.46,.545],[.51,-.091,.477],[-.12,-.56,.54],[-.49,.58,.27],
 [-.68,-.23,-.03],[.69,.3,-.07],[.46,-.51,-.24],[-.33,-.53,-.4],[.16,.46,-.4],[-.45,.08,-.53],[.313,-.03,-.61]])
def joints(v):
 d,i=cKDTree(seeds).query(v.reshape(3,-1).T,2)
 return (d[:,1]-d[:,0]).reshape(v.shape[1:]),i[:,0].reshape(v.shape[1:])
gap,ix=joints(w)
def cuts(g,i):return .157*sat(1-g*9.9)**1.35+.019*np.exp(-g*5)+A([-.063,-.076,.006,.02,.014,-.014,.024,0,-.035,-.01,.043,-.017])[i]
field=s+cuts(gap,ix)
im=vtk.vtkImageData();im.SetDimensions(N,N,N);im.SetOrigin(-1,-1,-1);im.SetSpacing(*([2/(N-1)]*3))
im.GetPointData().SetScalars(numpy_to_vtk(field.astype('f').ravel(order='F'),deep=True))
mesh=vtk.vtkFlyingEdges3D();mesh.SetInputData(im);mesh.SetValue(0,0);mesh.Update()
def rock(count):
 dec=vtk.vtkQuadricDecimation();dec.SetInputData(mesh.GetOutput());dec.SetTargetReduction(1-count/mesh.GetOutput().GetNumberOfPolys());dec.Update()
 obj=dec.GetOutput()
 p=vtk_to_numpy(obj.GetPoints().GetData()).astype(float)
 idx=vtk_to_numpy(obj.GetPolys().GetConnectivityArray()).reshape(-1,3)[:,::-1]
 a,b,c=p[idx].transpose(1,0,2);cross=np.cross(b-a,c-a)
 if (cross*a).sum()<0:idx=idx[:,::-1];cross=-cross
 axis=abs(cross).argmax(1)
 warped=A([map_coordinates(j,(p.T+1)*((N-1)/2),order=1) for j in w])
 g,i=joints(warped)
 tint=np.ones_like(p)*[.97,.954,.945]
 tint=blend(tint,[.36,.37,.1],(.074-g)*15+noise(p.T,42)*.18)
 tint*=((1-.82*np.exp(-g*20))*(.31+.69*sat((p[:,1]+.87)*2.95)))[:,None]
 p[:,1]+=.847
 geo('Granite',p,idx,p[:,:2],tint)
 # Preserve shared normals at projection seams.
 _,norm,_,_,_=data['Crag']['Granite'].pop()
 for j,axes in enumerate([[2,1],[0,2],[0,1]]):
  ids,faces=np.unique(idx[axis==j],return_inverse=True)
  data['Crag']['Granite'].append((p[ids],norm[ids],p[ids][:,axes]*[.94,-.94],tint[ids],faces.reshape(-1,3)))
start('Crag')
rock(17000)
grain=granite()
start('Scree')
material('Loam',grain,.99,bump=1.25)
loft('Loam','947459',(0,0,0),[(-.074,1.18,1.11),(.015,1.041,1.006),(.064,.68,.62),(.1,.4,.4)],64,rough=.095,tile=5)
for t in range(98):
 a=U(0,tau);r=U(.78,1.098);k=U(.008,.033) if t>8 else U(.043,.098)
 ball('Granite',R.choice(['f4e4ce','b6a28b','b9af9d']),(r*cos(a),.016,r*sin(a)),(k,k*.74,k*.86),7,.73,[0,a,0],.19)
material('Sedge')
for a in [.31,1.031,1.86,2.7,3.8,4.2,5.46,6.13]:
 o=A([.927*cos(a),.022,.924*sin(a)])
 ball('Loam','859038',o,(.155,.029,.125),12,rough=.16)
 for j in range(39):
  b=U(0,tau);r=U(.04,.215);h=U(.12,.257)-r*.48
  d=A([cos(b),0,sin(b)]);u=A([-sin(b),0,cos(b)])*U(.003,.007)
  pts=[o+d*(.022+r*t*t)+[0,h*t,0]+u*l*(1.035-t) for t in [0,.38,.68,1] for l in [-1,1]]
  geo('Sedge',pts,grid(1,4),np.zeros((8,2)),np.repeat([col(k) for k in ['3b331b','5d612a','909048',R.choice(['acaa65','d3c387','999948'])]],2,0))
end('../art/outcrop.glb')
data.clear()
for k in 'meshes nodes materials textures images accessors bufferViews'.split():D[k].clear()
D['scenes'][0]['nodes'].clear();M.clear();buf.clear()
start('Crag');material('Granite');rock(1050);end('../art/outcrop_far.glb')
