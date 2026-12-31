extends SceneTree
var m
var requests:=0
var cancellations:=0
func _initialize():call_deferred("run")
func expect(ok:bool,msg:String)->void:
 if not ok:push_error(msg);quit(1);assert(ok,msg)
func frames(n:int)->void:
 for i in range(n):await physics_frame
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
 touch(i,p,true);touch(i,p,false)
func check_layout(v:Vector2,safe:Rect2):
 var h:Control=m.touch_hud
 var p:Control=m.phone
 h.apply_layout(v,safe);m.sync_quality_layout();m.refresh_hud()
 var opener:Rect2=p.open_button.get_global_rect()
 expect(safe.encloses(opener) and not h.status_panel.intersects(opener) and not h.dialogue.get_global_rect().intersects(opener) and not m.quality.panel.get_global_rect().intersects(opener),"opener safe, no HUD/quality overlap "+str(v))
 expect(not opener.intersects(Rect2(h.idle_center-Vector2.ONE*h.joystick_radius,Vector2.ONE*h.joystick_radius*2)),"opener clear joystick")
 click(p.open_button,27)
 expect(p.opened and not h.visible and not m.quality.panel.visible and not p.open_button.visible,"modal hides ordinary HUD and quality")
 expect(safe.encloses(p.panel_rect),"phone panel safe "+str(v))
 var controls:Array=[p.medical_button,p.security_button,p.close_button]
 for i in range(controls.size()):
  var b:Button=controls[i]
  expect(safe.encloses(b.get_global_rect()) and p.panel_rect.encloses(b.get_global_rect()),"phone button safe "+str(v))
  expect(b.size.y>=minf(safe.size.y/8.15,44.0),"phone targets adequate")
  for j in range(i+1,controls.size()):expect(not b.get_global_rect().intersects(controls[j].get_global_rect()),"no button overlap")
 expect(p.panel_rect.encloses(p.status.get_global_rect()),"status readable")
 click(p.close_button,28)
 expect(not p.opened and h.visible and m.quality.panel.visible,"close restores old HUD")
func run()->void:
 m=load("res://main.tscn").instantiate()
 root.add_child(m)
 await frames(30)
 var h:Control=m.touch_hud
 var p:Control=m.phone
 # UI-isolation gate: the integrated physical emergency service has its own
 # independent route test. Substitute only this test fixture receiver.
 for connection in p.aid_requested.get_connections():p.aid_requested.disconnect(connection.callable)
 for connection in p.aid_cancel_requested.get_connections():p.aid_cancel_requested.disconnect(connection.callable)
 p.aid_requested.connect(func(service:String):
  expect(service=="medical","only implemented service")
  requests+=1
  p.set_response_status("En ruta a la explanada de la clínica",true,true))
 p.aid_cancel_requested.connect(func():
  cancellations+=1
  p.set_response_status("Solicitud cancelada",false,false))
 check_layout(Vector2(1280,720),Rect2(0,0,1280,720))
 check_layout(Vector2(844,390),Rect2(22,6,800,372))
 check_layout(Vector2(932,430),Rect2(25,0,882,412))
 check_layout(Vector2(740,360),Rect2(18,5,704,350))
 h.update_layout();m.sync_quality_layout();m.refresh_hud()
 var rect:Rect2=h.safe_rect
 var left:=rect.position+rect.size*Vector2(.20,.80)
 var right:=rect.position+rect.size*Vector2(.75,.44)
 var pp:Vector2=p.open_button.get_global_rect().get_center()
 touch(1,left,true);drag(1,left-Vector2(0,70),Vector2(0,-70))
 touch(2,right,true)
 expect(m.move_id==1 and m.look_id==2 and h.joystick_active,"existing independent touches active")
 # Drag away from the phone before releasing must not open.
 touch(3,pp,true);drag(3,pp+Vector2(0,150),Vector2(0,150));touch(3,pp+Vector2(0,150),false)
 expect(not p.opened,"off-target release cancels opener")
 click(p.open_button,3)
 emulated_click(pp)
 expect(p.opened and m.move_id<0 and m.look_id<0 and m.touch_move==Vector2.ZERO and not h.joystick_active and h.held_actions.is_empty() and p.held_actions.is_empty(),"opening neutralizes existing controls")
 var yaw0:float=m.yaw
 var pos0:Vector3=m.avatar.position
 touch(1,left,false);touch(2,right,false)
 touch(4,left,true);drag(4,left-Vector2(0,70),Vector2(0,-70));touch(4,left,false)
 touch(5,right,true);drag(5,right+Vector2(70,0),Vector2(70,0));touch(5,right,false)
 Input.action_press("forward");Input.action_press("jump")
 await frames(15)
 Input.action_release("forward");Input.action_release("jump")
 expect(m.avatar.position.distance_to(pos0)<.05 and m.yaw==yaw0 and m.move_id<0 and m.look_id<0,"modal blocks movement, jump, camera and stale touch")
 click(p.security_button,6)
 expect(requests==0 and p.security_button.disabled,"unimplemented security cannot fake dispatch")
 var medical:Vector2=p.medical_button.get_global_rect().get_center()
 touch(6,medical,true);touch(7,medical,true)
 touch(6,medical,false);touch(7,medical,false)
 emulated_click(medical)
 expect(requests==1 and p.busy and p.medical_button.disabled and p.cancel_available,"simultaneous touch emits exactly one medical request")
 click(p.close_button,8);expect(p.busy and not p.opened,"status persists while phone closed")
 click(p.open_button,9);expect(p.status.text.contains("En ruta") and p.busy,"read actual response again")
 click(p.security_button,10)
 expect(cancellations==1 and not p.busy and p.security_button.disabled and p.status.text.contains("cancelada"),"one cancellation signal, returns security unavailable")
 touch(11,medical,true)
 m._notification(Node.NOTIFICATION_APPLICATION_FOCUS_OUT)
 touch(11,medical,false)
 expect(not p.opened and requests==1 and p.held_actions.is_empty() and m.move_id<0 and m.look_id<0,"focus loss closes and neutralizes, no delayed request")
 # Gameplay remains usable after closing, using actual joystick route.
 touch(12,left,true);drag(12,left-Vector2(0,70),Vector2(0,-70))
 await frames(22)
 touch(12,left,false)
 await frames(16)
 expect(m.avatar.position.distance_to(pos0)>.5 and m.move_id<0 and not p.opened,"real walking resumes")
 expect(m.credits==180 and m.receipts==0 and m.recovery_count==0,"no state mutations or paid services")
 print("PASS phone four safe-area fixtures, native touch modal neutralization/reopen/cancel, duplicate suppression, disabled unavailable security, actual movement restored; simulated signal receiver, no real calls.")
 quit(0)
