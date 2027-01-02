extends Node3D
## V69 original walkable travel hall: consult routes and local conditions.
const PLOT:=Rect2(-22.0,2.3,6.0,6.0)
const RAMP:=Rect2(-16.0,4.1,3.6,2.4)
const FLOOR:=.80
## Station is wholly west of the municipal corridor x=-16.5.
## South-facing entrance avoids Oren's source (-16, 3.1), both in world space.
const HALL_CENTER:=Vector3(-20.25,.12,-3.5)
const LOCAL_CENTER:=Vector3(-19,0,5.3)
const BASE:=.15
const ROOF_BOTTOM:=3.42
const STONE:=Color("#bab8a3")
const COPPER:=Color("#ba9062")
const TEAL:=Color("#3d7574")
const DARK:=Color("#374f52")
const SOIL:=Color("#665443")
var enabled:=false
var triangles:=0
var surfaces:=0
var collider_count:=0
var ramp_max_grade:=0.0
var ramp_faces:=PackedVector3Array()
var solid:StaticBody3D
var terrain:Node3D
var stone:SurfaceTool
var frame:SurfaceTool

func setup(ground:Node3D)->bool:
 if enabled or not is_instance_valid(ground) or not ground.matched_context:return false
 terrain=ground
 rotation.y=-PI/2
 position=HALL_CENTER-transform.basis*LOCAL_CENTER
 for i in range(17):
  for j in range(21):
   var y:float=ground_at(lerpf(PLOT.position.x,PLOT.end.x,i/16.),lerpf(PLOT.position.y,PLOT.end.y,j/20.))
   if not is_finite(y) or y>FLOOR-.055 or BASE>y-.025:return false
 var grid:Array[PackedVector3Array]=[]
 for i in range(9):
  var row:=PackedVector3Array()
  for j in range(13):
   var x:=lerpf(RAMP.position.x,RAMP.end.x,i/8.)
   var z:=lerpf(RAMP.position.y,RAMP.end.y,j/12.)
   var toe:float=ground_at(RAMP.end.x,z)+.025
   var h:=lerpf(FLOOR,toe,i/8.)
   if not is_finite(h) or h<ground_at(x,z)+.009:return false
   row.append(Vector3(x,h,z))
  grid.append(row)
 for i in range(8):
  for j in range(12):
   var a:Vector3=grid[i][j];var b:Vector3=grid[i+1][j];var c:Vector3=grid[i+1][j+1];var d:Vector3=grid[i][j+1]
   for f in [PackedVector3Array([a,b,c]),PackedVector3Array([a,c,d])]:
    var n:Vector3=(f[1]-f[0]).cross(f[2]-f[0]).normalized()
    ramp_max_grade=maxf(ramp_max_grade,Vector2(n.x,n.z).length()/absf(n.y))
    if ramp_max_grade>.24:return false
    # Dense check across each triangle, not only the sampled vertices.
    for u in range(5):
     for v in range(5-u):
      var p:Vector3=f[0]+(f[1]-f[0])*u/4.+(f[2]-f[0])*v/4.
      if p.y<ground_at(p.x,p.z)+.005:return false
    if n.y<0:ramp_faces.append_array(f)
    else:ramp_faces.append_array(PackedVector3Array([f[0],f[2],f[1]]))
 name="AuroraTravelHall"
 solid=StaticBody3D.new();solid.name="TravelHallStructure";solid.collision_layer=1;solid.collision_mask=6;add_child(solid)
 var m:=StandardMaterial3D.new()
 m.vertex_color_use_as_albedo=true;m.vertex_color_is_srgb=true
 m.albedo_texture=load("res://assets/scans/concrete_pavement_02-color.jpg")
 m.normal_texture=load("res://assets/scans/concrete_pavement_02-normal.webp");m.normal_enabled=true;m.normal_scale=.42
 m.roughness_texture=load("res://assets/scans/concrete_pavement_02-arm.jpg");m.roughness_texture_channel=BaseMaterial3D.TEXTURE_CHANNEL_GREEN
 m.roughness=.84;m.texture_filter=BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
 stone=batch(m)
 var colored:=StandardMaterial3D.new();colored.vertex_color_use_as_albedo=true;colored.roughness=.78
 frame=batch(colored)
 _build(grid)
 _commit(stone,"MineralFoundation",false)
 _commit(frame,"BronzeAndAzureHall",true)
 var sign:=_label("TravelTitle","ESTACIÓN DE VIAJEROS",Vector3(-15.91,3.56,5.3),Color("#f7e4b5"),.0046)
 sign.rotation.y=PI/2
 enabled=true
 return true

func ground_at(x:float,z:float)->float:
  # Mesh and collision are authored in hall-local coordinates; sample the unchanged world terrain.
 var p:=transform*Vector3(x,0,z)
 return terrain.ground_height(p.x,p.z)-position.y

func batch(m:Material)->SurfaceTool:
 var s:=SurfaceTool.new();s.begin(Mesh.PRIMITIVE_TRIANGLES);s.set_material(m);return s
func tri(s:SurfaceTool,a:Vector3,b:Vector3,c:Vector3,hint:Vector3,shade:Color)->void:
 var n:Vector3=(b-a).cross(c-a).normalized()
 if n.length_squared()<.5:return
 var points:Array[Vector3]=[a,c,b]
 if n.dot(hint)<0:
  n=-n;points=[a,b,c]
 for v in points:
  s.set_normal(n);s.set_color(shade)
  s.set_uv(Vector2(v.x,v.z)/1.5 if absf(n.y)>.5 else (Vector2(v.y,v.z) if absf(n.x)>.5 else Vector2(v.x,v.y))/1.5)
  s.add_vertex(v)
 triangles+=1
func quad(s:SurfaceTool,a:Vector3,b:Vector3,c:Vector3,d:Vector3,hint:Vector3,shade:Color)->void:
 tri(s,a,b,c,hint,shade);tri(s,a,c,d,hint,shade)
func box(s:SurfaceTool,c:Vector3,size:Vector3,shade:Color,collide:=false)->void:
 var h:=size*.5
 var a:=c+Vector3(-h.x,-h.y,-h.z);var b:=c+Vector3(h.x,-h.y,-h.z)
 var cc:=c+Vector3(h.x,h.y,-h.z);var d:=c+Vector3(-h.x,h.y,-h.z)
 var e:=c+Vector3(-h.x,-h.y,h.z);var f:=c+Vector3(h.x,-h.y,h.z)
 var g:=c+Vector3(h.x,h.y,h.z);var j:=c+Vector3(-h.x,h.y,h.z)
 quad(s,a,b,cc,d,Vector3.FORWARD,shade);quad(s,e,f,g,j,Vector3.BACK,shade)
 quad(s,a,e,j,d,Vector3.LEFT,shade);quad(s,b,f,g,cc,Vector3.RIGHT,shade)
 quad(s,d,cc,g,j,Vector3.UP,shade.lightened(.055));quad(s,a,b,f,e,Vector3.DOWN,shade.darkened(.13))
 if collide:
  var sh:=BoxShape3D.new();sh.size=size;var col:=CollisionShape3D.new();col.shape=sh;col.position=c;solid.add_child(col);collider_count+=1
func _commit(st:SurfaceTool,title:String,shadow:bool)->MeshInstance3D:
 # Tangents are required only for the credited stone normal map.
 if st==stone:st.generate_tangents()
 var v:=MeshInstance3D.new();v.name=title;v.mesh=st.commit()
 v.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_ON if shadow else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
 add_child(v);surfaces+=1;return v
func _label(title:String,value:String,p:Vector3,tint:Color,size:float)->Label3D:
 var label:=Label3D.new();label.name=title;label.text=value;label.position=p
 label.modulate=tint;label.font_size=32;label.pixel_size=size;label.alpha_cut=Label3D.ALPHA_CUT_DISCARD;label.outline_size=3;add_child(label)
 return label

func _build(grid:Array[PackedVector3Array])->void:
 box(stone,Vector3(-19,(FLOOR+BASE)*.5,5.3),Vector3(6,FLOOR-BASE,6),STONE,true)
 # Exact shared surface for ramp render and collision, including a grounded
 # tapered skirt at the open sides. No change to previous district triangles.
 for i in range(0,ramp_faces.size(),3):
  tri(stone,ramp_faces[i],ramp_faces[i+1],ramp_faces[i+2],Vector3.UP,STONE)
 var physical_ramp:=ramp_faces.duplicate()
 for j in [0,12]:
  for i in range(8):
   var a:Vector3=grid[i][j];var b:Vector3=grid[i+1][j]
   var c:=Vector3(b.x,BASE,b.z);var d:=Vector3(a.x,BASE,a.z)
   var hint:=Vector3.FORWARD if j==0 else Vector3.BACK
   quad(stone,a,b,c,d,hint,STONE.darkened(.08))
   for f in [PackedVector3Array([a,b,c]),PackedVector3Array([a,c,d])]:
    if (f[1]-f[0]).cross(f[2]-f[0]).dot(hint)<0:physical_ramp.append_array(f)
    else:physical_ramp.append_array(PackedVector3Array([f[0],f[2],f[1]]))
 var ramp_collision:=ConcavePolygonShape3D.new();ramp_collision.set_faces(physical_ramp)
 var ramp_shape:=CollisionShape3D.new();ramp_shape.shape=ramp_collision;solid.add_child(ramp_shape);collider_count+=1
 # Roof and three solid walls, with a broad east doorway.
 box(frame,Vector3(-19,ROOF_BOTTOM+.12,5.3),Vector3(6,.24,6),DARK,true)
 box(stone,Vector3(-21.9,2.11,5.3),Vector3(.20,2.62,6),STONE,true)
 for z in [2.40,8.20]:
  box(stone,Vector3(-19,2.11,z),Vector3(5.6,2.62,.20),STONE,true)
 for z in [3.20,7.40]:
  box(stone,Vector3(-16.10,2.11,z),Vector3(.20,2.62,1.8),STONE,true)
  box(frame,Vector3(-15.98,2.11,z),Vector3(.04,2.50,1.60),TEAL)
 box(frame,Vector3(-16.10,3.16,5.3),Vector3(.20,.52,2.4),DARK,true)
 # Finite bronze trim, faceted roof ridge and two separate counters.
 for z in [2.48,8.12]:
  box(frame,Vector3(-19,3.48,z),Vector3(6,.24,.17),COPPER)
 for x in [-21.7,-19.9,-18.1,-16.3]:
  box(frame,Vector3(x,3.73,5.3),Vector3(.16,.10,5.8),COPPER)
 box(frame,Vector3(-19,3.72,5.3),Vector3(5.8,.15,.40),TEAL)
 for z in [3.02,7.58]:
  box(stone,Vector3(-20.5,1.22,z),Vector3(2.1,.84,.48),STONE,true)
  box(frame,Vector3(-20.5,1.66,z),Vector3(2.20,.08,.58),COPPER,true)
  for x in [-21.08,-19.92]:
   box(frame,Vector3(x,1.79,z),Vector3(.34,.18,.22),DARK,true)
 # Directional wall mural, simple opaque artwork above floor.
 for i in range(5):
  box(frame,Vector3(-21.77,2.62,4.1+i*.6),Vector3(.035,.45+i*.07,.35),TEAL.lightened(i*.05))
 var guide:=_label("Wayfinding","RUTAS · ORIENTACIÓN",Vector3(-21.72,2.40,4.1),Color("#f4deb7"),.0030);guide.rotation.y=PI/2
 var support:=_label("Support","REFUGIO · INFORMACIÓN",Vector3(-21.72,2.40,6.7),Color("#f4deb7"),.0030);support.rotation.y=PI/2

func covered(p:Vector3)->bool:
 if not enabled or not p.is_finite():return false
 p=to_local(p)
 return Rect2(-21.92,2.38,5.84,5.84).has_point(Vector2(p.x,p.z)) and p.y>=FLOOR-.065 and p.y<=ROOF_BOTTOM-1.45
