extends SceneTree
var m
func _initialize():call_deferred("run")
func expect(ok:bool,msg:String):
 if not ok:push_error(msg);quit(1);assert(ok,msg)
func frames(n:int):
 for i in range(n):await physics_frame
func run():
 m=load("res://main.tscn").instantiate()
 root.add_child(m)
 await frames(15)
 var q=m.quality
 var synthetic_samples:Array[float]=[]
 for i in range(1,21):synthetic_samples.append(float(i))
 expect(is_equal_approx(q.percentile95(synthetic_samples),19.0),"p95 nearest rank arithmetic only; not device performance")
 var w=m.weather
 var sun=m.district_sun
 var rain=w._rain
 var resolution=m.get_viewport().get_visible_rect().size
 expect(q.current_mode==q.Preset.BALANCED,"conservative default")
 expect(sun.shadow_enabled and sun.directional_shadow_mode==DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS and sun.directional_shadow_max_distance==28.0,"balanced shadow budget")
 expect(rain.amount==240 and rain.fixed_fps==24,"balanced particle budget")
 expect(not q.diagnostics_enabled and not q.diagnostics_label.visible and q.diagnostics_label.text.is_empty(),"local measurement opt-in")
 # At the actual rain phase, toggling quality does not reset weather or wet materials.
 w.set_process(false)
 w.apply_phase(36)
 var wet:float=w.wetness
 var rough:Array=[]
 var sun_energy=sun.light_energy
 for row in w._surfaces:rough.append(row.mat.roughness)
 expect(rain.emitting and wet>.95,"real weather state present")
 q.quality_button.pressed.emit()
 expect(q.current_mode==q.Preset.HIGH and rain.amount==380 and rain.fixed_fps==30,"High restores exact V3 rain budget")
 expect(sun.shadow_enabled and sun.directional_shadow_mode==DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS and sun.directional_shadow_max_distance==40.0,"High restores exact V3 shadow configuration")
 expect(q.quality_button.text.ends_with("Alto"),"quality button communicates selected mode")
 q.quality_button.pressed.emit()
 expect(q.current_mode==q.Preset.SAVING and rain.amount==110 and rain.fixed_fps==15 and not sun.shadow_enabled,"Saving lowers rendering budget")
 expect(q.quality_button.text.ends_with("Ahorro"),"quality mode label")
 expect(w.wetness==wet and is_equal_approx(sun.light_energy,sun_energy) and rain.emitting and rain.visible,"quality switch does not change weather, rain visibility or lighting energy")
 for i in range(rough.size()):expect(is_equal_approx(w._surfaces[i].mat.roughness,rough[i]),"wet PBR surface unchanged")
 expect(m.get_viewport().get_visible_rect().size==resolution,"no blanket resolution reduction")
 expect(m.credits==180 and m.receipts==0 and m.gear.is_empty(),"wallet and gear untouched")
 expect(not q.set_mode(9,false) and q.current_mode==q.Preset.SAVING,"invalid selections rejected")
 q.quality_button.pressed.emit()
 expect(q.current_mode==q.Preset.BALANCED and rain.amount==240,"cycle returns balanced")
 # The controls are touch-targetable, but a touch start on graphics controls isn't
 # interpreted as a world camera drag. Touch movement elsewhere remains available.
 var safe:=Rect2(24,32,1120,670)
 q.set_safe_rect(safe)
 await frames(3)
 var actual:Rect2=q.panel.get_global_rect()
 expect(actual.position.y>=safe.position.y and actual.end.x<=safe.end.x+.1,"quality anchors to supplied safe right/top margins")
 expect(not q.menu_open and not q.quality_button.is_visible_in_tree(),"quality menu starts collapsed as compact icon")
 var open_press:=InputEventScreenTouch.new()
 open_press.index=6;open_press.pressed=true;open_press.position=q.menu_button.get_global_rect().get_center()
 m._input(open_press)
 expect(m.look_id<0 and m.move_id<0,"menu toggle cannot seize camera")
 open_press.pressed=false;m._input(open_press)
 await frames(3)
 expect(q.menu_open and q.quality_button.is_visible_in_tree(),"real touch expands quality drawer")
 var press:=InputEventScreenTouch.new()
 press.index=7;press.pressed=true;press.position=q.quality_button.get_global_rect().get_center()
 expect(q.blocks_touch(press.position),"quality touch region")
 m._input(press)
 expect(m.look_id<0 and m.move_id<0,"quality touch cannot seize camera")
 # Real touch sequence: release outside its original button, then re-use the index.
 press.pressed=false
 press.position=Vector2(640,315);m._input(press)
 expect(q.current_mode==q.Preset.BALANCED,"off-target release cancels quality change")
 press.pressed=true
 m._input(press)
 expect(m.look_id==7,"touch looking outside its region still works")
 press.pressed=false;m._input(press)
 expect(m.look_id<0,"touch released")
 # Use engine-dispatched touch buttons (not GUI mouse emulation) even on mobile.
 var toggle_press:=InputEventScreenTouch.new()
 toggle_press.index=12;toggle_press.pressed=true;toggle_press.position=q.diagnostics_button.get_global_rect().get_center()
 m.get_viewport().push_input(toggle_press,true)
 toggle_press.pressed=false;m.get_viewport().push_input(toggle_press,true)
 expect(q.diagnostics_enabled and q.diagnostics_label.visible and "headless" in q.diagnostics_label.text and not "FPS" in q.diagnostics_label.text,"headless must never pretend to measure device")
 toggle_press.pressed=true;m.get_viewport().push_input(toggle_press,true)
 toggle_press.pressed=false;m.get_viewport().push_input(toggle_press,true)
 expect(not q.diagnostics_enabled and not q.diagnostics_label.visible and q.diagnostics_label.text.is_empty(),"diagnostics opt-out removes readout")
 # Explicit test-only file (not the app's real preference file).
 var path:="user://quality-smoke-"+str(OS.get_process_id())+".cfg"
 var cfg:=ConfigFile.new()
 cfg.set_value(q.PREF_SECTION,q.PREF_KEY,99)
 expect(cfg.save(path)==OK,"test preference fixture")
 q._path=path
 expect(q.read_preference()==q.Preset.BALANCED,"invalid saved preference fallback")
 q.set_mode(q.Preset.HIGH,true)
 var saved:=ConfigFile.new()
 expect(saved.load(path)==OK and saved.get_value(q.PREF_SECTION,q.PREF_KEY)==q.Preset.HIGH,"local quality stored")
 expect(saved.get_sections().size()==1 and saved.get_section_keys(q.PREF_SECTION).size()==1,"only quality persisted; diagnostics not persisted")
 var q2=load("res://scripts/aurora_mobile_quality.gd").new()
 root.add_child(q2)
 q2.setup(sun,w,path)
 expect(q2.current_mode==q2.Preset.HIGH and not q2.diagnostics_enabled,"new setup reloads valid mode, diagnostics off")
 q2.queue_free()
 DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
 q._path=""
 print("PASS 3 Android quality modes: 110/15Hz shadows off; 240/24Hz 2 cascades 28m; 380/30Hz 4 cascades 40m; restored V3 wet materials, opt-in headless no FPS, touch ownership, only local quality preference; resolution and wallet unchanged")
 quit(0)
