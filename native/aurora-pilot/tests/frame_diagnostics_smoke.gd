extends SceneTree

var m
func _initialize():call_deferred("run")
func expect(ok:bool,msg:String): 
 if not ok:push_error(msg);quit(1);assert(ok,msg)
func frames(n:int):
 for i in range(n):await process_frame
func touch(index:int,p:Vector2,pressed:bool):
 var e:=InputEventScreenTouch.new()
 e.index=index;e.position=p;e.pressed=pressed
 m.get_viewport().push_input(e,true)
func toggle(q,index:int):
 var p:Vector2=q.diagnostics_button.get_global_rect().get_center()
 touch(index,p,true)
 expect(m.look_id<0 and m.move_id<0,"diagnostic button does not seize camera or movement")
 touch(index,p,false)
func layout(q,h:Control,fixture:Vector2,safe:Rect2):
 h.apply_layout(fixture,safe)
 h.set_modal(false)
 h.offer_btn.visible=true;h.talk_btn.visible=true
 m.sync_quality_layout()
 await frames(3)
 var compact_rect:Rect2=q.panel.get_global_rect()
 expect(safe.encloses(compact_rect),"compact menu within safe rect "+str(fixture))
 if not q.menu_open:
  var mp:Vector2=q.menu_button.get_global_rect().get_center()
  touch(49,mp,true);touch(49,mp,false)
  await frames(3)
 expect(q.menu_open and q.diagnostics_button.is_visible_in_tree(),"expanded settings drawer shows diagnostics toggle")
 var off_rect:Rect2=q.panel.get_global_rect()
 expect(safe.encloses(off_rect),"collapsed diagnostic panel within safe rect "+str(fixture))
 toggle(q,50)
 expect(q.diagnostics_enabled and q.diagnostics_label.visible,"real direct touch toggles diagnostic")
 expect("headless" in q.diagnostics_label.text and not "FPS" in q.diagnostics_label.text,"headless actual UI explicitly unavailable")
 # Exercise the graphical label layout using representative synthetic string; never
 # displayed by a normal headless runtime and never interpreted as benchmark.
 q.diagnostics_label.text="29.9 FPS · p95 45.2 ms\nMedia local · n=240\ngl_compatibility / opengl3"
 q._fit_diagnostic_panel()
 await frames(4)
 var on_rect:Rect2=q.panel.get_global_rect()
 expect(safe.encloses(on_rect),"expanded panel within safe rect "+str(fixture))
 expect(not on_rect.intersects(h.status_panel),"no overlap with status")
 for b in [h.offer_btn,h.jump_btn,h.talk_btn]:
  expect(not on_rect.intersects(b.get_global_rect()),"no overlap with gameplay action "+b.text+" fixture "+str(fixture)+" panel "+str(on_rect)+" action "+str(b.get_global_rect()))
 expect(q.diagnostics_label.get_global_rect().size.y>=16.0,"readout has visible height")
 expect(on_rect.encloses(q.diagnostics_label.get_global_rect()),"readout fits panel")
 toggle(q,51)
 await frames(4)
 expect(not q.diagnostics_enabled and not q.diagnostics_label.visible and q.diagnostics_label.text.is_empty(),"toggle off hides all metrics")
 var shrunk:Rect2=q.panel.get_global_rect()
 expect(shrunk.size.y<=off_rect.size.y+.1 and shrunk.size.y<on_rect.size.y-.1,"collapsed panel releases former diagnostic touch region")
 var mp_close:Vector2=q.menu_button.get_global_rect().get_center()
 touch(52,mp_close,true);touch(52,mp_close,false)
 await frames(3)
 expect(not q.menu_open and q.panel.get_global_rect().size.y<=compact_rect.size.y+.1,"re-collapsing drawer restores compact icon footprint")
 return

func run():
 m=load("res://main.tscn").instantiate();root.add_child(m)
 await frames(6)
 var q=m.quality
 expect(not q.diagnostics_enabled and q._frame_samples.is_empty(),"disabled default")
 q._process(.2);expect(q._previous_frame_usec<0 and q._frame_samples.is_empty(),"disabled process does not sample")
 q.set_diagnostics(true)
 q._process(.2);expect(q._previous_frame_usec<0 and q._frame_samples.is_empty(),"headless process never samples")
 expect("headless" in q.diagnostic_text() and not "FPS" in q.diagnostic_text(),"headless cannot expose synthetic numbers")
 var t:=1000000
 expect(not q._observe_frame(t),"first callback anchors without sample")
 for i in range(20):
  t+=30000;q._observe_frame(t)
 for i in range(2):
  t+=200000;q._observe_frame(t)
 expect(q._last_sample_count==22,"22 actual wall-clock intervals, includes stalls")
 expect(is_equal_approx(q._last_p95_ms,200.0),"p95 includes stall (not clamped simulation delta)")
 expect(is_equal_approx(q._last_mean_fps,22.0),"mean rate based on same window")
 expect("22.0 FPS" in q.format_diagnostic("gl_compatibility","opengl3") and "p95 200.0 ms" in q.format_diagnostic("gl_compatibility","opengl3") and "n=22" in q.format_diagnostic("gl_compatibility","opengl3"),"formatted snapshot conveys rate, p95, count")
 expect("headless" in q.diagnostic_text(),"test synthetic values never leak to actual headless UI")
 var before:int=q._frame_samples.size()
 expect(not q._observe_frame(t) and q._frame_samples.size()==before,"duplicate timestamp ignored")
 for i in range(600):
  t+=16000;q._observe_frame(t)
 expect(q._frame_samples.size()==q.FRAME_WINDOW_MAX and q._last_sample_count==q.FRAME_WINDOW_MAX,"bounded rolling window")
 q._observe_frame(t-1)
 expect(q._frame_samples.is_empty() and q._last_sample_count==0,"backward synthetic clock resets")
 q._observe_frame(t+17000)
 q._notification(Node.NOTIFICATION_APPLICATION_FOCUS_OUT)
 expect(not q._diag_focused and q._frame_samples.is_empty() and q._last_sample_count==0 and q._previous_frame_usec==-1,"focus out clears evidence")
 q._notification(Node.NOTIFICATION_APPLICATION_FOCUS_IN)
 expect(q._diag_focused and q._previous_frame_usec==-1,"focus in anchors anew")
 q._observe_frame(t+100000000)
 expect(q._frame_samples.is_empty(),"new first anchor excludes suspended gap")
 q._observe_frame(t+100017000)
 q._notification(Node.NOTIFICATION_APPLICATION_PAUSED)
 expect(q._diag_paused and q._frame_samples.is_empty(),"pause clears")
 q._notification(Node.NOTIFICATION_APPLICATION_RESUMED)
 expect(not q._diag_paused and q._previous_frame_usec==-1,"resume clears timing anchor")
 q._observe_frame(t+200000000);q._observe_frame(t+200017000)
 q.set_mode(q.Preset.HIGH,false)
 expect(q._frame_samples.is_empty() and q._last_sample_count==0,"quality change resets window for honest per-preset measurement")
 q.set_mode(q.Preset.BALANCED,false)
 q.set_diagnostics(false)
 await frames(3)
 for pair in [[Vector2(1280,720),Rect2(0,0,1280,720)],[Vector2(844,390),Rect2(22,6,800,372)],[Vector2(932,430),Rect2(25,0,882,412)],[Vector2(740,360),Rect2(18,5,704,350)]]:
  await layout(q,m.touch_hud,pair[0],pair[1])
 expect(m.credits==180 and m.receipts==0 and m.gear.is_empty(),"no gameplay state change")
 print("PASS Android diagnostic: monotonic wall-clock stalls, p95=200ms / mean=22fps synthetic, count 22, bounded window 240, lifecycle and quality reset, headless unavailable, touch toggle, four landscape safe areas, no input/layout overlap or save changes. No real device FPS claim.")
 quit(0)
