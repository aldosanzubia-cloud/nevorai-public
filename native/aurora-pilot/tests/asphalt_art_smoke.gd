extends SceneTree
func _initialize():call_deferred("run")
func check(ok:bool,msg:String):
 if not ok:push_error(msg);quit(1);assert(ok,msg)
func run():
 var m=load("res://main.tscn").instantiate();root.add_child(m)
 for i in range(30):await physics_frame
 var road=m.world.get_node("OriginalWorldContext/Context_asphalt_1_0")
 var ar:Array=road.mesh.surface_get_arrays(0)
 for i in range(ar[Mesh.ARRAY_VERTEX].size()):
  var v:Vector3=ar[Mesh.ARRAY_VERTEX][i]
  var expected:Vector2=(Vector2(v.x,v.z)/4.2).rotated(deg_to_rad(18.0))
  check(ar[Mesh.ARRAY_TEX_UV][i].distance_to(expected)<.00001,"actual continuous world UV")
 var mat=road.get_active_material(0)
 check(mat.albedo_texture.resource_path=="res://assets/scans/asphalt_02-soft-color.jpg" and is_equal_approx(mat.normal_scale,.42),"subtler albedo/normal, only asphalt")
 var img:Image=mat.albedo_texture.get_image()
 check(img.is_compressed() and img.get_mipmap_count()==9 and img.get_data_size()==174776,"native 512 mips/compression same active payload")
 var dry:Color=mat.albedo_color
 m.weather.apply_phase(36.0)
 check(mat.albedo_color.r<dry.r and mat.roughness<.36,"existing real wetness still updates road")
 m.weather.apply_phase(0.0)
 check(mat.albedo_color.is_equal_approx(dry),"dry color restores")
 print("PASS asphalt original geometry/continuous UV, native 512² variant mips, normal .42, wet road contract")
 quit()
