extends SceneTree
const State=preload("res://scripts/synthetic_state.gd")
const LocalSave=preload("res://scripts/aurora_local_save.gd")
var m
var folder:=""
func _initialize():call_deferred("run")
func check(ok:bool,msg:String):
 if not ok: push_error(msg);quit(1);assert(ok,msg)
func frames(n:int):
 for i in range(n):await physics_frame
func walk_until(action:String,condition:Callable,max_frames:=250):
 Input.action_press(action)
 var reached:=false
 for i in range(max_frames):
  await physics_frame
  if condition.call():reached=true;break
 Input.action_release(action)
 await frames(12)
 check(reached,"physical path not reached "+action)
func tap(b:Button,index:int):
 for pressed in [true,false]:
  var e:=InputEventScreenTouch.new()
  e.index=index;e.position=b.get_global_rect().get_center();e.pressed=pressed
  m.get_viewport().push_input(e,true)
func run():
 folder="user://echo-v5-test-"+str(Time.get_ticks_usec())
 check(DirAccess.make_dir_recursive_absolute(folder)==OK,"temporary fixture path")
 var path:=folder+"/pilot.save"
 # Real V4 format compatibility: its known keys exactly, old scanner remains.
 var prior=State.new()
 check(prior.buy_scanner(),"fixture old scanner")
 var old:Dictionary=prior.state.duplicate(true)
 old.schema_version=1;old.erase("discovery_receipt");old.erase("resources");old.erase("garden")
 var store=LocalSave.new(folder+"/v4.save")
 check(store.commit(old,prior.validate_snapshot),"valid V4 checkpoint")
 var migrated=State.new();migrated.enable_local_save(folder+"/v4.save")
 check(migrated.state.schema_version==3 and migrated.state.credits==65 and migrated.state.gear==["scanner"] and migrated.state.resources.lumina_seed==0 and not migrated.buy_scanner(),"lossless V4 migration")
 check(migrated.scan_echo(State.ECHO_ID,Vector2(0,27),true,true) and migrated.state.credits==77 and migrated.state.xp==15,"new discovery persists after V4 migration")
 var migrated_again=State.new();migrated_again.enable_local_save(folder+"/v4.save")
 check(migrated_again.state==migrated.state and not migrated_again.scan_echo(State.ECHO_ID,Vector2(0,27),true,true),"migration persists one discovery")
 m=load("res://main.tscn").instantiate();m.local_save_test_path=path;root.add_child(m)
 await frames(32)
 check(m.echo.name=="LuminaEcho" and m.echo.visual.visible and m.echo_distance()>7.0,"visible real local discovery mesh, outside range")
 check(not m.interact_primary() and not m.pilot_state.scan_echo(State.ECHO_ID,Vector2(0,27),true,true),"no scanner no reward")
 await walk_until("forward",func():return m.trade_range())
 check(m.trade_range() and m.inside_market(),"actual physical market")
 tap(m.offer_btn,12);check(m.offer_open and m.credits==180,"actual touch purchase offer")
 tap(m.confirm_btn,13);check(m.credits==65 and m.receipts==1,"one paid scanner")
 check(not m.scan_ready() and not m.interact_primary(),"inside blocked, no speculative scan")
 await walk_until("back",func():return m.avatar.position.x<4.9)
 check(not m.inside_market() and not m.scan_ready(),"outside door still out of range")
 await walk_until("back",func():return m.scan_ready())
 check(m.echo_distance()<=7 and m.echo_line_clear() and m.walked_exit and m.offer_btn.text=="Escanear eco" and m.offer_btn.visible,"real movement outside reveals contextual scan")
 check(not m.pilot_state.scan_echo("wrong_id",Vector2(0,27),true,true) and not m.pilot_state.scan_echo(State.ECHO_ID,Vector2(0,27),true,false) and not m.pilot_state.scan_echo(State.ECHO_ID,Vector2(INF,27),true,true),"wrong/occluded/non-finite scan rejected")
 tap(m.offer_btn,14)
 check(m.audio.purchase_events==1 and m.audio.scan_events==1 and m.credits==77 and m.receipts==2 and m.pilot_state.state.xp==15 and m.pilot_state.state.resources.lumina_seed==1 and m.echo.recorded and not m.echo.visual.visible,"physical touch scan actual reward once and depleted visual")
 check(not m.interact_primary() and not m.pilot_state.scan_echo(State.ECHO_ID,Vector2(0,27),true,true),"duplicate scan rejected")
 check(m.audio.scan_events==1,"no duplicate scan sound")
 var receipt:Dictionary=m.pilot_state.state.discovery_receipt.duplicate(true)
 check(Vector2(receipt.x,receipt.z).distance_to(State.ECHO_POINT)<=7.0,"receipt recorded actual position")
 root.remove_child(m);m.free()
 m=load("res://main.tscn").instantiate();m.local_save_test_path=path;root.add_child(m)
 await frames(34)
 check(m.credits==77 and m.receipts==2 and m.pilot_state.state.xp==15 and m.pilot_state.state.resources.lumina_seed==1 and not m.echo.visual.visible and not m.scan_ready(),"actual new scene reload persisted unique reward")
 root.remove_child(m);m.free()
 for prefix in ["pilot.save","v4.save"]:
  for suffix in ["",".bak",".tmp",".bak.tmp"]:
   if FileAccess.file_exists(folder+"/"+prefix+suffix):DirAccess.remove_absolute(folder+"/"+prefix+suffix)
 DirAccess.remove_absolute(folder)
 print("PASS V4 save migration and physical Android touch scanner loop: one 115 purchase, 12 Vélix/15 XP/1 seed echo, grounded line-of-sight, depleted after reload")
 quit(0)
