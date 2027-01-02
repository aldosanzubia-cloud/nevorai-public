extends Node3D
## V74 Casa de cosecha: original agricultural information pavilion on
## preflight-validated southeast parcel. No economy, new texture files,
## lights, fake travel or changed terrain/nav. Solid physical entrance.
const PLOT:=Rect2(10.8,50.0,4.8,4.0)
const RAMP:=Rect2(12.0,47.4,2.4,2.6)
# R2: preserve authored model local coordinates, rotate whole parcel east.
# Clear old z49 public corridor; surveyed .90m minimum separation.
const AUTHORED_CENTER:=Vector3(13.2,0,52.0)
const SITE_CENTER:=Vector3(13.2,0,52.3)
const PLOT_WORLD:=Rect2(11.2,49.9,4.0,4.8)
const RAMP_WORLD:=Rect2(15.2,51.1,2.6,2.4)
const FLOOR:=.48
const BASE:=.035
const EAVE:=2.86
const RIDGE:=3.34
const THICKNESS:=.16
const STONE:=Color("#c2b69b")
const OLIVE:=Color("#637e66")
const COPPER:=Color("#b49062")
const TIMBER:=Color("#b18a68")
const DARK:=Color("#344b40")
const SOIL:=Color("#625441")
const LEAF:=Color("#7ca57a")
var enabled:=false
var triangles:=0
var surfaces:=0
var collider_count:=0
var ramp_max_grade:=0.
var ramp_faces:=PackedVector3Array()
var roof_faces:=PackedVector3Array()
var solid:StaticBody3D
var terrain:Node3D
var stone:SurfaceTool
var wood:SurfaceTool
var accent:SurfaceTool

func material(base:String,norm:String,rough:String,channel:=BaseMaterial3D.TEXTURE_CHANNEL_RED)->StandardMaterial3D:
 var m:=StandardMaterial3D.new();m.vertex_color_use_as_albedo=true;m.vertex_color_is_srgb=true;m.roughness=.83
 if base!="":
  m.albedo_texture=load(base);m.normal_texture=load(norm);m.normal_enabled=true;m.normal_scale=.36
  m.roughness_texture=load(rough);m.roughness_texture_channel=channel
  m.texture_filter=BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
 return m
func batch(m:Material)->SurfaceTool:
 var s:=SurfaceTool.new();s.begin(Mesh.PRIMITIVE_TRIANGLES);s.set_material(m);return s
func authored_to_world(p:Vector3)->Vector3:
 return transform*p
func terrain_height(x:float,z:float)->float:
 var p:=authored_to_world(Vector3(x,0,z))
 return terrain.ground_height(p.x,p.z)
func setup(ground:Node3D)->bool:
 if enabled or not is_instance_valid(ground) or not ground.matched_context:return false
 terrain=ground
 var turn:=Basis(Vector3.UP,-PI*.5)
 transform=Transform3D(turn,SITE_CENTER-turn*AUTHORED_CENTER)
 for ix in range(27):
  for iz in range(23):
   var x:=lerpf(PLOT.position.x,PLOT.end.x,ix/26.)
   var z:=lerpf(PLOT.position.y,PLOT.end.y,iz/22.)
   var h:float=terrain_height(x,z)
   if not is_finite(h) or h>FLOOR-.055 or BASE>h-.025:return false
 var grid:Array[PackedVector3Array]=[]
 # Exact toe follows the existing terrain; upward ramp is a shared sampled
 # triangulation. No new floor baked into the old world.
 for i in range(9):
  var row:=PackedVector3Array()
  var x:=lerpf(RAMP.position.x,RAMP.end.x,i/8.)
  var toe:float=terrain_height(x,RAMP.position.y)+.025
  for j in range(13):
   var z:=lerpf(RAMP.position.y,RAMP.end.y,j/12.)
   var h:=lerpf(toe,FLOOR,j/12.)
   if not is_finite(h) or h<terrain_height(x,z)+.009:return false
   row.append(Vector3(x,h,z))
  grid.append(row)
 for i in range(8):
  for j in range(12):
   var a:Vector3=grid[i][j];var b:Vector3=grid[i+1][j];var c:Vector3=grid[i+1][j+1];var d:Vector3=grid[i][j+1]
   for f in [PackedVector3Array([a,b,c]),PackedVector3Array([a,c,d])]:
    var n:Vector3=(f[1]-f[0]).cross(f[2]-f[0]).normalized()
    ramp_max_grade=maxf(ramp_max_grade,Vector2(n.x,n.z).length()/absf(n.y))
    if ramp_max_grade>.24:return false
    for u in range(5):
     for v in range(5-u):
      var p:Vector3=f[0]+(f[1]-f[0])*u/4.+(f[2]-f[0])*v/4.
      if p.y<terrain_height(p.x,p.z)+.005:return false
    if n.y<0:ramp_faces.append_array(f)
    else:ramp_faces.append_array(PackedVector3Array([f[0],f[2],f[1]]))
 name="AuroraHarvestHouse"
 solid=StaticBody3D.new();solid.name="HarvestHouseStructure";solid.collision_layer=1;solid.collision_mask=6;add_child(solid)
 stone=batch(material("res://assets/scans/concrete_pavement_02-color.jpg","res://assets/scans/concrete_pavement_02-normal.webp","res://assets/scans/concrete_pavement_02-arm.jpg",BaseMaterial3D.TEXTURE_CHANNEL_GREEN))
 wood=batch(material("res://assets/scans/wood_floor-color.jpg","res://assets/scans/wood_floor-normal.png","res://assets/scans/wood_floor-rough.jpg"))
 accent=batch(material("","",""))
 build(grid)
 if not commit_mesh(stone,"StoneRampAndRaisedBeds",true,false):return false
 if not commit_mesh(wood,"TimberCanopyAndScreens",true,true):return false
 if not commit_mesh(accent,"CopperRoofAndProduce",false,true):return false
 var sign:=label("HarvestTitle","CASA DE COSECHA",Vector3(13.2,2.75,49.85),Color("#f9e8b2"),.0039)
 sign.rotation.y=PI
 for i in range(2):
  var l:=label("BedLabel"+str(i),"HOJAS DE AURORA" if i==0 else "FRUTOS DE LÚMINA",Vector3(11.55 if i==0 else 14.85,1.22,50.92),Color("#dcebb4"),.0026)
  l.rotation.y=PI
 enabled=triangles<=1150 and surfaces==3 and collider_count<=27
 return enabled
func tri(s:SurfaceTool,a:Vector3,b:Vector3,c:Vector3,hint:Vector3,tint:Color)->PackedVector3Array:
 var n:Vector3=(b-a).cross(c-a).normalized()
 if n.length_squared()<.5:return PackedVector3Array()
 var points:=PackedVector3Array([a,c,b])
 if n.dot(hint)<0:n=-n;points=PackedVector3Array([a,b,c])
 for v:Vector3 in points:
  s.set_normal(n);s.set_color(tint)
  s.set_uv((Vector2(v.x,v.z) if absf(n.y)>.5 else (Vector2(v.y,v.z) if absf(n.x)>.5 else Vector2(v.x,v.y)))/1.4)
  s.add_vertex(v)
 triangles+=1
 return points
func quad(s:SurfaceTool,a:Vector3,b:Vector3,c:Vector3,d:Vector3,hint:Vector3,tint:Color)->void:
 tri(s,a,b,c,hint,tint);tri(s,a,c,d,hint,tint)
func box(s:SurfaceTool,c:Vector3,size:Vector3,tint:Color,collide:=false)->void:
 var h:=size*.5
 var a:=c+Vector3(-h.x,-h.y,-h.z);var b:=c+Vector3(h.x,-h.y,-h.z)
 var cc:=c+Vector3(h.x,h.y,-h.z);var d:=c+Vector3(-h.x,h.y,-h.z)
 var e:=c+Vector3(-h.x,-h.y,h.z);var f:=c+Vector3(h.x,-h.y,h.z)
 var g:=c+Vector3(h.x,h.y,h.z);var j:=c+Vector3(-h.x,h.y,h.z)
 quad(s,a,b,cc,d,Vector3.FORWARD,tint);quad(s,e,f,g,j,Vector3.BACK,tint)
 quad(s,a,e,j,d,Vector3.LEFT,tint);quad(s,b,f,g,cc,Vector3.RIGHT,tint)
 quad(s,d,cc,g,j,Vector3.UP,tint.lightened(.055));quad(s,a,b,f,e,Vector3.DOWN,tint.darkened(.12))
 if collide:
  var sh:=BoxShape3D.new();sh.size=size;var col:=CollisionShape3D.new();col.shape=sh;col.position=c;solid.add_child(col);collider_count+=1
func concave(faces:PackedVector3Array)->void:
 var shape:=ConcavePolygonShape3D.new();shape.set_faces(faces)
 var c:=CollisionShape3D.new();c.shape=shape;solid.add_child(c);collider_count+=1
func physical_roof(a:Vector3,b:Vector3,c:Vector3,d:Vector3,hint:Vector3,tint:Color)->void:
 roof_faces.append_array(tri(accent,a,b,c,hint,tint))
 roof_faces.append_array(tri(accent,a,c,d,hint,tint))
func commit_mesh(st:SurfaceTool,node_name:String,textured:bool,shadow:bool)->bool:
 if textured:st.generate_tangents()
 var mesh:=st.commit()
 if mesh==null:return false
 var n:=MeshInstance3D.new();n.mesh=mesh;n.name=node_name
 n.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_ON if shadow else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
 add_child(n);surfaces+=mesh.get_surface_count()
 return true
func label(node_name:String,value:String,p:Vector3,tint:Color,size:float)->Label3D:
 var l:=Label3D.new();l.name=node_name;l.text=value;l.position=p;l.modulate=tint;l.font_size=32;l.pixel_size=size;l.alpha_cut=Label3D.ALPHA_CUT_DISCARD;l.outline_size=3;add_child(l);return l
func build(grid:Array[PackedVector3Array])->void:
 box(stone,Vector3(13.2,(FLOOR+BASE)*.5,52.0),Vector3(4.8,FLOOR-BASE,4),STONE,true)
 for i in range(0,ramp_faces.size(),3):
  tri(stone,ramp_faces[i],ramp_faces[i+1],ramp_faces[i+2],Vector3.UP,STONE)
 var ramp_solid:=ramp_faces.duplicate()
 # Grounded skirt at the two authored ramp sides is the exact same visual/solid mesh.
 for i in [0,8]:
  for j in range(12):
   var a:Vector3=grid[i][j];var b:Vector3=grid[i][j+1];var c:=Vector3(b.x,BASE,b.z);var d:=Vector3(a.x,BASE,a.z)
   var hint:=Vector3.LEFT if i==0 else Vector3.RIGHT
   ramp_solid.append_array(tri(stone,a,b,c,hint,STONE.darkened(.08)))
   ramp_solid.append_array(tri(stone,a,c,d,hint,STONE.darkened(.08)))
 concave(ramp_solid)
 # Open entrance facade and half-height side parapets provide views of beds.
 box(stone,Vector3(13.2,1.67,53.90),Vector3(4.8,2.38,.20),STONE,true)
 for x:float in [10.90,15.50]:
  box(stone,Vector3(x,.85,52.0),Vector3(.20,.74,3.8),STONE,true)
  box(wood,Vector3(x,1.24,52.0),Vector3(.24,.08,3.8),TIMBER)
 for x:float in [11.04,15.36]:
  for z:float in [50.16,53.76]:
   box(wood,Vector3(x,1.72,z),Vector3(.22,2.48,.22),TIMBER,true)
 box(wood,Vector3(13.2,2.74,50.10),Vector3(4.8,.25,.20),TIMBER,true)
 box(accent,Vector3(13.2,2.75,49.998),Vector3(2.15,.18,.035),DARK)
 # Real closed gabled roof: top/bottom and fascia are the exact same solid mesh.
 for side:float in [-1.,1.]:
  var xx:float=13.2+side*2.4
  var a:=Vector3(13.2,RIDGE,50.0);var b:=Vector3(xx,EAVE,50.0)
  var c:=Vector3(xx,EAVE,54.0);var d:=Vector3(13.2,RIDGE,54.0)
  var up:=Vector3.UP*THICKNESS
  physical_roof(a+up,b+up,c+up,d+up,Vector3.UP,OLIVE if side<0 else OLIVE.lightened(.13))
  physical_roof(a,b,c,d,Vector3.DOWN,TIMBER)
  physical_roof(a,b,b+up,a+up,Vector3.FORWARD,COPPER)
  physical_roof(d,c,c+up,d+up,Vector3.BACK,COPPER)
  physical_roof(b,c,c+up,b+up,Vector3.RIGHT if side>0 else Vector3.LEFT,COPPER)
  # Bronze standing strips are superficial well above player, original roof style.
  for z:float in [50.60,52.0,53.40]:
   var p0:=Vector3(13.2,RIDGE+THICKNESS+.008,z-.032)
   var p1:=Vector3(xx,EAVE+THICKNESS+.008,z-.032)
   var p2:=Vector3(xx,EAVE+THICKNESS+.008,z+.032)
   var p3:=Vector3(13.2,RIDGE+THICKNESS+.008,z+.032)
   quad(accent,p0,p1,p2,p3,Vector3.UP,COPPER)
 concave(roof_faces)
 box(wood,Vector3(13.2,RIDGE+THICKNESS+.028,52.0),Vector3(.16,.07,4.),TIMBER)
 # Two bounded grow boxes, with soil and hand-built noninteractive crops.
 for x:float in [11.55,14.85]:
  box(stone,Vector3(x,.73,52.0),Vector3(1.08,.50,1.90),STONE,true)
  box(wood,Vector3(x,1.00,52.0),Vector3(1.12,.08,1.94),TIMBER,true)
  box(accent,Vector3(x,1.05,52.0),Vector3(.92,.035,1.72),SOIL)
  for i in range(6):
   var col:=i%2;var row:=i/2
   var pos:=Vector3(x+(-.23 if col==0 else .23),1.067,51.42+float(row)*.58)
   plant(pos,x<13.)
 # Rear display/information counter and two visible produce trays.
 box(wood,Vector3(13.2,.91,53.38),Vector3(2.24,.86,.48),TIMBER,true)
 box(stone,Vector3(13.2,1.36,53.38),Vector3(2.32,.08,.54),STONE,true)
 for x:float in [12.63,13.77]:
  box(wood,Vector3(x,1.43,53.38),Vector3(.76,.07,.38),TIMBER)
  for j in range(3):
   var p:=Vector3(x-.22+float(j)*.22,1.50,53.38)
   box(accent,p,Vector3(.135,.112,.14),Color("#b68c45") if x<13. else Color("#819e63"))
 # Original agricultural mural: solid seed icon and channel marks on rear.
 box(wood,Vector3(13.2,2.13,53.78),Vector3(2.5,.83,.025),DARK)
 for j in range(5):
  var p:=Vector3(12.32+float(j)*.44,2.13,53.75)
  var s:=.12+.04*float(j%3)
  quad(accent,p+Vector3(-s,-.19,0),p+Vector3(s,-.19,0),p+Vector3(s*.3,.19,0),p+Vector3(-s*.3,.19,0),Vector3.FORWARD,LEAF.lightened(float(j)*.05))
func plant(p:Vector3,leafy:bool)->void:
 # Individual original crops: four broad faceted leaves and a compact
 # visible colored pod. Art only, contained inside solid grow boxes.
 for i in range(4):
  var a:=float(i)*TAU/4.
  var dir:=Vector3(cos(a),0,sin(a));var side:=Vector3(-dir.z,0,dir.x)
  var root:=p+Vector3.UP*.015
  var tip:=p+dir*.16+Vector3.UP*(.25 if leafy else .17)
  var mid:=p+dir*.09+Vector3.UP*.14
  var c:=LEAF.lightened(float(i%2)*.15) if leafy else Color("#91a65f")
  tri(accent,root,mid+side*.075,tip,Vector3.UP,c)
  tri(accent,root,tip,mid-side*.075,Vector3.UP,c.darkened(.10))
  tri(accent,root,tip,mid+side*.075,Vector3.DOWN,c.darkened(.18))
  tri(accent,root,mid-side*.075,tip,Vector3.DOWN,c.darkened(.20))
 if not leafy:
  var c:=Color("#d19b52")
  # Four-sided small fruit, original fantasy crop; no invented reward.
  var top:=p+Vector3.UP*.17;var bottom:=p+Vector3.UP*.055
  var pts:Array[Vector3]=[]
  for i in range(4):
   pts.append(p+Vector3(cos(float(i)*TAU/4.)*.062,.11,sin(float(i)*TAU/4.)*.062))
  for i in range(4):
   var j:=(i+1)%4
   tri(accent,top,pts[i],pts[j],Vector3.UP,c)
   tri(accent,bottom,pts[j],pts[i],Vector3.DOWN,c.darkened(.14))
func covered(p:Vector3)->bool:
 if not enabled or not p.is_finite():return false
 var local:=to_local(p)
 return Rect2(10.99,50.15,4.42,3.65).has_point(Vector2(local.x,local.z)) and local.y>=FLOOR-.065 and local.y<=EAVE-1.45
