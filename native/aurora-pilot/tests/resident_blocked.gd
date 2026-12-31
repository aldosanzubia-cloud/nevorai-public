extends SceneTree
var m
func _initialize():call_deferred("run")
func wait_frames(n:int):
 for i in range(n):await physics_frame
func expect(ok:bool,msg:String):
 if not ok:push_error(msg);quit(1);assert(ok,msg)
func walk_until(action:String,condition:Callable):
 Input.action_press(action)
 var hit=false
 for i in range(90):
  await physics_frame
  if condition.call():hit=true;break
 Input.action_release(action)
 await wait_frames(18)
 expect(hit,"player physical target: "+action)
func run():
 m=load("res://main.tscn").instantiate();root.add_child(m)
 await wait_frames(12)
 var n=m.resident;var state=m.pilot_state
 var before=JSON.stringify(state.state)
 expect(not state.resident_purchase(n.ID,Vector2(4.15,25.2),false),"ungrounded exact market point denied")
 expect(not state.resident_purchase("wrong",Vector2(4.15,25.2),true),"identity denied")
 expect(not state.resident_purchase(n.ID,Vector2(NAN,25.2),true),"nonfinite denied")
 expect(before==JSON.stringify(state.state),"negative calls no mutation")
 await walk_until("left",func():return m.avatar.position.z<24.97)
 await walk_until("forward",func():return m.avatar.position.x>4.0)
 var p=Vector2(m.avatar.position.x,m.avatar.position.z)
 print("physical obstruction",p,"distance",p.distance_to(n.BUY_AT))
 expect(p.distance_to(n.BUY_AT)<.40,"physical player obstructs exact service target")
 var maxstep:=0.0;var last:Vector2=n.horizontal()
 for i in range(240):
  await physics_frame
  var pos:Vector2=n.horizontal();maxstep=maxf(maxstep,pos.distance_to(last));last=pos
  expect(pos.x<4.95 and pos.y<25.35,"resident stays off door axis and inside sidewalk")
  expect(state.resident_snapshot().market_receipt==null and state.state.local_market_stock==80.0,"occupied service target delays purchase")
 await walk_until("back",func():return m.avatar.position.x<2.8)
 last=n.horizontal()
 var done=false
 for i in range(720):
  await physics_frame
  var pos:Vector2=n.horizontal();maxstep=maxf(maxstep,pos.distance_to(last));last=pos
  if state.resident_snapshot().goal=="rest":done=true;break
 expect(done and n.horizontal().distance_to(n.HOME)<.2 and maxstep<.09,"recovers route after block, physical return")
 expect(state.resident_snapshot().funds==27 and state.resident_snapshot().supply==52 and absf(state.state.local_market_stock-79.98375)<1e-8,"one verified receipt after obstruction")
 expect(m.credits==180,"player untouched")
 print("PASS actual player obstruction, no partial/early debit, resumes after clearing and returns; maxstep ",maxstep)
 quit(0)
