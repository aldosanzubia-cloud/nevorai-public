extends SceneTree
const Touch=preload("res://scripts/aurora_touch_hud.gd")
var m
var jump_presses:=0
var offer_presses:=0
func _initialize():call_deferred("run")
func frames(n:int):
 for i in range(n):await physics_frame
func expect(ok:bool,msg:String):
 if not ok:
  push_error(msg)
  quit(1)
  assert(ok,msg)
func touch(i:int,p:Vector2,pressed:bool,canceled:=false):
 var e:=InputEventScreenTouch.new()
 e.index=i;e.position=p;e.pressed=pressed;e.canceled=canceled
 m.get_viewport().push_input(e,true)
func drag(i:int,p:Vector2,r:Vector2):
 var e:=InputEventScreenDrag.new()
 e.index=i;e.position=p;e.relative=r
 m.get_viewport().push_input(e,true)
func emulated_click(p:Vector2):
 for pressed in [true,false]:
  var e:=InputEventMouseButton.new()
  e.device=InputEvent.DEVICE_ID_EMULATION
  e.position=p;e.global_position=p;e.button_index=MOUSE_BUTTON_LEFT;e.pressed=pressed
  m.get_viewport().push_input(e,true)
func click(b:Button,i:int):
 var p:=b.get_global_rect().get_center()
 touch(i,p,true)
 touch(i,p,false)
func layout_test(h:Control,v:Vector2,safe:Rect2):
 h.apply_layout(v,safe)
 h.set_modal(false)
 h.offer_btn.visible=true
 h.talk_btn.visible=true
 var b:Array=[h.jump_btn,h.offer_btn,h.talk_btn]
 for a in b:
  expect(safe.encloses(a.get_global_rect()),"touch target inside safe viewport: "+str(v)+a.text)
  expect(a.size.y>=minf(safe.size.y/8.15,44.0),"adequate normalized touch target: "+str(a.size))
 for i in range(b.size()):
  for j in range(i+1,b.size()):
   expect(not b[i].get_global_rect().intersects(b[j].get_global_rect()),"no action overlap")
   expect(b[i].get_global_rect().position.x>=safe.position.x+safe.size.x*.45,"actions outside joystick region")
 expect(safe.encloses(h.status_panel),"readable status panel safe")
 m.sync_quality_layout()
 expect(safe.encloses(m.quality.panel.get_global_rect()),"quality panel inside safe logical layout")
 expect(not m.quality.panel.get_global_rect().intersects(h.status_panel),"quality and HUD must not overlap")
 expect(not h.status_panel.intersects(h.talk_btn.get_global_rect()),"status does not overlap actions")
 expect(safe.encloses(Rect2(h.idle_center-Vector2.ONE*h.joystick_radius,Vector2.ONE*h.joystick_radius*2)),"idle joystick ring safe")
 h.set_modal(true)
 expect(h.confirm_btn.visible and h.cancel_btn.visible and not h.offer_btn.visible and not h.talk_btn.visible and not h.jump_btn.visible,"purchase modal hides ordinary controls")
 expect(safe.encloses(h.confirm_btn.get_global_rect()) and safe.encloses(h.cancel_btn.get_global_rect()),"purchase buttons in safe area")
 expect(not h.confirm_btn.get_global_rect().intersects(h.cancel_btn.get_global_rect()),"purchase buttons do not overlap")
 h.set_modal(false)

func run():
 m=load("res://main.tscn").instantiate()
 root.add_child(m)
 await frames(35)
 var h:Control=m.touch_hud
 h.jump_btn.pressed.connect(func():jump_presses+=1)
 h.offer_btn.pressed.connect(func():offer_presses+=1)
 expect(m.avatar.is_on_floor(),"initial ground")
 var fixtures=[Vector2(1280,720),Vector2(844,390),Vector2(932,430)]
 layout_test(h,fixtures[0],Rect2(Vector2.ZERO,fixtures[0]))
 layout_test(h,fixtures[1],Rect2(Vector2(22,6),Vector2(800,372)))
 layout_test(h,fixtures[2],Rect2(Vector2(25,0),Vector2(882,412)))
 var mapped:=Touch.safe_area_for_canvas(Vector2(1280,720),Vector2(844,390),Rect2(Vector2(20,6),Vector2(802,372)))
 expect(mapped.position.y>0 and mapped.end.y<720 and mapped.size.x>1200,"Android safe-area mapping across letterbox")
 h.update_layout()
 m.sync_quality_layout()
 m.refresh_hud()
 var rect:Rect2=h.safe_rect
 var a:=rect.position+rect.size*Vector2(.20,.80)
 var c:=rect.position+rect.size*Vector2(.75,.44)
 var y0:float=m.avatar.position.y
 var yaw0:float=m.yaw
 touch(10,a,true)
 drag(10,a+Vector2(0,-70),Vector2(0,-70))
 expect(m.move_id==10 and h.joystick_active and m.touch_move.length()>.9,"left touch drives visible joystick")
 touch(11,c,true)
 drag(11,c+Vector2(16,0),Vector2(16,0))
 expect(m.look_id==11 and abs(m.yaw-yaw0)>.01 and m.move_id==10 and m.touch_move.length()>.9,"right look independent of held joystick")
 var j:Vector2=h.jump_btn.get_global_rect().get_center()
 touch(12,j,true)
 expect(m.move_id==10 and m.look_id==11 and h.held_actions.has(12),"third finger owns jump action, not camera")
 touch(12,j,false)
 emulated_click(j)
 expect(m.jump_requested and not h.held_actions.has(12) and jump_presses==1,"third finger jump releases once; synthetic mouse suppressed")
 await frames(9)
 expect(m.avatar.position.y>y0+.15,"actual jump while movement and look active")
 touch(11,c,false)
 expect(m.look_id<0 and m.move_id==10 and h.joystick_active,"releasing camera leaves move active")
 touch(10,a,false)
 expect(m.move_id<0 and m.touch_move==Vector2.ZERO and not h.joystick_active,"releasing move clears visual and movement")
 await frames(60)
 expect(m.avatar.is_on_floor(),"landing after multitouch")
 # UI press then release off button must not execute an action.
 touch(13,j,true)
 drag(13,j-Vector2(0,150),Vector2(0,-150))
 touch(13,j-Vector2(0,150),false)
 expect(not m.jump_requested and m.look_id<0,"dragging off action cancels, never rotates camera")
 # Cancellation and focus interrupt reset each active ID.
 touch(14,a,true)
 drag(14,a+Vector2(5,-20),Vector2(5,-20))
 touch(15,c,true)
 touch(16,j,true)
 touch(16,j,false,true)
 expect(m.move_id<0 and m.look_id<0 and not h.joystick_active and h.held_actions.is_empty(),"canceled touch clears all safely")
 touch(17,a,true);touch(18,c,true);touch(19,j,true)
 m._notification(Node.NOTIFICATION_APPLICATION_FOCUS_OUT)
 expect(m.move_id<0 and m.look_id<0 and not h.joystick_active and h.held_actions.is_empty(),"focus loss clears all held control IDs")
 # Restore the known forward-facing test heading; walk through the physical door.
 m.yaw=yaw0;m.update_look()
 # The prior nine frames of movement produce <.4m travel, still near the open doorway.
 touch(20,a,true)
 drag(20,a+Vector2(0,-70),Vector2(0,-70))
 var reached:=false
 for i in range(180):
  await physics_frame
  if m.trade_range():
   reached=true
   break
 touch(20,a,false)
 await frames(18)
 expect(reached and m.trade_range() and m.walked_inside,"physical touch route reaches actual cashier")
 expect(m.credits==180 and m.receipts==0 and h.offer_btn.visible,"contextual interaction appears only in range")
 var offer_point:Vector2=h.offer_btn.get_global_rect().get_center()
 touch(25,a,true);touch(26,c,true)
 click(h.offer_btn,21)
 emulated_click(offer_point)
 expect(m.offer_open and m.credits==180 and h.confirm_btn.visible and not h.jump_btn.visible and offer_presses==1,"direct touch offer once, no charge even emulated duplicate")
 expect(m.move_id<0 and m.look_id<0 and h.held_actions.is_empty(),"modal neutralizes held move and camera")
 click(h.cancel_btn,22)
 expect(not m.offer_open and m.credits==180 and m.receipts==0,"direct touch cancel no charge")
 click(h.offer_btn,23);click(h.confirm_btn,24)
 expect(m.credits==65 and m.receipts==1 and m.gear==["scanner"] and not h.offer_btn.visible,"explicit direct touch purchase exactly once")
 expect(not m.open_trade(),"second scanner refused")
 print("PASS Android HUD three landscape fixtures + safe-area/letterbox, three independent touch IDs, actual jump and movement, off-target/cancel/focus release, actual door→cashier and exact direct touch purchase. Synthetic headless, not phone FPS.")
 quit(0)
