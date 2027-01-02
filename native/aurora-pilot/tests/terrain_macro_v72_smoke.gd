extends SceneTree
var m
var out_dir:=""
var count:=0
var hz:=60
var revised:=true
func _initialize():
 # Normal smoke execution needs no arguments. Optional baseline mode and
 # output directory are for independently comparing actual poses/arrays.
 for arg in OS.get_cmdline_user_args():
  if arg.is_valid_int():hz=clampi(int(arg),30,60)
  elif arg=="baseline":revised=false
  elif arg=="candidate":revised=true
  else:out_dir=arg
 Engine.physics_ticks_per_second=hz
 call_deferred("run")
func check(ok:bool,msg:String):
 count+=1
 if not ok:push_error(msg);quit(1);assert(ok,msg)
func tuple3(v:Vector3)->Array:return [v.x,v.y,v.z]
func color3(c:Color)->Array:return [c.r,c.g,c.b]
func dump_tree(n:Node,group:String,out:Array,labels:Array)->void:
 if not is_instance_valid(n):return
 if n is MeshInstance3D and n.is_visible_in_tree() and is_instance_valid(n.mesh):
  var b=n as MeshInstance3D
  var skel:Skeleton3D=b.get_node_or_null(b.skeleton) as Skeleton3D
  for s in range(b.mesh.get_surface_count()):
   if b.mesh is ArrayMesh and b.mesh.surface_get_primitive_type(s)!=Mesh.PRIMITIVE_TRIANGLES:continue
   var a:Array=b.mesh.surface_get_arrays(s)
   var verts:PackedVector3Array=a[Mesh.ARRAY_VERTEX]
   var indices:PackedInt32Array=a[Mesh.ARRAY_INDEX] if a[Mesh.ARRAY_INDEX]!=null else PackedInt32Array()
   if indices.is_empty():
    indices.resize(verts.size())
    for j in range(indices.size()):indices[j]=j
   var vertex_colors:PackedColorArray=a[Mesh.ARRAY_COLOR] if a[Mesh.ARRAY_COLOR]!=null else PackedColorArray()
   var bones:PackedInt32Array=a[Mesh.ARRAY_BONES] if a[Mesh.ARRAY_BONES]!=null else PackedInt32Array()
   var weights:PackedFloat32Array=a[Mesh.ARRAY_WEIGHTS] if a[Mesh.ARRAY_WEIGHTS]!=null else PackedFloat32Array()
   var use_skin:bool=is_instance_valid(skel) and is_instance_valid(b.skin) and not bones.is_empty() and not weights.is_empty()
   var mat=b.get_active_material(s)
   var base:Color=mat.albedo_color if mat is StandardMaterial3D else Color("#cccccc")
   var vc_on:bool=vertex_colors.size()==verts.size() and mat is StandardMaterial3D and mat.vertex_color_use_as_albedo
   var uv_out:Array=[]
   var uv_array:PackedVector2Array=a[Mesh.ARRAY_TEX_UV] if a[Mesh.ARRAY_TEX_UV]!=null else PackedVector2Array()
   var texture_path:String=""
   var uv_scale:=Vector3.ONE
   var uv_offset:=Vector3.ZERO
   if mat is StandardMaterial3D and mat.albedo_texture!=null and uv_array.size()==verts.size():
    texture_path=mat.albedo_texture.resource_path
    if "::" in texture_path:
     var image:Image=mat.albedo_texture.get_image()
     if image!=null:
      if image.is_compressed():image.decompress()
      if not image.is_empty():
       var stable:="embedded-"+str(hash(texture_path))+".png";image.save_png(out_dir+"/"+stable);texture_path=stable
    uv_scale=mat.uv1_scale
    uv_offset=mat.uv1_offset
   var result:Array=[]
   var colors:Array=[]
   var skin_matrices:Array[Transform3D]=[]
   if use_skin:
    skel.force_update_all_bone_transforms()
    for k in range(b.skin.get_bind_count()):
     var bone:int=b.skin.get_bind_bone(k)
     if bone<0:bone=skel.find_bone(b.skin.get_bind_name(k))
     if bone>=0 and bone<skel.get_bone_count():skin_matrices.append(skel.get_bone_global_pose(bone)*b.skin.get_bind_pose(k))
     else:skin_matrices.append(Transform3D.IDENTITY)
   var count:int=bones.size()/verts.size() if use_skin else 0
   for j in range(verts.size()):
    var orig:=verts[j]
    var pos:=Vector3.ZERO
    if use_skin:
     var sum:=0.0
     for k in range(count):
      var w:=weights[j*count+k]
      var bone:=bones[j*count+k]
      if w>0.0 and bone>=0 and bone<skin_matrices.size():
       pos+=(skin_matrices[bone]*orig)*w;sum+=w
     if sum>.00001:pos=skel.global_transform*(pos/sum)
     else:pos=b.global_transform*orig
    else:pos=b.global_transform*orig
    result.append(tuple3(pos))
    if not texture_path.is_empty():uv_out.append([uv_array[j].x*uv_scale.x+uv_offset.x,uv_array[j].y*uv_scale.y+uv_offset.y])
    if vc_on:colors.append(color3(base*vertex_colors[j]))
   out.append({"node":str(b.get_path()),"group":group,"surface":s,"verts":result,"indices":Array(indices),"base":color3(base),"colors":colors,"skinned":use_skin,"texture_path":texture_path,"uv":uv_out,"texture_omitted":mat is StandardMaterial3D and mat.albedo_texture!=null,"alpha":base.a,"material":mat.resource_name if is_instance_valid(mat) else ""})
 if n is Label3D and n.is_visible_in_tree():labels.append({"text":n.text,"pos":tuple3(n.global_position),"color":color3(n.modulate),"group":group})
 for c in n.get_children():dump_tree(c,group,out,labels)


func exact_hash(data:Variant)->String:
 var ctx:=HashingContext.new()
 ctx.start(HashingContext.HASH_SHA256)
 ctx.update(var_to_bytes(data))
 return ctx.finish().hex_encode()
func run():
 m=load("res://main.tscn").instantiate()
 var path:="user://v72-terrain-fictitious-"+str(Time.get_ticks_usec())+".save"
 m.local_save_test_path=path
 root.add_child(m)
 for i in range(20):await physics_frame
 m.weather.set_process(false)
 m.weather.apply_phase(0)
 m.quality.set_mode(2,false)
 var context=m.world.get_node("OriginalWorldContext")
 var earth:MeshInstance3D=context.get_node("Context_earth_1_0")
 var a:Array=earth.mesh.surface_get_arrays(0)
 var material:StandardMaterial3D=earth.get_active_material(0)
 check(a[Mesh.ARRAY_VERTEX].size()==1233,"same context earth vertex count")
 check(material.albedo_texture.resource_path=="res://assets/terrain/aurora-earth-layers-v15.png","same fine albedo")
 check(material.roughness_texture.resource_path=="res://assets/terrain/aurora-earth-orm-v15.png","same ORM")
 check(material.detail_enabled==revised,"expected detail state")
 if revised:
  for mode in [0,1,2,0,2]:
   m.quality.set_mode(mode,false)
   check(material.detail_enabled==(mode>0),"quality fallback")
   m.weather.apply_phase(36)
   check(material.detail_enabled==(mode>0) and is_equal_approx(material.albedo_color.g,lerpf(1.0,.73,m.weather.wetness)),"wetness and detail independent")
   m.weather.apply_phase(0)
   check(material.detail_enabled==(mode>0) and material.albedo_color.is_equal_approx(Color.WHITE),"dry restored, detail independent")
  check(material.detail_albedo!=null and material.detail_albedo.resource_path=="res://assets/terrain/aurora-earth-macro-v72.png" and material.detail_albedo.get_image().is_compressed() and material.detail_albedo.get_image().has_mipmaps(),"actual VRAM compressed macro texture and mipmaps")
  check(material.detail_albedo.get_width()==512 and material.detail_albedo.get_height()==512,"macro resolution")
  check(material.detail_uv_layer==BaseMaterial3D.DETAIL_UV_2 and material.detail_blend_mode==BaseMaterial3D.BLEND_MODE_MUL,"built-in UV2 multiply")
  check(a[Mesh.ARRAY_TEX_UV2].size()==a[Mesh.ARRAY_VERTEX].size(),"all context UV2")
  check(a[Mesh.ARRAY_TANGENT].size()==a[Mesh.ARRAY_VERTEX].size()*4,"all context tangents")
  for i in range(a[Mesh.ARRAY_VERTEX].size()):
   var v:Vector3=a[Mesh.ARRAY_VERTEX][i]
   check(a[Mesh.ARRAY_TEX_UV2][i].distance_to(Vector2((v.x+64.)/128.,(v.z+24.)/96.))<.000001,"affine macro mapping")
   for j in range(4):check(is_finite(a[Mesh.ARRAY_TANGENT][i*4+j]),"finite tangent")
 var collisions:Dictionary={}
 for body in m.expansion.get_children():
  if body is StaticBody3D:
   for c in body.get_children():
    if c is CollisionShape3D and c.shape is ConcavePolygonShape3D:
     collisions[str(body.name)]=exact_hash(c.shape.get_faces())
 var data:Dictionary={"ground_faces":m.expansion.ground_faces,"collision_hashes":collisions,"earth_positions":exact_hash(a[Mesh.ARRAY_VERTEX]),"earth_normals":exact_hash(a[Mesh.ARRAY_NORMAL]),"earth_colors":exact_hash(a[Mesh.ARRAY_COLOR]),"earth_uv1":exact_hash(a[Mesh.ARRAY_TEX_UV]),"captures":[]}
 var prepared:Dictionary=context.prepare_meteorite(m.expansion)
 check(not prepared.is_empty(),"crater preparation retained")
 var c:Array=prepared.crater.surface_get_arrays(0)
 check(c[Mesh.ARRAY_VERTEX].size()==432,"crater unchanged count")
 data.crater_positions=exact_hash(c[Mesh.ARRAY_VERTEX])
 data.crater_normals=exact_hash(c[Mesh.ARRAY_NORMAL])
 data.crater_colors=exact_hash(c[Mesh.ARRAY_COLOR])
 data.crater_uv1=exact_hash(c[Mesh.ARRAY_TEX_UV])
 if revised:
  check(prepared.material==material,"earth and actual crater share detail/wetness material")
  check(c[Mesh.ARRAY_TEX_UV2].size()==432 and c[Mesh.ARRAY_TANGENT].size()==432*4,"complete crater UV2 and tangents")
  for t in c[Mesh.ARRAY_TANGENT]:check(is_finite(t),"finite crater tangent")
  for i in range(c[Mesh.ARRAY_VERTEX].size()):
   var v:Vector3=c[Mesh.ARRAY_VERTEX][i]
   check(c[Mesh.ARRAY_TEX_UV2][i].distance_to(Vector2((v.x+64.)/128.,(v.z+24.)/96.))<.000001,"crater continuous affine mapping")
 var baseline:Dictionary={"collision_hashes":{"ExpandedGround":"fd12600e6ea89098e64222f97007f282bec06a268ef81f1b9e0d025fb158a04f","ExpandedGroundEast":"e6b5cded708ac2364ac71f354c1b0f13042fef2efeca6205c732101b48f14bdd","ExpandedGroundEastPocket":"558c7f0126b2a67eaff7598739dae1d941d80cc5437b5b570d16bdec72763b7d","ExpandedGroundNorth":"882882ac49f449e8588bfce706ac5a96ed9d6e2d8371f421c002b14eedcdf8ab","ExpandedGroundSouth":"50221343451f3c9c8ab36a6733b20e71459d4a23b9dba1f7175c13225018c16f","ExpandedGroundWest":"7864449c78ab0df094daa827a873bfdb9c4cb6c54d6a518560e38d20a8ed242e"},"crater_colors":"6acf8c9fa1cc48e1c4087b04e4d590377a3f61f6a02f9474fe6a424acf749f66","crater_normals":"612fefa1ed12590c5636ff29345c575a50fd20672b7c69415e35f7ff955ec384","crater_positions":"d7e2762230d8259cd1315df8c019989342c3df3581ac5cea0d6b732ad0570e1d","crater_uv1":"ac4b572b2ea16b7937022974a84911ddbd22f9dfc985d42e801cff46b3d5921a","earth_colors":"9f7eed67e38483eb5695f79b18f0eb15731376ff0a44e6ba1a7786b295197d81","earth_normals":"a6b7cc62adc368daba93cc285c6fbd8722136b03b0c1f6c5a8562e7c091377f4","earth_positions":"eb4ca1b3203c3dfc6af67feebd9fdc790de4ba2e39eaadfa438e9663aa43114d","earth_uv1":"7caab52d55ef3ab84e2e731a5d60dba63d11a775e047d775b91e9dace39c7d06","ground_faces":15844}
 for key in baseline:
  if key=="collision_hashes":
   check(data.collision_hashes.size()==baseline.collision_hashes.size(),"all six exact collision chunks")
   for chunk in baseline.collision_hashes:check(data.collision_hashes.get(chunk)==baseline.collision_hashes[chunk],"exact legacy collision "+chunk)
  else:check(data.get(key)==baseline[key],"exact legacy terrain field "+key)
 for loc in [[Vector2(-18,26),0.0,-.36],[Vector2(7,4),1.1,-.43]]:
  var p:Vector2=loc[0];m.avatar.position=Vector3(p.x,m.expansion.ground_height(p.x,p.y)+.045,p.y);m.avatar.velocity=Vector3.ZERO
  m.yaw=loc[1];m.pitch=loc[2]
  m.camera_rig.reset(m.pivot,m.arm,m.camera,m.yaw,m.pitch,m.avatar.position.y,false,m.body_visual)
  for i in range(30):await physics_frame
  check(m.avatar.is_on_floor(),"real posed camera grounded")
  var surfaces:Array=[]
  var labels:Array=[]
  if not out_dir.is_empty():
   for node_name in ["OriginalWorldContext","AuroraLandscape","AuroraBoundaryLandscape","AuroraNorthCanopy"]:
    dump_tree(m.world.get_node_or_null(node_name),node_name,surfaces,labels)
   dump_tree(m.avatar.get_node("ExplorerVisual"),"player",surfaces,labels)
  data.captures.append({"surface":surfaces,"player":tuple3(m.avatar.position),"position":tuple3(m.camera.global_position),"forward":tuple3(-m.camera.global_basis.z),"up":tuple3(m.camera.global_basis.y),"fov":m.camera.fov})
 if not out_dir.is_empty():
  var f=FileAccess.open(out_dir+"/data.json",FileAccess.WRITE)
  f.store_string(JSON.stringify(data));f.close()
 print("PASS actual terrain source audit ",hz,"Hz ",count," assertions; ",m.expansion.ground_faces," collision faces, ",a[Mesh.ARRAY_VERTEX].size()," earth verts, 432 crater verts, two real-camera transform captures; detail ",revised)
 root.remove_child(m);m.free()
 for suffix in ["",".bak"]:DirAccess.remove_absolute(path+suffix)
 quit(0)
