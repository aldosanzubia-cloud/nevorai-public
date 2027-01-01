extends SceneTree
## QA-only deterministic close-up of actual V54 MultiMesh transform submissions.
## Args: <absolute output dir> [--dry-run] [--mode=0|1|2]
## Run with --fixed-fps 60. Real PNG capture requires a graphical driver.
const PATCH:=0
const FPS:=60
const CLIP_FRAMES:=120
const WARM_FRAMES:=6
const AVATAR_XZ:=Vector2(-7.2,7.8)
const CAMERA_XZ:=Vector2(-7.75,7.2)
const LOOK_XZ:=Vector2(-11.0,5.0)
var game:Node
var grass:Node
var camera:Camera3D
var output_dir:String
var dry_run:=false
var mode:=2
var metadata:Dictionary={}

func _initialize():call_deferred("run")

func require_ok(ok:bool,message:String)->bool:
 if not ok:
  push_error(message)
  quit(1)
 return ok

func point_at(xz:Vector2,offset:float)->Vector3:
 return Vector3(xz.x,game.expansion.ground_height(xz.x,xz.y)+offset,xz.y)

func vector_data(v:Vector3)->Array:
 return [v.x,v.y,v.z]

func visible_roots()->int:
 var space:=camera.get_world_3d().direct_space_state
 var count:=0
 for j in range(grass.NEAR_COUNTS[mode]):
  var root_pos:Vector3=grass.instance_points[PATCH][j]
  var check_pos:=root_pos+Vector3.UP*.12
  if camera.is_position_behind(check_pos):continue
  if not root.get_viewport().get_visible_rect().has_point(camera.unproject_position(check_pos)):continue
  var q:=PhysicsRayQueryParameters3D.create(camera.global_position,check_pos,1)
  if space.intersect_ray(q).is_empty():count+=1
 return count

func reset_wind()->void:
 for p in range(grass.batches.size()):
  grass._restore_from(p,0)
 grass.wind_elapsed=0.0
 grass.wind_poll=0.0
 grass.wind_suspended=false
 grass.apply_mode()

func measure()->Dictionary:
 var max_tip:=0.0
 var max_root:=0.0
 var count:int=grass.animated_counts[PATCH]
 for j in range(grass.NEAR_COUNTS[mode]):
  var rest:Transform3D=grass.rest_transforms[PATCH][j]
  var current:Transform3D=grass.current_transforms[PATCH][j]
  max_root=maxf(max_root,rest.origin.distance_to(current.origin))
  max_tip=maxf(max_tip,(rest.basis.y-current.basis.y).length()*.31)
 return {"active":count,"root_displacement_m":max_root,"tip_displacement_m":max_tip,"wind_clock_s":grass.wind_elapsed,"updates":grass.wind_updates,"writes":grass.wind_writes}

func capture_case(label:String,phase:float,animate:bool)->bool:
 var w=game.weather
 reset_wind()
 w.elapsed=phase
 w.apply_phase(phase)
 w._rain.global_position=Vector3(game.avatar.global_position.x,7.2,game.avatar.global_position.z)
 w._inside_market=false
 w.update_emitter()
 if is_instance_valid(w.ripples):
  w.ripples.clock=.55
  w.ripples.update_ripples(0.,w.rain_strength,w.wetness,game.avatar.global_position,false,mode,Callable(w,"inside_shelter_at"))
 var before:=int(grass.wind_writes)
 if animate:
  for i in range(WARM_FRAMES):grass.update_wind(1.0/FPS)
  if not require_ok(grass.animated_counts[PATCH]==grass.NEAR_COUNTS[mode] and grass.wind_writes>before,"No active grass writes before "+label):return false
 else:
  if not require_ok(grass.animated_counts[PATCH]==0,"Static comparator did not restore rest"):return false
 var shot_transform:=camera.global_transform
 var start_updates:=int(grass.wind_updates)
 var start_writes:=int(grass.wind_writes)
 var max_tip:=0.0
 var max_root:=0.0
 var samples:Array=[]
 if not dry_run:
  # Let the actual viewport settle while the grass is held at our warm phase.
  for i in range(12):await RenderingServer.frame_post_draw
  DirAccess.make_dir_recursive_absolute(output_dir.path_join(label))
 for i in range(CLIP_FRAMES):
  if animate:grass.update_wind(1.0/FPS)
  if not require_ok(camera.is_current() and camera.global_transform==shot_transform,"QA camera moved during capture"):return false
  var m:=measure()
  m["frame"]=i
  m["clip_time_s"]=float(i+1)/FPS
  m["update_delta"]=int(m["updates"])-start_updates
  m["write_delta"]=int(m["writes"])-start_writes
  max_tip=maxf(max_tip,float(m.tip_displacement_m))
  max_root=maxf(max_root,float(m.root_displacement_m))
  if not require_ok(m.active==(grass.NEAR_COUNTS[mode] if animate else 0),"Unexpected active count on frame "+str(i)):return false
  if not require_ok(m.root_displacement_m<=0.000001,"Grass roots moved"):return false
  samples.append(m)
  if not dry_run:
   await RenderingServer.frame_post_draw
   var bitmap:=root.get_viewport().get_texture().get_image()
   if not require_ok(bitmap!=null and not bitmap.is_empty(),"No real raster image"):return false
   var path:=output_dir.path_join(label).path_join("%04d.png"%i)
   if not require_ok(bitmap.save_png(path)==OK,"Saving viewport frame failed"):return false
 var updates:=int(grass.wind_updates)-start_updates
 var writes:=int(grass.wind_writes)-start_writes
 var expected:int=int(CLIP_FRAMES*grass.WIND_HZ[mode]/FPS) if animate else 0
 if not require_ok(updates==expected,"Wrong fixed-time update cadence for "+label+": "+str(updates)+" vs "+str(expected)):return false
 if not require_ok((writes>0 and max_tip>0.001) if animate else (writes==0 and max_tip==0.0),"Wrong motion/write state for "+label):return false
 # Every submitted transform belongs to a near batch and is written at most
 # once per update tick; different patch positions may be in range together.
 var active_total:=0
 for count in grass.animated_counts:active_total+=count
 if not require_ok(writes<=updates*active_total,"Wind exceeded bounded writes"):return false
 metadata.cases[label]={"phase":phase,"weather":str(w.weather_name),"rain_strength":w.rain_strength,"wetness":w.wetness,"wind":vector_data(Vector3(w.foliage_wind().x,0,w.foliage_wind().y)),"warm_frames":WARM_FRAMES if animate else 0,"updates":updates,"writes":writes,"expected_updates":expected,"max_tip_displacement_m":max_tip,"max_root_displacement_m":max_root,"samples":samples}
 print(label,": ",w.weather_name," rain=",w.rain_strength," active ",grass.animated_counts[PATCH]," updates=",updates," writes=",writes," max-tip-m=",max_tip," root-m=",max_root)
 return true

func run():
 var args:=OS.get_cmdline_user_args()
 if not require_ok(not args.is_empty(),"Pass an absolute output directory"):return
 output_dir=args[0]
 dry_run=args.has("--dry-run")
 for arg in args:
  if arg.begins_with("--mode="):mode=int(arg.trim_prefix("--mode="))
 if not require_ok(output_dir.is_absolute_path() and mode in [0,1,2],"Absolute output directory and mode 0..2 required"):return
 if not dry_run and not require_ok(DisplayServer.get_name()!="headless","Real raster requires a functioning display driver, not headless dummy"):return
 if not require_ok(DirAccess.make_dir_recursive_absolute(output_dir)==OK,"Cannot create output directory"):return
 game=load("res://main.tscn").instantiate()
 game.local_save_test_path="user://v54-grass-visual-synthetic-"+str(Time.get_ticks_usec())+".save"
 root.add_child(game)
 for i in range(30):await physics_frame
 game.weather.set_process(false)
 game.quality.set_mode(mode,false)
 game.avatar.global_position=point_at(AVATAR_XZ,.045)
 game.avatar.velocity=Vector3.ZERO
 for i in range(45):await physics_frame
 if not require_ok(game.avatar.is_on_floor() and game.recovery_count==0,"Synthetic avatar did not settle safely on terrain"):return
 if not require_ok(Vector2(game.avatar.global_position.x,game.avatar.global_position.z).distance_to(AVATAR_XZ)<.2,"Unexpected avatar displacement"):return
 # Close-up QA camera, not a claim about native third-person framing. Leave
 # actual rendered scene/objects intact; same fixed camera throughout.
 camera=Camera3D.new()
 camera.name="GrassVisualQACamera"
 camera.fov=58.0
 camera.near=.05
 camera.far=90.0
 root.add_child(camera)
 camera.global_position=point_at(CAMERA_XZ,1.25)
 camera.look_at(point_at(LOOK_XZ,.18),Vector3.UP)
 camera.make_current()
 grass=game.world.get_node("AuroraGrassTufts")
 grass.set_process(false)
 # Stop avatar/physics updates after landing; freeze this dev-only shot
 # without disabling current-camera rendering or existing weather objects.
 game.set_physics_process(false)
 for child in game.get_children():
  if child is CanvasLayer:child.visible=false
 await physics_frame
 grass.apply_mode()
 if not require_ok(grass.near_flags[PATCH] and grass.batches[PATCH].multimesh.visible_instance_count==grass.NEAR_COUNTS[mode],"Selected patch was not near in requested profile"):return
 var roots:=visible_roots()
 if not require_ok(roots>=int(grass.NEAR_COUNTS[mode]*.65),"Too few roots inside unobstructed camera framing: "+str(roots)):return
 metadata={"version":54,"renderer":str(RenderingServer.get_current_rendering_method()),"display":DisplayServer.get_name(),"raster":not dry_run,"fixed_step_hz":FPS,"clip_frames":CLIP_FRAMES,"profile":mode,"patch":PATCH,"target_roots":grass.NEAR_COUNTS[mode],"unobstructed_projected_roots":roots,"avatar":vector_data(game.avatar.global_position),"camera":vector_data(camera.global_position),"rotation":vector_data(camera.global_rotation),"fov":camera.fov,"logical_viewport":str(root.get_viewport().get_visible_rect().size),"cases":{},"note":"Deterministic QA sample, not actual FPS or Android raster. Static storm is V54 with animation held at original rest, not a V53 build."}
 print("Camera=",camera.global_position," rotation=",camera.global_rotation," safe avatar=",game.avatar.global_position," visible roots=",roots,"/",grass.NEAR_COUNTS[mode])
 if not await capture_case("static_storm",38.0,false):return
 if not await capture_case("clear_motion",5.0,true):return
 if not await capture_case("storm_motion",38.0,true):return
 if not require_ok(metadata.cases.storm_motion.max_tip_displacement_m>metadata.cases.clear_motion.max_tip_displacement_m*5.0,"Storm is not visibly stronger than clear"):return
 var file:=FileAccess.open(output_dir.path_join("grass_capture_metadata.json"),FileAccess.WRITE)
 if not require_ok(file!=null,"Cannot write JSON metadata"):return
 file.store_string(JSON.stringify(metadata,"\t"))
 file.close()
 print("PASS fixed-step grass capture ", "metadata only" if dry_run else "real viewport sequence", "; not FPS")
 quit(0)
