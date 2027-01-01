extends SceneTree
## Independent integration edge cases. Synthetic logical viewport, real scene and input path.
## No handset display, FPS, or real Android orientation is claimed.
var m
var checks:=0
func _initialize():
 call_deferred("run")
func expect(ok:bool,message:String):
 checks+=1
 if not ok:
  push_error(message);quit(1);assert(ok,message)
func frames(n:int):
 for i in range(n):await physics_frame
func touch(i:int,p:Vector2,down:bool):
 var event:=InputEventScreenTouch.new()
 event.index=i;event.position=p;event.pressed=down
 m.get_viewport().push_input(event,true)
func tap(i:int,p:Vector2):
 touch(i,p,true);touch(i,p,false)
func mouse_motion(p:Vector2,delta:Vector2):
 var e:=InputEventMouseMotion.new()
 e.position=p;e.relative=delta;e.button_mask=MOUSE_BUTTON_MASK_RIGHT
 m.get_viewport().push_input(e,true)
func check_layout(v:Vector2,safe:Rect2):
 var h=m.touch_hud
 var q=m.quality
 h.apply_layout(v,safe);m.sync_quality_layout()
 h.dialogue.text="La clínica está disponible. Acércate al punto de ayuda y permanece en suelo."
 q.set_diagnostics(true);q.set_menu_open(true)
 await frames(5)
 # Use the exact renderer-format text and impact-format text, with fictional samples
 # only. The headless diagnostic guard remains unchanged.
 q._last_mean_fps=29.8;q._last_p95_ms=33.1;q._last_sample_count=240
 var stats:={"fps":29.8,"p95":33.1,"worst":1035.2,"over":123,"n":1200}
 q._impact_result={"mode":q.current_mode,"before":stats,"after":stats}
 for report in [q.format_diagnostic("gl_compatibility","opengl3"),q.format_impact(),"Impacto · mantén sitio y cámara\nMismo perfil, hasta 2 s después"]:
  for opened in [true,false]:
   q.set_menu_open(opened)
   q.diagnostics_label.text=report;q._fit_diagnostic_panel()
   await frames(5)
   var r:Rect2=q.panel.get_global_rect()
   expect(safe.encloses(r),"quality report inside safe rect "+str(v)+" "+str(r))
   expect(r.encloses(q.diagnostics_label.get_global_rect()),"complete diagnostic label inside quality rect")
   expect(not r.intersects(h.status_panel),"quality does not obscure status")
   expect(not r.intersects(h.dialogue.get_global_rect()),"quality does not obscure dialogue")
   expect(safe.encloses(h.dialogue.get_global_rect()),"dialogue remains inside safe region")
   expect(not h.dialogue.get_global_rect().intersects(h.talk_btn.get_global_rect()),"dialogue clear of action")
   expect(not r.intersects(m.phone.open_button.get_global_rect()),"quality clear of phone")
   expect(q.diagnostics_label.text==report,"no diagnostic value loss")
 q.set_menu_open(false);q.set_diagnostics(false);await frames(4)
 expect(h.dialogue.get_rect().position.is_equal_approx(h.dialogue_base.position),"closed readout restores dialogue")
 for label in ["Recoger fragmentos","Observar meteorito","Restaurar refugio","Recibir atención","Confirmar 20 Vélix","Escanear impacto","Aceptar misión"]:
  h.offer_btn.text=label;h.fit_action_text(h.offer_btn)
  var b:Button=h.offer_btn
  var font:Font=b.get_theme_font("font");var f:int=b.get_theme_font_size("font_size")
  var sb:StyleBox=b.get_theme_stylebox("normal")
  expect(font.get_string_size(label,HORIZONTAL_ALIGNMENT_LEFT,-1,f).x<=b.size.x-sb.get_content_margin(SIDE_LEFT)-sb.get_content_margin(SIDE_RIGHT),"complete action phrase "+label+" @"+str(v))
func run():
 m=load("res://main.tscn").instantiate();root.add_child(m);await frames(30)
 var h=m.touch_hud
 var q=m.quality
 for fixture in [[Vector2(740,360),Rect2(18,5,704,350)],[Vector2(844,390),Rect2(22,6,800,372)],[Vector2(390,780),Rect2(0,44,390,702)],[Vector2(320,650),Rect2(0,28,320,594)]]:
  await check_layout(fixture[0],fixture[1])
 h.apply_layout(Vector2(740,360),Rect2(18,5,704,350));m.sync_quality_layout();await frames(3)
 tap(1,q.menu_button.get_global_rect().get_center());await frames(3)
 var start:int=q.current_mode
 touch(2,q.quality_button.get_global_rect().get_center(),true)
 tap(3,q.menu_button.get_global_rect().get_center());await frames(3)
 tap(4,q.menu_button.get_global_rect().get_center());await frames(3)
 touch(2,q.quality_button.get_global_rect().get_center(),false)
 expect(q.current_mode==start,"old quality held action cannot fire after close/reopen")
 touch(5,h.jump_btn.get_global_rect().get_center(),true)
 tap(6,q.menu_button.get_global_rect().get_center());await frames(3)
 touch(5,h.jump_btn.get_global_rect().get_center(),false)
 expect(not m.jump_requested,"old jump held across drawer toggle canceled")
 var yaw0:float=m.yaw
 mouse_motion(q.menu_button.get_global_rect().get_center(),Vector2(20,0))
 expect(is_equal_approx(yaw0,m.yaw),"right mouse drag over actual settings button ignored")
 mouse_motion(h.safe_rect.position+h.safe_rect.size*Vector2(.75,.45),Vector2(20,0))
 expect(not is_equal_approx(yaw0,m.yaw),"right mouse drag world still moves camera")
 yaw0=m.yaw
 # Enter actual trade-range state without touching the economy or any real save.
 m.avatar.position=Vector3(m.CASHIER.x,.19,m.CASHIER.y)
 m.avatar.velocity=Vector3.ZERO
 expect(m.open_trade(),"actual trade interaction opens")
 expect(not q.panel.visible and not q.menu_open,"trade hides quality")
 tap(7,q.menu_button.get_global_rect().get_center())
 expect(m.offer_open and not q.menu_open,"quality cannot reopen during trade")
 mouse_motion(h.safe_rect.get_center(),Vector2(20,0))
 expect(is_equal_approx(m.yaw,yaw0),"trade prevents right mouse camera")
 m.cancel_trade()
 expect(q.panel.visible and not q.menu_open,"cancel trade restores compact settings")
 expect(m.credits==180 and m.receipts==0 and m.gear.is_empty(),"no economy change")
 print("PASS adaptive_hud_review_smoke ",checks," checks · real scene, logical viewport fakes, synthetic report samples and input events")
 quit(0)
