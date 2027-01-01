extends SceneTree
## V43 independent of the historical scripted path: physical touch traversal
## from unchanged spawn into and out of the new district, with solid edges.
var m
var hz:=60
var travelled:=0.0
var checks:=0
var samples:=0
var inside_samples:=0
func _initialize():
 var args:=OS.get_cmdline_user_args()
 if not args.is_empty():hz=clampi(int(args[0]),30,60)
 Engine.physics_ticks_per_second=hz
 call_deferred("run")
func check(ok:bool,msg:String):
 checks+=1
 if not ok:push_error(msg);quit(1);assert(ok,msg)
func step():
 var p:Vector3=m.avatar.position
 await physics_frame
 var q:Vector3=m.avatar.position
 var d:=Vector2(q.x-p.x,q.z-p.z).length()
 check(d<.25 and q.y>-1.2 and m.recovery_count==0,"continuous, no falling")
 travelled+=d;samples+=1
 if q.x>24.1:
  inside_samples+=1
  check(q.x<44.0 and q.z>30.0 and q.z<55.0,"player inside actual pocket")
func frames(n:int):
 for i in range(n):await step()
func touch(i:int,p:Vector2,pressed:bool):
 var e:=InputEventScreenTouch.new();e.index=i;e.position=p;e.pressed=pressed;m.get_viewport().push_input(e,true)
func drag(i:int,p:Vector2,d:Vector2):
 var e:=InputEventScreenDrag.new();e.index=i;e.position=p;e.relative=d;m.get_viewport().push_input(e,true)
func stick(dir:Vector2,end:Callable,block:=false):
 var h:Control=m.touch_hud
 var p:Vector2=h.safe_rect.position+h.safe_rect.size*Vector2(.20,.82);var d:Vector2=dir*70.0*h.scale_ui
 touch(12,p,true);drag(12,p+d,d)
 check(m.move_id==12 and m.touch_move.length()>.8,"actual screen joystick")
 var found:=false
 for i in range(hz*(2 if block else 25)):
  await step()
  if end.call():found=true;break
 touch(12,p+d,false);await frames(ceili(hz*.25))
 check((not block and found or block and not found) and m.avatar.is_on_floor() and m.move_id<0,"physical milestone or boundary reached "+str(m.avatar.position))
func walk_x(x:float):
 var plus:bool=x>m.avatar.position.x
 await stick(Vector2(0,-1 if plus else 1),func():return m.avatar.position.x>=x if plus else m.avatar.position.x<=x)
func walk_z(z:float):
 var plus:bool=z>m.avatar.position.z
 await stick(Vector2(1 if plus else -1,0),func():return m.avatar.position.z>=z if plus else m.avatar.position.z<=z)
func run():
 var path:="user://v43_pocket_touch_"+str(Time.get_ticks_usec())+".save"
 m=load("res://main.tscn").instantiate();m.local_save_test_path=path;root.add_child(m);await frames(36)
 check(m.expansion.east_pocket_enabled,"validated connected east pocket")
 m.weather.set_process(false);m.weather.apply_phase(0)
 var state:Dictionary=m.pilot_state.state.duplicate(true)
 var had_save:=FileAccess.file_exists(path)
 var old_bytes:=FileAccess.get_file_as_bytes(path) if had_save else PackedByteArray()
 await walk_x(0.0)
 await walk_z(44.0)
 await walk_x(42.0)
 check(m.region_name()=="Lúmina · Nueva zona urbana","real contextual district HUD")
 # Push against actual outer east boundary then navigate around all three edges.
 await stick(Vector2(0,-1),func():return m.avatar.position.x>=44.0,true)
 check(m.avatar.position.x>43.4,"far east physically contained")
 await walk_z(31.7)
 await stick(Vector2(-1,0),func():return m.avatar.position.z<=30.0,true)
 check(m.avatar.position.z<30.6,"north pocket physically contained")
 await walk_z(53.0)
 await stick(Vector2(1,0),func():return m.avatar.position.z>=55.0,true)
 check(m.avatar.position.z>54.4,"south pocket physically contained")
 await walk_z(44.0)
 await walk_x(0.0)
 await walk_z(38.0)
 check(m.region_name()!="Lúmina · Nueva zona urbana" and m.avatar.is_on_floor(),"return to unchanged original district")
 # Natural simulation continues during the 160m walk: Sair purchases
 # supplies with his own funds and returns. No player or other ledger change.
 var evolved:Dictionary=m.pilot_state.state.duplicate(true)
 var before_player:=state.duplicate(true)
 var after_player:=evolved.duplicate(true)
 for k in ["local_market_stock","residents"]:
  before_player.erase(k);after_player.erase(k)
 check(before_player==after_player,"all non-resident state and player ledger unchanged")
 var sair:Dictionary=m.pilot_state.resident_snapshot()
 check(sair.goal=="rest" and sair.revision==2 and sair.funds==27 and sair.supply==52 and sair.market_receipt.paid==13 and sair.market_receipt.provisions==52,"unchanged Sair autonomous purchase and return")
 check(is_equal_approx(evolved.local_market_stock,79.98375),"only original Sair market stock delta")
 check(FileAccess.file_exists(path),"natural resident tick saved")
 var evolved_bytes:=FileAccess.get_file_as_bytes(path)
 check(not had_save or evolved_bytes!=old_bytes,"natural tick persisted normally")
 check(inside_samples>hz*10 and travelled>95.0,"substantial real touch walk")
 print("PASS V43 east pocket ",hz," Hz ",checks," checks, ",samples," frames, ",inside_samples," samples inside new zone, ",travelled," m actual touch; no handset FPS")
 root.remove_child(m);m.free()
 m=load("res://main.tscn").instantiate();m.local_save_test_path=path;root.add_child(m)
 await frames(15)
 check(m.pilot_state.state==evolved and FileAccess.get_file_as_bytes(path)==evolved_bytes,"byte-exact evolved save reload")
 root.remove_child(m);m.free()
 for suffix in ["",".bak"]:DirAccess.remove_absolute(path+suffix)
 quit(0)
