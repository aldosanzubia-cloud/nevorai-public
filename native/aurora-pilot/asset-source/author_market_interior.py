"""Original mobile-scale market interior. All points are Godot metric X,Y,Z,
exported from Blender coordinate X,-Z,Y. Art is bounded by V4 collision envelopes."""
import bpy,math,json,hashlib,sys
from pathlib import Path
from mathutils import Vector
root=Path(__file__).resolve().parents[1]
F=.1747753592
MATS=['graphite','bronze','wood','ceramic','teal','ochre','light','atlas']
class Builder:
 def __init__(self,name):self.name=name;self.faces=[]
 def face(self,pts,mat,center=None,uv=None):
  pts=[Vector(p) for p in pts]
  if center is not None and (pts[1]-pts[0]).cross(pts[2]-pts[0]).dot(sum(pts,Vector())/len(pts)-Vector(center))<0:
   pts.reverse()
   if uv:uv=uv[::-1]
  if uv is None:
   n=(pts[1]-pts[0]).cross(pts[2]-pts[0]);axis=max(range(3),key=lambda i:abs(n[i]))
   uv=[((p.x*.85,p.z*.85) if axis==1 else ((p.z*.95,p.y*.95) if axis==0 else (p.x*.95,p.y*.95))) for p in pts]
  self.faces.append((pts,mat,list(uv)))
 def box(self,x0,x1,y0,y1,z0,z1,mat,bevel=0.0):
  # octagonal footprint with real clipped corners; major pieces also bevel along Y.
  b=min(bevel,(x1-x0)*.22,(z1-z0)*.22,(y1-y0)*.22)
  c=((x0+x1)/2,(y0+y1)/2,(z0+z1)/2)
  if b<.0001:
   loops=[[(x0,y,z0),(x1,y,z0),(x1,y,z1),(x0,y,z1)] for y in (y0,y1)]
  else:
   loops=[]
   for y,inset in [(y0,b*.5),(y0+b*.48,0),(y1-b*.48,0),(y1,b*.5)]:
    a,aa=x0+inset,x1-inset;d,dd=z0+inset,z1-inset;k=b*.72
    loops.append([(a+k,y,d),(aa-k,y,d),(aa,y,d+k),(aa,y,dd-k),(aa-k,y,dd),(a+k,y,dd),(a,y,dd-k),(a,y,d+k)])
  self.face(loops[0],mat,c);self.face(loops[-1],mat,c)
  for lo,hi in zip(loops,loops[1:]):
   for j in range(len(lo)):
    k=(j+1)%len(lo);self.face([lo[j],lo[k],hi[k],hi[j]],mat,c)
 def cylinder(self,x,z,y0,y1,r,mat,n=10,top_scale=1.0):
  c=(x,(y0+y1)*.5,z)
  loops=[[(x+radius*math.cos(i*2*math.pi/n),y,z+radius*math.sin(i*2*math.pi/n)) for i in range(n)]for y,radius in [(y0,r*.90),(y0+.012,r),(y1-.014,r*top_scale),(y1,r*top_scale*.90)]]
  self.face(loops[0],mat,c);self.face(loops[-1],mat,c)
  for lo,hi in zip(loops,loops[1:]):
   for j in range(n):
    k=(j+1)%n;self.face([lo[j],lo[k],hi[k],hi[j]],mat,c)
 def label(self,pts,tile,center):
  x,y,w,h=tile;u0=(x+4)/1024;u1=(x+w-4)/1024;v0=1-(y+h-4)/512;v1=1-(y+4)/512
  self.face(pts,'atlas',center,[(u0,v0),(u1,v0),(u1,v1),(u0,v1)])
 def mesh(self,mats):
  verts=[];faces=[];uv=[];slots=[]
  for ps,mat,us in self.faces:
   start=len(verts);verts.extend((p.x,-p.z,p.y) for p in ps);faces.append(tuple(range(start,start+len(ps))));uv+=us;slots.append(MATS.index(mat))
  data=bpy.data.meshes.new(self.name);data.from_pydata(verts,[],faces);data.update()
  for name in MATS:data.materials.append(mats[name])
  coords=data.uv_layers.new(name='UVMap')
  for q,v in enumerate(uv):coords.data[q].uv=v
  for q,p in enumerate(data.polygons):p.material_index=slots[q];p.use_smooth=False
  obj=bpy.data.objects.new(self.name,data);bpy.context.collection.objects.link(obj);return obj
 def summary(self):
  p=[v for f,m,u in self.faces for v in f]
  return dict(name=self.name,triangles=sum(len(f)-2 for f,m,u in self.faces),materials=sorted(set(m for f,m,u in self.faces)),bounds=[[min(v[k]for v in p),max(v[k]for v in p)]for k in range(3)])
def products(b,x,z,y,j):
 # compact cartridges, ceramic canisters, crated mineral, and slender bottles.
 # visual dimensions intentionally fit below and within actual shelf colliders.
 kind=j%4
 if kind==0:
  b.box(x-.118,x+.118,y,y+.21,z-.088,z+.088,'ochre',.015)
  for y1 in [y+.032,y+.16]:b.box(x-.119,x+.119,y1,y1+.022,z-.089,z+.089,'graphite')
  edge=x-.120
  b.label([(edge,y+.058,z-.074),(edge,y+.058,z+.074),(edge,y+.145,z+.074),(edge,y+.145,z-.074)],(0,256,256,128),(x,y,z))
 elif kind==1:
  # Cylindrical canister with actual cap and cap ring.
  b.cylinder(x,z,y,y+.195,.086,'ceramic',8)
  b.cylinder(x,z,y+.186,y+.215,.072,'bronze',8)
  edge=x-.087
  b.label([(edge,y+.058,z-.050),(edge,y+.058,z+.050),(edge,y+.135,z+.050),(edge,y+.135,z-.050)],(256,256,256,128),(x,y,z))
 elif kind==2:
  b.box(x-.112,x+.112,y,y+.214,z-.094,z+.094,'teal',.018)
  b.box(x-.114,x+.114,y+.175,y+.203,z-.095,z+.095,'graphite')
  b.box(x-.112,x+.112,y+.01,y+.027,z-.094,z+.094,'bronze')
  edge=x-.115
  b.label([(edge,y+.044,z-.078),(edge,y+.044,z+.078),(edge,y+.151,z+.078),(edge,y+.151,z-.078)],(512,256,256,128),(x,y,z))
 else:
  b.cylinder(x,z,y,y+.225,.065,'teal',8,top_scale=.60)
  b.cylinder(x,z,y+.216,y+.24,.038,'ceramic',8)
def counter():
 b=Builder('Aurora_Counter')
 b.box(8.82,10.78,F,F+.12,22.77,23.38,'bronze',.022)
 b.box(8.78,10.82,F+.10,F+.91,22.74,23.42,'graphite',.045)
 # Inset wooden panels and graphite divider channels on the public +Z face.
 for x0,x1 in [(8.84,9.35),(9.39,10.18),(10.22,10.76)]:
  b.box(x0,x1,F+.21,F+.84,23.404,23.439,'wood',.006)
 for x in [8.80,9.37,10.20,10.80]:
  b.box(x-.012,x+.012,F+.18,F+.88,23.408,23.446,'bronze')
 b.box(8.79,10.81,F+.87,F+.92,23.418,23.448,'light',.004)
 b.box(8.75,10.85,F+.91,F+1.06,22.70,23.45,'ceramic',.035)
 # Recessed-facing brand placard, still inside collider X/Z.
 b.box(9.43,10.14,F+.47,F+.69,23.431,23.447,'graphite',.004)
 b.label([(9.45,F+.485,23.448),(10.12,F+.485,23.448),(10.12,F+.675,23.448),(9.45,F+.675,23.448)],(0,0,512,128),(9.8,.9,23.41))
 # Actual kiosk: low angled screen, reader and buttons all above the solid counter.
 b.box(8.88,9.38,F+1.06,F+1.13,22.79,23.28,'graphite',.012)
 b.box(8.94,9.32,F+1.13,F+1.20,22.85,23.10,'bronze',.012)
 # wedge housing: front low towards +Z, back elevated towards -Z.
 x0,x1=8.89,9.36;zf,zb=23.23,22.87;yf,yb=F+1.27,F+1.41;bottom=F+1.17
 vertices=[(x0,bottom,zf),(x1,bottom,zf),(x1,bottom,zb),(x0,bottom,zb),(x0,yf,zf),(x1,yf,zf),(x1,yb,zb),(x0,yb,zb)]
 c=(9.12,F+1.27,23.05)
 for idx in [(0,1,2,3),(0,1,5,4),(1,2,6,5),(2,3,7,6),(3,0,4,7),(4,5,6,7)]:b.face([vertices[i]for i in idx],'graphite',c)
 b.label([(x0+.026,yf+.012,zf-.02),(x1-.026,yf+.012,zf-.02),(x1-.026,yb-.005,zb+.019),(x0+.026,yb-.005,zb+.019)],(512,0,512,128),(9.12,F+1.21,23.05))
 for x in [9.43,9.54]:b.box(x,x+.065,F+1.06,F+1.085,23.0,23.085,'light',.005)
 # Padded carrier and slim resource sample on right, without obstruction.
 b.box(10.21,10.60,F+1.06,F+1.19,22.82,23.12,'teal',.015)
 b.box(10.23,10.58,F+1.18,F+1.205,22.85,23.09,'bronze',.006)
 return b
def rack(name,z0,z1,index):
 b=Builder(name);x0,x1=11.15,11.66
 b.box(x0+.02,x1-.02,F,F+.12,z0+.025,z1-.025,'bronze',.018)
 b.box(x1-.082,x1-.018,F+.11,F+1.69,z0+.04,z1-.04,'wood',.008)
 for z in [z0+.045,z1-.045]:
  for x in [x0+.035,x1-.035]:
   b.box(x-.025,x+.025,F+.10,F+1.72,z-.025,z+.025,'graphite',.007)
 for y in [.14,.56,.98,1.40]:
  b.box(x0+.014,x1-.011,F+y,F+y+.056,z0+.07,z1-.07,'ceramic',.009)
  b.box(x0+.008,x0+.028,F+y+.004,F+y+.043,z0+.08,z1-.08,'bronze')
  # matte, visible front-edge emissive strip above product line.
  if y>.14:b.box(x0+.030,x0+.045,F+y-.018,F+y-.008,z0+.095,z1-.095,'light')
 for level,y in enumerate([.196,.616,1.036]):
  for j in range(3):
   z=z0+.24+j*(z1-z0-.48)/2
   products(b,11.39,z,F+y,j+level+index)
 # Top brand plate replaces the flat old top rack and never exceeds collider.
 b.box(x0+.012,x1-.015,F+1.46,F+1.71,z0+.07,z1-.07,'graphite',.012)
 xx=x0+.008
 b.label([(xx,F+1.489,z0+.09),(xx,F+1.489,z1-.09),(xx,F+1.685,z1-.09),(xx,F+1.685,z0+.09)],(0 if index==0 else 512,128,512,128),(x0+.06,F+1.58,(z0+z1)/2))
 b.box(x0+.012,x1-.012,F+1.70,F+1.72,z0+.012,z1-.012,'bronze',.006)
 return b
def overhead():
 b=Builder('Aurora_Overhead')
 for x in [7.35,10.2]:
  b.box(x-.68,x+.68,3.124,3.234,25.07,25.33,'graphite',.022)
  b.box(x-.62,x+.62,3.111,3.126,25.10,25.30,'bronze',.008)
  b.box(x-.54,x+.54,3.105,3.113,25.12,25.28,'light',.004)
  for xx in [x-.48,x+.48]:b.box(xx-.025,xx+.025,3.234,F+3.10,25.162,25.218,'bronze')
  for xx in [x-.62,x+.62]:b.box(xx-.018,xx+.018,3.109,3.124,25.12,25.28,'graphite')
 return b

def materials():
 mats={}
 def mat(name,col,rough=.5,metal=0.0,em=0.0):
  m=bpy.data.materials.new("Aurora market "+name);m.use_nodes=True;m.diffuse_color=(*col,1)
  bs=m.node_tree.nodes.get("Principled BSDF");bs.inputs['Base Color'].default_value=(*col,1);bs.inputs['Roughness'].default_value=rough;bs.inputs['Metallic'].default_value=metal
  if em:bs.inputs['Emission Color'].default_value=(*col,1);bs.inputs['Emission Strength'].default_value=em
  mats[name]=m;return m
 mat('graphite',(.055,.09,.10),.38,.55);mat('bronze',(.45,.27,.087),.38,.63)
 wood=mat('wood',(.47,.27,.15),.57)
 nt=wood.node_tree;bs=nt.nodes.get('Principled BSDF')
 for suffix,colorspace in [('color.jpg','sRGB'),('normal.png','Non-Color'),('rough.jpg','Non-Color')]:
  tex=nt.nodes.new('ShaderNodeTexImage');tex.image=bpy.data.images.load(str(root/'assets/scans'/('wood_floor-'+suffix)),check_existing=True);tex.image.colorspace_settings.name=colorspace
  if suffix=='color.jpg':nt.links.new(tex.outputs['Color'],bs.inputs['Base Color'])
  elif suffix=='normal.png':
   normal=nt.nodes.new('ShaderNodeNormalMap');normal.inputs['Strength'].default_value=.52;nt.links.new(tex.outputs['Color'],normal.inputs['Color']);nt.links.new(normal.outputs['Normal'],bs.inputs['Normal'])
  else:nt.links.new(tex.outputs['Color'],bs.inputs['Roughness'])
 mat('ceramic',(.69,.71,.64),.32,.10);mat('teal',(.09,.29,.25),.43,.15);mat('ochre',(.62,.37,.13),.54,.06);mat('light',(.76,.87,.71),.28,0.0,.85)
 atlas=mat('atlas',(.3,.45,.42),.70);nt=atlas.node_tree;bs=nt.nodes.get('Principled BSDF')
 tex=nt.nodes.new('ShaderNodeTexImage');tex.image=bpy.data.images.load(str(root/'asset-source/market-identity-atlas.png'),check_existing=True);nt.links.new(tex.outputs['Color'],bs.inputs['Base Color'])
 return mats
def sha(p):return hashlib.sha256(p.read_bytes()).hexdigest()
def main():
 bpy.ops.wm.read_factory_settings(use_empty=True)
 mats=materials()
 models=[counter(),rack('Aurora_Rack_North',23.02,24.68,0),rack('Aurora_Rack_South',26,27.42,1),overhead()]
 objs=[m.mesh(mats) for m in models]
 # exact component domains; scanner/rack labels stay inside horizontal collision footprints.
 limits=[((8.75,10.85),(F,F+1.46),(22.7,23.45)),((11.15,11.66),(F,F+1.72),(23.02,24.68)),((11.15,11.66),(F,F+1.72),(26,27.42)),((6.67,10.88),(3.10,F+3.1),(25.07,25.33))]
 for model,domain in zip(models,limits):
  s=model.summary()
  for ab,lim in zip(s['bounds'],domain):assert ab[0]>=lim[0]-1e-5 and ab[1]<=lim[1]+1e-5,(s,lim)
 tris=sum(m.summary()['triangles'] for m in models)
 assert tris<=6500,tris
 # Persist fully editable Blender authoring file (packed, no external refs).
 bpy.ops.file.pack_all()
 bpy.ops.wm.save_as_mainfile(filepath=str(root/'asset-source/market-interior.blend'))
 target=root/'assets/aurora-market-interior.glb'
 bpy.ops.export_scene.gltf(filepath=str(target),export_format='GLB',export_yup=True,export_tangents=True)
 ctx=root/'assets/context.json'
 old=json.loads(ctx.read_text())
 chosen=[old[i] for i in range(485,645)]
 furniture_hash=hashlib.sha256(json.dumps(chosen,separators=(',',':'),ensure_ascii=False).encode()).hexdigest()
 report=dict(source='Original NÉVORAI art; local existing CC0 wood scan reused. Atlas original typography/layout.',asset=target.name,sha256=sha(target),bytes=target.stat().st_size,contextSha256=sha(ctx),originalFaceRange=[485,644],originalFaces=len(chosen),originalTriangles=sum(len(f['p'])-2 for f in chosen),triangles=tris,materials=MATS,components=[m.summary()for m in models],sourceTextures={p.name:sha(p)for p in sorted((root/'assets/scans').glob('wood_floor-*')) if p.suffix in ['.jpg','.png']},atlasSha256=sha(root/'asset-source/market-identity-atlas.png'),removedFaceJsonCanonicalSha256=furniture_hash)
 (root/'assets/market-interior-manifest.json').write_text(json.dumps(report,indent=2)+'\n')
 print('V5 market asset',json.dumps(report,indent=2))
if __name__=='__main__':main()
