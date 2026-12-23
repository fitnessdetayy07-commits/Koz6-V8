"""Blender 4.x --background --factory-startup --python-exit-code 1 --python build_koz6.py"""
from pathlib import Path
import bpy, bmesh, random, struct, json, zlib, tempfile
import numpy as np
from math import tau, sin, cos
from mathutils import Vector

ROOT = Path(__file__).resolve().parent
TEMP = tempfile.TemporaryDirectory()
R = random.Random()
MATS = {}
PARTS = []
P = 'wood_planks'
D = 'dark_wood'
I = 'rust_iron'
C = 'cast_iron'
S = 'soot'
A = 'charred_wood'
G = 'moss'
COLORS = {P:(133,108,81), D:(91,70,53), I:(113,65,43), C:(65,60,56),
          S:(37,34,32), A:(47,36,28), G:(71,72,39)}

def png(name, rgb):
    def chunk(key, data):
        return struct.pack('>I',len(data))+key+data+struct.pack('>I',zlib.crc32(key+data))
    h,w = rgb.shape[:2]
    raw = b''.join(b'\0'+row.tobytes() for row in rgb.clip(0,255).astype('uint8'))
    path = Path(TEMP.name)/('K8_'+name+'.png')
    path.write_bytes(b'\x89PNG\r\n\x1a\n'+chunk(b'IHDR',struct.pack('>IIBBBBB',w,h,8,2,0,0,0))
                     +chunk(b'IDAT',zlib.compress(raw,5))+chunk(b'IEND',b''))
    return path

def fallback(key):
    # Tileable grain, knots, pits and oxide. No shader-specific nodes in the GLB.
    n = 128
    y,x = np.mgrid[:n,:n]/n
    rng = np.random.default_rng(762+list(COLORS).index(key))
    def noise(w,h):
        grid = rng.standard_normal((h,w))
        u,v = x*w,y*h
        i,j = u.astype(int),v.astype(int)
        a,b = u-i,v-j
        return sum(grid[(j+dy)%h,(i+dx)%w]*(a if dx else 1-a)*(b if dy else 1-b)
                   for dx in (0,1) for dy in (0,1))
    fine = noise(n,n)
    patch = noise(7,7)+.5*noise(28,28)+.25*noise(90,90)
    tone = 1+.10*fine+.11*patch
    if key in (P,D,A):
        q = x+.003*noise(9,5)+.0009*noise(35,18)
        for cx,cy in rng.uniform(.09,.91,(7,2)):
            r = ((x-cx)/.032)**2+((y-cy)/.065)**2
            q += (x-cx)*np.exp(-r)*1.5
            tone -= .45*np.exp(-r*5)
        tone += .11*noise(170,5)+.08*noise(410,28)-.23*np.maximum(0,np.cos(q*tau*91))**8
        tone -= .33*np.maximum(0,noise(250,7)-1.35)
    rgb = tone[:,:,None]*COLORS[key]
    if key in (I,C,S):
        oxide = np.clip((patch+.24*fine-(.42 if key==C else .94))*2,0,1)
        rgb = rgb*(1-oxide[:,:,None])+oxide[:,:,None]*tone[:,:,None]*[149,77,40]
    dx = (np.roll(tone,-1,1)-np.roll(tone,1,1))*.46
    dy = (np.roll(tone,1,0)-np.roll(tone,-1,0))*.46
    normal = np.stack((-dx,-dy,np.ones_like(dx)),axis=2)
    normal /= np.linalg.norm(normal,axis=2,keepdims=True)
    png(key+'_relief',127.5*(normal+1))
    return png(key,rgb)

def material(key):
    if key in MATS:
        return MATS[key]
    mat = bpy.data.materials.new('K8_'+key)
    mat.use_nodes = True
    tree = mat.node_tree
    bs = tree.nodes.get('Principled BSDF')
    bs.inputs['Metallic'].default_value = {I:.34,C:.58,S:.23}.get(key,0.)
    bs.inputs['Roughness'].default_value = {I:.9,C:.88,S:.95}.get(key,.93)
    files = {f.name.lower():f for f in (ROOT/'textures').glob('*') if f.is_file()}
    for k,channel in enumerate(('Color','NormalGL','Roughness')):
        path = next((files[(key+'_'+channel+ext).lower()] for ext in ('.png','.jpg','.jpeg')
                     if (key+'_'+channel+ext).lower() in files),None)
        if k==1 and not path and (Path(TEMP.name)/('K8_'+key+'_relief.png')).exists():
            path = Path(TEMP.name)/('K8_'+key+'_relief.png')
        if not path and k:
            continue
        img = bpy.data.images.load(str(path or fallback(key)))
        img.colorspace_settings.name = 'Non-Color' if k else 'sRGB'
        if k==2:
            w,h = img.size
            buf = np.empty(w*h*4,dtype=np.float32)
            img.pixels.foreach_get(buf)
            rough = .88+.07*buf.reshape(h,w,4)[::-1,:,0:1].clip(0,1)
            img = bpy.data.images.load(str(png(key+'_matte',np.repeat((rough*255).clip(225,242),3,axis=2))))
            img.colorspace_settings.name = 'Non-Color'
        tex = tree.nodes.new('ShaderNodeTexImage')
        tex.image = img
        tex.location = (-800,400-k*350)
        socket = tex.outputs['Color']
        if k==1:
            node = tree.nodes.new('ShaderNodeNormalMap')
            node.location = (-450,0)
            tree.links.new(socket,node.inputs['Color'])
            socket = node.outputs['Normal']
        tree.links.new(socket,bs.inputs[('Base Color','Normal','Roughness')[k]])
    MATS[key] = mat
    return mat

def part(verts,faces,key,bevel=0,grain=2):
    bm = bmesh.new()
    vs = [bm.verts.new(v) for v in verts]
    for face in faces:
        bm.faces.new([vs[i] for i in face])
    bmesh.ops.recalc_face_normals(bm,faces=list(bm.faces))
    if bevel:
        bmesh.ops.bevel(bm,geom=list(bm.edges),offset=bevel,segments=2,clamp_overlap=True)
    bmesh.ops.triangulate(bm,faces=list(bm.faces))
    bm.normal_update()
    uv = bm.loops.layers.uv.new('UVMap')
    du,dv = R.random(),R.random()
    # Compensate V6 fit in the coordinates used by shared scan materials.
    fit = [2.,1.,1.031] if name.startswith('wall') else [1.,1.,1.]
    density = (.60 if name.startswith('wall') else 1.24) if key in (P,D,A) else 1.02
    if name=='door_leaf': density=.66
    # Dominant-axis cube projection, common physical texel density.
    for face in bm.faces:
        axis = max(range(3),key=lambda i:abs(face.normal[i]))
        u,v = ((1,2),(0,2),(0,1))[axis]
        if u==grain:
            u,v = v,u
        for loop in face.loops:
            pt = loop.vert.co
            loop[uv].uv = (du+pt[u]*density*fit[u],dv+pt[v]*density*fit[v])
    mesh = bpy.data.meshes.new('K6_piece')
    bm.to_mesh(mesh)
    bm.free()
    mesh.materials.append(material(key))
    obj = bpy.data.objects.new('K6_piece',mesh)
    bpy.context.collection.objects.link(obj)
    PARTS.append(obj)

def sides(n):
    return [(j,(j+1)%n,(j+1)%n+n,j+n) for j in range(n)]

def profile(points,y,depth,key,b=.002,grain=2):
    n = len(points)
    part([(x,y+s*depth/2,z) for s in (-1,1) for x,z in points],
         [list(range(n)),list(range(n,2*n))]+sides(n),key,b,grain)

def box(key,x,y,z,w,d,h,b=.003):
    profile([(x+sx*w/2,z+sz*h/2) for sx,sz in ((-1,-1),(1,-1),(1,1),(-1,1))],
            y,d,key,min(b,min(w,d,h)*.27),int(np.argmax([w,d,h])))

def rod(key,x,y,z,r,length,axis=2,n=12,hollow=False):
    verts,faces = [],[]
    for radius in ([r,r-.009] if hollow else [r]):
        for s in (-1,1):
            for j in range(n):
                pt = [x,y,z]
                pt[axis] += s*length/2
                pt[(axis+1)%3] += radius*cos(j*tau/n)
                pt[(axis+2)%3] += radius*sin(j*tau/n)
                verts.append(pt)
    faces += sides(n)
    if hollow:
        faces += [tuple(i+2*n for i in f) for f in sides(n)]
        for k in (0,n):
            faces += [(k+j,k+(j+1)%n,k+(j+1)%n+2*n,k+j+2*n) for j in range(n)]
    else:
        faces += [list(range(n)),list(range(n,2*n))]
    part(verts,faces,key,min(.0018,r*.18,length*.24) if n>=12 else 0,axis)

def pin(x,y,z,r=.009):
    # Short tapered, rounded iron head
    n=10
    verts=[(x+r*a*cos(j*tau/n),y+.003*b,z+r*a*sin(j*tau/n))
           for a,b in ((.77,-1),(1,-.38),(1,.38),(.77,1)) for j in range(n)]
    faces=[list(range(n)),list(range(n*3,n*4))]
    for k in range(3): faces.extend(tuple(i+k*n for i in f) for f in sides(n))
    part(verts,faces,I)

def boards(a,b,low,high,n):
    n = max(n,round((b-a)*10.8))
    step=(b-a)/n
    box(A,(a+b)/2,0,(low+high)/2,b-a,.067,high-low,.001)
    for i in range(n):
        x=a+(i+.5)*step
        d=R.uniform(.123,.156)
        w=step-.0023
        skew=R.uniform(-.001,.001)
        face=[(x-w/2,low),(x+w/2,low),(x+w/2+skew,high),(x-w/2+skew,high)]
        profile(face,0,d,P,R.uniform(.002,.004))
        for z in [low+.046,high-.055]+([1.24] if high-low>1.8 else []):
            pin(x+R.uniform(-.016,.016),-d/2-.002,z+R.uniform(-.006,.006),.007)
        if high-low>.45:
            for j in range(R.randint(1,3)):
                t=x+R.uniform(-.028,.028)
                z=R.uniform(low+.07,high-.22)
                profile([(t,z),(t+.001,z+.045),(t+.002,z+.155),(t-.0006,z+.052)],-d/2,.0009,A,0)

def splinter(x,w,h,key=P,depth=.14):
    slope=R.uniform(-.155,.155)
    n=24
    tips=[]
    for i in range(n+1):
        u=i/n
        height=h+slope*(u-.5)+.027*sin(u*9)+R.uniform(-.045,.04)
        if i in (3,9,16,21): height+=R.uniform(.023,.153)
        tips.append((x+w*u,height))
    profile([(x,.18),(x+w,.18)]+tips[::-1],0,depth,key,.0006)
    for side in (-1,1):
        lower=[(u,min(v-.021,h-.153+R.uniform(-.11,.055))) for u,v in tips]
        profile(tips+lower[::-1],side*depth/2,.0018,A,0)
        for i in (3,9,16,21):
            u,v=tips[i]
            profile([(u,v),(u-.003,v-.084),(u+.001,v-.164)],side*(depth/2+.001),.001,P,0)
    pin(x+w*.45,-depth/2-.002,.244,.009)

def wall(kind):
    broken = kind=='wall_broken'
    door = kind=='wall_doorway'
    window = kind=='wall_window'
    if not door:
        box(D,0,0,.09,2,.20,.18,.006)
    if broken:
        pts = [(-1,2.44)]+[(R.uniform(.39,.59),2.44+i*.016) for i in range(11)]+[(-1,2.6)]
        profile(pts,0,.20,D,.001,0)
    else:
        box(D,0,0,2.52,2,.20,.16,.006)
    for s in (-1,1):
        if broken and s==1:
            splinter(.88,.12,1.61,D,.19)
            continue
        box(D,s*.94,0,1.31,.12,.20,2.26,.005)
        if door:
            box(D,s*.75,0,.09,.5,.20,.18)
    if broken:
        boards(-.88,-.08,.18,2.44,6)
        for i,h in enumerate([1.59,1.15,.87,.63,1.08,1.31,1.49]):
            splinter(-.08+i*.137,.134,h)
        box(D,.297,.025,1.31,.055,.11,2.26)
        profile([(-.12,1.62),(.43,1.62),(.45,1.64),(.405,1.65),(.502,1.668),(.38,1.68),(.44,1.71),(-.12,1.71)],.062,.068,D,.001,0)
        box(D,.435,.063,.86,.99,.06,.085)
        profile([(.02,1.22),(.035,1.12),(.408,1.65),(.34,1.68)],.021,.04,D)
        for i in range(3):
            x = -.08+i*.123
            profile([(x,2.44),(x+.12,2.44)]+[(x+j*.012,1.89+.16*i+R.uniform(-.09,.08)) for j in reversed(range(11))],0,.128,A,.001)
    elif door or window:
        half,lo,hi = (.37,0,2.084) if door else (.56,.956,2.076)
        outer = half+.105
        boards(-.88,-outer,.18,2.44,4 if door else 2)
        boards(outer,.88,.18,2.44,4 if door else 2)
        boards(-outer,outer,hi+.11,2.44,8)
        box(D,0,0,hi+.055,outer*2,.218,.11)
        for s in (-1,1):
            box(D,s*(half+.0525),0,(hi+lo)/2,.105,.19,hi-lo)
            if door:
                for z in (.32,1.76):
                    box(I,s*.416,-.098,z,.071,.006,.159)
                    rod(I,s*.381,-.099,z,.011,.105)
                    for dz in (-.05,.05):
                        pin(s*.43,-.104,z+dz)
        if window:
            boards(-outer,outer,.18,lo-.10,10)
            box(D,0,0,lo-.05,2*outer,.22,.1)
            rod(I,0,0,(hi+lo)/2,.026,hi-lo,2,16)
            for z in (lo+.009,hi-.009):
                box(I,0,0,z,.134,.103,.018)
                for x in (-.047,.047):
                    rod(I,x,0,z,.009,.029,2,8)
    else:
        boards(-.88,-.06,.18,2.44,7)
        boards(.06,.88,.18,2.44,7)
        box(D,0,0,1.31,.12,.20,2.26)
    for s in (-1,1):
        for f in (-1,1):
            for z,t in ((.09,1),(2.52,-1)):
                if broken and s==1 and t<0:
                    continue
                box(I,s*.872,f*.102,z,.214,.004,.055)
                box(I,s*.94,f*.102,z+t*.105,.055,.004,.155)
                for x,dz in ((.94,0),(.79,0),(.94,.157)):
                    pin(s*x,f*.107,z+t*dz,.011)

def leaf():
    for i in range(9):
        x=(i-4)*.164
        box(P,x,0,1.07,.162,R.uniform(.087,.099),2.14,.004)
    for f in (-1,1):
        for z in (.215,1.915):
            box(D,0,f*.067,z,1.468,.041,.123,.004)
            for s in (-1,1):
                box(I,s*.591,f*.091,z,.278,.008,.082)
                for k in (.489,.574,.694): pin(s*k,f*.097,z,.013)
        profile([(-.71,.277),(-.56,.277),(.71,1.853),(.56,1.853)],f*.064,.036,D,.003)
        box(I,-.534,f*.058,1.05,.116,.023,.315)
        for z in (.942,1.158):
            rod(I,-.534,f*.098,z,.015,.077,1)
            pin(-.534,f*.073,z+.033,.008)
        rod(I,-.534,f*.139,1.05,.018,.246)
    for x in (-.521,.521):
        box(I,x,0,2.09,.097,.133,.1)
        rod(I,x,0,2.161,.044,.145,1,20)

def crate():
    box(D,0,0,.036,1.04,.72,.072,.006)
    for s in (-1,1):
        for j in range(5):
            box(P,0,s*.325,.122+j*.1,1.04,.066,.099,.004)
            box(P,s*.485,0,.122+j*.1,.068,.585,.099,.004)
        for f in (-1,1):
            box(D,s*.47,f*.356,.321,.091,.028,.502)
            for z in (.054,.518):
                box(I,s*.458,f*.374,z,.138,.009,.065)
                box(I,s*.524,f*.304,z,.009,.148,.065)
                pin(s*.478,f*.381,z)
                rod(I,s*.531,f*.268,z,.009,.006,0,8)
            box(I,s*.307,f*.362,.286,.057,.009,.572)
            for z in (.041,.158,.436,.53):
                pin(s*.307,f*.369,z)
        for z in (.053,.53):
            box(D,s*.507,0,z,.034,.58,.075)
        for y in (-.09,.09):
            box(I,s*.524,y,.36,.024,.055,.094)
            rod(I,s*.55,y,.36,.011,.058,0)
        rod(I,s*.579,0,.36,.012,.204,1)
        for y in (-.09,.09):
            rod(I,s*.581,y,.312,.009,.10,2)
        rod(I,s*.581,0,.26,.012,.198,1)
        rod(I,s*.307,.384,.574,.018,.096,0)
        box(I,s*.307,.37,.516,.076,.029,.118)
    box(I,0,-.367,.459,.132,.015,.095)
    for s in (-1,1):
        rod(I,.019*s,-.404,.443,.005,.058)
        rod(I,.019*s,-.39,.472,.005,.032,1)
        box(D,0,s*.335,.061,1.04,.058,.107)
    rod(I,0,-.404,.414,.005,.044,0)
    rod(I,0,-.39,.46,.011,.05,1)
    for side in (-1,1):
        pin(side*.05,-.377,.46)
    merge('Chest')
    for j in range(7):
        box(P,0,(j-3)*.106,.617,1.05,.105,.086,.005)
    for s in (-1,1):
        box(D,s*.307,0,.678,.097,.74,.036)
        for f in (-1,1):
            box(I,s*.307,f*.291,.7,.059,.185,.01)
            box(I,s*.307,f*.378,.638,.059,.012,.128)
            box(I,s*.46,f*.344,.664,.132,.054,.009)
            box(I,s*.499,f*.273,.664,.054,.09,.009)
            for x,y in ((.307,.245),(.307,.334),(.433,.344),(.499,.251)):
                rod(I,s*x,f*y,.707 if x==.307 else .67,.009,.006,2,8)
    box(I,0,-.336,.666,.085,.099,.012)
    box(I,0,-.383,.577,.068,.014,.173)
    for sign in (-1,1):
        rod(I,.031*sign,-.331,.675,.008,.007,2,10)
        pin(sign*.017,-.392,.532,.007)
        for y in (-.17,0,.17):
            rod(I,sign*.307,y,.679,.007,.04,2,8)
    rod(I,0,-.384,.636,.015,.106,0)
    merge('Lid')

def stove():
    for s in (-1,1):
        for f in (-1,1):
            profile([(s*x,z) for x,z in ((.265,0),(.312,0),(.28,.185),(.193,.185))],
                    f*.249,.058,C,.005)
            rod(I,s*.328,f*.207,.641,.009,.124,0)
            rod(I,s*.269,f*.259,.689,.009,.009,2,8)
        rod(I,s*.39,0,.641,.01,.434,1)
    def casting(z,w,d,h,r,key):
        points = [(a*(w/2-r)+r*cos(i*tau/20),b*(d/2-r)+r*sin(i*tau/20))
                  for j,(a,b) in enumerate(((1,1),(-1,1),(-1,-1),(1,-1)))
                  for i in range(j*5,j*5+6)]
        n=len(points)
        part([(x,y,z+f*h/2) for f in (-1,1) for x,y in points],
             [list(range(n)),list(range(n,2*n))]+sides(n),key,.004)
    casting(.41,.57,.57,.49,.034,C)
    casting(.17,.59,.585,.04,.025,I)
    casting(.668,.624,.612,.04,.038,C)
    box(S,0,-.077,.69,.506,.381,.008)
    for x in (-.115,.115):
        rod(C,x,-.087,.696,.097,.008,2,28)
        rod(S,x,-.15,.701,.009,.003)
    for z,h in ((.268,.108),(.477,.282)):
        box(S,0,-.291,z,.441,.023,h,.009)
        box(C,0,-.311,z,.416,.025,h-.018,.007)
        for s in (-1,1):
            box(I,.205,-.326,z+s*h*.29,.083,.021,.022)
            rod(I,.239,-.318,z+s*h*.29,.014,.048)
            box(I,0,-.325,z+s*(h/2-.024),.384,.006,.008)
            box(I,s*.19,-.325,z,.008,.006,h-.045)
    box(I,0,-.339,.273,.181,.044,.023)
    box(I,-.188,-.341,.49,.157,.026,.028)
    rod(C,-.248,-.35,.436,.011,.115)
    for i in range(10):
        rod(I,-.248,-.35,.39+i*.009,.015+.005*sin(i*.35),.005,2,10)
    for x in (-.238,.238):
        for z in (.22,.297,.383,.573):
            pin(x,-.336,z,.009)
    for j in range(4):
        box(S,-.073+j*.049,-.325,.241,.033,.004,.009,.001)
    for f in (-1,1):
        box(I,f*.283,0,.192,.014,.554,.032)
        for t in (-1,1):
            box(I,f*.286,t*.217,.587,.017,.053,.127)
            for z in (.558,.603):
                rod(C,f*.297,t*.217,z,.009,.008,0,8)
    rod(I,0,-.334,.436,.067,.018,1,24)
    for j in range(6):
        a = tau*j/6
        rod(S,.044*cos(a),-.344,.436+.044*sin(a),.011,.004,1)
    pin(0,-.346,.436,.014)
    rod(I,-.072,.181,.702,.104,.027,2,32)
    rod(C,-.072,.181,.733,.09,.068,2,32)
    rod(C,-.072,.181,.895,.079,.296,2,32,True)
    rod(S,-.072,.181,.769,.069,.004,2,24)

def select(objs):
    bpy.ops.object.select_all(action='DESELECT')
    for ob in objs:
        ob.select_set(True)
    bpy.context.view_layer.objects.active = objs[0]

def merge(name):
    select(PARTS)
    bpy.ops.object.join()
    ob = bpy.context.object
    ob.name = ob.data.name = name
    bpy.ops.object.transform_apply(location=True,rotation=True,scale=True)
    GROUP.append(ob)
    PARTS.clear()

def bounds(items):
    coords = np.array([tuple(v.co) for ob in items for v in ob.data.vertices])
    return coords.min(0),coords.max(0)

def export(name,folder,far):
    items = GROUP
    lo,hi = bounds(items)
    span = hi-lo
    if name.startswith('wall'):
        assert np.allclose(span,[2,.22,2.6],atol=.00001),span
    if far:
        for ob in items:
            select([ob])
            mod = ob.modifiers.new('K6_reduce','DECIMATE')
            mod.ratio = .40
            mod.use_collapse_triangulate = True
            bpy.ops.object.modifier_apply(modifier=mod.name)
    low,high = bounds(items)
    for ob in items:
        for vert in ob.data.vertices:
            vert.co = (np.array(vert.co)-low)*span/(high-low)-span*[.5,.5,0]
        ob.data.update()
        assert tuple(ob.scale)==(1,1,1)
    select(items)
    path = folder/(name+('_far' if far else '')+'.glb')
    bpy.ops.export_scene.gltf(filepath=str(path),export_format='GLB',use_selection=True,
        export_yup=True,export_apply=True,export_texcoords=True,export_normals=True,
        export_tangents=True,export_animations=False,export_cameras=False,export_lights=False)
    raw = path.read_bytes()
    doc = json.loads(raw[20:20+struct.unpack_from('<I',raw,12)[0]])
    count = 0
    for mesh in doc['meshes']:
        for p in mesh['primitives']:
            assert {'POSITION','NORMAL','TEXCOORD_0','TANGENT'} <= p['attributes'].keys()
            count += doc['accessors'][p['indices']]['count']//3
    print('K6',path.name,count,span)
    return count

if __name__=='__main__':
    bpy.ops.wm.read_factory_settings(use_empty=True)
    for idx,name in enumerate(('wall_solid','wall_broken','wall_doorway','wall_window','crate_supply','stove_camp','door_leaf')):
        GROUP = []
        R.seed(761+idx)
        folder = ROOT/'art'/('buildings' if idx<4 or idx==6 else 'props')
        folder.mkdir(parents=True,exist_ok=True)
        if idx<4:
            wall(name)
        elif idx==4:
            crate()
        elif idx==5:
            stove()
        else:
            leaf()
        if PARTS:
            merge(name)
        near = export(name,folder,False)
        far = export(name,folder,True)
        assert 0 < far < near
        for ob in GROUP:
            bpy.data.objects.remove(ob,do_unlink=True)
    TEMP.cleanup()

