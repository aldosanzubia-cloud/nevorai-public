extends SceneTree
var m
func _initialize():call_deferred("run")
func frames(n:int):
 for i in range(n):await physics_frame
func expect(ok:bool,msg:String):
 if not ok:push_error(msg);quit(1);assert(ok,msg)
func walk_until(action:String,condition:Callable,limit:=220):
 Input.action_press(action)
 var hit=false
 for i in range(limit):
  await physics_frame
  if condition.call():hit=true;break
 Input.action_release(action)
 await frames(16)
 expect(hit,"physical route: "+action)
func tap(p:Vector2,k:int):
 var e:=InputEventScreenTouch.new()
 e.position=p;e.index=k;e.pressed=true
 m._input(e)
 e.pressed=false
 m._input(e)
func run():
 m=load("res://main.tscn").instantiate()
 root.add_child(m)
 await frames(35)
 var a=m.audio
 var w=m.weather
 expect(is_instance_valid(a) and a.mode==2,"deterministic V5 audio fixture")
 expect(a.get_child_count()==5,"exactly five bounded positional voices")
 for p in a.get_children():
  expect(p is AudioStreamPlayer3D and p.max_polyphony==1,"all voices spatial and bounded")
 expect(a._rain_open.stream.loop_mode==AudioStreamWAV.LOOP_FORWARD and absf(a._rain_open.stream.get_length()-8.0)<.01,"eight-second real loop")
 w.set_process(false);w.apply_phase(0)
 var still:int=a.player_steps
 await frames(20)
 expect(a.player_steps==still and a._open_gain==0.0 and a._shelter_gain==0.0,"stationary clear")
 await walk_until("right",func():return m.avatar.position.z>27.25)
 expect(a.surface_steps.dry>=1,"physical dry street steps")
 await walk_until("back",func():return m.avatar.position.x<3.25)
 await walk_until("left",func():return m.avatar.position.z<26.15)
 await frames(10)
 expect(absf(m.avatar.position.z-25.96)<.9,"aligned real door")
 still=a.player_steps
 m.jump_btn.pressed.emit()
 await frames(10)
 expect(not m.avatar.is_on_floor(),"jump in air")
 await frames(58)
 expect(a.player_steps==still,"no footfall airborne/stationary")
 w.apply_phase(36)
 await frames(34)
 expect(a._open_gain>.8 and a._shelter_gain<.01,"outdoor storm raises open rain")
 var viewport_size:Vector2=m.get_viewport().get_visible_rect().size
 var e:=InputEventScreenTouch.new()
 e.position=Vector2(viewport_size.x*.2,viewport_size.y*.80);e.index=3;e.pressed=true
 m._input(e)
 var drag:=InputEventScreenDrag.new()
 drag.index=3;drag.position=e.position+Vector2(0,-70);drag.relative=Vector2(0,-70)
 m._input(drag)
 var reached:=false
 for i in range(220):
  await physics_frame
  if m.trade_range():reached=true;break
 e.pressed=false;m._input(e)
 await frames(40)
 expect(reached and m.inside_market(),"physical door/cashier touch")
 expect(a.surface_steps.wet>=1 and a.surface_steps.interior>=1,"wet and floor types reached in real traversal")
 expect(a._open_gain<.01 and a._shelter_gain>.30,"shelter crossfade")
 expect(a.resident_steps>0,"Sair physical motion triggered spatial feet")
 expect(m.credits==180 and m.receipts==0 and a.purchase_events==0,"audio never charges")
 m.offer_btn.pressed.emit();m.cancel_btn.pressed.emit()
 expect(a.purchase_events==0 and m.credits==180,"cancel silent")
 m.offer_btn.pressed.emit();m.confirm_btn.pressed.emit()
 expect(a.purchase_events==1 and m.credits==65 and m.receipts==1,"one successful receipt effect")
 expect(not m.confirm_trade() and a.purchase_events==1,"duplicate refused and no second effect")
 a.play_scan() # direct device module dispatch; V5 scan caller implemented by root.
 expect(a.scan_events==1 and a._device.stream==a.SCAN,"scan effect dispatches own nonmusical sweep")
 var q=m.quality.audio_button
 expect(is_instance_valid(q) and q.text=="Sonido · Normal","level button")
 tap(m.quality.menu_button.get_global_rect().get_center(),16)
 await frames(3)
 tap(q.get_global_rect().get_center(),17)
 expect(a.mode==0 and q.text=="Sonido · Silencio","direct touch mute")
 for p in a.get_children():expect(not p.playing,"muted voices stop")
 tap(q.get_global_rect().get_center(),18)
 expect(a.mode==1 and q.text=="Sonido · Suave","touch soft gain")
 tap(q.get_global_rect().get_center(),19)
 expect(a.mode==2,"touch normal gain")
 a._notification(Node.NOTIFICATION_APPLICATION_FOCUS_OUT)
 await frames(20)
 expect(a.suspended and a._open_gain==0.0,"suspend stops ambient")
 for p in a.get_children():expect(not p.playing,"focus out stops all voices")
 a._notification(Node.NOTIFICATION_APPLICATION_FOCUS_IN)
 await frames(20)
 expect(not a.suspended and a._shelter_gain>.30,"resume recomputes current shelter")
 await walk_until("back",func():return m.avatar.position.x<4.9)
 await frames(34)
 expect(not m.inside_market() and a._open_gain>.85 and a._shelter_gain<.01,"exit resumes open rain")
 expect(m.avatar.is_on_floor() and m.credits==65 and m.receipts==1,"route preserved")
 print("PASS original spatial foley physical route; dry/wet/interior steps ",a.surface_steps,"; Sair ",a.resident_steps,"; one purchase/scan; quiet, shelter, mute, focus, ledger preserved. Headless dispatch only, not handset acoustics.")
 var tmp:="user://aurora_audio_pref_test_%d.cfg" % OS.get_process_id()
 a._path=tmp
 expect(a.set_mode(1,true) and a.read_preference()==1,"local sound preference stores and reloads one int")
 var cfg:=ConfigFile.new()
 expect(cfg.load(tmp)==OK and cfg.get_sections()==PackedStringArray(["sound"]) and cfg.get_section_keys("sound")==PackedStringArray(["mode"]),"no extra audio telemetry/preferences")
 cfg.set_value("sound","mode",1000);cfg.save(tmp)
 expect(a.read_preference()==2,"invalid preference safe default")
 DirAccess.remove_absolute(ProjectSettings.globalize_path(tmp))
 a._path=""
 a.set_mode(0,false)
 await frames(6)
 quit(0)
