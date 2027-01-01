extends SceneTree
## Independent V47 actual road ripple lifecycle and touch shelter test.
var m
var hz:=60
var travelled:=0.0
var count:=0
var samples:=0
var covered_samples:=0
var ripple:MultiMeshInstance3D
var w:Node
var peak:=0
var rendered_frames:=0
var growth:=0
var fading:=0
var anchors:Array=[]
var previous:Dictionary={}
var expected_cap:=18
var faces:Array
const SITES:=[[-1.2,14.1,.83,.60,178],[2.7,18.2,.92,.72,183],[-1.2,22.0,.83,.78,188],[2.7,26.3,.80,.65,193],[-1.2,30.0,.75,.67,198],[2.6,34.0,.85,.70,203]]
func _initialize():
 var args:=OS.get_cmdline_user_args()
 if not args.is_empty():hz=clampi(int(args[0]),30,60)
 Engine.physics_ticks_per_second=hz
 call_deferred("run")
func check(ok:bool,msg:String):
 count+=1
 if not ok:push_error(msg);quit(1);assert(ok,msg)
func step():
 var p:Vector3=m.avatar.position
 await physics_frame
 var q:Vector3=m.avatar.position
 var distance:=Vector2(q.x-p.x,q.z-p.z).length()
 check(distance<.25 and q.y>-1.2 and m.recovery_count==0,"continuous physics; no recovery or teleport")
 travelled+=distance;samples+=1
 if is_instance_valid(w):
  w._process(1.0/hz)
  audit_active()
 if m.covered_civic_space(q):covered_samples+=1
func frames(n:int):
 for i in range(n):await step()
func touch(p:Vector2,pressed:bool):
 var e:=InputEventScreenTouch.new();e.index=16;e.position=p;e.pressed=pressed;m.get_viewport().push_input(e,true)
func drag(p:Vector2,d:Vector2):
 var e:=InputEventScreenDrag.new();e.index=16;e.position=p;e.relative=d;m.get_viewport().push_input(e,true)
func walk(target:Vector2):
 var h:Control=m.touch_hud
 var p:Vector2=h.safe_rect.position+h.safe_rect.size*Vector2(.20,.82)
 var previous:=Vector2.ZERO
 touch(p,true)
 var found:=false
 for i in range(hz*30):
  var current:=Vector2(m.avatar.position.x,m.avatar.position.z)
  var delta:=target-current
  if delta.length()<.11:
   found=true;break
  var local:=Vector3(delta.x,0,delta.y).rotated(Vector3.UP,-m.camera_rig.smoothed_yaw)
  var magnitude:=clampf(delta.length()*1.75,.40,1.0)
  var d:Vector2=Vector2(local.x,local.z).normalized()*70.0*h.scale_ui*magnitude
  drag(p+d,d-previous);previous=d
  check(m.move_id==16 and m.touch_move.length()>.12,"screen joystick captured")
  await step()
 touch(p+previous,false);await frames(ceili(hz*.35))
 check(found and m.avatar.is_on_floor() and m.move_id<0 and Vector2(m.avatar.position.x,m.avatar.position.z).distance_to(target)<.30,"milestone "+str(target)+" actual "+str(m.avatar.position))

func audit_active():
 if not is_instance_valid(ripple):return
 var mm:MultiMesh=ripple.multimesh
 var visible:int=mm.visible_instance_count if ripple.visible else 0
 check(visible>=0 and visible<=expected_cap,"visible instance cap")
 if w.rain_strength<=.18 or w.wetness<=.25 or w._inside_market:
  check(visible==0,"no active rings dry/sheltered")
 if visible==0:previous.clear();return
 rendered_frames+=1;peak=maxi(peak,visible)
 check(ripple.active_rows.size()==visible and ripple.active_count==visible,"actual visibility matches authoritative update rows")
 var current:Dictionary={}
 var vertices:PackedVector3Array=mm.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
 for i in range(visible):
  # Dummy renderer getters return identity. Decode the actual packed
  # Float32 upload payload which is assigned to MultiMesh.buffer.
  var row:Dictionary=ripple.active_rows[i]
  check(is_same(row,ripple._row_pool[i]),"diagnostic row also preallocated/reused")
  var buf:PackedFloat32Array=ripple.instance_buffer
  check(buf.size()==18*16,"exact bounded 288-float upload buffer")
  var ofs:=i*16
  var local_t:=Transform3D(Basis(Vector3(buf[ofs],buf[ofs+4],buf[ofs+8]),Vector3(buf[ofs+1],buf[ofs+5],buf[ofs+9]),Vector3(buf[ofs+2],buf[ofs+6],buf[ofs+10])),Vector3(buf[ofs+3],buf[ofs+7],buf[ofs+11]))
  var t:=ripple.global_transform*local_t
  var col:=Color(buf[ofs+12],buf[ofs+13],buf[ofs+14],buf[ofs+15])
  var r:float=row.radius
  check(local_t.origin.is_equal_approx(row.center) and absf(local_t.basis.x.length()-r)<1e-6 and absf(col.a-row.opacity)<1e-6,"upload payload matches independent lifecycle metadata")
  check(absf(col.r-.77)<1e-6 and absf(col.g-.87)<1e-6 and absf(col.b-.92)<1e-6,"actual upload RGB")
  check(r>=.044 and r<=.236 and row.age>=0 and row.age<=1 and row.opacity<=.721,"bounded radius, age, alpha")
  check(not w.inside_shelter_at(row.center),"no hit inside civic cover")
  check(Vector2(m.avatar.position.x-row.center.x,m.avatar.position.z-row.center.z).length()<12,"ring is near observer")
  check(t.origin.is_finite() and t.basis.is_finite() and is_finite(col.a) and col.a>=0 and col.a<=1,"finite ripple transform/color")
  var selected=-1
  for j in range(SITES.size()):
   var s:Array=SITES[j]
   if pow((t.origin.x-s[0])/s[2],2)+pow((t.origin.z-s[1])/s[3],2)<=1.0001:selected=j;break
  check(selected>=0,"actual center exists within one of six authored puddles: "+str(t.origin))
  if selected<0:continue
  var site:Array=SITES[selected];var face:Array=faces[site[4]].p
  var a:=Vector3(face[0][0],face[0][1],face[0][2]);var b:=Vector3(face[3][0],face[3][1],face[3][2])
  var slope:float=(b.y-a.y)/(b.z-a.z)
  var min_delta:=INF;var max_delta:=-INF
  for v in vertices:
   var p:Vector3=t*v
   var y:=a.y+slope*(p.z-a.z)
   min_delta=minf(min_delta,p.y-y);max_delta=maxf(max_delta,p.y-y)
   check(pow((p.x-site[0])/site[2],2)+pow((p.z-site[1])/site[3],2)<1.05,"actual ripple vertex remains in authored puddle ellipse")
   check(p.y-y>.003 and p.y-y<.045,"ripple hugs actual rendered road above existing puddle surface")
  check(max_delta-min_delta<.005,"ripple parallel to authored road")
  var key:=str(roundi(t.origin.x*10000))+":"+str(roundi(t.origin.z*10000))
  var size:=t.basis.x.length()
  if previous.has(key):
   if size>previous[key].x+.0001:growth+=1
   if col.a<previous[key].y-.0001:fading+=1
  current[key]=Vector2(size,col.a)
 previous=current
func set_phase(t:float):
 w.elapsed=t;w.apply_phase(t)
func run():
 var path:="user://v47_qa_"+str(Time.get_ticks_usec())+".save"
 m=load("res://main.tscn").instantiate();m.local_save_test_path=path;root.add_child(m)
 await frames(hz)
 w=m.weather;w.set_process(false)
 faces=JSON.parse_string(FileAccess.get_file_as_string("res://assets/context.json"))
 var mm_nodes:=w.find_children("*","MultiMeshInstance3D",true,false)
 check(mm_nodes.size()==1,"one actual new instanced rendering pool")
 ripple=mm_nodes[0]
 check(ripple.get_child_count()==0 and ripple.cast_shadow==GeometryInstance3D.SHADOW_CASTING_SETTING_OFF,"visual only no shadows or children")
 check(w.find_children("*","CollisionShape3D",true,false).is_empty(),"weather has no colliders")
 check(w.find_children("*","Light3D",true,false).size()==1,"no new light budget")
 var mm:MultiMesh=ripple.multimesh
 check(mm.instance_count<=18 and mm.instance_count>0 and mm.use_colors,"bounded preallocated color-capable pool")
 check(mm.mesh.get_surface_count()==1,"one mesh surface")
 var arr:Array=mm.mesh.surface_get_arrays(0)
 var num:int=arr[Mesh.ARRAY_INDEX].size() if arr[Mesh.ARRAY_INDEX]!=null else arr[Mesh.ARRAY_VERTEX].size()
 check(num/3<=48 and num%3==0,"ring triangle budget")
 var mat:StandardMaterial3D=mm.mesh.surface_get_material(0)
 check(mat.transparency==BaseMaterial3D.TRANSPARENCY_ALPHA and mat.vertex_color_use_as_albedo and mat.shading_mode==BaseMaterial3D.SHADING_MODE_UNSHADED and mat.cull_mode==BaseMaterial3D.CULL_DISABLED,"actual shared alpha-feather material")
 var colors:PackedColorArray=arr[Mesh.ARRAY_COLOR]
 var zero:=0;var one:=0
 for c in colors:
  if c.a==0:zero+=1
  elif c.a==1:one+=1
 check(zero>0 and one>0 and zero+one==colors.size(),"actual inner/outer edge fade vertices")
 print("POOL ",mm.instance_count," max capacity; ring triangles ",num/3," surface1; ",zero," transparent and ",one," opaque edge vertices")
 var old_save:Dictionary=m.pilot_state.state.duplicate(true)
 # Weather must have no lasting save mutations; Sair's ordinary economic
 # state may evolve naturally, so preserve all unrelated keys.
 for mode in [2,1,0]:
  m.quality.set_mode(mode,false)
  expected_cap=[6,12,18][mode]
  peak=0;growth=0;fading=0;rendered_frames=0
  set_phase(0);await frames(hz/2)
  check(not ripple.visible or mm.visible_instance_count==0,"clear weather no ring")
  set_phase(37);await frames(hz*4)
  check(peak>0 and rendered_frames>hz and growth>0 and fading>0,"rings truly visible, expand and fade")
  print("MODE ",mode," peak ",peak," visible-frames ",rendered_frames," grows ",growth," fades ",fading)
  set_phase(63);await frames(hz)
  check((not ripple.visible or mm.visible_instance_count==0) and w._puddles.visible,"drying puddles persist without ripple")
  set_phase(0);await frames(hz/2)
  check(not w._puddles.visible and (not ripple.visible or mm.visible_instance_count==0),"complete dry restores old appearance")
 check(mm==ripple.multimesh,"same reused mesh pool across modes/weather")
 # Directly test all six registered sites in isolation without teleporting
 # the player. These calls are not touch-route metrics.
 for j in range(SITES.size()):
  var site:Array=SITES[j]
  var target:=Vector3(site[0],0,site[1])
  ripple.update_ripples(.05,1.,1.,target,false,2,Callable(w,"inside_shelter_at"))
  var found:=false
  for row in ripple.active_rows:
   if row.site==j:found=true
  check(found,"all registered authored sites can produce a ring")
 ripple.update_ripples(.05,1.,1.,Vector3(100,0,100),false,2,Callable(w,"inside_shelter_at"))
 check(not ripple.visible and mm.visible_instance_count==0,"no distant rings far outside authored sites")
 ripple.update_ripples(.05,1.,1.,m.avatar.position,false,2,func(_p):return true)
 check(not ripple.visible and mm.visible_instance_count==0,"per-site physical shelter filter honored")
 ripple.update_ripples(.05,.18,1.,m.avatar.position,false,2,Callable(w,"inside_shelter_at"))
 check(not ripple.visible and mm.visible_instance_count==0,"rain threshold inclusive")
 ripple.update_ripples(.05,1.,.25,m.avatar.position,false,2,Callable(w,"inside_shelter_at"))
 check(not ripple.visible and mm.visible_instance_count==0,"wet threshold inclusive")
 m.quality.set_mode(1,false);expected_cap=12
 set_phase(38);await frames(hz*2);check(ripple.visible and mm.visible_instance_count>0,"spawn wet road nearby response")
 # Focus out immediately clears the actual pool and freezes its clock
 w._notification(Node.NOTIFICATION_APPLICATION_FOCUS_OUT)
 var frozen_clock:float=ripple.clock
 check(not ripple.visible and mm.visible_instance_count==0,"focus cancels active ripples immediately")
 await frames(hz)
 check(ripple.clock==frozen_clock and not ripple.visible and mm.visible_instance_count==0,"no repopulation in background")
 w._notification(Node.NOTIFICATION_APPLICATION_FOCUS_IN)
 await frames(hz)
 check(ripple.visible and mm.visible_instance_count>0 and ripple.clock>frozen_clock,"fresh ripples resume safely")
 m.health.player_dose=5.0
 await walk(Vector2(7.0,m.avatar.position.z))
 check(m.inside_market() and w._inside_market and not w._rain.emitting,"actual native entry suppresses rain")
 check(not ripple.visible or mm.visible_instance_count==0,"actual market shelter clears ripple pool")
 var before_dose:float=m.health.player_dose
 await frames(hz*2)
 check(m.health.player_dose<before_dose-.4,"legacy shelter dissipates health exposure")
 await walk(Vector2(3.8,m.avatar.position.z))
 check(not m.inside_market() and w._rain.emitting,"native exit returns rain")
 await frames(hz*2)
 check(ripple.visible and mm.visible_instance_count>0,"native exit respawns fresh ripple")
 set_phase(0);await frames(hz)
 var state:Dictionary=m.pilot_state.state.duplicate(true)
 for key in old_save.keys():
  if key not in ["local_market_stock","residents"]:check(state[key]==old_save[key],"legacy save field unchanged "+str(key))
 check(m.credits==180 and m.receipts==0 and m.pilot_state.health_condition()=="well" and m.recovery_count==0,"health, wallet and floor unchanged")
 check(m.pilot_state.validate_snapshot(state),"save schema valid")
 print("PASS V47 independent ",hz," Hz ",count," assertions; touch ",travelled," meters; ",samples," physics frames; no handset FPS")
 quit(0)
