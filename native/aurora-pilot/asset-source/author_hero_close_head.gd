extends SceneTree
## Native mesh authoring from local original Blender study. No runtime dependency.
const OUT:="res://assets/hero/head-close-study.res"
func _initialize():call_deferred("go")
func fail(msg:String):
 push_error(msg);quit(1);assert(false,msg)
func vec(v:Array)->Vector3:return Vector3(v[0],v[1],v[2])
func go():
 var args:=OS.get_cmdline_user_args()
 if args.size()!=1:fail("local original sculpt JSON required")
 var data=JSON.parse_string(FileAccess.get_file_as_string(args[0]))
 if not data is Dictionary or data.indices.size()%3!=0 or data.indices.size()/3>1988 or data.indices.size()/3<=788:fail("topology budget")
 var hero:Node3D=load("res://assets/explorer-lod.glb").instantiate()
 var old:=hero.find_child("Original_V138_head",true,false) as MeshInstance3D
 if not is_instance_valid(old) or not old.mesh is ArrayMesh:fail("original player head unavailable")
 var base:=old.mesh as ArrayMesh
 if base.get_surface_count()!=1 or base.surface_get_array_index_len(0)!=2364:fail("original topology")
 var a:Array=base.surface_get_arrays(0)
 var bb:PackedInt32Array=a[Mesh.ARRAY_BONES].slice(0,4)
 var ww:PackedFloat32Array=a[Mesh.ARRAY_WEIGHTS].slice(0,4)
 for i in range(a[Mesh.ARRAY_VERTEX].size()):
  for k in range(4):
   if absf(a[Mesh.ARRAY_WEIGHTS][4*i+k]-ww[k])>1e-6 or ww[k]>0 and a[Mesh.ARRAY_BONES][4*i+k]!=bb[k]:fail("not original rigid head")
 var v:=PackedVector3Array();var n:=PackedVector3Array();var c:=PackedColorArray();var bones:=PackedInt32Array();var weights:=PackedFloat32Array();var idx:=PackedInt32Array()
 for i in range(data.vertices.size()):
  var p:=vec(data.vertices[i]);var nn:=vec(data.normals[i]);var color:=vec(data.colors[i])
  if not p.is_finite() or not nn.is_finite() or absf(nn.length()-1.)>1e-4 or not base.get_aabb().grow(.00002).has_point(p):fail("invalid or unbounded head")
  v.append(p);n.append(nn);c.append(Color(color.x,color.y,color.z,1));bones.append_array(bb);weights.append_array(ww)
 for i in range(0,data.indices.size(),3):
  var tri:=PackedInt32Array([int(data.indices[i]),int(data.indices[i+2]),int(data.indices[i+1])])
  var cross:Vector3=(v[tri[1]]-v[tri[0]]).cross(v[tri[2]]-v[tri[0]])
  if cross.length()<1e-8 or cross.dot(n[tri[0]]+n[tri[1]]+n[tri[2]])>=0.:fail("triangle winding/degenerate")
  idx.append_array(tri)
 var arrays:Array=[];arrays.resize(Mesh.ARRAY_MAX)
 arrays[Mesh.ARRAY_VERTEX]=v;arrays[Mesh.ARRAY_NORMAL]=n;arrays[Mesh.ARRAY_COLOR]=c
 arrays[Mesh.ARRAY_BONES]=bones;arrays[Mesh.ARRAY_WEIGHTS]=weights;arrays[Mesh.ARRAY_INDEX]=idx
 var mesh:=ArrayMesh.new();mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
 mesh.surface_set_material(0,base.surface_get_material(0));mesh.custom_aabb=base.get_aabb()
 mesh.resource_name="Explorador original - cabeza cercana"
 if ResourceSaver.save(mesh,OUT,ResourceSaver.FLAG_COMPRESS)!=OK:fail("save failed")
 print("PASS original hero head ",idx.size()/3," tris ",v.size()," vertices, original bone ",bb," weights ",ww," one original material, exact custom bounds ",mesh.custom_aabb)
 hero.free();quit()
