extends SceneTree
var m
func _initialize():call_deferred("run")
func check(ok:bool,msg:String):
 if not ok:push_error(msg);quit(1);assert(ok,msg)
func frames(n:int):
 for i in range(n):await process_frame
func touch(index:int,p:Vector2,pressed:bool):
 var e:=InputEventScreenTouch.new();e.index=index;e.position=p;e.pressed=pressed
 m.get_viewport().push_input(e,true)
func baseline(q,t:int)->int:
 q._observe_frame(t)
 for i in range(125):
  t+=16000;q._observe_frame(t)
 return t
func gate(q):
 var t:=baseline(q,6000000000)
 q._mark_impact(t+4000)
 q._impact_committed=true
 t+=180000;q._observe_frame(t)
 for i in range(115):
  t+=16000;q._observe_frame(t)
 check(not q._impact_result.is_empty(),"pinned completed")
 var a:Dictionary=q._impact_result.before
 var b:Dictionary=q._impact_result.after
 check(a.n==125 and absf(a.fps-62.5)<.001 and a.p95==16.0 and a.worst==16.0 and a.over==0,"exact reference")
 check(b.n==115 and b.worst==180.0 and b.over==1 and b.p95==16.0 and absf(b.fps-115000.0/2004.0)<.001,"cross-marker hitch preserved in event windows")
 var pinned:Dictionary=q._impact_result.duplicate(true)
 for i in range(400):
  t+=16000;q._observe_frame(t)
 check(q._impact_result==pinned and q._frame_samples.size()==240,"rolling window never erases pinned impact")
 check("headless" in q.diagnostic_text() and not "FPS" in q.diagnostic_text(),"normal headless cannot display synthetic measurements")
 return
func layout(q,h:Control,fixture:Vector2,safe:Rect2):
 h.apply_layout(fixture,safe)
 h.set_modal(false)
 h.offer_btn.visible=true;h.talk_btn.visible=true
 m.sync_quality_layout()
 await frames(3)
 q.diagnostics_label.text=q.format_impact()
 q._fit_diagnostic_panel()
 await frames(4)
 var r:Rect2=q.panel.get_global_rect()
 check(safe.encloses(r),"pinned panel safe "+str(fixture)+" rect "+str(r))
 check(not r.intersects(h.status_panel),"no status overlap")
 for b in [h.offer_btn,h.jump_btn,h.talk_btn]:
  check(not r.intersects(b.get_global_rect()),"no gameplay button overlap "+b.text+" "+str(fixture))
 check(r.encloses(q.diagnostics_label.get_global_rect()),"readout enclosed")
func run():
 m=load("res://main.tscn").instantiate();root.add_child(m)
 await frames(5)
 var q=m.quality
 check(m.meteorite.impact_diagnostics==q,"actual native event is linked to opt-in diagnostics")
 check(not q.diagnostics_enabled and q._impact_recent.is_empty(),"opt-in disabled default")
 q.set_diagnostics(true)
 q.arm_impact_diagnostics();q.begin_impact_diagnostics();q.commit_impact_diagnostics();q._process(.1)
 check(not q._impact_armed and q._impact_result.is_empty() and q._impact_recent.is_empty(),"headless hooks no capture")
 gate(q)
 for pair in [[Vector2(1280,720),Rect2(0,0,1280,720)],[Vector2(844,390),Rect2(22,6,800,372)],[Vector2(932,430),Rect2(25,0,882,412)],[Vector2(740,360),Rect2(18,5,704,350)]]:
  await layout(q,m.touch_hud,pair[0],pair[1])
 q.set_mode(q.Preset.HIGH,false)
 check(q._impact_result.is_empty() and q._impact_recent.is_empty(),"profile invalidation")
 gate(q)
 q._notification(Node.NOTIFICATION_APPLICATION_FOCUS_OUT)
 check(q._impact_result.is_empty() and q._impact_recent.is_empty(),"focus loss invalidation")
 q._notification(Node.NOTIFICATION_APPLICATION_FOCUS_IN)
 gate(q)
 q._notification(Node.NOTIFICATION_APPLICATION_PAUSED)
 check(q._impact_result.is_empty() and q._impact_recent.is_empty(),"pause invalidation")
 q._notification(Node.NOTIFICATION_APPLICATION_RESUMED)
 gate(q)
 q.set_diagnostics(false)
 check(q._impact_result.is_empty() and q._impact_recent.is_empty(),"opt-in off invalidation")
 q.set_diagnostics(true)
 q._observe_frame(9000000000);q._observe_frame(9000016000)
 q._mark_impact(9000020000)
 check(q._impact_marker_usec<0 and "faltó" in q._impact_notice,"insufficient reference no numbers")
 check(not m.pilot_state.state.has("meteorite"),"diagnostic test cannot change game state or create receipt")
 print("PASS impact diagnostic synthetic windows beyond 32-bit ticks, crossing 180ms hitch retained, reference/event count and p95/worst/over33 exact, pinned unaffected by rolling, four safe landscape layouts and reset/guards, headless unavailable")
 quit(0)
