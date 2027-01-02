extends SceneTree
## Relevo: actual local scene input, two independent completed destinations, no save/reward.
var m
var hz:=60
var checks:=0
var walked:=0.0
func _initialize():
 var args:=OS.get_cmdline_user_args()
 if not args.is_empty():hz=clampi(int(args[0]),30,60)
 Engine.physics_ticks_per_second=hz
 call_deferred("run")
func check(ok:bool,msg:String):
 checks+=1
 if not ok:push_error(msg);quit(1);assert(ok,msg)
func step():
 var previous:Vector3=m.avatar.position
 await physics_frame
 var d:=Vector2(m.avatar.position.x-previous.x,m.avatar.position.z-previous.z).length()
 check(m.recovery_count==0 and m.avatar.position.y>-1.2 and d<.24,"continuous touch travel, no recovery")
 walked+=d
func frames(n:int):
 for i in range(n):await step()
func touch(p:Vector2,pressed:bool):
 var e:=InputEventScreenTouch.new();e.index=21;e.position=p;e.pressed=pressed;m.get_viewport().push_input(e,true)
func drag(p:Vector2,d:Vector2):
 var e:=InputEventScreenDrag.new();e.index=21;e.position=p;e.relative=d;m.get_viewport().push_input(e,true)
func tap(button:Button):
 check(button.visible and not button.disabled,"actual visible touch "+button.text)
 var p:Vector2=button.get_global_rect().get_center()
 touch(p,true);await physics_frame;touch(p,false)
 await frames(3)
func button_click():await tap(m.talk_btn)
func walk(target:Vector2):
 var h:Control=m.touch_hud
 var p:Vector2=h.safe_rect.position+h.safe_rect.size*Vector2(.20,.82)
 var previous:=Vector2.ZERO
 touch(p,true)
 var found:=false
 for i in range(hz*35):
  var current:=Vector2(m.avatar.position.x,m.avatar.position.z)
  var delta:=target-current
  if delta.length()<.11:
   found=true;break
  var local:=Vector3(delta.x,0,delta.y).rotated(Vector3.UP,-m.camera_rig.smoothed_yaw)
  var magnitude:=clampf(delta.length()*1.75,.40,1.0)
  var d:Vector2=Vector2(local.x,local.z).normalized()*70.0*h.scale_ui*magnitude
  drag(p+d,d-previous);previous=d
  check(m.move_id==21 and m.touch_move.length()>.12,"screen joystick captured")
  await step()
 touch(p+previous,false);await frames(ceili(hz*.35))
 check(found and m.avatar.is_on_floor() and m.move_id<0 and Vector2(m.avatar.position.x,m.avatar.position.z).distance_to(target)<.30,"walk milestone "+str(target)+" actual "+str(m.avatar.position))
func hall_target(local:Vector2)->Vector2:
 var p:Vector3=m.travel_hall.to_global(Vector3(local.x,0,local.y));return Vector2(p.x,p.z)
func observatory_target(local:Vector2)->Vector2:
 var p:Vector3=m.observatory.to_global(Vector3(local.x,0,local.y));return Vector2(p.x,p.z)
func safe_ledger()->Array:
 return [m.pilot_state.state.credits,m.pilot_state.state.xp,m.pilot_state.state.gear.duplicate(true),m.pilot_state.state.resources.duplicate(true)]
func no_mission_save(path:String):
 check(not m.pilot_state.state.has("relevo") and not FileAccess.get_file_as_string(path).contains('"relevo"'),"no Relevo persistence or new save fields")
func layout_test():
 var h:Control=m.touch_hud
 var v:Vector2=h.size;var safe:Rect2=h.safe_rect
 for fixture in [[Vector2(320,650),Rect2(0,28,320,594)],[Vector2(390,780),Rect2(0,44,390,702)],[Vector2(844,390),Rect2(22,6,800,372)]]:
  h.apply_layout(fixture[0],fixture[1]);m.sync_quality_layout();m.refresh_hud()
  check(fixture[1].encloses(h.offer_btn.get_global_rect()) and fixture[1].encloses(h.talk_btn.get_global_rect()),"new contextual actions inside safe canvas")
  check(not h.offer_btn.get_global_rect().intersects(h.talk_btn.get_global_rect()),"two native controls never overlap")
  check(not h.dialogue.get_global_rect().intersects(h.talk_btn.get_global_rect()) and fixture[1].encloses(h.dialogue.get_global_rect()),"dialogue inside, clear of actions")
  for btn:Button in [h.offer_btn,h.talk_btn]:
   var font:Font=btn.get_theme_font("font");var sz:int=btn.get_theme_font_size("font_size");var sb:StyleBox=btn.get_theme_stylebox("normal")
   check(font.get_string_size(btn.text,HORIZONTAL_ALIGNMENT_LEFT,-1,sz).x<=btn.size.x-sb.get_content_margin(SIDE_LEFT)-sb.get_content_margin(SIDE_RIGHT),"full new label fits "+btn.text)
  check(h.dialogue.get_combined_minimum_size().y<=h.dialogue.size.y+1.0,"whole dialogue fits at "+str(fixture[0])+" minimum "+str(h.dialogue.get_combined_minimum_size())+" actual "+str(h.dialogue.size))
 h.apply_layout(v,safe);m.sync_quality_layout();m.refresh_hud()
func guard_test():
 var r=m.relevo
 check(r.phase=="active" and r.receipts.is_empty(),"active report")
 var saved:=safe_ledger()
 var before:float=r.elapsed
 m.health.player_dose=40.;await frames(3)
 check(r.elapsed==before and r.phase=="active" and r.primary_action().is_empty() and "Fatiga" in m.hud.text,"health priority and clock pause")
 m.health.player_dose=0.
 await frames(3)
 check(r.elapsed>before,"resume active-time only")
 await tap(m.phone.open_button)
 check(m.phone.opened,"existing actual phone opens")
 before=r.elapsed;await frames(hz)
 check(r.elapsed==before and r.phase=="active" and r.primary_action().is_empty(),"phone pauses without cancel")
 await tap(m.phone.close_button);check(not m.phone.opened,"phone closes")
 await tap(m.quality.menu_button);check(m.quality.menu_open,"quality opens")
 before=r.elapsed;await frames(hz);check(r.elapsed==before and r.phase=="active","quality pauses")
 await tap(m.quality.menu_button);check(not m.quality.menu_open,"quality closes")
 before=r.elapsed;m.meteorite.set_physics_process(false);m.meteorite.phase="warning";await frames(3)
 check(r.elapsed==before and "meteorito" in m.hud.text.to_lower() and r.primary_action().is_empty(),"meteorito stays priority")
 m.meteorite.phase="idle";m.meteorite.set_physics_process(true)
 var prev:String=m.incursion.phase;m.incursion.phase="active"
 before=r.elapsed;r.step(.05,false,false)
 check(r.elapsed==before and r.phase=="active" and r.primary_action().is_empty(),"defense has priority")
 m.incursion.phase=prev
 prev=m.resonance.phase;m.resonance.phase="active"
 r.step(.05,false,false);check(r.elapsed==before and r.primary_action().is_empty(),"resonance priority")
 m.resonance.phase=prev
 prev=m.escort.phase;m.escort.phase="active"
 r.step(.05,false,false);check(r.elapsed==before and r.primary_action().is_empty(),"escort priority")
 m.escort.phase=prev
 prev=m.incursion.recovery.stage;m.incursion.recovery.stage="carrying"
 r.step(.05,false,false);check(r.elapsed==before and r.primary_action().is_empty(),"repair carrying priority")
 m.incursion.recovery.stage=prev
 prev=m.incursion.recovery_coop.phase;m.incursion.recovery_coop.phase="en_route"
 r.step(.05,false,false);check(r.elapsed==before and r.primary_action().is_empty(),"cooperation priority")
 m.incursion.recovery_coop.phase=prev
 m.arena_transitioning=true;r.step(.05,false,false)
 check(r.elapsed==before and r.primary_action().is_empty(),"arena transition priority")
 m.arena_transitioning=false
 r.step(.05,false,true);check(r.elapsed==before and r.phase=="active","storm no ranking pressure")
 await frames(3)
 check(r.elapsed>before and r.phase=="active" and safe_ledger()==saved,"all priorities restored, no mutation")
func approach_talia()->void:
 var talia:Node3D=m.travel_staff[0]
 for attempt in range(3):
  var local:Vector3=m.travel_hall.to_local(talia.person.global_position)
  await walk(hall_target(Vector2(local.x,4.7)))
  if talia.talk_ready():break
 check(talia.talk_ready() and m.talk_btn.text=="Hablar con Talia","actual return to station guide")

func actual_tornado_trial()->void:
 var relay=m.relevo;var wind=m.tornado
 var saved:=safe_ledger();var token:int=relay.report_serial
 await walk(wind.REFUGE)
 check(wind.shelter_choice_ready(m.avatar.global_position,m.avatar.is_on_floor()) and m.offer_btn.text==wind.REFUGE_ACTION,"idle tornado available while accepted report active")
 await tap(m.offer_btn)
 check(wind.phase=="warning" and relay.phase=="active" and relay.report_serial==token and relay.primary_action().is_empty() and m.offer_btn.text==wind.CANCEL_ACTION,"actual tornado started, courier paused, cancel tornado wins")
 var clock:float=relay.elapsed
 # Actual phone modal takes precedence; both clocks remain paused while open.
 await tap(m.phone.open_button);check(m.phone.opened,"phone modal during real tornado")
 var tornado_clock:float=wind.elapsed
 await frames(hz)
 check(relay.elapsed==clock and wind.elapsed==tornado_clock and wind.paused_for_priority,"both clocks paused by actual phone")
 await tap(m.phone.close_button)
 var phases:Dictionary={}
 for i in range(hz*36):
  if not wind.active():break
  phases[wind.phase]=true
  check(relay.elapsed==clock and relay.report_serial==token and relay.phase=="active" and relay.primary_action().is_empty() and m.offer_btn.text==wind.CANCEL_ACTION,"active tornado phase keeps report and clock paused")
  if m.quality.current_mode!=0 and wind.phase=="climax":m.quality.set_mode(0,false)
  await step()
 check(wind.phase=="complete" and wind.successful and wind.sheltered_seconds>=8. and phases.has("warning") and phases.has("climax") and phases.has("aftermath") and relay.elapsed==clock,"completed actual safe refuge, no hidden final tick")
 m.quality.set_mode(1,false)
 await frames(3)
 check(relay.elapsed>clock and relay.report_serial==token and relay.phase=="active" and relay.armed_receiver.is_empty() and safe_ledger()==saved,"resume same courier after actual hazard, no rewards")
 print("RELEVO actual tornado refuge ",hz,"Hz retained serial ",token,", frozen clock ",clock,", safe seconds ",wind.sheltered_seconds)

func route(receiver:String):
 var path:="user://relevo_test_"+receiver+"_"+str(Time.get_ticks_usec())+".save"
 var start_walk:=walked
 m=load("res://main.tscn").instantiate();m.local_save_test_path=path;root.add_child(m)
 await frames(hz)
 var relay=m.relevo
 check(is_instance_valid(relay) and relay.phase=="idle" and relay.primary_action().is_empty() and relay.receipts.is_empty(),"scene-only mission available but not automatically started")
 check(relay.deliver(m.city_hall,1).is_empty(),"no remote forged delivery")
 m.weather.set_process(false);m.weather.apply_phase(0)
 await walk(Vector2(0,m.avatar.position.z));await walk(Vector2(0,8));await walk(Vector2(-10,8));await walk(Vector2(-12,2.8))
 await walk(hall_target(Vector2(-11.5,5.3)));await walk(hall_target(Vector2(-17,5.3)))
 var talia:Node3D=m.travel_staff[0]
 for attempt in range(3):
  var local:Vector3=m.travel_hall.to_local(talia.person.global_position)
  await walk(hall_target(Vector2(local.x,4.7)))
  if talia.talk_ready():break
 check(talia.talk_ready() and m.talk_btn.text=="Hablar con Talia" and m.talk_btn.visible,"Talia actual indoor dialogue")
 var g:int=talia.greetings
 await button_click()
 check(talia.greetings==g+1 and "Talia" in m.dialogue_label.text and relay.phase=="offered" and m.offer_btn.text==relay.ACCEPT,"talk offers, does not accept")
 check(relay.receipts.is_empty() and relay.report_serial==0,"no auto start")
 if receiver=="Elena":
  layout_test()
  var p:Vector2=m.offer_btn.get_global_rect().get_center();touch(p,true);await frames(2)
  m.phone.open();await frames(3);touch(p,false);await frames(3)
  check(relay.phase!="active" and relay.report_serial==0,"stale held accept cannot fire behind phone")
  m.phone.close();await frames(3)
  await button_click();check(m.offer_btn.text==relay.ACCEPT,"rearm after canceled prompt")
  # Controlled fixture: an electrical hazard invalidates held ACCEPT even
  # if it disappears before old pointer release. No real hazard route claimed.
  p=m.offer_btn.get_global_rect().get_center();touch(p,true);await frames(2)
  m.weather.apply_phase(34.0);m.refresh_hud()
  check(m.weather.weather_name=="Tormenta eléctrica" and relay.phase=="idle" and relay.primary_action().is_empty(),"electrical hazard clears armed acceptance")
  m.weather.apply_phase(0);m.refresh_hud();touch(p,false);await frames(3)
  check(relay.phase!="active" and relay.report_serial==0 and m.tornado.phase=="idle","old accept release cannot trigger idle tornado")
  await button_click();check(m.offer_btn.text==relay.ACCEPT,"fresh explicit offer after hazard")
  await tap(m.offer_btn)
  check(relay.phase=="active" and m.tornado.phase=="idle","real accepted without automatic tornado")
  if m.tornado.shelter_choice_ready(m.avatar.global_position,m.avatar.is_on_floor()):
   check(m.offer_btn.text==m.tornado.REFUGE_ACTION,"idle tornado marker wins over ordinary cancel after acceptance")
   await walk(hall_target(Vector2(-20.7,5.3)))
  check(m.offer_btn.text==relay.CANCEL,"actual voluntary cancel reachable outside marker")
  await tap(m.offer_btn)
  check(relay.phase=="cancelled" and relay.completed==0 and relay.receipts.is_empty(),"actual cancel gives no receipt")
  await approach_talia()
  await button_click();check(m.offer_btn.text==relay.ACCEPT,"fresh explicit offer")
 var initial:=safe_ledger()
 await tap(m.offer_btn)
 check(relay.phase=="active" and relay.report_serial>0 and relay.pickup_weather=="Despejado" and safe_ledger()==initial,"actual accept one report, no economy")
 var token:int=relay.report_serial
 no_mission_save(path)
 if receiver=="Elena":
  await guard_test()
  await actual_tornado_trial()
 check(relay.deliver(m.weather_observer,token).is_empty() and relay.phase=="active","forged remote delivery rejected")
 var depart:=walked
 await walk(hall_target(Vector2(-17,5.3)));await walk(hall_target(Vector2(-11.5,5.3)))
 check(not m.travel_hall.covered(m.avatar.position),"actual station exit")
 await walk(Vector2(-12,2.8));await walk(Vector2(-10,8));await walk(Vector2(0,8))
 var target:Node3D;var expected_offer:String;var id:String
 if receiver=="Elena":
  await walk(Vector2(-1.8,8));await walk(Vector2(-1.8,12.55));await walk(Vector2(-2.95,12.55))
  check(m.inside_city_hall() and m.city_hall.talk_ready() and m.talk_btn.text=="Hablar con Elena Solís","actual city hall and Elena")
  target=m.city_hall;expected_offer="Abrir Ayuntamiento";id="elena"
 else:
  await walk(Vector2(0,4));await walk(Vector2(11.2,4))
  await walk(observatory_target(Vector2(m.observatory.RAMP.end.x+.5,18.8)))
  check(not m.weather_observer.talk_ready(),"cannot deliver through wall")
  await walk(observatory_target(Vector2(15.95,18.8)));await walk(observatory_target(Vector2(14.8,18.8)));await walk(observatory_target(Vector2(14.8,18.24)));await frames(hz*3)
  check(m.observatory.inside(m.avatar.position) and m.weather_observer.talk_ready() and m.talk_btn.text=="Hablar con Cira","actual observatory and Cira")
  target=m.weather_observer;expected_offer="Consultar clima";id="cira"
 var expected_arrival:String="Despejado"
 if receiver=="Cira":
  # A real existing weather-profile fixture changes the locally observed
  # condition between pickup and delivery; no new hazard or forecast.
  m.weather.apply_phase(16.0);await frames(3)
  expected_arrival="Nublado"
  check(m.weather.weather_name==expected_arrival and relay.pickup_weather=="Despejado","report retains actual departure weather while local weather changes")
 check(m.offer_btn.text==expected_offer and m.offer_btn.visible and relay.receipts.is_empty(),"normal legacy action present, arrival never auto delivers")
 await button_click()
 check(relay.armed_receiver==id and relay.armed_serial==token and m.talk_btn.text=="Entregar a "+receiver and m.offer_btn.text==expected_offer,"normal talk arms actual explicit delivery, old primary retained")
 if receiver=="Cira":layout_test()
 # Controlled one-tick hazard fixture at the recipient, not a physical
 # tornado activation: the existing report must survive and require rearm.
 var held:Vector2=m.talk_btn.get_global_rect().get_center()
 touch(held,true);await frames(2)
 var hold_clock:float=relay.elapsed
 var wind=m.tornado;var old_phase:String=wind.phase
 wind.phase="warning";m.refresh_hud()
 check(relay.armed_receiver.is_empty() and relay.arm_seconds==0. and relay.report_serial==token and relay.elapsed==hold_clock and relay.primary_action().is_empty(),"hazard fixture clears delivery arm immediately")
 wind.phase=old_phase;m.refresh_hud();touch(held,false);await frames(3)
 check(relay.phase=="active" and relay.completed==0 and relay.armed_receiver.is_empty(),"stale delivery cannot trigger old or replacement action")
 await button_click()
 check(relay.armed_receiver==id and m.talk_btn.text=="Entregar a "+receiver,"fresh dialogue required after hazard")
 var other:Node3D=m.weather_observer if target==m.city_hall else m.city_hall
 check(relay.deliver(other,token).is_empty() and relay.phase=="active" and relay.completed==0,"wrong recipient cannot consume report")
 m.refresh_hud();await button_click()
 check(m.talk_btn.text=="Entregar a "+receiver,"rearm after rejected wrong target")
 var pre_delivery:=safe_ledger()
 await button_click()
 check(relay.phase=="complete" and relay.report_serial==0 and relay.completed==1 and relay.receipts.size()==1 and relay.receipts.has(id),"actual unique chosen session receipt")
 check(relay.receipts[id].serial==token and relay.receipts[id].departure=="Despejado" and relay.receipts[id].arrival==expected_arrival and relay.receipts[id].best>0. and not relay.receipts[id].assisted,"observed local data and voluntary best")
 check(safe_ledger()==pre_delivery and safe_ledger()==initial,"unchanged player economy/resources/XP")
 check(relay.deliver(target,token).is_empty() and relay.completed==1,"duplicate/stale report rejected")
 check(m.offer_btn.text==expected_offer,"old primary still present after reward")
 var lore:String=m.dialogue_label.text
 check(("pronóstico" in lore if id=="cira" else "estado municipal" in lore),"unique useful local role dialogue")
 await button_click()
 check("Sello" in m.dialogue_label.text and relay.receipts.size()==1 and relay.completed==1,"later dialogue remembers chosen receipt without repeat reward")
 no_mission_save(path)
 print("RELEVO ",receiver," ",hz,"Hz route ",walked-depart,"m from Talia, ",walked-start_walk,"m incl origin; associated seal ",relay.receipts[id],"; ",checks," cumulative checks")
 root.remove_child(m);m.free()
 for suffix in ["",".bak"]:DirAccess.remove_absolute(path+suffix)
 await process_frame
func run():
 var args:=OS.get_cmdline_user_args()
 if args.size()>1 and args[1] in ["Elena","Cira"]:await route(args[1])
 else:
  await route("Elena");await route("Cira")
 var path:="user://relevo_reload_"+str(Time.get_ticks_usec())+".save"
 m=load("res://main.tscn").instantiate();m.local_save_test_path=path;root.add_child(m);await frames(hz)
 check(m.relevo.receipts.is_empty() and m.relevo.phase=="idle" and m.relevo.completed==0,"new session explicitly resets reports")
 root.remove_child(m);m.free()
 for suffix in ["",".bak"]:DirAccess.remove_absolute(path+suffix)
 var scope:String=String(args[1])+" branch" if args.size()>1 and args[1] in ["Elena","Cira"] else "both branches"
 print("PASS Relevo ",hz,"Hz ",checks," checks, ",walked,"m actual touch, ",scope," and old interaction priorities; no save or economic change")
 quit(0)
