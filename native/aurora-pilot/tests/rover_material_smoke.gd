extends SceneTree
## V49 authored per-face UV and tangent atlas on the actual rover instance.
var checks:=0
func _initialize():call_deferred("run")
func require(ok:bool,msg:String):
 checks+=1
 if not ok:push_error(msg);quit(1);assert(ok,msg)
func run():
 var m=load("res://main.tscn").instantiate()
 root.add_child(m)
 for i in range(30):await physics_frame
 var art=m.rover.art
 require(is_instance_valid(art) and art.near_triangles==1678 and art.far_triangles==734 and art.surfaces==5,"exact original geometry and surface cap")
 var mat:StandardMaterial3D=art.near_body_mesh.surface_get_material(0)
 require(mat==art.far_body_mesh.surface_get_material(0),"one shared body material for both LODs")
 require(mat.vertex_color_use_as_albedo and mat.normal_enabled and is_equal_approx(mat.normal_scale,.28),"vertex paint remains authoritative; normal map applied")
 require(is_equal_approx(mat.roughness,.49) and is_equal_approx(mat.metallic,.12) and mat.roughness_texture_channel==BaseMaterial3D.TEXTURE_CHANNEL_RED,"paint roughness uses map, unchanged base material")
 require(mat.texture_filter==BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC,"anisotropic full mipmap filtering")
 var texture_bytes:=0
 for tex:Texture2D in [mat.albedo_texture,mat.normal_texture,mat.roughness_texture]:
  require(tex.resource_path.begins_with("res://assets/rover/") and tex.get_width()==512 and tex.get_height()==512,"bounded atlas")
  var im:Image=tex.get_image()
  require(im.is_compressed() and im.get_mipmap_count()==9,"VRAM compressed with all 9 lower mips")
  texture_bytes+=im.get_data_size()
 require(texture_bytes==699104,"bounded encoded payload")
 var painted:=0
 var flat:=0
 for mesh:ArrayMesh in [art.near_body_mesh,art.far_body_mesh]:
  var arr:Array=mesh.surface_get_arrays(0)
  var vertices:PackedVector3Array=arr[Mesh.ARRAY_VERTEX]
  var normals:PackedVector3Array=arr[Mesh.ARRAY_NORMAL]
  var uv:PackedVector2Array=arr[Mesh.ARRAY_TEX_UV]
  var tangents:PackedFloat32Array=arr[Mesh.ARRAY_TANGENT]
  var colors:PackedColorArray=arr[Mesh.ARRAY_COLOR]
  require(uv.size()==vertices.size() and tangents.size()==4*vertices.size(),"complete UV and tangent frames")
  for i in range(vertices.size()):
   var t:=Vector3(tangents[i*4],tangents[i*4+1],tangents[i*4+2])
   require(vertices[i].is_finite() and uv[i].is_finite() and t.is_finite() and absf(t.length()-1.0)<.01 and absf(t.dot(normals[i]))<.01 and absf(tangents[i*4+3])>.99,"orthonormal tangent and finite stream")
   var c:Color=colors[i]
   var paint:=c.is_equal_approx(Color("#527f77")) or c.is_equal_approx(Color("#739998"))
   if paint:
    require(uv[i].x>=.029 and uv[i].x<=.721 and uv[i].y>=.029 and uv[i].y<=.721,"paint maps only inside photographed patch")
    painted+=1
   else:
    require(uv[i].x>=.839 and uv[i].x<=.961 and uv[i].y>=.839 and uv[i].y<=.961,"nonpaint uses neutral patch")
    flat+=1
  for i in range(0,uv.size(),3):
   require(absf((uv[i+1]-uv[i]).cross(uv[i+2]-uv[i]))>1e-9,"nondegenerate UV triangle")
 require(painted>100 and flat>100,"painted shell and flat trim are distinct")
 for mesh:ArrayMesh in [art.near_wheel_mesh,art.far_wheel_mesh]:
  var wheel_mat:StandardMaterial3D=mesh.surface_get_material(0)
  require(wheel_mat!=mat and wheel_mat.albedo_texture==null and not wheel_mat.normal_enabled,"wheels unchanged")
 print("PASS V49 rover material ",checks," assertions, ",painted," paint and ",flat," neutral vertices; ",texture_bytes," encoded texture bytes; no handset FPS")
 quit(0)
