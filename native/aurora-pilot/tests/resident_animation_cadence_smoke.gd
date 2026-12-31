extends SceneTree
# Deterministic sampling experiment, not graphics or handset FPS measurement.
var m
func _initialize():call_deferred("run")
func expect(ok:bool,msg:String):
 if not ok:push_error(msg);quit(1);assert(ok,msg)
func frames(n:int):
 for i in range(n):await process_frame
func observe(n:int)->Dictionary:
 var a=m.resident.animation
 var last:float=a.current_animation_position
 var elapsed:=0.0
 var changed:=0
 for i in range(n):
  await process_frame
  var now:float=a.current_animation_position
  var delta:=fposmod(now-last,a.current_animation_length)
  if delta>.00001:changed+=1
  elapsed+=delta
  last=now
 return {"changed":changed,"animation_seconds":elapsed}
func run():
 m=load("res://main.tscn").instantiate();root.add_child(m)
 await frames(30)
 var test_fps:=int(OS.get_environment("NEVORAI_CADENCE_TEST_FPS"))
 if test_fps not in [30,60]:test_fps=60
 var samples:=test_fps*2
 var r=m.resident
 expect(r.art_loaded and m.hero_loaded,"authored characters")
 # Direct fixture for sampling only. Independent physical route covers actual
 # Sair walking, purchases, return, camera movement and save contracts.
 r.set_physics_process(false)
 r.animation.play("Idle")
 r.animation.speed_scale=1.0
 r.position=Vector3(-7.5,.16,14.0)
 m.avatar.position=Vector3(14.0,.16,38.0)
 await frames(30)
 m.quality.set_mode(0,false)
 await frames(30)
 expect(r.far_idle,"both distances exceed saving threshold")
 var before:float=r.idle_pending
 var low:Dictionary=await observe(samples)
 expect(low.changed==30 and absf(low.animation_seconds+r.idle_pending-before-2.0)<.001,"15 updates/sec with exact accumulated elapsed time")
 m.quality.set_mode(1,false)
 await frames(30)
 expect(r.far_idle,"both distances exceed balanced threshold")
 before=r.idle_pending
 var balanced:Dictionary=await observe(samples)
 expect(balanced.changed==30 and absf(balanced.animation_seconds+r.idle_pending-before-2.0)<.001,"Balanced far settled idle")
 m.quality.set_mode(2,false)
 await frames(3)
 expect(not r.far_idle and r.idle_pending==0.0,"High flushes pending")
 var high:Dictionary=await observe(samples)
 expect(high.changed==samples and absf(high.animation_seconds-2.0)<.001,"High full render callback cadence")
 m.quality.set_mode(0,false)
 await frames(30)
 expect(r.far_idle,"re-enter far settled idle")
 m.avatar.position=r.position+Vector3(3,0,0)
 await frames(5)
 expect(not r.far_idle and r.idle_pending==0.0,"near player immediately restores full rate")
 var near:Dictionary=await observe(samples)
 expect(near.changed==samples and absf(near.animation_seconds-2.0)<.001,"near full cadence")
 m.avatar.position=Vector3(14.0,.16,38.0)
 await frames(30)
 expect(r.far_idle,"far idle resets when both are distant")
 # Active camera within the threshold independently of the far-away player.
 var fixture_cam:=Camera3D.new()
 root.add_child(fixture_cam)
 fixture_cam.position=r.global_position+Vector3(2,1,2)
 fixture_cam.make_current()
 await frames(3)
 expect(not r.far_idle and r.idle_pending==0.0,"near active camera immediately restores full rate even when player is far")
 m.camera.make_current()
 fixture_cam.queue_free()
 await frames(30)
 expect(r.far_idle,"far idle re-enters when camera moves out")
 r.animation.play("Walk",.18)
 await frames(30)
 expect(not r.far_idle,"Walk never throttled even across map")
 var walk:Dictionary=await observe(samples)
 expect(walk.changed==samples and absf(walk.animation_seconds-2.0)<.001,"full walking cadence")
 expect(m.animation_player.callback_mode_process!=AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL,"hero original callback mode")
 print("PASS measured advance position samples per ",samples," render callbacks: Ahorro=",low.changed," Equilibrado=",balanced.changed," Alto=",high.changed," near=",near.changed," walk=",walk.changed," exact 2s elapsed conserved; no FPS claim")
 quit(0)
