extends SceneTree
var demo:Node3D
var enc:Node3D
var hud:Control
var hz:int=60
var checks:int=0
var walked:float=0.
var last:=Vector3.ZERO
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
 print("PASS independent ",hz,"Hz ",checks," checks ",walked,"m actual touch")
 demo.free();quit()
