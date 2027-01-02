extends SceneTree
## OFFLINE asset authoring only. Re-chart existing Nara uniform, face and
## medical bag via padded bind-space projections. Every near/imported LOD
## triangle retains original positions, normal, color and four joint weights;
## split only at UV charts. No skeleton, skin, animation, geometry or
## original Nara GLB changes.
const OUT:="res://assets/nara/"
const SOURCE:="res://assets/nara-medic.glb"
const PAD:=5.0
const ATLAS:=Vector2(1024,512)
var manifest:Dictionary={}
class ChartBuilder:
 var original:Array
 var kind:int
 var map:Dictionary={}
 var source_vertex:=PackedInt32Array()
 var positions:=PackedVector3Array()
 var normals:=PackedVector3Array()
 var colors:=PackedColorArray()
 var uv:=PackedVector2Array()
 var bones:=PackedInt32Array()
 var weights:=PackedFloat32Array()
 var tangents:=PackedFloat32Array()
 var tangent_sum:=PackedVector3Array()
 var bitangent_sum:=PackedVector3Array()
 var lod_counts:Array=[]
 var degenerates:=0
 var uv_failures:=0
 func chart(a:int,b:int,c:int)->int:
  var p:PackedVector3Array=original[Mesh.ARRAY_VERTEX]
  var ns:PackedVector3Array=original[Mesh.ARRAY_NORMAL]
  var n:Vector3=-(p[b]-p[a]).cross(p[c]-p[a])
  var avg:Vector3=ns[a]+ns[b]+ns[c]
  if n.length_squared()<1e-15:n=avg
  elif n.dot(avg)<0:n=-n
  var t:=n.abs()
  if t.z>=t.x and t.z>=t.y:return 0 if n.z>=0 else 1
  if t.x>=t.y:return 2 if n.x>=0 else 3
  return 4 if n.y>=0 else 5
 func project(p:Vector3,k:int)->Vector2:
  var lo:Vector3=[Vector3(-.535,0.,-.350),Vector3(-.139,1.410,-.153),Vector3(-.131,.989,.081)][kind]
  var hi:Vector3=[Vector3(.535,1.470,.140),Vector3(.128,1.755,.145),Vector3(.128,1.340,.218)][kind]
  var a:int=0 if k<2 or k>=4 else 2
  var b:int=1 if k<4 else 2
  var u:=clampf((p[a]-lo[a])/(hi[a]-lo[a]),0.,1.)
  var v:=1.0-clampf((p[b]-lo[b])/(hi[b]-lo[b]),0.,1.)
  var size:float=[192.,128.,96.][kind]
  var corner:Vector2=[Vector2(0,0),Vector2(576,0),Vector2(576,256)][kind]+Vector2((k%3)*size,(k/3)*size)
  return (corner+Vector2(5.,5.)+Vector2(u,v)*(size-1.-10.))/Vector2(1024.,512.)
 func vertex(index:int,k:int)->int:
  var key:=index*6+k
  if map.has(key):return map[key]
  var j:=positions.size()
  map[key]=j;source_vertex.append(index)
  var p:Vector3=original[Mesh.ARRAY_VERTEX][index]
  positions.append(p)
  normals.append(original[Mesh.ARRAY_NORMAL][index])
  colors.append(original[Mesh.ARRAY_COLOR][index])
  uv.append(project(p,k))
  for i in range(4):
   bones.append(original[Mesh.ARRAY_BONES][index*4+i])
   weights.append(original[Mesh.ARRAY_WEIGHTS][index*4+i])
  tangent_sum.append(Vector3.ZERO);bitangent_sum.append(Vector3.ZERO)
  return j
 func accumulate(a:int,b:int,c:int)->void:
  var e1:Vector3=positions[b]-positions[a];var e2:Vector3=positions[c]-positions[a]
  var q1:Vector2=uv[b]-uv[a];var q2:Vector2=uv[c]-uv[a]
  var den:=q1.cross(q2)
  var area:=e1.cross(e2).length()
  if area<=1e-10:degenerates+=1;return
  if absf(den)<1e-12:uv_failures+=1;return
  var t:Vector3=(e1*q2.y-e2*q1.y)/den
  var b0:Vector3=(e2*q1.x-e1*q2.x)/den
  if not t.is_finite() or not b0.is_finite():uv_failures+=1;return
  for j in [a,b,c]:
   tangent_sum[j]+=t*area;bitangent_sum[j]+=b0*area
 func rebuild(indices:PackedInt32Array)->PackedInt32Array:
  var result:=PackedInt32Array()
  for i in range(0,indices.size(),3):
   var a:=indices[i];var b:=indices[i+1];var c:=indices[i+2]
   var k:=chart(a,b,c)
   var x:=vertex(a,k);var y:=vertex(b,k);var z:=vertex(c,k)
   result.append_array(PackedInt32Array([x,y,z]))
   accumulate(x,y,z)
  return result
 func finalize_tangents()->void:
  for i in range(positions.size()):
   var n:=normals[i].normalized()
   var t:=tangent_sum[i]-n*tangent_sum[i].dot(n)
   if t.length_squared()<1e-12:
    var axis:=Vector3.RIGHT if absf(n.x)<.8 else Vector3.UP
    t=axis-n*axis.dot(n)
   t=t.normalized()
   var hand:float=-1. if n.cross(t).dot(bitangent_sum[i])<0 else 1.
   tangents.append_array(PackedFloat32Array([t.x,t.y,t.z,hand]))
 func dictionary(near:PackedInt32Array)->Array:
  var a:Array=[];a.resize(Mesh.ARRAY_MAX)
  a[Mesh.ARRAY_VERTEX]=positions;a[Mesh.ARRAY_NORMAL]=normals;a[Mesh.ARRAY_COLOR]=colors;a[Mesh.ARRAY_TEX_UV]=uv
  a[Mesh.ARRAY_TANGENT]=tangents;a[Mesh.ARRAY_BONES]=bones;a[Mesh.ARRAY_WEIGHTS]=weights;a[Mesh.ARRAY_INDEX]=near
  return a
 func verify(source_indices:PackedInt32Array,dest:PackedInt32Array)->bool:
  if source_indices.size()!=dest.size():return false
  for j in range(source_indices.size()):
   if source_vertex[dest[j]]!=source_indices[j]:return false
  return true

func _initialize():call_deferred("go")
func fail(msg:String):
 push_error(msg);quit(1);assert(false,msg)
func decode(data:PackedByteArray)->PackedInt32Array:
 var a:=PackedInt32Array();a.resize(data.size()/2)
 for j in range(a.size()):a[j]=data.decode_u16(j*2)
 return a
func detail_material(base:StandardMaterial3D)->StandardMaterial3D:
 var m:=base.duplicate() as StandardMaterial3D
 m.resource_name="Nara original medical uniform atlas"
 m.albedo_texture=load(OUT+"atlas-medical-color.png")
 m.normal_enabled=true;m.normal_texture=load(OUT+"atlas-medical-normal.png");m.normal_scale=.45
 m.roughness=1.;m.roughness_texture=load(OUT+"atlas-medical-orm.png");m.roughness_texture_channel=BaseMaterial3D.TEXTURE_CHANNEL_GREEN
 m.metallic=1.;m.metallic_texture=m.roughness_texture;m.metallic_texture_channel=BaseMaterial3D.TEXTURE_CHANNEL_BLUE
 m.texture_filter=BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
 m.texture_repeat=false
 return m
func author(source:ArrayMesh,kind:int,path:String)->bool:
 var a:Array=source.surface_get_arrays(0)
 var v:PackedVector3Array=a[Mesh.ARRAY_VERTEX]
 var idx:PackedInt32Array=a[Mesh.ARRAY_INDEX]
 var builder:=ChartBuilder.new();builder.original=a;builder.kind=kind
 var near:=builder.rebuild(idx)
 if not builder.verify(idx,near):return false
 var lods:=source.get("_surfaces")[0].get("lods",[]) as Array
 var mapped_lods:Dictionary={}
 var counts:Array=[]
 for j in range(0,lods.size(),2):
  var raw:PackedByteArray=lods[j+1]
  var original_idx:=decode(raw)
  var mapped:=builder.rebuild(original_idx)
  if not builder.verify(original_idx,mapped):return false
  mapped_lods[float(lods[j])]=mapped
  counts.append(original_idx.size()/3)
 builder.finalize_tangents()
 if builder.uv_failures>0:return false
 var result:=ArrayMesh.new()
 result.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,builder.dictionary(near),[],mapped_lods,0)
 result.surface_set_material(0,detail_material(source.surface_get_material(0)))
 result.resource_name=["Nara medic uniform","Nara face and hair","Nara medical bag"][kind]
 if result.get_surface_count()!=1 or result.surface_get_array_index_len(0)!=idx.size():return false
 var err:=ResourceSaver.save(result,path,ResourceSaver.FLAG_COMPRESS)
 if err!=OK:return false
 manifest[path]={"source_vertices":v.size(),"new_vertices":builder.positions.size(),"triangles":idx.size()/3,"lod_triangles":counts,"degenerate_source_triangles_all_levels":builder.degenerates,"uv_failures":builder.uv_failures,"aabb":str(result.get_aabb())}
 print(path," ",manifest[path])
 return true
func go():
 var r=load(SOURCE).instantiate();root.add_child(r)
 var body:MeshInstance3D=r.find_child("Mesh_0",true,false)
 var pack:MeshInstance3D=r.find_child("Original_V138_pack",true,false)
 if not is_instance_valid(body) or not is_instance_valid(pack):fail("original sources absent")
 var head:MeshInstance3D=r.find_child("Original_V138_head",true,false)
 if not is_instance_valid(head):fail("head absent")
 if not author(head.mesh,1,OUT+"head-medical.res"):fail("head authoring failed")
 if not author(body.mesh,0,OUT+"body-medical.res"):fail("body authoring failed")
 if not author(pack.mesh,2,OUT+"pack-medical.res"):fail("pack authoring failed")
 var f:=FileAccess.open(OUT+"authoring-medical.json",FileAccess.WRITE)
 f.store_string(JSON.stringify(manifest,"  "));f.close()
 root.remove_child(r);r.free();quit(0)
