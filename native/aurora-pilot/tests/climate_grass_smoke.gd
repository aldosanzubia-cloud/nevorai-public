extends SceneTree
func _initialize():call_deferred("run")
func check(ok:bool,msg:String)->void:
 if not ok:push_error(msg);quit(1);assert(ok,msg)
func run()->void:
 var m=load("res://main.tscn").instantiate();root.add_child(m)
 for i in range(48):await physics_frame
 var e:Environment=m.district_environment
 check(e.tonemap_mode==Environment.TONE_MAPPER_ACES and is_equal_approx(e.tonemap_exposure,.90) and is_equal_approx(e.tonemap_white,2.0),"ACES conservative live exposure; no manual gamma")
 var shell_count:=0
 for node in m.emergency.find_children("*","MeshInstance3D",true,false):
  for i in range(node.mesh.get_surface_count()):
   var mat:Material=node.get_active_material(i)
   if mat is StandardMaterial3D and mat.albedo_color.is_equal_approx(Color("#bbd4d0")):
    check(mat.albedo_texture==null and not mat.emission_enabled,"only original plain shell color")
    shell_count+=1
 # Stage5 may replace the primitive coat with its separately tested detailed
 # rig. Keep six exact plain surfaces for fallback; detailed art owns its own
 # material/rig assertions instead of requiring obsolete shell pieces.
 if "art_loaded" in m.emergency and m.emergency.art_loaded:
  check(m.emergency.model_triangles>0,"detailed Nara rig loaded; stage5 art gate verifies vertex colors")
 else:
  check(shell_count==6,"six near-white shell surfaces targeted "+str(shell_count))
 var w=m.weather
 w.apply_phase(0.0)
 check(is_equal_approx(w._sun.light_energy,1.35) and is_equal_approx(w._sun.shadow_opacity,1.0),"clear retained")
 var clear_ambient:Color=e.ambient_light_color
 w.apply_phase(16.0)
 check(w.weather_name=="Nublado" and is_equal_approx(w._sun.light_energy,.87) and is_equal_approx(w._sun.shadow_opacity,.84),"half gloom cloudy light calibrated")
 w.apply_phase(36.0)
 check(is_equal_approx(w._sun.light_energy,.39) and is_equal_approx(w._sun.shadow_opacity,.68) and w._sun.light_color.is_equal_approx(Color(.83,.86,.89)),"full gloom neutral sun and shadow opacity")
 var storm_ambient:Color=e.ambient_light_color
 check(storm_ambient.b-storm_ambient.r<.13 and is_equal_approx(e.ambient_light_energy,.90),"less blue storm ambient; fill preserved")
 w.apply_phase(0.0)
 check(is_equal_approx(w._sun.light_energy,1.35) and is_equal_approx(w._sun.shadow_opacity,1.0) and e.ambient_light_color.is_equal_approx(clear_ambient),"clear restored after weather")
 var grass=m.world.get_node("AuroraGrassTufts")
 check(grass.triangle_count==4 and grass.batches.size()==5 and grass.instance_points.size()==5,"five spatial batches, shared tiny blade mesh")
 check(grass.find_children("*","CollisionObject3D",true,false).is_empty(),"no grass collision")
 var mat:StandardMaterial3D=grass.shared_mesh.surface_get_material(0)
 check(mat.transparency==BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR and is_equal_approx(mat.alpha_scissor_threshold,.42),"scissored original leaf cards")
 var img:Image=mat.albedo_texture.get_image()
 check(img.is_compressed() and img.get_width()==256 and img.get_height()==256 and img.get_mipmap_count()==8,"compressed original leaf alpha and full mips")
 print("Grass encoded image bytes: ",img.get_data_size())
 var max_offset:=0.0
 for i in range(grass.batches.size()):
  var batch:MultiMeshInstance3D=grass.batches[i]
  var mm:=batch.multimesh
  check(mm.mesh==grass.shared_mesh and mm.mesh.get_surface_count()==1 and mm.instance_count==48 and batch.cast_shadow==GeometryInstance3D.SHADOW_CASTING_SETTING_OFF,"all five shared scissored bounded batches")
  for j in range(mm.instance_count):
   var p:Vector3=grass.instance_points[i][j]
   check(grass.eligible(Vector2(p.x,p.z)),"every tuft outside reserved path/core except verified clinic grass strip")
   # Dummy renderer discards instance storage; only graphical driver supports
   # a meaningful readback. The CPU placements are exactly those sent to API.
   if DisplayServer.get_name()!="headless":
    check(batch.to_global(mm.get_instance_transform(j).origin).distance_to(p)<.0002,"actual MultiMesh instance placement")
   var q=PhysicsRayQueryParameters3D.create(p+Vector3.UP*.6,p-Vector3.UP*.6,1)
   var hit=m.world.get_world_3d().direct_space_state.intersect_ray(q)
   check(not hit.is_empty() and str(hit.collider.name).begins_with("ExpandedGround"),"actual support below tuft")
   max_offset=maxf(max_offset,absf(p.y-hit.position.y))
 check(max_offset<.12,"grounding tolerance "+str(max_offset))
 var sums:Array[int]=[]
 for mode in range(3):
  m.quality.set_mode(mode,false)
  for i in range(4):await process_frame
  var total:=0
  for i in range(grass.batches.size()):
   var batch:MultiMeshInstance3D=grass.batches[i]
   check(batch.multimesh.visible_instance_count==(grass.NEAR_COUNTS[mode] if grass.near_flags[i] else grass.FAR_COUNTS[mode]) and is_equal_approx(batch.visibility_range_end,grass.RANGES[mode]),"preset count and spatial range")
   total+=batch.multimesh.visible_instance_count
  sums.append(total)
 check(sums[0]<=60 and sums[1]<=140 and sums[2]<=240,"bounded instance caps per preset")
 if DisplayServer.get_name()=="headless":print("Dummy renderer: MultiMesh transform buffer readback unavailable; CPU placements and physical supports verified")
 print("PASS V15 exposure .90/2; Nara shell/fallback scope; cloud sun .87/.39 shadow .84/.68; neutral storm ambient ",storm_ambient,"; grass ",sums," instances ×4 base tris, 5 batches, max ground offset ",max_offset,"m; no GPU/FPS claim")
 quit(0)
