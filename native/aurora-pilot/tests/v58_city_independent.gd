extends SceneTree
## Independent tests through main and actual viewport touch. Headless simulation only.
var m
var mm
var hz:=60
var checks:=0
var walked:=0.0
var life
var members:Array
var observed:Dictionary={}
var tracking:=false
var max_step:=0.0
var min_gap:=INF
var snap:Dictionary
var saved:PackedByteArray
var backup:PackedByteArray
var meeting_samples:=0
var meeting_interrupts:=0
var last_meetings:=0
var path:String
func _initialize():
 var args:=OS.get_cmdline_user_args()
 if not args.is_empty():hz=clampi(int(args[0]),30,60)
 Engine.physics_ticks_per_second=hz
 call_deferred("run")
func check(ok:bool,msg:String):
 checks+=1
 if not ok:
  push_error(msg);quit(1);assert(ok,msg)
func touch(i:int,p:Vector2,pressed:bool,canceled:=false):
 var e:=InputEventScreenTouch.new();e.index=i;e.position=p;e.pressed=pressed;e.canceled=canceled
 m.get_viewport().push_input(e,true)
func drag(i:int,p:Vector2,d:Vector2):
 var e:=InputEventScreenDrag.new();e.index=i;e.position=p;e.relative=d
 m.get_viewport().push_input(e,true)
func pos(n:Node3D)->Vector2:return Vector2(n.global_position.x,n.global_position.z)
func step():
 var p:Vector2=pos(m.avatar)
 var from:Array=[]
 if tracking:
  for n in members:from.append(pos(n))
 await physics_frame
 var d:=pos(m.avatar).distance_to(p)
 walked+=d
 check(d<.24 and m.recovery_count==0,"continuous actual player movement")
 if tracking:
  for i in range(members.size()):
   var n:CharacterBody3D=members[i]
   var moved:float=pos(n).distance_to(from[i])
   max_step=maxf(max_step,moved)
   check(moved<.13,"no teleport for "+str(n.name))
   check(is_finite(n.position.y) and n.position.y>-1.2 and n.is_on_floor(),"citizen grounded "+str(n.name)+" at "+str(n.position))
   observed[n]["walked"]+=moved
   observed[n]["duties"][n.duty]=true
  var gap:float=pos(members[0]).distance_to(pos(members[1]))
  min_gap=minf(min_gap,gap)
  check(gap>=.47,"citizen capsules never overlap "+str(gap))
  if life.meetings>last_meetings:
   check(life.meetings==last_meetings+1 and life.meeting_elapsed==0.0 and not life.rain_active,"meeting increments only one dry pair completion")
   for n in members:check(pos(n).distance_to(n.route[2])<.145 and n.player_distance()>=n.YIELD,"meeting completion physically at true station and uninterrupted")
   last_meetings=life.meetings
  if members[0].phase=="meeting" and members[1].phase=="meeting":
   meeting_samples+=1
   for n in members:check(pos(n).distance_to(n.route[2])<.15 and n.player_distance()>=n.YIELD-.05,"paired meeting participants at actual stations")
func frames(n:int):
 for i in range(n):await step()
func walk(target:Vector2):
 print("walk to ",target)
 var h:Control=m.touch_hud
 var anchor:Vector2=h.safe_rect.position+h.safe_rect.size*Vector2(.20,.82)
 var previous:=Vector2.ZERO
 touch(21,anchor,true)
 var found:=false
 for i in range(hz*40):
  var delta:=target-pos(m.avatar)
  if delta.length()<.13:
   found=true;break
  var local:=Vector3(delta.x,0,delta.y).rotated(Vector3.UP,-m.camera_rig.smoothed_yaw)
  var d:Vector2=Vector2(local.x,local.z).normalized()*70*h.scale_ui*clampf(delta.length()*1.75,.4,1.0)
  drag(21,anchor+d,d-previous);previous=d
  check(m.move_id==21 and m.touch_move.length()>.12,"actual touchscreen joystick captured")
  await step()
 touch(21,anchor+previous,false);await frames(ceili(hz*.35))
 check(found and m.avatar.is_on_floor() and m.move_id<0 and pos(m.avatar).distance_to(target)<.30,"walk reached "+str(target)+" actual "+str(m.avatar.position))
func check_map():
 if not mm.visible:return
 var r:Rect2=mm.get_global_rect()
 var t:Rect2=mm.toggle.get_global_rect()
 var h:Control=m.touch_hud
 check(h.safe_rect.encloses(r) and h.safe_rect.encloses(t) and not r.intersects(t),"map within safe area")
 var occupied=[h.status_panel,h.dialogue.get_global_rect(),h.look_hint.get_global_rect(),h.move_hint.get_global_rect(),m.phone.open_button.get_global_rect(),m.quality.panel.get_global_rect()]
 for b:Button in h.tracked_buttons:
  if b!=mm.toggle and b.visible:occupied.append(b.get_global_rect())
 for a in occupied:
  check(not t.intersects(a) and not r.intersects(a),"map disjoint "+str(a))
 mm.sample_now()
 check(mm.player_point.distance_to(pos(m.avatar))<.03,"minimap uses actual player")
func layouts():
 var h:Control=m.touch_hud
 for pair in [[Vector2(1280,720),Rect2(36,8,1208,685)],[Vector2(1024,600),Rect2(18,8,984,580)],[Vector2(844,390),Rect2(22,6,800,372)],[Vector2(740,360),Rect2(18,5,704,350)],[Vector2(390,780),Rect2(0,44,390,702)],[Vector2(320,650),Rect2(0,28,320,594)]]:
  h.apply_layout(pair[0],pair[1]);m.sync_quality_layout();m.refresh_hud();await frames(2)
  if m.talk_btn.visible:
   check(pair[1].encloses(m.talk_btn.get_global_rect()),"contextual talk contained in safe area")
   check(h.button_at(m.talk_btn.get_global_rect().get_center())==m.talk_btn,"actual talk hit target")
  check_map()
 h.apply_layout(Vector2(1280,720),Rect2(0,0,1280,720));m.sync_quality_layout();m.refresh_hud();await frames(2)
func unchanged(msg:String):
 check(m.pilot_state.state==snap and FileAccess.get_file_as_bytes(path)==saved and FileAccess.get_file_as_bytes(path+".bak")==backup,msg)
func run():
 path="user://v58_city_"+str(Time.get_ticks_usec())+".save"
 m=load("res://main.tscn").instantiate();m.local_save_test_path=path;root.add_child(m)
 m.resident.set_physics_process(false)
 m.weather.set_process(false);m.weather.apply_phase(0)
 await frames(hz)
 mm=m.minimap
 life=m.get("plaza_life");check(is_instance_valid(life),"city controller integrated into actual main")
 members=life.members
 check(members.size()==2,"bounded pair of civilians")
 for n:CharacterBody3D in members:
  check(n.collision_layer==4 and bool(n.collision_mask&1) and bool(n.collision_mask&2),"solid characters collide with ground and avatar")
  check(not n.talk_ready() and n.dialogue().is_empty(),"remote interaction denied")
  observed[n]={"walked":0.0,"duties":{}}
 tracking=true
 snap=m.pilot_state.state.duplicate(true)
 check(m.pilot_state.local_save.commit(snap,m.pilot_state.validate_snapshot),"seed a valid test save")
 saved=FileAccess.get_file_as_bytes(path);backup=FileAccess.get_file_as_bytes(path+".bak")
 check(not saved.is_empty(),"save bytes exist")
 m.touch_hud.apply_layout(Vector2(1280,720),Rect2(0,0,1280,720));m.sync_quality_layout();m.refresh_hud()
 await frames(hz*40)
 for n in members:
  print(n.name," routine: ",observed[n])
  check(observed[n].walked>10.0,"citizen walks continuously through routine")
  check(observed[n].duties.size()>=2,"citizen changes duty with actual routine")
  check(n.reached_stations>=2,"at least two physical stations reached")
  check(n.art.loaded and (n.art.selected_level==3 or not n.art.visible),"far mobile LOD selected or offscreen")
 check(life.meetings>=1,"two civilians complete a physical autonomous meeting")
 # Weather while the player is remote, far idle LOD should reduce callback cost.
 m.weather.apply_phase(35.0);await frames(hz*14)
 for n in members:check(n.phase=="rain_pause" and n.under_cover(),"civilians settle under actual canopy at their original station")
 var anim0:Array=[]
 for n in members:anim0.append(n.art.animation_updates)
 await frames(hz*2)
 for i in range(members.size()):
  var n=members[i]
  var updates:int=n.art.animation_updates-anim0[i]
  check(updates<=32 and (updates>0 or not n.art.visible),"far idle animation cadence capped: "+str(updates))
  check(n.art.selected_level==3 or not n.art.visible,"distant dormant character LOD kept")
 m.weather.apply_phase(0);await frames(hz*13)
 for n in members:check(n.phase not in ["rain_pause","rain_return"],"fair weather resumes autonomous routine")
 unchanged("unattended city routine never mutates save")
 await walk(Vector2(0,m.avatar.position.z))
 await walk(Vector2(0,49))
 await finish_city()
 print("PASS independent V58 city ",hz," Hz ",checks," checks; player ",walked," m; max citizen step ",max_step,"; minimum citizen gap ",min_gap,"; meetings ",life.meetings,", samples ",meeting_samples,", verified interrupts ",meeting_interrupts,"; observations ",observed.values(),"; no handset FPS")
 root.remove_child(m);m.free()
 for s in ["",".bak"]:DirAccess.remove_absolute(path+s)
 quit(0)
func near_member(n:CharacterBody3D):
 for attempt in range(8):
  if n.talk_ready() and n.player_distance()<1.18:return
  var p:=pos(n)
  await walk(Vector2(p.x,49))
  await walk(p+Vector2(0,-1.0))
  if n.talk_ready() and n.player_distance()<1.18:return
 check(false,"could not approach actual civilian by touch "+str(n.name)+" at "+str(n.position))
func talk_tap():
 var p:Vector2=m.talk_btn.get_global_rect().get_center()
 touch(22,p,true);await step();touch(22,p,false);await frames(2)
func finish_city():
 var left:CharacterBody3D=members[0]
 var right:CharacterBody3D=members[1]
 await walk(Vector2(15.5,49))
 check(not left.talk_ready() and not right.talk_ready(),"historical escort corridor unobstructed, no competing civilian talk")
 check(m.talk_btn.text.begins_with("Hablar con Nemi")==false and m.talk_btn.text.begins_with("Hablar con Ivo")==false,"no remote civilian dialogue on escort corridor")
 await walk(Vector2(0,49))
 # Wait for a meeting, then interrupt via the physical route.
 var seen_meeting:=false
 for i in range(hz*40):
  if left.phase=="meeting" and right.phase=="meeting":
   seen_meeting=true;break
  await step()
 check(seen_meeting,"station-paired face-to-face meeting exists")
 var before_meetings:int=life.meetings
 await walk(Vector2(4.8,49.0))
 await walk(Vector2(4.8,50.3))
 # Wait just outside the meeting range until the pair begin, then enter.
 for i in range(hz*36):
  if left.phase=="meeting" and right.phase=="meeting" and life.meeting_elapsed<.7:break
  await step()
 check(left.phase=="meeting" and right.phase=="meeting" and life.meeting_elapsed<.8,"player staged outside current social meeting")
 var interrupted_count:int=life.meetings
 await walk(Vector2(4.8,51.68))
 check(left.player_distance()<left.YIELD and life.meetings==interrupted_count,"approach interrupts meeting before completion")
 check(left.phase!="meeting" and right.phase!="meeting" and life.meeting_elapsed==0.0,"interruption clears both meeting flags and elapsed timer")
 meeting_interrupts+=1
 await frames(hz*3)
 check(life.meetings==interrupted_count,"lingering player does not cause fake meeting completion")
 await near_member(left)
 check(left.talk_ready() and m.talk_btn.visible and "Nemi" in m.talk_btn.text,"contextual Nemi dialogue visible")
 # Check nearby character acts via actual touchscreen, not direct dialogue call.
 m.quality.set_mode(2,false);await frames(2)
 check(left.art.selected_level==1 and left.art.selected_triangles<=5670,"close bounded high-detail skin/rig LOD")
 m.quality.set_mode(0,false);await frames(2)
 check(left.art.selected_level>=2 and left.art.selected_triangles<=2834,"close low-detail skin/rig LOD")
 m.quality.set_mode(1,false);await frames(2)
 await layouts()
 var actual:Vector2=m.talk_btn.get_global_rect().get_center()
 var old_text:String=m.dialogue_label.text
 var greets0:int=left.greetings
 touch(22,actual,true);touch(22,actual,false,true);await frames(2)
 check(m.dialogue_label.text==old_text and left.greetings==greets0,"canceled contextual press does not greet")
 touch(22,actual,true);m._notification(NOTIFICATION_APPLICATION_FOCUS_OUT);m._notification(NOTIFICATION_APPLICATION_FOCUS_IN);touch(22,actual,false);await frames(2)
 check(m.dialogue_label.text==old_text and left.greetings==greets0,"focus-out stale release does not greet")
 # Keep two independent fingers (camera and stationary movement) held while tapping third.
 var h:Control=m.touch_hud
 var anchor:Vector2=h.safe_rect.position+h.safe_rect.size*Vector2(.20,.82)
 var look:Vector2=mm.get_global_rect().get_center()
 touch(0,anchor,true);touch(1,look,true);drag(1,look+Vector2(12,0),Vector2(12,0))
 check(m.move_id==0 and m.look_id==1,"move and camera held concurrently")
 touch(2,actual,true);touch(2,actual,false);await frames(2)
 check("Nemi" in m.dialogue_label.text and left.greetings==greets0+1 and m.move_id==0 and m.look_id==1,"third-finger civilian greeting; other touches preserved")
 var txt:String=m.dialogue_label.text
 touch(0,anchor,false);touch(1,look+Vector2(12,0),false);await frames(2)
 var mouse:=InputEventMouseButton.new();mouse.device=InputEvent.DEVICE_ID_EMULATION;mouse.button_index=MOUSE_BUTTON_LEFT;mouse.position=actual;mouse.pressed=true;m.get_viewport().push_input(mouse,true);mouse.pressed=false;m.get_viewport().push_input(mouse,true)
 check(m.dialogue_label.text==txt and left.greetings==greets0+1,"emulated mouse release does not duplicate greeting")
 unchanged("talk leaves save byte-exact")
 # Pause near civilian briefly. Rain should change their status without teleporting.
 var here:=pos(left)
 await frames(hz*4)
 check(pos(left).distance_to(here)<.26,"nearby civilian yields to player and stays accessible")
 m.weather.apply_phase(35)
 await frames(hz*2)
 if left.talk_ready():
  await talk_tap()
  check("lluvia" in m.dialogue_label.text.to_lower() or "tormenta" in m.dialogue_label.text.to_lower(),"rain-aware greeting")
 # Leave and wait for both to recover; this detects interruption deadlocks.
 await walk(Vector2(pos(m.avatar).x,49))
 await walk(Vector2(0,49))
 await frames(hz*13)
 for n in members:check(n.phase=="rain_pause","rain routine eventually returns after interrupted meeting")
 m.weather.apply_phase(0)
 await frames(hz*35)
 check(life.meetings>before_meetings,"autonomous meeting resumes after player interruption and rain")
 await near_member(right)
 check(right.talk_ready() and "Ivo" in m.talk_btn.text,"distinct Ivo contextual dialogue")
 await talk_tap()
 check("Ivo" in m.dialogue_label.text,"Ivo responds with his own identity")
 unchanged("social meeting, interruption and both greetings keep old save unchanged")
 await walk(Vector2(pos(m.avatar).x,49))
 await walk(Vector2(0,49))
