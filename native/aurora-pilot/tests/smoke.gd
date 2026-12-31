extends SceneTree
var m
func _initialize():
 call_deferred("run")
func frames(n:int):
 for i in range(n):
  await physics_frame
func expect(ok:bool,msg:String):
 if not ok:
  push_error(msg)
  quit(1)
  assert(ok,msg)
func walk_until(action:String,condition:Callable,max_frames:=180):
 Input.action_press(action)
 var hit=false
 for i in range(max_frames):
  await physics_frame
  if condition.call():
   hit=true
   break
 Input.action_release(action)
 await frames(18)
 expect(hit,"motion target not reached: "+action)
func run():
 m=load("res://main.tscn").instantiate()
 root.add_child(m)
 await frames(30)
 expect(m.shell_loaded,"authored GLB must really load")
 expect(m.context_loaded,"real render-only street geometry must load")
 expect(m.hero_loaded,"licensed skinned hero with actual animations must load")
 expect(m.market_walls.size()==8,"exact five walls + three furniture colliders")
 expect(m.avatar.is_on_floor(),"avatar grounded")
 expect(not m.open_trade(),"outside purchase denied")
 await walk_until("right",func(): return m.avatar.position.z>27.25)
 var before=m.avatar.position.x
 Input.action_press("forward")
 await frames(60)
 Input.action_release("forward")
 await frames(18)
 expect(m.avatar.position.x>before and m.avatar.position.x<5.25,"wall collision blocks physical crossing")
 await walk_until("back",func(): return m.avatar.position.x<4.2)
 await walk_until("left",func(): return m.avatar.position.z<26.15)
 expect(abs(m.avatar.position.z-25.96)<1.0,"door alignment")
 var y0=m.avatar.position.y
 m.jump_btn.pressed.emit()
 await frames(9)
 expect(m.avatar.position.y>y0+.15,"physical jump")
 await frames(60)
 expect(m.avatar.is_on_floor(),"physical landing")
 var viewport_size=m.get_viewport().get_visible_rect().size
 var press:=InputEventScreenTouch.new()
 press.index=3
 press.position=Vector2(viewport_size.x*.2,viewport_size.y*.80)
 press.pressed=true
 m._input(press)
 var drag:=InputEventScreenDrag.new()
 drag.index=3
 drag.position=press.position+Vector2(0,-70)
 drag.relative=Vector2(0,-70)
 m._input(drag)
 var reached=false
 for i in range(180):
  await physics_frame
  if m.trade_range():
   reached=true
   break
 press.pressed=false
 m._input(press)
 await frames(18)
 expect(reached and m.walked_inside and m.trade_range(),"actual door entrance + cashier reach")
 expect(m.credits==180 and m.receipts==0,"no automatic charge")
 m.offer_btn.pressed.emit()
 expect(m.offer_open and m.credits==180,"explicit offer only")
 m.cancel_btn.pressed.emit()
 expect(not m.offer_open and m.credits==180 and m.receipts==0,"touch cancel has no charge")
 m.offer_btn.pressed.emit()
 m.confirm_btn.pressed.emit()
 expect(m.credits==65 and m.gear==["scanner"] and m.receipts==1,"one actual scanner receipt")
 expect(not m.confirm_trade() and not m.open_trade() and m.credits==65,"duplicate refused")
 await walk_until("back",func():return m.avatar.position.x<4.9)
 expect(m.walked_exit and not m.inside_market(),"physical market exit")
 Input.action_press("back")
 await frames(800)
 Input.action_release("back")
 await frames(18)
 expect(m.avatar.position.x>-24.0 and m.avatar.position.x<-23.3 and m.avatar.is_on_floor() and m.recovery_count==0,"visible perimeter blocks falling")
 press.pressed=true
 m._input(press)
 m._input(drag)
 expect(m.touch_move.length()>.5,"touch active before focus interruption")
 m._notification(Node.NOTIFICATION_APPLICATION_FOCUS_OUT)
 expect(m.touch_move==Vector2.ZERO and m.move_id<0 and m.look_id<0,"focus interruption clears controls")
 print("PASS native exact wall, jump, touch door/cashier, touch cancel, explicit 180→65/one scanner, duplicate denied, physical exit, perimeter and focus; fixture only")
 quit(0)
