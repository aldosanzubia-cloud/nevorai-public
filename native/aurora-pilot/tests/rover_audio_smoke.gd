extends SceneTree
## V49 actual main scene, real touch input and spatial rover audio. V48 route reused.
## braking, collision/boundary and dismount. Never teleport the actor.
var m
var hz:=60
var checks:=0
var walked:=0.0
var driven:=0.0
var max_speed:=0.0
var foot_after_board:=0
var motor_peak:=0.0
var roll_peak:=0.0
var forward_samples:=0
var reverse_samples:=0
var quiet_samples:=0
var audio_samples:=0
var last_motor_gain:=0.0
var last_roll_gain:=0.0
var last_motor_pitch:=.74
var enforce_smoothing:=true
func _initialize():
 var args:=OS.get_cmdline_user_args()
 if not args.is_empty():hz=clampi(int(args[0]),30,60)
 Engine.physics_ticks_per_second=hz
 call_deferred("run")
func check(ok:bool,msg:String):
 checks+=1
 if not ok:push_error(msg);quit(1);assert(ok,msg)
func step():
 var previous:Vector3=m.avatar.position
 var rover_previous:Vector3=m.rover.position
 var mounted:bool=m.rover.riding
 await physics_frame
 var d:=Vector2(m.avatar.position.x-previous.x,m.avatar.position.z-previous.z).length()
 check(m.recovery_count==0 and m.avatar.position.y>-1.2,"no recovery")
 if mounted and m.rover.riding:
  driven+=Vector2(m.rover.position.x-rover_previous.x,m.rover.position.z-rover_previous.z).length()
  max_speed=maxf(max_speed,m.rover.speed)
  check(d<.24 and m.avatar.position.distance_to(m.rover.rider_position())<.0001,"continuous passenger and vehicle motion")
  check(m.rover.speed<5.62,"bounded speed "+str(m.rover.speed))
  var f=m.audio.rover_audio
  check(m.audio.player_steps==foot_after_board,"no footsteps while riding")
  check(f.motor_gain>=0 and f.motor_gain<=1 and f.roll_gain>=0 and f.roll_gain<=1,"bounded gains")
  check(f.motor_pitch>=.67 and f.motor_pitch<=1.42 and f.roll_pitch>=.70 and f.roll_pitch<=1.25,"bounded nonmusical speed pitch")
  if enforce_smoothing and not m.audio.suspended and m.audio.mode!=0:
   check(absf(f.motor_gain-last_motor_gain)<=2.6/hz+.001 and absf(f.roll_gain-last_roll_gain)<=2.6/hz+.001,"smooth gain per tick")
   check(absf(f.motor_pitch-last_motor_pitch)<=1.8/hz+.001,"smooth pitch per tick")
  last_motor_gain=f.motor_gain;last_roll_gain=f.roll_gain;last_motor_pitch=f.motor_pitch
  motor_peak=maxf(motor_peak,f.motor_gain);roll_peak=maxf(roll_peak,f.roll_gain)
  audio_samples+=1
  if f.observed_speed>1.0 and f.reverse:reverse_samples+=1
  if f.observed_speed>3.0 and not f.reverse:forward_samples+=1
  if f.observed_speed<=.05 and f.motor_gain==0 and f.roll_gain==0:quiet_samples+=1
 elif not mounted and not m.rover.riding:
  walked+=d
  check(d<.24,"continuous foot travel")
func frames(n:int):
 for i in range(n):await step()
func touch(p:Vector2,pressed:bool):
 var e:=InputEventScreenTouch.new();e.index=21;e.position=p;e.pressed=pressed;m.get_viewport().push_input(e,true)
func drag(p:Vector2,d:Vector2):
 var e:=InputEventScreenDrag.new();e.index=21;e.position=p;e.relative=d;m.get_viewport().push_input(e,true)
func button_click():
 var p:Vector2=m.offer_btn.get_global_rect().get_center()
 touch(p,true);await physics_frame;touch(p,false)
 await physics_frame
func walk(target:Vector2):
 var h:Control=m.touch_hud
 var p:Vector2=h.safe_rect.position+h.safe_rect.size*Vector2(.20,.82)
 var previous:=Vector2.ZERO
 touch(p,true)
 var found:=false
 for i in range(hz*35):
  var current:=Vector2(m.avatar.position.x,m.avatar.position.z)
  var delta:=target-current
  if delta.length()<.11:
   found=true;break
  var local:=Vector3(delta.x,0,delta.y).rotated(Vector3.UP,-m.camera_rig.smoothed_yaw)
  var magnitude:=clampf(delta.length()*1.75,.40,1.0)
  var d:Vector2=Vector2(local.x,local.z).normalized()*70.0*h.scale_ui*magnitude
  drag(p+d,d-previous);previous=d
  check(m.move_id==21 and m.touch_move.length()>.12,"screen joystick captured")
  await step()
 touch(p+previous,false);await frames(ceili(hz*.35))
 check(found and m.avatar.is_on_floor() and m.move_id<0 and Vector2(m.avatar.position.x,m.avatar.position.z).distance_to(target)<.30,"walk milestone "+str(target)+" actual "+str(m.avatar.position))
func drive(direction:Vector2,seconds:float):
 var h:Control=m.touch_hud
 var p:Vector2=h.safe_rect.position+h.safe_rect.size*Vector2(.20,.82)
 var local:=Vector3(direction.x,0,direction.y).rotated(Vector3.UP,-m.camera_rig.smoothed_yaw)
 var d:=Vector2(local.x,local.z).normalized()*70.0*float(h.scale_ui)
 touch(p,true);drag(p+d,d)
 check(m.move_id==21 and m.touch_move.length()>.8,"actual driving joystick")
 await frames(roundi(hz*seconds))
 # Mode and focus can stop sound immediately even during observed motion.
 if m.rover.speed>2.0 and m.audio.mode==2 and forward_samples>0:
  var f=m.audio.rover_audio
  check(f.motor_gain>0 and f.roll_gain>0 and f.motor_pitch>.75,"actual movement drives both audio layers")
 touch(p+d,false);await frames(ceili(hz*1.0))
 check(m.rover.speed<.25,"vehicle brakes on released joystick")
func run():
 var path:="user://v49_rover_audio_"+str(Time.get_ticks_usec())+".save"
 m=load("res://main.tscn").instantiate();m.local_save_test_path=path;root.add_child(m);await physics_frame
 check(is_instance_valid(m.rover),"civil rover exists in actual main")
 var a=m.audio
 var f=a.rover_audio
 check(is_instance_valid(f) and f.get_parent()==m.rover and f.get_child_count()==2,"exactly two spatial child voices on actual rover")
 check(a.get_child_count()==5,"existing five mixer voices unchanged")
 for voice in f.get_children():
  check(voice is AudioStreamPlayer3D and voice.max_polyphony==1 and voice.max_distance==22.0,"bounded mono spatial voice")
  var stream:AudioStreamWAV=voice.stream
  check(stream.format==AudioStreamWAV.FORMAT_16_BITS and not stream.stereo and stream.mix_rate==24000,"actual original PCM import")
  check(stream.loop_mode==AudioStreamWAV.LOOP_FORWARD and stream.loop_begin==0 and stream.loop_end==48000 and absf(stream.get_length()-2.0)<.001,"exact looping resource")
  var data:=stream.data
  check(data.size()==96000,"two seconds mono PCM bytes")
  check(absf(float(data.decode_s16(0)-data.decode_s16(data.size()-2)))/32768<.004,"runtime loop seam")
 check(f.motor_gain==0 and f.roll_gain==0 and not f.motor.playing and not f.rolling.playing,"parked startup silent")
 a.audible_output=true # Dummy headless playback flags only, not physical listening.
 await frames(hz)
 check(m.rover.is_on_floor() and not m.rover.riding and not m.rover.can_board(m.avatar),"parked and out-of-range")
 var ray:=PhysicsRayQueryParameters3D.create(m.rover.position+Vector3(-2,.74,0),m.rover.position+Vector3(2,.74,0),4)
 var hit:Dictionary=m.world.get_world_3d().direct_space_state.intersect_ray(ray)
 check(not hit.is_empty() and hit.collider==m.rover,"actual solid rover collision body on player collision mask")
 m.weather.set_process(false);m.weather.apply_phase(0)
 var credits:int=m.credits
 await walk(Vector2(0,m.avatar.position.z))
 await walk(Vector2(0,49))
 await walk(Vector2(35,49))
 await walk(Vector2(35,48.05))
 check(m.rover.can_board(m.avatar) and m.offer_btn.visible and m.offer_btn.text=="Subir al rover","physical boarding prompt")
 var snap:Dictionary=m.pilot_state.state.duplicate(true)
 var saved:=FileAccess.get_file_as_bytes(path)
 foot_after_board=a.player_steps
 await button_click()
 foot_after_board=a.player_steps
 check(m.rover.riding and not m.body_visual.visible and m.avatar.collision_layer==0 and m.avatar.collision_mask==0 and not m.jump_btn.visible and m.audio.player_driving,"board with actual button")
 await frames(hz)
 check(m.offer_btn.text=="Bajar del rover" and m.arm.spring_length>=5.0,"driving HUD and camera")
 a._notification(NOTIFICATION_APPLICATION_PAUSED)
 m._notification(NOTIFICATION_APPLICATION_PAUSED)
 var pause_pos:Vector3=m.rover.position
 Input.action_press("forward")
 await frames(hz)
 Input.action_release("forward")
 check(m.rover.riding and m.rover.position.distance_to(pause_pos)<.02 and m.rover_input_suspended,"focus pause suppresses driving even with held input")
 check(a.suspended and not f.motor.playing and not f.rolling.playing and f.motor_gain==0 and f.roll_gain==0,"pause stops both actual voices")
 m._notification(NOTIFICATION_APPLICATION_RESUMED)
 a._notification(NOTIFICATION_APPLICATION_RESUMED)
 check(not m.rover_input_suspended,"focus resume restores controls")
 var initial:Vector3=m.rover.global_position
 await drive(Vector2(1,0),1.65)
 check(m.rover.position.x>initial.x+3.0,"actual acceleration and east movement")
 check(f.motor_gain<.01 and f.roll_gain<.01 and not f.motor.playing and not f.rolling.playing,"park after braking fades to silence")
 # Direct preference control and playback gating on current actual movement.
 # No altered physical movement: isolated presentation API exercise while parked.
 a.set_mode(0,false)
 check(not f.motor.playing and not f.rolling.playing and f.motor_gain==0 and f.roll_gain==0,"mute immediately stops both loops")
 a.set_mode(1,false)
 check(a.mode==1,"quiet preference preserved")
 a.set_mode(2,false)
 enforce_smoothing=false
 await frames(2)
 enforce_smoothing=true
 var after_east:Vector3=m.rover.position
 await drive(Vector2(0,1),2.0)
 check(m.rover.position.z>after_east.z+2.0,"actual steering and south movement")
 check(driven>5.0 and max_speed>3.0,"meaningful driving")
 # Push toward the southern practice boundary; no teleport or boundary crossing.
 await drive(Vector2(0,1),3.0)
 check(m.rover.position.z<=m.rover.DRIVE_MAX.y+.10,"bounded east area")
 # Reverse safely away from the limit.
 var south:float=m.rover.position.z
 await drive(Vector2(0,-1),1.6)
 check(m.rover.position.z<south-1.0 and m.rover.can_exit(m.avatar),"reverse and safe exit")
 var parked:Vector3=m.rover.position
 check(m.offer_btn.text=="Bajar del rover" and not m.offer_btn.disabled,"exit button when stopped")
 await button_click();await frames(hz)
 check(not m.rover.riding and m.body_visual.visible and m.avatar.collision_layer==2 and m.avatar.collision_mask==5 and m.avatar.is_on_floor() and not m.audio.player_driving and m.jump_btn.visible,"restored actor and controls")
 check(m.avatar.position.distance_to(parked)<2.0 and m.rover.position.distance_to(parked)<.03,"exit adjacent to parked rover")
 check(m.credits==credits and m.pilot_state.state==snap and FileAccess.get_file_as_bytes(path)==saved,"session-local driving leaves save bytes unchanged")
 check(f.motor_gain==0 and f.roll_gain==0 and not f.motor.playing and not f.rolling.playing,"dismount silent")
 check(motor_peak>.6 and roll_peak>.5 and forward_samples>hz and reverse_samples>10 and quiet_samples>hz and audio_samples>hz*3,"meaningful forward/reverse/quiet physical samples")
 # Test focus and mute mid-motion on presentation state without touching the player
 # or claiming a physical phone audio measurement.
 f.step_sources(1.0,4.5,4.5,true,2,true)
 check(f.motor_gain>0 and f.roll_gain>0 and f.motor.playing and f.rolling.playing,"dummy audio dispatch")
 a._notification(NOTIFICATION_APPLICATION_FOCUS_OUT)
 check(a.suspended and not f.motor.playing and not f.rolling.playing and f.motor_gain==0 and f.roll_gain==0,"mid-sound focus loss immediate stop")
 a._notification(NOTIFICATION_APPLICATION_FOCUS_IN)
 f.step_sources(1.0,4.5,-4.5,true,1,true)
 check(f.reverse and f.motor.playing and f.rolling.playing,"dummy reverse/quiet dispatch")
 var quiet_db:float=f.motor.volume_db
 f.step_sources(1.0,4.5,-4.5,true,2,true)
 check(f.motor.volume_db>quiet_db+4.8,"quiet vs normal volume")
 a.set_mode(0,false)
 check(not f.motor.playing and not f.rolling.playing and f.motor_gain==0 and f.roll_gain==0,"mid-sound mute immediate stop")
 print("PASS V49 rover spatial audio ",hz," Hz ",checks," checks; route ",walked,"m foot + ",driven,"m driven; ",audio_samples," actual audio samples, forward ",forward_samples,", reverse ",reverse_samples,", quiet ",quiet_samples,", max gains ",motor_peak,"/",roll_peak,"; dummy playback only, no handset acoustics/FPS")
 root.remove_child(m);m.free()
 for suffix in ["",".bak"]:DirAccess.remove_absolute(path+suffix)
 quit(0)
