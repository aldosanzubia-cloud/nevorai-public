extends SceneTree
## Independent V68 audit of actual rendered-mesh floor support and whole-scene
## active geometry during real touch gameplay. Derived from the PR50 review
## probe, preserving the original V63 real-input path; no HP/timer mutations.
## Fixed simulation frequency is not a hardware performance benchmark.
var demo:Node3D
var enc:Node3D
var hud:Control
var hz:int=60
var checks:int=0
var walked:float=0.
var last:=Vector3.ZERO
var mesh_cache:Dictionary={}
var peak:Dictionary={}
var full_max_tris:=0
var full_max_verts:=0
var full_max_surfs:=0
var effects_peak:=0
var samples:=0
var path_floor_pen:Dictionary={}
var path_floor_worst:Dictionary={}
var cue_samples:int=0
var cue_ring_min:float=INF
var path_samples:int=0
var empty_foot_samples:=0
var floor_base:Array=[]
var floor_detail:Array=[]
func build_independent_cache():
 for m:MeshInstance3D in [enc.plaza_art.base_batch_node,enc.plaza_art.detail_batch_node]:
  for i_s in range(m.mesh.get_surface_count()):
   var ar=m.mesh.surface_get_arrays(i_s)
   var vv:PackedVector3Array=ar[Mesh.ARRAY_VERTEX]
   var ix:PackedInt32Array=ar[Mesh.ARRAY_INDEX] if ar[Mesh.ARRAY_INDEX]!=null else PackedInt32Array()
   if ix.is_empty():
    ix.resize(vv.size())
    for j in range(ix.size()):ix[j]=j
   for i in range(0,ix.size(),3):
    var a=m.to_global(vv[ix[i]]);var b=m.to_global(vv[ix[i+1]]);var c=m.to_global(vv[ix[i+2]])
    if maxf(a.y,maxf(b.y,c.y))>0.10 or maxf(a.y,maxf(b.y,c.y))<0.:continue
    var n=(b-a).cross(c-a)
    if absf(n.y)<0.000001 or absf(n.normalized().y)<.7:continue
    var row=[a,b,c,minf(a.x,minf(b.x,c.x)),maxf(a.x,maxf(b.x,c.x)),minf(a.z,minf(b.z,c.z)),maxf(a.z,maxf(b.z,c.z))]
    if m==enc.plaza_art.base_batch_node:floor_base.append(row)
    else:floor_detail.append(row)
func quick_floor(p:Vector3)->float:
 var best:=0.
 var batches=[floor_base,floor_detail] if enc.plaza_art.detail_batch_node.visible else [floor_base]
 for batch in batches:
  for row in batch:
   if p.x<row[3]-0.00001 or p.x>row[4]+0.00001 or p.z<row[5]-0.00001 or p.z>row[6]+0.00001:continue
   var a:Vector3=row[0];var b:Vector3=row[1];var c:Vector3=row[2]
   var hit=Geometry3D.ray_intersects_triangle(Vector3(p.x,.1,p.z),Vector3.DOWN,a,b,c)
   if hit!=null:best=maxf(best,hit.y)
 return best

func skin_y(mesh:MeshInstance3D)->Array:
 var skel:Skeleton3D=mesh.get_node_or_null(mesh.skeleton)
 var a=mesh.mesh.surface_get_arrays(0)
 var verts:PackedVector3Array=a[Mesh.ARRAY_VERTEX]
 var bones:PackedInt32Array=a[Mesh.ARRAY_BONES]
 var weights:PackedFloat32Array=a[Mesh.ARRAY_WEIGHTS]
 var indices:PackedInt32Array=a[Mesh.ARRAY_INDEX]
 var active:=PackedByteArray()
 active.resize(verts.size())
 for i in indices:active[i]=1
 var matrices:Array[Transform3D]=[]
 skel.force_update_all_bone_transforms()
 for k in range(mesh.skin.get_bind_count()):
  var bone=mesh.skin.get_bind_bone(k)
  if bone<0:bone=skel.find_bone(mesh.skin.get_bind_name(k))
  matrices.append(skel.get_bone_global_pose(bone)*mesh.skin.get_bind_pose(k))
 var stride:int=bones.size()/verts.size()
 var minp:=Vector3.INF
 var clr_min:=INF
 var below:=0
 var support_count:=0
 for i in range(verts.size()):
  if active[i]==0:continue
  var v:=Vector3.ZERO
  var sw:=0.
  for k in range(stride):
   var w:=weights[i*stride+k]
   if w>0.0:v+=(matrices[bones[i*stride+k]]*verts[i])*w;sw+=w
  var world:=skel.global_transform*(v/sw)
  if world.y<.10:
   support_count+=1
   var floor:=quick_floor(world)
   if world.y-floor<clr_min:clr_min=world.y-floor;minp=world
  if world.y<0.:below+=1
 return [minp,below,support_count]
func visual_floor(p:Vector3)->float:
 var best:float=-INF
 for m:MeshInstance3D in enc.plaza_art.find_children("*","MeshInstance3D",true,false):
  if not m.is_visible_in_tree() or m.mesh==null:continue
  for s in range(m.mesh.get_surface_count()):
   var a=m.mesh.surface_get_arrays(s)
   var vv:PackedVector3Array=a[Mesh.ARRAY_VERTEX]
   var ix:PackedInt32Array=a[Mesh.ARRAY_INDEX] if a[Mesh.ARRAY_INDEX]!=null else PackedInt32Array()
   if ix.is_empty():
    ix.resize(vv.size())
    for i in range(ix.size()):ix[i]=i
   for i in range(0,ix.size(),3):
    # Looking down from 10cm above physical floor excludes tall structures.
    var hit=Geometry3D.ray_intersects_triangle(Vector3(p.x,0.10,p.z),Vector3.DOWN,m.to_global(vv[ix[i]]),m.to_global(vv[ix[i+1]]),m.to_global(vv[ix[i+2]]))
    if hit!=null:best=maxf(best,hit.y)
 return best

func sample():
 if enc==null:return
 if floor_base.is_empty():build_independent_cache()
 var tr:=0;var ve:=0;var su:=0
 for m:MeshInstance3D in demo.find_children("*","MeshInstance3D",true,false):
  if m.mesh==null or not m.is_visible_in_tree():continue
  var id:int=m.mesh.get_instance_id()
  if not mesh_cache.has(id):
   var array:Vector3i=Vector3i.ZERO
   for s in range(m.mesh.get_surface_count()):
    var a=m.mesh.surface_get_arrays(s)
    var v=a[Mesh.ARRAY_VERTEX];var ix=a[Mesh.ARRAY_INDEX]
    if v==null:continue
    array.x+=(v.size()/3 if ix==null or ix.is_empty() else ix.size()/3)
    array.y+=v.size();array.z+=1
   mesh_cache[id]=array
  var q:Vector3i=mesh_cache[id];tr+=q.x;ve+=q.y;su+=q.z
 var lhs:Vector3i=Vector3i(enc.kael.rig_ctrl.selected_level,enc.vesper.rig_ctrl.selected_level,enc.citizen_rig.selected_level)
 var k:String=str(lhs)+(" detail" if enc.plaza_art.detail_batch_node.visible else " nodetail")
 if not peak.has(k) or tr>peak[k][0]:peak[k]=[tr,ve,su,enc.phase,enc.active_vfx_count]
 full_max_tris=maxi(full_max_tris,tr)
 full_max_verts=maxi(full_max_verts,ve)
 full_max_surfs=maxi(full_max_surfs,su)
 effects_peak=maxi(effects_peak,enc.active_vfx_count);samples+=1
 if samples%maxi(1,hz/6)==0 and enc.phase in ["discovery","alert","combat","victory","defeat"]:
  path_samples+=1
  for r in [enc.kael.rig_ctrl,enc.vesper.rig_ctrl,enc.citizen_rig]:
   var res=skin_y(r.rig_meshes[0]);var p:Vector3=res[0]
   if int(res[2])==0:
    check(int(res[1])==0,"no near-ground vertices: airborne pose also has no underground vertices")
    empty_foot_samples+=1
    continue
   var floor:float=visual_floor(p)
   check(p.is_finite() and is_finite(floor),"actual indexed foot support has visible floor: "+str([r.role,r.last_pose_mode,r.selected_level,p,floor,enc.phase]))
   check(p.y-floor>=-0.004,"actual indexed foot penetration stays within 4 mm on visible floor")
   var kk:String=r.role+" LOD"+str(r.selected_level)
   if not path_floor_pen.has(kk) or p.y-floor<path_floor_pen[kk]:
    path_floor_pen[kk]=p.y-floor;path_floor_worst[kk]=[p, floor, r.last_pose_mode, enc.phase]
  for v in enc.villains:
   if v.telegraph_ring.visible:
    cue_samples+=1
    var center:Vector3=v.telegraph_ring.global_position
    var radius:float=v.telegraph_ring.mesh.top_radius*v.telegraph_ring.scale.x
    var top:float=center.y+v.telegraph_ring.mesh.height*.5
    # sample center and perimeter against independently traversed meshes
    for j in range(9):
     var spot:Vector3=center if j==8 else center+Vector3(cos(TAU*j/8.0),0,sin(TAU*j/8.0))*radius
     var cue_floor:=visual_floor(spot)
     check(is_finite(cue_floor) and top-cue_floor>0.0,"visible cue top clears actual visible floor")
     cue_ring_min=minf(cue_ring_min,top-cue_floor)


func _initialize():
 var args:=OS.get_cmdline_user_args()
 if not args.is_empty():hz=int(args[0])
 Engine.physics_ticks_per_second=hz
 call_deferred("run")
func check(ok:bool,msg:String):
 checks+=1
 if not ok:push_error(msg);quit(1);assert(ok,msg)
func frames(n:int):
 for i in range(n):
  await physics_frame
  sample()
  var d:float=demo.avatar.global_position.distance_to(last)
  walked+=d
  check(d<.4,"no teleport in actual touch play")
  last=demo.avatar.global_position
func touch(idx:int,at:Vector2,down:bool,cancelled:=false):
 var e:=InputEventScreenTouch.new();e.index=idx;e.position=at;e.pressed=down;e.canceled=cancelled
 demo.get_viewport().push_input(e,true)
func drag(idx:int,at:Vector2,rel:Vector2):
 var e:=InputEventScreenDrag.new();e.index=idx;e.position=at;e.relative=rel
 demo.get_viewport().push_input(e,true)
func tap(b:Button,idx:=2):
 check(is_instance_valid(b) and b.is_visible_in_tree() and not b.disabled,"visible button")
 var p:Vector2=b.get_global_rect().get_center()
 touch(idx,p,true);touch(idx,p,false)
func walk(vec:Vector2,n:int):
 var p:Vector2=hud.idle_center
 touch(1,p,true);drag(1,p+vec,vec);await frames(n);touch(1,p+vec,false)
 await frames(ceili(.17*hz))
func arrive_invitation():
 await walk(Vector2(0,-56),ceili(1.4*hz))
 check(enc.phase=="discovery" and enc.invitation_available and hud.invite_panel.visible,"approach should invite not begin")
func walk_out():
 await walk(Vector2(0,56),ceili(1.9*hz))
 check(demo.avatar.global_position.distance_to(enc.to_global(enc.RELAY_POS))>enc.DISENGAGE_RANGE,"left range physically")
func aim(target:Vector3):
 var d:Vector3=target-demo.avatar.global_position
 var yaw_target:float=atan2(-d.x,-d.z)
 var diff:float=wrapf(yaw_target-demo.yaw,-PI,PI)
 var cam_pt:=Vector2(360,180)
 touch(9,cam_pt,true)
 var cur:=cam_pt
 for i in range(6):
  var delta:=Vector2(clampf(-diff/.0055/6,-90,90),0)
  cur+=delta;drag(9,cur,delta)
 touch(9,cur,false)
func run():
 demo=load("res://scenes/aurora_grey_veil_demo.tscn").instantiate()
 root.add_child(demo)
 last=demo.avatar.global_position
 await frames(10)
 hud=demo.hud;enc=demo.encounter
 check(is_equal_approx(enc.kael.windup_duration,0.55) and is_equal_approx(enc.vesper.windup_duration,0.65),"original cue timing")
 hud.apply_layout(Vector2(740,360),Rect2(18,5,704,350))
 await frames(2)
 # Same prior joystick, walk forward with no offensive input, leave and wait.
 await arrive_invitation()
 var p0:Vector3=demo.avatar.global_position
 await frames(hz*2)
 check(enc.phase=="discovery" and enc.player_hp==100. and enc.citizen_hp==100.,"ignore invitation safely")
 await walk_out()
 await frames(hz*6)
 check(enc.phase=="discovery" and enc.player_hp==100. and enc.citizen_hp==100. and not enc.invitation_available,"walk away safely")
 # Decline via real button, ensure no shift of avatar, no re-prompt while still near.
 await arrive_invitation()
 var predecline:Vector3=demo.avatar.global_position
 tap(hud.btn_decline);await frames(hz)
 check(enc.phase=="discovery" and enc.outcome=="cancelled" and not enc.invitation_available,"decline and do not immediately repeat")
 check(demo.avatar.global_position.distance_to(predecline)<.05,"decline no relocation")
 await walk_out()
 # Accept and reproduce focus-out freeze with a genuine shield tap.
 await arrive_invitation();tap(hud.btn_accept);await frames(ceili(1.2*hz))
 check(enc.phase=="combat","explicit accepted")
 tap(hud.btn_shield);await frames(2)
 var t:float=enc.encounter_time
 var shield:float=enc.shield_timer
 var citizen:float=enc.citizen_hp
 var health:float=enc.player_hp
 var enemy:Vector3=enc.kael.global_position
 var player:Vector3=demo.avatar.global_position
 var p:Vector2=hud.btn_pulse.get_global_rect().get_center()
 var n:int=enc.pulses_fired
 touch(7,p,true)
 demo.propagate_notification(Node.NOTIFICATION_APPLICATION_FOCUS_OUT)
 await frames(hz*2)
 check(enc.encounter_time==t and enc.shield_timer==shield and enc.citizen_hp==citizen and enc.player_hp==health and enc.kael.global_position==enemy and demo.avatar.global_position==player,"exact focus freeze")
 demo.propagate_notification(Node.NOTIFICATION_APPLICATION_PAUSED)
 demo.propagate_notification(Node.NOTIFICATION_APPLICATION_FOCUS_IN)
 await frames(hz)
 check(enc.encounter_time==t and enc.shield_timer==shield,"overlapping app pause not prematurely resumed")
 demo.propagate_notification(Node.NOTIFICATION_APPLICATION_RESUMED)
 touch(7,p,false);await frames(2)
 check(enc.pulses_fired==n and enc.encounter_time>t,"resume with held touch release not firing")
 print("FOCUS time ",t," shield ",shield," Elian ",citizen," frozen, resumed ",enc.encounter_time)
 # Now cancel accepted encounter with exit button; no teleport or defeat.
 var before:Vector3=demo.avatar.global_position
 tap(hud.btn_exit);await frames(3)
 check(enc.phase=="discovery" and enc.outcome=="cancelled","actual exit button")
 check(before.distance_to(demo.avatar.global_position)<.05,"exit no teleport")
 await walk_out()
 # Actual automatic disengage of previously accepted encounter.
 await arrive_invitation();tap(hud.btn_accept);await frames(ceili(1.1*hz))
 await walk_out();check(enc.phase=="discovery" and enc.outcome=="cancelled","back away auto-cancels accepted encounter")
 # Fresh invitation and complete using actual touch only (no API or HP mutations).
 await arrive_invitation();tap(hud.btn_accept);await frames(ceili(1.1*hz))
 var shield_used:=false
 var dash_used:=false
 var joy:Vector2=hud.idle_center
 var previous:=Vector2.ZERO
 touch(1,joy,true)
 for step:int in range(hz*45):
  if enc.phase in ["victory","defeat"]:break
  if enc.phase=="combat" and step%maxi(1,int(hz/10))==0:
   var target:CharacterBody3D=enc.kael if enc.kael.state!="defeated" else enc.vesper
   aim(target.global_position)
   var here:Vector3=demo.avatar.global_position
   var desired:Vector3=enc.to_global(Vector3(-2.2 if target==enc.kael else 2.4,0.08,2.8))
   var move:Vector3=desired-here
   move.y=0
   var local:Vector3=move.rotated(Vector3.UP,-demo.camera_rig.smoothed_yaw)
   var joystick:Vector2=Vector2(local.x,local.z).limit_length(1.0)*hud.joystick_radius*1.2 if move.length()>.35 else Vector2.ZERO
   drag(1,joy+joystick,joystick-previous)
   previous=joystick
   if enc.shield_cd<=0. and enc.player_energy>=enc.SHIELD_COST and (enc.kael.telegraph_active or enc.vesper.telegraph_active or not shield_used):
    tap(hud.btn_shield,5);shield_used=true
   if not dash_used and enc.dash_cd<=0. and enc.player_energy>=enc.DASH_COST and enc.shield_timer<=0.:
    tap(hud.btn_dash,6);dash_used=true
   if enc.pulse_cd<=0. and enc.player_energy>=enc.PULSE_COST:
    var origin:Vector3=demo.avatar.global_position+Vector3.UP*1.15
    if not enc._segment_hits_obstacle(origin,target.global_position+Vector3.UP*1.15):tap(hud.btn_pulse,3)
  await frames(1)
 touch(1,joy+previous,false)
 await frames(5)
 print("OUTCOME ",enc.phase," pHP ",enc.player_hp," Elian ",enc.citizen_hp," hits ",enc.hits_landed," shield ",enc.shields_used," dash ",enc.dashes_used," Kael ",enc.kael.hp," Vesper ",enc.vesper.hp," at ",demo.avatar.global_position)
 check(enc.phase=="victory" and enc.hits_landed>=8 and enc.shields_used>0 and enc.dashes_used>0,"actual input victory")
 var win_pos:Vector3=demo.avatar.global_position
 tap(hud.btn_free_play,8);await frames(5)
 check(enc.phase=="discovery" and demo.avatar.global_position.distance_to(win_pos)<.05,"victory back-free no teleport")
 check(path_samples>=200 and empty_foot_samples<path_samples and cue_samples>0,"actual combat supplies ample independent floor and cue observations")
 check(full_max_tris<=32500 and full_max_verts<=40000 and full_max_surfs<=72,"actual full scene including player and active effects within art budgets")
 check(effects_peak>0 and full_max_tris>=18000,"audit covers actual live upgraded scene and effects")
 print("PASS V68 independent art ",hz,"Hz ",checks," checks ",walked,"m actual touch")
 print("OBSERVED actual touch frame max full mesh stats ",peak," max active VFX ",effects_peak," samples ",samples)
 print("PATH_ACTUAL floor minimum clearance ",path_floor_pen," worst ",path_floor_worst," samples ",path_samples," no-near-ground actor samples ",empty_foot_samples," cue_samples ",cue_samples," cue minimum top clearance ",cue_ring_min)
 print("OBSERVED independent full maxima ",full_max_tris," triangles / ",full_max_verts," vertices / ",full_max_surfs," surfaces; not GPU or phone FPS")
 demo.free();quit()
