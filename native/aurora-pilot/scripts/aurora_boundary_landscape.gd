extends Node3D
## Visual-only relief at and outside the connected physical boundary. Four
## connected spatial batches keep the draw-count small; no new colliders.
const CX:=0.0
const CZ:=17.0
const HALF_X:=23.93
const HALF_Z:=37.93
# The eastern extension is a notch in the old rectangular boundary.
# Keep the west/south/north meshes exactly as authored. Only east changes.
const POCKET_NORTH:=30.07
const POCKET_EAST:=43.93
const EAST_STEPS:=[13,5,7,5]
const EAST_TREE_SITES:=[[0,.24],[0,.68],[1,.50],[2,.25],[2,.75],[3,.50]]
const EAST_CITY_SITES:=[[0,.47],[1,.57],[2,.50],[3,.48]]
const OFFSETS:=[0.0,.38,2.9,8.0,18.0,36.0]
const COLORS:=[Color(.45,.41,.32),Color(.49,.45,.35),Color(.34,.40,.27),Color(.27,.35,.28),Color(.32,.41,.36),Color(.38,.45,.43)]
var triangles:=0
var forest_count:=0
var city_count:=0
var terrain:Node3D
var material:StandardMaterial3D
var st:SurfaceTool
var bank_faces:Array[PackedVector3Array]=[]

func setup(ground:Node3D)->void:
 terrain=ground
 material=StandardMaterial3D.new()
 material.vertex_color_use_as_albedo=true
 material.vertex_color_is_srgb=true
 material.roughness=.95
 material.cull_mode=BaseMaterial3D.CULL_DISABLED
 material.albedo_texture=load("res://assets/terrain/aurora-earth-detail.png")
 material.texture_filter=BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
 for side in range(4):
  if side==2 and terrain.east_pocket_enabled:make_east_pocket()
  else:make_side(side)

func noise_at(p:Vector2)->float:
 return .5+.24*sin(p.x*.19+p.y*.15)+.18*cos(p.y*.28-p.x*.21)

func perimeter(side:int,t:float)->Vector2:
 match side:
  0:return Vector2(-HALF_X,lerpf(CZ-HALF_Z,CZ+HALF_Z,t))
  1:return Vector2(lerpf(-HALF_X,HALF_X,t),CZ+HALF_Z)
  2:return Vector2(HALF_X,lerpf(CZ+HALF_Z,CZ-HALF_Z,t))
  _:return Vector2(lerpf(HALF_X,-HALF_X,t),CZ-HALF_Z)

func ring(p:Vector2,r:int)->Vector3:
 var n:=noise_at(p)
 var off:float=OFFSETS[r]
 var x:=p.x*(HALF_X+off)/HALF_X
 var z:=CZ+(p.y-CZ)*(HALF_Z+off)/HALF_Z
 var g:float=terrain.ground_height(p.x,p.y)
 var height:float=[-.035,.70,2.6+1.25*n,4.3+3.0*n,5.3+5.2*n,5.6+4.0*n][r]
 return Vector3(x,g+height,z)

# Clockwise along the four portions of the new eastern perimeter.
# Ring offsets use the same old miter at the northeast/southeast joints;
# the inner notch miter moves north-east, never into the new parcel.
func east_perimeter(edge:int,t:float)->Vector2:
 match edge:
  0:return Vector2(HALF_X,lerpf(CZ-HALF_Z,POCKET_NORTH,t))
  1:return Vector2(lerpf(HALF_X,POCKET_EAST,t),POCKET_NORTH)
  2:return Vector2(POCKET_EAST,lerpf(POCKET_NORTH,CZ+HALF_Z,t))
  _:return Vector2(lerpf(POCKET_EAST,HALF_X,t),CZ+HALF_Z)

func east_ring(edge:int,t:float,r:int)->Vector3:
 var p:=east_perimeter(edge,t)
 var n:=noise_at(p)
 var off:float=OFFSETS[r]
 var z:=p.y+off*(2.0*t-1.0) if edge==2 else p.y+(off if edge==3 else -off)
 var g:float=terrain.ground_height(p.x,p.y)
 var height:float=[-.035,.70,2.6+1.25*n,4.3+3.0*n,5.3+5.2*n,5.6+4.0*n][r]
 return Vector3(p.x+off,g+height,z)

func make_east_pocket()->void:
 bank_faces.clear()
 st=SurfaceTool.new();st.begin(Mesh.PRIMITIVE_TRIANGLES);st.set_material(material)
 for edge in range(EAST_STEPS.size()):
  var steps:int=EAST_STEPS[edge]
  for i in range(steps):
   var a:=float(i)/steps
   var b:=float(i+1)/steps
   var pa:=east_perimeter(edge,a)
   var pb:=east_perimeter(edge,b)
   for r in range(5):
    var v0:=east_ring(edge,a,r);var v1:=east_ring(edge,b,r)
    var v2:=east_ring(edge,b,r+1);var v3:=east_ring(edge,a,r+1)
    tri(v0,v1,v2,shade(pa,r),shade(pb,r),shade(pb,r+1))
    tri(v0,v2,v3,shade(pa,r),shade(pb,r+1),shade(pa,r+1))
 for i in range(EAST_TREE_SITES.size()):
  var edge:int=EAST_TREE_SITES[i][0]
  var t:float=EAST_TREE_SITES[i][1]
  var p:=east_perimeter(edge,t)
  var n:=noise_at(p)
  tree(east_ring(edge,t,3),.95+n*.5,3.2+n*1.4,n,12+i)
  forest_count+=1
 for i in range(EAST_CITY_SITES.size()):
  var edge:int=EAST_CITY_SITES[i][0]
  var t:float=EAST_CITY_SITES[i][1]
  var p:=east_perimeter(edge,t)
  var n:=noise_at(p)
  city(east_ring(edge,t,4),2.5+n*1.5,3.1+n*5.0,n,4+i)
  city_count+=1
 var node:=MeshInstance3D.new();node.name="HorizonSector2"
 node.mesh=st.commit()
 node.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
 add_child(node)
 bank_faces.clear()

func shade(p:Vector2,r:int)->Color:
 return (COLORS[r] as Color).lerp(Color(.55,.51,.40),noise_at(p)*.25)

func tri(a:Vector3,b:Vector3,c:Vector3,ca:Color,cb:Color,cc:Color,bank:=true)->void:
 if bank:bank_faces.append(PackedVector3Array([a,b,c]))
 var normal:Vector3=(c-a).cross(b-a).normalized()
 if bank and normal.y<0:normal=-normal
 for row in [[a,ca],[b,cb],[c,cc]]:
  var v:Vector3=row[0]
  var uv:=Vector2(v.x,v.z)/2.7 if absf(normal.y)>.5 else Vector2(v.x if absf(normal.z)>absf(normal.x) else v.z,v.y)/2.7
  st.set_uv(uv if bank else Vector2(.5,.5))
  st.set_normal(normal);st.set_color(row[1]);st.add_vertex(v)
 triangles+=1

func quad(a:Vector3,b:Vector3,c:Vector3,d:Vector3,col:Color)->void:
 tri(a,b,c,col,col,col,false)
 tri(a,c,d,col,col,col,false)

# Sample the actual already-authored bank triangles, not the continuous
# analytic noise again. Keep x/z anchors and sink only the base of silhouettes.
func support_height(p:Vector2)->float:
 for f in bank_faces:
  var a:=Vector2(f[0].x,f[0].z)
  var b:=Vector2(f[1].x,f[1].z)-a
  var c:=Vector2(f[2].x,f[2].z)-a
  var den:=b.cross(c)
  if absf(den)<.000001:continue
  var q:=p-a
  var u:=q.cross(c)/den
  var v:=b.cross(q)/den
  if u>=-.00001 and v>=-.00001 and u+v<=1.00001:
   return f[0].y+(f[1].y-f[0].y)*u+(f[2].y-f[0].y)*v
 return -INF

func rooted(p:Vector3,rx:float,rz:float,bury:float)->Vector3:
 var y:=support_height(Vector2(p.x,p.z))
 if not is_finite(y):y=p.y
 for x in [-1.0,1.0]:
  for z in [-1.0,1.0]:
   var v:=support_height(Vector2(p.x+x*rx,p.z+z*rz))
   if is_finite(v):y=minf(y,v)
 return Vector3(p.x,y-bury,p.z)

func tree(p:Vector3,rad:float,height:float,n:float,index:int)->void:
 var phase:=float(index)*2.399963
 var tr:=rad*.16
 var base:=rooted(p,tr,tr,.12)
 # The trunk is tapered, with a modest lean that reaches inside the crown.
 var lean:=Vector3(cos(phase),0,sin(phase))*rad*.10
 var bark:=Color(.25,.24,.18).lerp(Color(.35,.30,.22),n*.45)
 for k in range(6):
  var a:=Vector3(cos(phase+TAU*k/6.0),0,sin(phase+TAU*k/6.0))
  var b:=Vector3(cos(phase+TAU*(k+1)/6.0),0,sin(phase+TAU*(k+1)/6.0))
  var aa:=base+a*tr;var bb:=base+b*tr
  var cc:=base+Vector3.UP*(height*.47)+lean+b*tr*.59
  var dd:=base+Vector3.UP*(height*.47)+lean+a*tr*.59
  quad(aa,bb,cc,dd,bark.lerp(bark.darkened(.15),absf(sin(phase+k))))
 # Broad and narrow species alternate; uneven radial rings, not cone stacks.
 var narrow:=index%3==0
 var breadth:=.76 if narrow else 1.05
 var height_levels:=[.36,.60,.81] if narrow else [.39,.64,.84]
 var widths:=[.63,1.0,.45] if narrow else [.76,1.0,.74]
 var crown:Array[PackedVector3Array]=[]
 var greens:Array[Color]=[]
 var tint:=Color(.18,.31,.22).lerp(Color(.30,.41,.30),n*.72)
 for level in range(3):
  var points:=PackedVector3Array()
  var offset:=lean+Vector3(cos(phase+level*1.7),0,sin(phase+level*1.7))*rad*.08
  for k in range(7):
   var angle:=phase+TAU*k/7.0
   var irregular:=1.0+.16*sin(phase*1.9+k*2.4+level*.87)
   var scale:float=rad*breadth*widths[level]*irregular
   var dy:=height*.027*sin(k*2.1+phase+level*.7)
   points.append(base+offset+Vector3(cos(angle)*scale,height*height_levels[level]+dy,sin(angle)*scale))
  crown.append(points)
  greens.append(tint.lerp(Color(.37,.47,.34),float(level)*.16))
 var under:=base+lean+Vector3.UP*(height*(.24 if narrow else .30))
 var apex:=base+lean*1.5+Vector3(cos(phase+.6),0,sin(phase+.6))*rad*.08+Vector3.UP*(height*(1.0 if narrow else .94))
 for k in range(7):
  var j:=(k+1)%7
  tri(under,crown[0][j],crown[0][k],tint.darkened(.18),greens[0],greens[0],false)
  for r in range(2):
   var col1:Color=greens[r];var col2:Color=greens[r+1]
   tri(crown[r][k],crown[r][j],crown[r+1][j],col1,col1,col2,false)
   tri(crown[r][k],crown[r+1][j],crown[r+1][k],col1,col2,col2,false)
  tri(crown[2][k],crown[2][j],apex,greens[2],greens[2],greens[2].lightened(.09),false)

func tower_block(p:Vector3,w:float,d:float,h:float,col:Color)->void:
 var a:=p+Vector3(-w*.5,0,-d*.5)
 var b:=a+Vector3(w,0,0);var c:=b+Vector3(0,0,d);var e:=a+Vector3(0,0,d)
 var up:=Vector3.UP*h
 # Restrained per-elevation shading and a vertical colour gradient share
 # the existing opaque vertex-colour material; no distant fake windows.
 for row in [[a,b,col],[b,c,col.darkened(.05)],[c,e,col.darkened(.09)],[e,a,col.darkened(.04)]]:
  var v:Vector3=row[0];var q:Vector3=row[1];var tint:Color=row[2]
  var lower:=tint.darkened(.12);var upper:=tint.lightened(.035)
  tri(v,q,q+up,lower,lower,upper,false);tri(v,q+up,v+up,lower,upper,upper,false)
 quad(a+up,b+up,c+up,e+up,col.lightened(.12))

func city(p:Vector3,w:float,h:float,n:float,index:int)->void:
 var depth:=w*(.82+.20*sin(index*1.47))
 var base:=rooted(p,w*.5,depth*.5,.16)
 var col:=Color(.33,.40,.41).lerp(Color(.45,.47,.43),n*.60)
 if index%3==1:col=col.lerp(Color(.30,.42,.42),.5)
 var floor_h:=h*(.62+.08*cos(index*1.3))
 var upper_w:=w*(.57+.11*sin(index*1.7))
 var upper_d:=depth*(.62+.10*cos(index*1.8))
 var offset:=Vector3((w-upper_w)*.23*sin(index*1.9),0,(depth-upper_d)*.22*cos(index*1.1))
 var cap_h:=minf(.24,h*.065)
 tower_block(base,w,depth,floor_h,col)
 var upper:=base+Vector3.UP*floor_h+offset
 tower_block(upper,upper_w,upper_d,h-floor_h-cap_h,col.lightened(.055))
 tower_block(upper+Vector3.UP*(h-floor_h-cap_h),upper_w*.78,upper_d*.83,cap_h,col.darkened(.10))

func make_side(side:int)->void:
 bank_faces.clear()
 st=SurfaceTool.new();st.begin(Mesh.PRIMITIVE_TRIANGLES);st.set_material(material)
 var steps:=20 if side%2==0 else 14
 for i in range(steps):
  var a:=perimeter(side,float(i)/steps);var b:=perimeter(side,float(i+1)/steps)
  for r in range(5):
   var pa:=ring(a,r);var pb:=ring(b,r);var pc:=ring(b,r+1);var pd:=ring(a,r+1)
   tri(pa,pb,pc,shade(a,r),shade(b,r),shade(b,r+1));tri(pa,pc,pd,shade(a,r),shade(b,r+1),shade(a,r+1))
 for i in range(6):
  var p:=perimeter(side,(float(i)+.6)/6.6)
  var base:=ring(p,3)
  var n:=noise_at(p)
  tree(base,.95+n*.5,3.2+n*1.4,n,side*6+i)
  forest_count+=1
 if side in [1,2]:
  for i in range(4):
   var p:=perimeter(side,(i+.7)/4.8)
   var n:=noise_at(p)
   city(ring(p,4),2.5+n*1.5,3.1+n*5.0,n,(side-1)*4+i)
   city_count+=1
 var node:=MeshInstance3D.new();node.name="HorizonSector%d"%side
 node.mesh=st.commit()
 node.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
 add_child(node)
 bank_faces.clear()
