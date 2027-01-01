extends Node3D
## Twin cantilevered civic rain shelters, identical to the actual V58 return
## stations. Two outer-edge posts leave front, rear and meeting aisles clear.
## Physics and rendering share the same physical roof panels and footings.
const CENTRES:Array[float]=[3.1,8.0]
const Z_FRONT:=50.67
const Z_BACK:=52.72
const HALF_WIDTH:=1.24
const COVER_HALF_WIDTH:=1.02
const COVER_FRONT:=50.88
const COVER_BACK:=52.49
const POST_Z:=50.91
const REAR_POST_Z:=52.47
const POST_X:=1.04
const HEIGHTS:Array[float]=[2.49,2.66,2.70,2.63,2.50]
const FRACTIONS:Array[float]=[0.,.20,.48,.76,1.]
const ROOF_THICKNESS:=.075
const TOP_HEADROOM:=1.75
var enabled:=false
var triangles:=0
var surfaces:=0
var collider_count:=0
var posts:=[]
var roof_shapes:=[]
var bases:=[]
var terrain:Node3D
var solid:StaticBody3D
var frame:SurfaceTool
var stone:SurfaceTool
var heights:Array[float]=[]

func setup(ground:Node3D)->bool:
 if enabled or not is_instance_valid(ground) or not ground.matched_context:return false
 terrain=ground
 # The terrain here is the existing meadow. Sample the complete roof footprint
 # before building; the shared roof heights must remain above the terrain.
 for c in CENTRES:
  var h:float=terrain.ground_height(c,51.65)
  if not is_finite(h):return false
  heights.append(h)
  for i in range(9):
   for j in range(9):
    var y:float=terrain.ground_height(c+lerpf(-HALF_WIDTH,HALF_WIDTH,i/8.0),lerpf(Z_FRONT,Z_BACK,j/8.0))
    if not is_finite(y) or absf(y-h)>.12:return false
 name="PlazaRainShelter"
 solid=StaticBody3D.new();solid.name="ShelterSolids";solid.collision_layer=1;solid.collision_mask=6;add_child(solid)
 var m:=StandardMaterial3D.new();m.vertex_color_use_as_albedo=true;m.roughness=.68;m.metallic=.22
 frame=batch(m)
 var paving:=StandardMaterial3D.new()
 paving.vertex_color_use_as_albedo=true;paving.vertex_color_is_srgb=true
 paving.albedo_texture=load("res://assets/scans/concrete_pavement_02-color.jpg")
 paving.normal_texture=load("res://assets/scans/concrete_pavement_02-normal.webp");paving.normal_enabled=true;paving.normal_scale=.42
 paving.roughness_texture=load("res://assets/scans/concrete_pavement_02-arm.jpg");paving.roughness_texture_channel=BaseMaterial3D.TEXTURE_CHANNEL_GREEN
 paving.roughness=.84;paving.texture_filter=BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
 stone=batch(paving)
 for i in range(CENTRES.size()):build_bay(CENTRES[i],heights[i])
 commit(frame,"TwinAwnings",true);commit(stone,"MineralFootings",false)
 enabled=true
 return true

func batch(m:Material)->SurfaceTool:
 var st:=SurfaceTool.new();st.begin(Mesh.PRIMITIVE_TRIANGLES);st.set_material(m);return st
func tri(st:SurfaceTool,a:Vector3,b:Vector3,c:Vector3,n_hint:Vector3,color:Color)->void:
 var n:Vector3=(b-a).cross(c-a).normalized()
 if n.length_squared()<.5:return
 var points:Array[Vector3]=[a,c,b]
 if n.dot(n_hint)<0:
  n=-n;points=[a,b,c]
 for p in points:
  st.set_normal(n);st.set_color(color)
  st.set_uv(Vector2(p.x,p.z)/1.4 if absf(n.y)>.5 else (Vector2(p.z,p.y) if absf(n.x)>.5 else Vector2(p.x,p.y))/1.4)
  st.add_vertex(p)
 triangles+=1
func quad(st:SurfaceTool,a:Vector3,b:Vector3,c:Vector3,d:Vector3,n:Vector3,color:Color)->void:
 tri(st,a,b,c,n,color);tri(st,a,c,d,n,color)
func prism(st:SurfaceTool,points:PackedVector3Array,top:Color,side:Color,underside:Color)->void:
 # 0..3 lower rectangle ordered clockwise in XZ, 4..7 corresponding upper.
 quad(st,points[0],points[1],points[2],points[3],Vector3.DOWN,underside)
 quad(st,points[4],points[5],points[6],points[7],Vector3.UP,top)
 quad(st,points[0],points[1],points[5],points[4],Vector3.FORWARD,side)
 quad(st,points[1],points[2],points[6],points[5],Vector3.RIGHT,side)
 quad(st,points[2],points[3],points[7],points[6],Vector3.BACK,side)
 quad(st,points[3],points[0],points[4],points[7],Vector3.LEFT,side)
func box_points(center:Vector3,size:Vector3)->PackedVector3Array:
 var h:=size*.5
 return PackedVector3Array([center+Vector3(-h.x,-h.y,-h.z),center+Vector3(h.x,-h.y,-h.z),center+Vector3(h.x,-h.y,h.z),center+Vector3(-h.x,-h.y,h.z),center+Vector3(-h.x,h.y,-h.z),center+Vector3(h.x,h.y,-h.z),center+Vector3(h.x,h.y,h.z),center+Vector3(-h.x,h.y,h.z)])
func box(st:SurfaceTool,c:Vector3,sz:Vector3,color:Color)->void:prism(st,box_points(c,sz),color,color,color)
func add_box_collision(c:Vector3,sz:Vector3,label_name:String)->CollisionShape3D:
 var sh:=BoxShape3D.new();sh.size=sz
 var col:=CollisionShape3D.new();col.name=label_name;col.shape=sh;col.position=c;solid.add_child(col);collider_count+=1
 return col
func panel_points(cx:float,width:float,z0:float,z1:float,y0:float,y1:float,thick:float)->PackedVector3Array:
 return PackedVector3Array([Vector3(cx-width*.5,y0,z0),Vector3(cx+width*.5,y0,z0),Vector3(cx+width*.5,y1,z1),Vector3(cx-width*.5,y1,z1),Vector3(cx-width*.5,y0+thick,z0),Vector3(cx+width*.5,y0+thick,z0),Vector3(cx+width*.5,y1+thick,z1),Vector3(cx-width*.5,y1+thick,z1)])
func add_panel_collision(points:PackedVector3Array,label_name:String)->void:
 var shape:=ConvexPolygonShape3D.new();shape.points=points
 var col:=CollisionShape3D.new();col.name=label_name;col.shape=shape;solid.add_child(col);roof_shapes.append(col);collider_count+=1
func commit(st:SurfaceTool,label_name:String,cast:bool)->void:
 st.generate_tangents()
 var n:=MeshInstance3D.new();n.name=label_name;n.mesh=st.commit();n.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_ON if cast else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
 add_child(n);surfaces+=n.mesh.get_surface_count()

func build_bay(c:float,ground_y:float)->void:
 var charcoal:=Color("#374849");var bronze:=Color("#ae8d61");var deep:=Color("#456663");var mint:=Color("#71958a");var roof_a:=Color("#76958c");var roof_b:=Color("#688981")
 # Faceted canopy panels have matching solid convex collision volumes.
 for i in range(FRACTIONS.size()-1):
  var z0:=lerpf(Z_FRONT,Z_BACK,FRACTIONS[i]);var z1:=lerpf(Z_FRONT,Z_BACK,FRACTIONS[i+1])
  var y0:=HEIGHTS[i]+ground_y;var y1:=HEIGHTS[i+1]+ground_y
  var pts:=panel_points(c,2.0*HALF_WIDTH,z0,z1,y0,y1,ROOF_THICKNESS)
  prism(frame,pts,roof_a if i%2==0 else roof_b,deep,charcoal);add_panel_collision(pts,"RoofPanel")
  # Raised copper side seams and deep longitudinal ribs on the underside.
  for side in [-1.0,1.0]:
   prism(frame,panel_points(c+side*(HALF_WIDTH-.045),.066,z0,z1,y0+ROOF_THICKNESS,y1+ROOF_THICKNESS,.035),bronze,bronze,bronze)
  for x in [-.66,0.,.66]:
   prism(frame,panel_points(c+x,.068,z0,z1,y0-.07,y1-.07,.07),deep,deep,charcoal)
 # Cantilever from each outer edge, leaving the central approach corridor
 # and moving residents' present and future station routes free of posts.
 var outside:= -1.0 if c==CENTRES[0] else 1.0
 for post_z:float in [POST_Z,REAR_POST_Z]:
  var x:float=c+outside*POST_X
  var y:float=terrain.ground_height(x,post_z)
  var post_top:=roof_under_z(post_z)+ground_y-.055
  var base_center:=Vector3(x,y+.045,post_z)
  var base_sz:=Vector3(.36,.16,.36)
  box(stone,base_center,base_sz,Color(.89,.88,.80));bases.append(add_box_collision(base_center,base_sz,"PostFooting"))
  var post_c:=Vector3(x,(y+.125+post_top)*.5,post_z);var post_sz:=Vector3(.16,post_top-y-.125,.16)
  box(frame,post_c,post_sz,charcoal);posts.append(add_box_collision(post_c,post_sz,"CantileverPost"))
  # Bronze sleeve and joint housing sit within short foot/head details.
  box(frame,Vector3(x,y+.29,post_z),Vector3(.19,.34,.19),bronze)
  box(frame,Vector3(x,post_top-.145,post_z),Vector3(.23,.27,.23),deep)
  box(frame,Vector3(x-outside*.20,post_top-.04,post_z),Vector3(.49,.13,.17),bronze)
  box(frame,Vector3(c,post_top-.08,post_z),Vector3(2.2,.16,.16),charcoal)
 var top:=roof_under_z(POST_Z)+ground_y
 # Sand-colored ground plaques and mint edge mark each actual dry bay, without
 # introducing a platform collider or stepping lip into original routes.
 for ix in range(4):
  for iz in range(3):
   var lx:=c-.63+ix*.315;var rx:=lx+.315;var nz:=51.65-.48+iz*.32;var sz:=nz+.32
   var pts:=[]
   for p in [Vector2(lx,nz),Vector2(rx,nz),Vector2(rx,sz),Vector2(lx,sz)]:pts.append(Vector3(p.x,terrain.ground_height(p.x,p.y)+.027,p.y))
   quad(stone,pts[0],pts[1],pts[2],pts[3],Vector3.UP,Color(.70,.84,.78) if ix in [0,3] else Color(.88,.89,.82))
 var label:=Label3D.new();label.name="BaySign";label.text="REFUGIO · "+("01" if c==CENTRES[0] else "02");label.font_size=34;label.pixel_size=.003;label.outline_size=4;label.modulate=Color("#d7dccc");label.position=Vector3(c,top-.035,Z_FRONT-.03);add_child(label)

func roof_under_z(z:float)->float:
 var f:float=clampf((z-Z_FRONT)/(Z_BACK-Z_FRONT),0,1)
 for i in range(FRACTIONS.size()-1):
  if f<=FRACTIONS[i+1]:return lerpf(HEIGHTS[i],HEIGHTS[i+1],(f-FRACTIONS[i])/(FRACTIONS[i+1]-FRACTIONS[i]))
 return HEIGHTS[-1]

func covered(p:Vector3)->bool:
 if not enabled or not p.is_finite() or p.z<COVER_FRONT or p.z>COVER_BACK:return false
 for i in range(CENTRES.size()):
  if absf(p.x-CENTRES[i])<=COVER_HALF_WIDTH:
   var g:float=terrain.ground_height(p.x,p.z)
   # Only a person-sized volume below a real solid panel, not the roof top.
   # At the conservative boundary the .22m capsule is still under the roof.
   return p.y>=g-.06 and p.y<=heights[i]+roof_under_z(p.z)-TOP_HEADROOM
 return false
