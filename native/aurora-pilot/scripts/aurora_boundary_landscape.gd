extends Node3D
## Visual-only relief at and outside the unchanged physical boundary. Four
## connected spatial batches keep the draw-count small; no new colliders.
const CX:=0.0
const CZ:=17.0
const HALF_X:=23.93
const HALF_Z:=37.93
const OFFSETS:=[0.0,.38,2.9,8.0,18.0,36.0]
const COLORS:=[Color(.45,.41,.32),Color(.49,.45,.35),Color(.34,.40,.27),Color(.27,.35,.28),Color(.32,.41,.36),Color(.38,.45,.43)]
var triangles:=0
var forest_count:=0
var city_count:=0
var terrain:Node3D
var material:StandardMaterial3D
var st:SurfaceTool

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
  make_side(side)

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

func shade(p:Vector2,r:int)->Color:
 return (COLORS[r] as Color).lerp(Color(.55,.51,.40),noise_at(p)*.25)

func tri(a:Vector3,b:Vector3,c:Vector3,ca:Color,cb:Color,cc:Color,bank:=true)->void:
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

func cone(p:Vector3,rad:float,height:float,col:Color)->void:
 for k in range(6):
  var a:=p+Vector3(cos(TAU*k/6.0)*rad,0,sin(TAU*k/6.0)*rad)
  var b:=p+Vector3(cos(TAU*(k+1)/6.0)*rad,0,sin(TAU*(k+1)/6.0)*rad)
  tri(a,b,p+Vector3.UP*height,col,col,col.lightened(.15),false)

func city(p:Vector3,w:float,h:float)->void:
 var a:=p+Vector3(-w/2,0,-w/2)
 var b:=a+Vector3(w,0,0);var c:=b+Vector3(0,0,w);var d:=a+Vector3(0,0,w)
 var up:=Vector3.UP*h;var col:=Color(.37,.44,.46)
 quad(a,b,b+up,a+up,col);quad(b,c,c+up,b+up,col.darkened(.05))
 quad(c,d,d+up,c+up,col);quad(d,a,a+up,d+up,col.darkened(.10))
 quad(a+up,b+up,c+up,d+up,col.lightened(.12))

func make_side(side:int)->void:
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
  cone(base,.95+n*.5,2.4+n*1.5,Color(.19,.33,.25))
  cone(base+Vector3.UP*(1.0+n*.4),.65+n*.35,2.2+n,Color(.25,.40,.30))
  forest_count+=1
 if side in [1,2]:
  for i in range(4):
   var p:=perimeter(side,(i+.7)/4.8)
   city(ring(p,4),2.5+noise_at(p)*1.5,3.1+noise_at(p)*5.0)
   city_count+=1
 var node:=MeshInstance3D.new();node.name="HorizonSector%d"%side
 node.mesh=st.commit()
 node.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
 add_child(node)
