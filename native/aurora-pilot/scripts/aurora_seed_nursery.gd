extends Node3D
## V65 local civic seed nursery: original mineral and copper pavilion with a
## real roof, walkable foundation and optional one-time watering. Session
## only; no rewards, saved counters, imported assets or external systems.
const PLOT:=Rect2(-22.0,-14.0,4.0,5.0)
const RAMP:=Rect2(-18.0,-12.8,2.7,2.0)
const FLOOR:=.70
const BASE:=.10
const ROOF_BOTTOM:=3.12
const VALVE:=Vector3(-21.30,1.48,-11.8)
const ACTION_DISTANCE:=1.25
const STONE:=Color("#bab8a3")
const COPPER:=Color("#ba9062")
const TEAL:=Color("#3d7574")
const DARK:=Color("#374f52")
const SOIL:=Color("#665443")
var enabled:=false
var watered:=false
var cycles:=0
var triangles:=0
var surfaces:=0
var collider_count:=0
var ramp_max_grade:=0.0
var ramp_faces:=PackedVector3Array()
var dry_art:MeshInstance3D
var wet_art:MeshInstance3D
var solid:StaticBody3D
var state_label:Label3D
var terrain:Node3D
var stone:SurfaceTool
var frame:SurfaceTool
var dry:SurfaceTool
var wet:SurfaceTool

func setup(ground:Node3D)->bool:
 if enabled or not is_instance_valid(ground) or not ground.matched_context:return false
 terrain=ground
 for i in range(17):
  for j in range(21):
   var y:float=terrain.ground_height(lerpf(PLOT.position.x,PLOT.end.x,i/16.),lerpf(PLOT.position.y,PLOT.end.y,j/20.))
   if not is_finite(y) or y>FLOOR-.055 or BASE>y-.025:return false
 var grid:Array[PackedVector3Array]=[]
 for i in range(9):
  var row:=PackedVector3Array()
  for j in range(13):
   var x:=lerpf(RAMP.position.x,RAMP.end.x,i/8.)
   var z:=lerpf(RAMP.position.y,RAMP.end.y,j/12.)
   var toe:float=terrain.ground_height(RAMP.end.x,z)+.025
   var h:=lerpf(FLOOR,toe,i/8.)
   if not is_finite(h) or h<terrain.ground_height(x,z)+.009:return false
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
      if p.y<terrain.ground_height(p.x,p.z)+.005:return false
    if n.y<0:ramp_faces.append_array(f)
    else:ramp_faces.append_array(PackedVector3Array([f[0],f[2],f[1]]))
 name="AuroraSeedNursery"
 solid=StaticBody3D.new();solid.name="NurseryStructure";solid.collision_layer=1;solid.collision_mask=6;add_child(solid)
 var m:=StandardMaterial3D.new()
 m.vertex_color_use_as_albedo=true;m.vertex_color_is_srgb=true
 m.albedo_texture=load("res://assets/scans/concrete_pavement_02-color.jpg")
 m.normal_texture=load("res://assets/scans/concrete_pavement_02-normal.webp");m.normal_enabled=true;m.normal_scale=.42
 m.roughness_texture=load("res://assets/scans/concrete_pavement_02-arm.jpg");m.roughness_texture_channel=BaseMaterial3D.TEXTURE_CHANNEL_GREEN
 m.roughness=.84;m.texture_filter=BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
 stone=batch(m)
 var colored:=StandardMaterial3D.new();colored.vertex_color_use_as_albedo=true;colored.roughness=.78
 frame=batch(colored)
 var foliage:=StandardMaterial3D.new();foliage.vertex_color_use_as_albedo=true;foliage.roughness=.9;foliage.cull_mode=BaseMaterial3D.CULL_DISABLED
 dry=batch(foliage);wet=batch(foliage)
 _build(grid)
 _commit(stone,"MineralFoundation",false)
 _commit(frame,"CopperCanopyAndBeds",true)
 dry_art=_commit(dry,"DrySeedBeds",false)
 wet_art=_commit(wet,"WateredSeedBeds",false)
 wet_art.visible=false
 var sign:=_label("NurseryTitle","VIVERO DEL ALBA",Vector3(-17.92,3.34,-11.5),Color("#f7e4b5"),.0054)
 sign.rotation.y=PI/2
 state_label=_label("IrrigationStatus","SEMILLAS · RIEGO PENDIENTE",Vector3(-21.05,1.92,-11.8),Color("#f7db9c"),.0032)
 state_label.rotation.y=PI/2
 enabled=true
 return true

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
 box(stone,Vector3(-20,(FLOOR+BASE)*.5,-11.5),Vector3(4,FLOOR-BASE,5),STONE,true)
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
 # A low west wall and four full-height corner pillars support the actual
 # solid roof. The east face and broad central aisle are always traversable.
 box(stone,Vector3(-21.90,1.16,-11.5),Vector3(.20,.92,4.65),STONE,true)
 for x in [-21.80,-18.20]:
  for z in [-13.79,-9.21]:
   box(frame,Vector3(x,(FLOOR+ROOF_BOTTOM)*.5,z),Vector3(.24,ROOF_BOTTOM-FLOOR,.24),DARK,true)
   box(frame,Vector3(x,2.98,z),Vector3(.29,.15,.29),COPPER)
 # Faceted exterior trim is attached above the real beam, never in the aisle.
 box(frame,Vector3(-20,ROOF_BOTTOM+.10,-11.5),Vector3(4.02,.20,5.02),TEAL,true)
 box(frame,Vector3(-17.98,3.31,-11.5),Vector3(.10,.25,5.03),COPPER,true)
 box(frame,Vector3(-22.02,3.31,-11.5),Vector3(.10,.25,5.03),COPPER,true)
 for z in [-13.55,-12.5,-11.5,-10.5,-9.45]:
  box(frame,Vector3(-20,3.38,z),Vector3(3.75,.115,.12),COPPER)
 # Twin solid mineral beds with narrow copper rims. Plants and channel
 # water remain wholly above the physical bed; no phantom large solid prop.
 for z in [-13.08,-9.92]:
  var center:=Vector3(-20.2,1.02,z)
  box(stone,center,Vector3(2.72,.64,1.12),STONE,true)
  box(frame,Vector3(center.x,1.355,z),Vector3(2.50,.03,.90),SOIL,true)
  for side in [-1.,1.]:
   box(frame,Vector3(center.x,1.38,z+side*.50),Vector3(2.71,.08,.10),COPPER,true)
  for xend in [center.x-1.31,center.x+1.31]:
   box(frame,Vector3(xend,1.38,z),Vector3(.10,.08,.91),COPPER,true)
  _bed_state(center.x,z)
 # Irrigation valve is a small, tangible control pedestal set at aisle end.
 box(frame,Vector3(VALVE.x,1.08,VALVE.z),Vector3(.37,.76,.50),DARK,true)
 box(frame,Vector3(VALVE.x,1.49,VALVE.z),Vector3(.44,.08,.56),COPPER,true)
 box(frame,Vector3(VALVE.x,1.58,VALVE.z),Vector3(.24,.13,.27),TEAL,true)

func _bed_state(x:float,z:float)->void:
 # Inset stripe, same coordinates, dark dry earth or blue flowing-water
 # color. Batched visual response (no recurring particle or animation cost).
 box(dry,Vector3(x,1.382,z),Vector3(2.27,.019,.15),Color("#403c30"))
 box(wet,Vector3(x,1.382,z),Vector3(2.27,.019,.15),Color("#48bfc2"))
 for i in range(5):
  var xx:float=x-1.0+i*.50
  for side in [-1.,1.]:
   var p:=Vector3(xx,1.38,z+side*.29)
   _seedling(dry,p,.16,Color("#8b935a"),i)
   _seedling(wet,p,.40,Color("#6cb86f"),i)
 # Small pale highlights make the wet surface legible without transparency.
 for i in range(5):
  box(wet,Vector3(x-.95+i*.47,1.394,z),Vector3(.22,.003,.035),Color("#a6ede0"))
func _seedling(st:SurfaceTool,root_p:Vector3,height:float,shade:Color,index:int)->void:
 for i in range(4):
  var angle:=TAU*i/4.+index*.31
  var dir:=Vector3(cos(angle),0,sin(angle));var across:=Vector3(-dir.z,0,dir.x)
  var center:=root_p+Vector3.UP*(height*.52)+dir*height*.36
  var tip:=root_p+Vector3.UP*height+dir*height*.56
  var left:=center+across*height*.18;var right:=center-across*height*.18
  var ridge:=center+Vector3.UP*height*.10
  tri(st,root_p,left,ridge,Vector3.UP,shade.darkened(.13));tri(st,left,tip,ridge,Vector3.UP,shade)
  tri(st,tip,right,ridge,Vector3.UP,shade.lightened(.12));tri(st,right,root_p,ridge,Vector3.UP,shade)

func covered(p:Vector3)->bool:
 return enabled and p.is_finite() and Rect2(-21.92,-13.9,3.84,4.8).has_point(Vector2(p.x,p.z)) and p.y>=FLOOR-.065 and p.y<=ROOF_BOTTOM-1.45
func interaction_ready(actor:CharacterBody3D)->bool:
 if not enabled or watered or not is_instance_valid(actor) or not actor.is_on_floor() or not covered(actor.global_position):return false
 var p:=actor.global_position
 if absf(p.y-FLOOR)>.075 or Vector2(p.x,p.z).distance_to(Vector2(VALVE.x,VALVE.z))>ACTION_DISTANCE:return false
 var q:=PhysicsRayQueryParameters3D.create(p+Vector3.UP*1.0,VALVE+Vector3(.245,.16,0),1)
 q.exclude=[actor.get_rid()]
 return actor.get_world_3d().direct_space_state.intersect_ray(q).is_empty()
func irrigate(actor:CharacterBody3D)->bool:
 if not interaction_ready(actor):return false
 watered=true;cycles+=1
 dry_art.visible=false;wet_art.visible=true
 state_label.text="SEMILLAS · RIEGO COMPLETO";state_label.modulate=Color("#a6ede0")
 return true
