extends SceneTree
var m
var npc
var escort
var checks:=0
func _initialize():call_deferred("run")
func check(ok:bool,msg:String):
 checks+=1
 if not ok:push_error(msg);quit(1);assert(ok,msg)
func frames(n:int):
 for i in range(n):await physics_frame
func touch(i:int,p:Vector2,pressed:bool,canceled:=false):
 var e:=InputEventScreenTouch.new();e.index=i;e.position=p;e.pressed=pressed;e.canceled=canceled
 m.get_viewport().push_input(e,true)
func drag(i:int,p:Vector2,r:Vector2):
 var e:=InputEventScreenDrag.new();e.index=i;e.position=p;e.relative=r
 m.get_viewport().push_input(e,true)
func move_for(dir:Vector2,n:int):
 var h:Control=m.touch_hud
 var p:Vector2=h.safe_rect.position+h.safe_rect.size*Vector2(.20,.82)
 var r:Vector2=dir*70.0*h.scale_ui
 touch(40,p,true);drag(40,p+r,r)
 await frames(n)
 touch(40,p+r,false)
 await frames(2)
func button(cancelled:=false):
 var p:Vector2=m.offer_btn.get_global_rect().get_center()
 touch(41,p,true);touch(41,p,false,cancelled)
 await frames(3)
func player_pos()->Vector2:return Vector2(m.avatar.position.x,m.avatar.position.z)
func run():
 m=load("res://main.tscn").instantiate()
 m.local_save_test_path="user://v57-escort-smoke-"+str(Time.get_ticks_usec())+".save"
 root.add_child(m);await frames(20)
 escort=m.escort;npc=escort.guardian
 check(escort.phase=="idle" and not escort.marker.visible and escort.ready_action()=="","remote cannot accept")
 var start_state:Dictionary=m.pilot_state.state.duplicate(true)
 # Isolate this small physical route from the already-verified district
 # traversal. Only arrange the initial test fixture; all mission movement is
 # collision-checked and driven by real touch input.
 var p:Vector2=npc.horizontal()+Vector2(0,1.5)
 m.avatar.position=Vector3(p.x,m.expansion.ground_height(p.x,p.y)+.04,p.y)
 m.avatar.velocity=Vector3.ZERO
 await frames(12)
 check(m.avatar.is_on_floor() and npc.talk_ready() and escort.marker.visible,"local pre-offer cue")
 check(m.offer_btn.visible and m.offer_btn.text=="Escoltar a Aylin","native primary context")
 await button(true)
 check(escort.phase=="idle","canceled touch cannot accept")
 await button()
 check(escort.phase=="active" and escort.checkpoints.size()==3 and escort.marker.visible,"explicit physical mission acceptance")
 var initial:float=npc.travelled
 var seen:Dictionary={}
 var loops:=0
 while escort.phase=="active" and loops<140:
  seen[escort.checkpoint_index]=true
  var d:Vector2=escort.checkpoints[escort.checkpoint_index]-npc.horizontal()
  var heading:Vector2=d.normalized() if d.length()>.23 else (npc.horizontal()-player_pos()).normalized()
  var target:Vector2=npc.horizontal()-heading*1.8
  var offset:Vector2=target-player_pos()
  if offset.length()>.30:
   await move_for(Vector2(offset.y,-offset.x).normalized(),mini(12,maxi(3,roundi(offset.length()*12.0))))
  else:await frames(12)
  loops+=1
  check(m.avatar.position.y>-1.0 and npc.position.y>-1.0 and m.recovery_count==0,"physical route remains grounded")
 check(escort.phase=="success" and seen.size()==3,"three legs completed by touch")
 check(npc.travelled-initial>7.4 and not escort.marker.visible,"minimum travelled path; marker removed")
 # Sair independently buys at the market during elapsed simulation time.
 # Exclude only these two existing autonomous fields, not player economy.
 for key in start_state:
  if key not in ["local_market_stock","residents"]:check(m.pilot_state.state[key]==start_state[key],"preserved non-autonomous ledger field "+key)
 check(m.pilot_state.state.size()==start_state.size(),"no new save keys")
 print("PASS guardian escort: checkpoints ",seen.size(),", actual NPC path ",npc.travelled-initial," m, ",checks," checks. Session only; desktop headless, not Android FPS.")
 quit(0)
