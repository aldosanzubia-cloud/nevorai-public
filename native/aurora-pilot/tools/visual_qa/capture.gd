extends SceneTree
## Reproducible visual test for NÉVORAI, no project modifications.
## Args: <output.png> [<phase_seconds> (38)] [<ripple_clock> (.55)] [--dry-run]
func _initialize():call_deferred("run")
func run():
 var args:=OS.get_cmdline_user_args()
 if args.is_empty():
  push_error("Pass an absolute output PNG path");quit(2);return
 var output_path:String=args[0]
 var phase:float=float(args[1]) if args.size()>1 else 38.
 var ripple_clock:float=float(args[2]) if args.size()>2 else .55
 var dry_run:=args.has("--dry-run")
 if not dry_run and DisplayServer.get_name()=="headless":
  push_error("Real raster needs a functioning display driver, not headless dummy");quit(3);return
 var game=load("res://main.tscn").instantiate()
 game.local_save_test_path="user://v47-visual-synthetic.save"
 root.add_child(game)
 for i in range(30):await physics_frame
 game.weather.set_process(false)
 game.quality.set_mode(2,false)
 # Actual exterior pavement and actual native third-person camera rig.
 var p:=Vector3(2.7,game.expansion.ground_height(2.7,18.2)+.045,18.2)
 game.avatar.global_position=p
 game.avatar.velocity=Vector3.ZERO
 game.yaw=0.55
 game.pitch=-.46
 game.camera_rig.reset(game.pivot,game.arm,game.camera,game.yaw,game.pitch,game.avatar.position.y,false,game.body_visual)
 for i in range(35):await physics_frame
 var w=game.weather
 w.elapsed=phase
 w.apply_phase(phase)
 w._rain.global_position=Vector3(game.avatar.global_position.x,7.2,game.avatar.global_position.z)
 w._inside_market=false
 w.update_emitter()
 if "ripples" in w and is_instance_valid(w.ripples):
  w.ripples.clock=ripple_clock
  w.ripples.update_ripples(0.,w.rain_strength,w.wetness,game.avatar.global_position,false,2,Callable(w,"inside_shelter_at"))
 game.refresh_hud()
 var vp:=root.get_viewport()
 print("Capture state: renderer ",RenderingServer.get_current_rendering_method()," display ",DisplayServer.get_name()," size ",vp.get_visible_rect().size," phase ",phase," weather ",w.weather_name," rain ",w.rain_strength," wet ",w.wetness," avatar ",game.avatar.global_position," camera ",game.camera.global_position," rotation ",game.camera.global_rotation," quality ",game.quality.current_mode)
 if "ripples" in w and is_instance_valid(w.ripples):print("Ripple clock ",w.ripples.clock," active instances ",w.ripples.active_count)
 if dry_run:
  quit();return
 # Allow render effects to settle. Weather phase and ripple clock stay fixed.
 for i in range(12):await RenderingServer.frame_post_draw
 var image:=vp.get_texture().get_image()
 if image==null or image.is_empty():
  push_error("No actual viewport raster image available");quit(4);return
 if image.save_png(output_path)!=OK:
  push_error("Failed to save viewport raster");quit(5);return
 print("Saved actual Godot viewport ",image.get_size()," ",output_path)
 quit()
