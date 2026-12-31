extends SceneTree
func check(v:bool,msg:String)->void:
 if not v:push_error(msg);quit(1);assert(v,msg)
func _initialize()->void:call_deferred("run")
func run()->void:
 var m=load("res://main.tscn").instantiate();root.add_child(m)
 for i in range(30):await physics_frame
 var landscape=m.world.get_node("AuroraLandscape")
 var mesh:MeshInstance3D=landscape.get_node("AuroraTrailAndCompass")
 check(mesh.mesh.get_surface_count()==2,"two surfaces")
 var art:=mesh.mesh.surface_get_material(0) as StandardMaterial3D
 var stone:=mesh.mesh.surface_get_material(1) as StandardMaterial3D
 check(art.albedo_texture==null and not art.normal_enabled,"original artwork accents untouched")
 check(stone.albedo_texture.resource_path=="res://assets/scans/concrete_pavement_02-color.jpg","reuse stone color")
 check(stone.normal_enabled and stone.normal_texture.resource_path=="res://assets/scans/concrete_pavement_02-normal.webp","reuse stone normal")
 check(stone.roughness_texture.resource_path=="res://assets/scans/concrete_pavement_02-arm.jpg" and stone.roughness_texture_channel==BaseMaterial3D.TEXTURE_CHANNEL_GREEN and stone.metallic==0.0,"reuse stone roughness")
 check(stone.texture_filter==BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC and stone.texture_repeat,"mipmap anisotropy and repeat")
 var a:=mesh.mesh.surface_get_arrays(0)
 var b:=mesh.mesh.surface_get_arrays(1)
 var pos:PackedVector3Array=b[Mesh.ARRAY_VERTEX]
 var uv:PackedVector2Array=b[Mesh.ARRAY_TEX_UV]
 var normals:PackedVector3Array=b[Mesh.ARRAY_NORMAL]
 var tan:PackedFloat32Array=b[Mesh.ARRAY_TANGENT]
 check(pos.size()>1000 and pos.size()==uv.size() and pos.size()==normals.size() and tan.size()==pos.size()*4,"complete metric UV and tangents")
 var max_uv_error:=0.0
 var sloped:=0
 for i in range(pos.size()):
  max_uv_error=maxf(max_uv_error,uv[i].distance_to(Vector2(pos[i].x,pos[i].z)/1.8))
  check(normals[i].is_finite() and normals[i].y>.5 and absf(normals[i].length()-1)<.001,"finite upward surface normal")
  var t:=Vector3(tan[4*i],tan[4*i+1],tan[4*i+2])
  check(t.is_finite() and absf(t.length()-1)<.002 and absf(t.dot(normals[i]))<.003,"finite orthogonal unit tangent")
  if normals[i].y<.999:sloped+=1
 check(max_uv_error<.0001 and sloped>0,"metric world UV and slope normals")
 check(int((a[Mesh.ARRAY_VERTEX].size()+pos.size())/3)==1474 and landscape.samples.size()==4422,"same exact triangle and vertex counts")
 check(landscape.find_children("*","CollisionObject3D",true,false).is_empty() and mesh.cast_shadow==GeometryInstance3D.SHADOW_CASTING_SETTING_OFF,"no new physical or shadow pass")
 print("PASS V18: ",pos.size()," textured vertices; ",sloped," sloped normals; UV max error ",max_uv_error,"; total 1474 triangles/4422 vertices, two surfaces, zero new texture maps or collision.")
 quit(0)
