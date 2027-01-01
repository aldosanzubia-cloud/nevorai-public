extends Node3D
## Shared physical sliding doorway: original four-leaf municipal portal and
## a two-leaf medical entrance. Geometry and safety share one controller.
## Static bodies deliberately never impart platform velocity. A conservative
## actor-only query guards every swept panel before moving any of them.
const EAST:float=-2.65
const ENTRY_N:float=10.85
const ENTRY_S:float=13.75
const WIDTH:float=.725
const DEPTH:float=.040
const BOTTOM:float=.09
const TOP:float=2.73
const Y:float=(BOTTOM+TOP)*.5
const OPEN_TIME:float=.68
const PLAYER_TRIGGER_DISTANCE:float=3.1
const CLOSE_TIME:float=1.0
const CLOSE_DELAY:float=1.4
const ACTOR_MASK:int=6
const SWEEP_MARGIN:float=.075
const PANEL_SIZE:=Vector3(DEPTH,TOP-BOTTOM,WIDTH+.006)
const CLOSED_Z:Array[float]=[11.2125,11.9375,12.6625,13.3875]
const OPEN_Z:Array[float]=[10.48,10.48,14.12,14.12]
const TRACK_X:Array[float]=[-2.625,-2.570,-2.570,-2.625]
var leaves:Array[StaticBody3D]=[]
var player:CharacterBody3D
var opening:=0.0
var clear_time:=0.0
var closing_blocked:=0
var initiated_open:=0
var query_box:=BoxShape3D.new()
var query:=PhysicsShapeQueryParameters3D.new()
# Default profile retains the V38 municipal geometry and detection byte-for-byte
# in parameter values; clinic selects a different authored profile before setup.
var entry_n:float=ENTRY_N
var entry_s:float=ENTRY_S
var width:float=WIDTH
var depth:float=DEPTH
var bottom:float=BOTTOM
var top:float=TOP
var panel_y:float=Y
var panel_size:Vector3=PANEL_SIZE
var closed_z:Array[float]=CLOSED_Z
var open_z:Array[float]=OPEN_Z
var track_x:Array[float]=TRACK_X
var trigger_x:float=-2.595
var sensor_x:float=-2.598
var sensor_z:float=12.30
var sensor_span:float=4.52
var approach_span:float=3.84
var rail_center:=Vector3(-2.582,2.79,12.30)
var rail_size:=Vector3(.18,.105,4.40)
var sensor_cover_center:=Vector3(-2.471,2.79,12.30)
var metal_color:=Color("#495e60")
var glass_color:=Color(.50,.73,.76,.34)

func _clinic_profile()->void:
 # West-facing doorway at x5.85 with 1.45m solid side piers. Both
 # leaves park beside the opening; their track never reaches the avenue.
 entry_n=32.08
 entry_s=34.52
 width=1.22
 bottom=.188
 top=2.715
 panel_y=(bottom+top)*.5
 panel_size=Vector3(depth,top-bottom,width+.006)
 closed_z=[32.69,33.91]
 open_z=[31.46,35.14]
 track_x=[5.685,5.685]
 trigger_x=5.685
 sensor_x=5.685
 sensor_z=33.30
 sensor_span=5.00
 approach_span=3.38
 rail_center=Vector3(5.69,2.775,33.30)
 rail_size=Vector3(.10,.105,4.92)
 sensor_cover_center=Vector3(5.62,2.775,33.30)
 metal_color=Color("#397c74")
 glass_color=Color(.72,.88,.87,.39)


func setup(actor:CharacterBody3D,clinic:bool=false)->void:
 if clinic:_clinic_profile()
 name="ClinicAutomaticDoor" if clinic else "MunicipalAutomaticDoor"
 player=actor
 var metal:=StandardMaterial3D.new()
 metal.albedo_color=metal_color
 metal.metallic=.35
 metal.roughness=.48
 var glass:=StandardMaterial3D.new()
 glass.albedo_color=glass_color
 glass.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA
 glass.roughness=.22
 glass.cull_mode=BaseMaterial3D.CULL_DISABLED
 var panel:=_panel_mesh(metal,glass)
 var shape:=BoxShape3D.new()
 shape.size=panel_size
 for i:int in range(closed_z.size()):
  var leaf:=StaticBody3D.new()
  leaf.name="DoorLeaf%d"%i
  leaf.collision_layer=1
  leaf.collision_mask=ACTOR_MASK
  leaf.position=Vector3(track_x[i],panel_y,closed_z[i])
  add_child(leaf)
  var collision:=CollisionShape3D.new()
  collision.shape=shape
  leaf.add_child(collision)
  var art:=MeshInstance3D.new()
  art.name="PanelArt"
  art.mesh=panel
  art.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
  leaf.add_child(art)
  leaves.append(leaf)
 var rail:=SurfaceTool.new()
 rail.begin(Mesh.PRIMITIVE_TRIANGLES)
 rail.set_material(metal)
 _append_box(rail,rail_center,rail_size)
 # Small sensor cover above the meeting line, not a floor obstruction.
 _append_box(rail,sensor_cover_center,Vector3(.035,.055,.18))
 var rail_art:=MeshInstance3D.new()
 rail_art.name="RailArt"
 rail_art.mesh=rail.commit()
 rail_art.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
 add_child(rail_art)
 # Existing game spawns away from the hall. A caller placing a character
 # centrally in the threshold before setup gets an already-open door,
 # rather than spawning intersecting a leaf. Never open into a pocket.
 if is_instance_valid(player):
  var p:=to_local(player.global_position)
  if absf(p.x-sensor_x)<.42 and p.z>entry_n+.36 and p.z<entry_s-.36 and p.y>-1.2 and p.y<top:
   _apply_opening(1.0)

func _panel_mesh(metal:Material,glass:Material)->ArrayMesh:
 var frame:=SurfaceTool.new()
 frame.begin(Mesh.PRIMITIVE_TRIANGLES)
 frame.set_material(metal)
 var height:=top-bottom
 for side:float in [-1.0,1.0]:
  _append_box(frame,Vector3(0,0,side*(width*.5-.025)),Vector3(depth,height,.05))
  _append_box(frame,Vector3(0,side*(height*.5-.028),0),Vector3(depth,.056,width-.10))
 # Slender horizontal midrail gives the clear panes a visible edge.
 _append_box(frame,Vector3(0,-.25,0),Vector3(depth,.032,width-.10))
 var mesh:=frame.commit()
 var pane:=SurfaceTool.new()
 pane.begin(Mesh.PRIMITIVE_TRIANGLES)
 pane.set_material(glass)
 # A single double-sided pane avoids duplicate alpha blending.
 var w:=width*.5-.05
 var h:=height*.5-.056
 for v:Vector3 in [Vector3(0,-h,-w),Vector3(0,h,w),Vector3(0,h,-w),Vector3(0,-h,-w),Vector3(0,-h,w),Vector3(0,h,w)]:
  pane.set_normal(Vector3.RIGHT)
  pane.add_vertex(v)
 pane.commit(mesh)
 return mesh

func _append_box(st:SurfaceTool,c:Vector3,s:Vector3)->void:
 var h:=s*.5
 for axis:Vector3 in [Vector3.RIGHT,Vector3.LEFT,Vector3.UP,Vector3.DOWN,Vector3.BACK,Vector3.FORWARD]:
  var u:=Vector3.UP if absf(axis.y)<.5 else Vector3.RIGHT
  var v:=axis.cross(u)
  var p:=c+axis*h
  u*=h
  v*=h
  for pt:Vector3 in [p-u-v,p+u+v,p+u-v,p-u-v,p-u+v,p+u+v]:
   st.set_normal(axis)
   st.add_vertex(pt)

func _z_at(i:int,f:float)->float:
 # Smooth acceleration and braking, no instantaneous position jump.
 return lerpf(closed_z[i],open_z[i],smoothstep(0.0,1.0,f))

func _apply_opening(f:float)->void:
 opening=clampf(f,0,1)
 for i:int in range(leaves.size()):
  leaves[i].position.z=_z_at(i,opening)

func _actors_in(center:Vector3,size_:Vector3,limit:int=8)->Array[Dictionary]:
 query_box.size=size_
 query.shape=query_box
 query.transform=Transform3D(Basis.IDENTITY,to_global(center))
 query.collision_mask=ACTOR_MASK
 return get_world_3d().direct_space_state.intersect_shape(query,limit)

func _near_player()->bool:
 if not is_instance_valid(player):return false
 var p:=to_local(player.global_position)
 return absf(p.x-trigger_x)<PLAYER_TRIGGER_DISTANCE and p.z>entry_n-.48 and p.z<entry_s+.48 and p.y>-1.2 and p.y<top

func _threshold_occupied()->bool:
 # Covers both tracks and full pocket travel with clearance. Elena's normal
 # patrol is further inside (x=-3.10), beyond this physical occupancy zone.
 return not _actors_in(Vector3(sensor_x,panel_y,sensor_z),Vector3(.30,top-bottom+.12,sensor_span),1).is_empty()

func _npc_approaching()->bool:
 # Normal officer patrol is parallel to the portal; only actors with actual
 # velocity toward the threshold request an early opening from outside it.
 for hit:Dictionary in _actors_in(Vector3(sensor_x,panel_y,sensor_z),Vector3(3.0,top-bottom+.12,approach_span)):
  var body:=hit.collider as CharacterBody3D
  if body==null or body==player:continue
  var p:=to_local(body.global_position)
  var vx:=body.velocity.x
  if (p.x-sensor_x)*vx<-.02 and absf(vx)>.08:return true
 return false

func _clear_sweep(next:float)->bool:
 for i:int in range(leaves.size()):
  var a:=_z_at(i,opening)
  var b:=_z_at(i,next)
  if is_equal_approx(a,b):continue
  var c:=Vector3(track_x[i],panel_y,(a+b)*.5)
  var size_:=panel_size+Vector3(2*SWEEP_MARGIN,.10,absf(a-b)+2*SWEEP_MARGIN)
  if not _actors_in(c,size_,1).is_empty():return false
 return true

func _physics_process(dt:float)->void:
 if leaves.size()!=closed_z.size():return
 var occupied:=_threshold_occupied()
 var wanted:=_near_player() or occupied or _npc_approaching()
 if wanted:
  clear_time=0.0
  if opening<=0.0:initiated_open+=1
 else:
  clear_time=minf(clear_time+dt,CLOSE_DELAY)
 var target:=1.0 if wanted or clear_time<CLOSE_DELAY and opening>0.0 else 0.0
 var next:=move_toward(opening,target,dt/(OPEN_TIME if target>opening else CLOSE_TIME))
 if next==opening:return
 if _clear_sweep(next):_apply_opening(next)
 else:
  # A blocked closing stroke reverses on the next frame. If a body is even
  # obstructing opening into a pocket, freeze rather than move through it.
  if next<opening:
   clear_time=0.0
   closing_blocked+=1
