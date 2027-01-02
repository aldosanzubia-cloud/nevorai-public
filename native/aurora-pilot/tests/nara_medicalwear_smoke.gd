extends SceneTree
## Native touch and actual medical dispatch; prove presentation-only substitution.
var hz:=60
var m
var n
var checks:=0
var walked:=0.0
var max_pose_delta:=0.0
var worst_sole_delta:=0.0
var min_old_floor:=INF
var min_new_floor:=INF
func _initialize():
 var a:=OS.get_cmdline_user_args()
 if not a.is_empty():hz=clampi(int(a[0]),30,60)
 Engine.physics_ticks_per_second=hz;call_deferred("run")
func check(ok:bool,msg:String):
 checks+=1
 if not ok:push_error(msg);quit(1);assert(ok,msg)
func touch(p:Vector2,pressed:bool):
 var e:=InputEventScreenTouch.new();e.index=21;e.position=p;e.pressed=pressed;m.get_viewport().push_input(e,true)
func drag(p:Vector2,d:Vector2):
 var e:=InputEventScreenDrag.new();e.index=21;e.position=p;e.relative=d;m.get_viewport().push_input(e,true)
func step():
 var old:Vector3=m.avatar.position
 await physics_frame
 var d:=Vector2(m.avatar.position.x-old.x,m.avatar.position.z-old.z).length()
 check(m.recovery_count==0 and m.avatar.position.y>-1.2 and d<.24,"continuous route")
 walked+=d
func frames(n:int):
 for i in range(n):await step()
func walk(target:Vector2):
 var h:Control=m.touch_hud
 var p:Vector2=h.safe_rect.position+h.safe_rect.size*Vector2(.20,.82)
 var previous:=Vector2.ZERO
 touch(p,true)
 var found:=false
 for i in range(hz*35):
  var delta:=target-Vector2(m.avatar.position.x,m.avatar.position.z)
  if delta.length()<.11:found=true;break
  var local:=Vector3(delta.x,0,delta.y).rotated(Vector3.UP,-m.camera_rig.smoothed_yaw)
  var joy:Vector2=Vector2(local.x,local.z).normalized()*70.*h.scale_ui*clampf(delta.length()*1.75,.40,1.)
  drag(p+joy,joy-previous);previous=joy
  check(m.move_id==21 and m.touch_move.length()>.12,"real joystick")
  await step()
 touch(p+previous,false);await frames(ceili(hz*.35))
 check(found and m.avatar.is_on_floor() and m.move_id<0 and Vector2(m.avatar.position.x,m.avatar.position.z).distance_to(target)<.30,"walk "+str(target))
func decode(raw:PackedByteArray)->PackedInt32Array:
 var a:=PackedInt32Array();a.resize(raw.size()/2)
 for i in range(a.size()):a[i]=raw.decode_u16(i*2)
 return a
func levels(mesh:ArrayMesh)->Array:
 var a:Array=mesh.surface_get_arrays(0)
 var out:Array=[a[Mesh.ARRAY_INDEX]]
 var lods:Array=mesh.get("_surfaces")[0].get("lods",[])
 for i in range(0,lods.size(),2):out.append(decode(lods[i+1]))
 return out
func map_validate(old:ArrayMesh,art:ArrayMesh,expected:int)->Dictionary:
 var a:Array=old.surface_get_arrays(0);var b:Array=art.surface_get_arrays(0)
 var v0:PackedVector3Array=a[Mesh.ARRAY_VERTEX];var v1:PackedVector3Array=b[Mesh.ARRAY_VERTEX]
 var map:Dictionary={}
 var ls0:Array=levels(old);var ls1:Array=levels(art)
 check(ls0.size()==ls1.size() and art.surface_get_array_index_len(0)==expected,"unchanged near and LOD counts")
 var s0:Array=old.get("_surfaces")[0].lods;var s1:Array=art.get("_surfaces")[0].lods
 for k in range(0,s0.size(),2):check(absf(float(s0[k])-float(s1[k]))<.000001,"exact LOD threshold")
 for j in range(ls0.size()):
  var i0:PackedInt32Array=ls0[j];var i1:PackedInt32Array=ls1[j]
  check(i0.size()==i1.size(),"unchanged LOD triangle counts")
  for k in range(i0.size()):
   var x:=i0[k];var y:=i1[k]
   if map.has(y):check(map[y]==x,"UV seam correspondence")
   else:map[y]=x
   check(v0[x].distance_to(v1[y])<.000001,"exact position")
   check(a[Mesh.ARRAY_NORMAL][x].dot(b[Mesh.ARRAY_NORMAL][y])>.99995,"unchanged normal")
   check(a[Mesh.ARRAY_COLOR][x]==b[Mesh.ARRAY_COLOR][y],"exact color")
   for i in range(4):
    check(a[Mesh.ARRAY_BONES][x*4+i]==b[Mesh.ARRAY_BONES][y*4+i],"exact joint")
    check(absf(a[Mesh.ARRAY_WEIGHTS][x*4+i]-b[Mesh.ARRAY_WEIGHTS][y*4+i])<.00002,"exact skin weight")
   if k%3==0:
    var uv:PackedVector2Array=b[Mesh.ARRAY_TEX_UV]
    var u:=uv[i1[k+1]]-uv[y];var w:=uv[i1[k+2]]-uv[y]
    check(absf(u.cross(w))>1e-12,"nondegenerate UV at every LOD")
 for k in range(v1.size()):
  check(map.has(k),"all recharted vertices correspond")
  var t:PackedFloat32Array=b[Mesh.ARRAY_TANGENT]
  var tangent:=Vector3(t[4*k],t[4*k+1],t[4*k+2])
  var n:Vector3=b[Mesh.ARRAY_NORMAL][k]
  check(tangent.is_finite() and absf(tangent.length()-1.)<.001 and absf(tangent.dot(n))<.002 and absf(absf(t[4*k+3])-1.)<.001,"finite orthonormal tangents and handedness")
  var u:Vector2=b[Mesh.ARRAY_TEX_UV][k]
  check(u.is_finite() and u.x>=0 and u.x<=1 and u.y>=0 and u.y<=1,"bounded UV")
 var mat:=art.surface_get_material(0) as StandardMaterial3D
 check(mat!=null and mat.normal_enabled and mat.roughness_texture_channel==BaseMaterial3D.TEXTURE_CHANNEL_GREEN and mat.metallic_texture_channel==BaseMaterial3D.TEXTURE_CHANNEL_BLUE and mat.vertex_color_use_as_albedo and not mat.vertex_color_is_srgb,"original vertex material plus physically authored channels")
 check(mat.texture_filter==BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC and mat.transparency==BaseMaterial3D.TRANSPARENCY_DISABLED,"opaque mipmapped atlas")
 for t:Texture2D in [mat.albedo_texture,mat.normal_texture,mat.roughness_texture]:
  check(t!=null and t.resource_path.begins_with("res://assets/nara/atlas-medical-") and t.get_image().is_compressed() and t.get_image().has_mipmaps() and t.get_width()==1024 and t.get_height()==512,"existing imported compressed texture")
 return map
func skin_point(a:Array,i:int,matrices:Array,global:Transform3D)->Vector3:
 var p:Vector3=a[Mesh.ARRAY_VERTEX][i]
 var out:=Vector3.ZERO;var sum:=0.
 for k in range(4):
  var w:float=a[Mesh.ARRAY_WEIGHTS][i*4+k];var bone:int=a[Mesh.ARRAY_BONES][i*4+k]
  if w>0.0:out+=(matrices[bone]*p)*w;sum+=w
 return global*(out/sum) if sum>.00001 else global*p
func compare_pose(source:ArrayMesh,node:MeshInstance3D,map:Dictionary,foot:bool):
 var skel:=node.get_node(node.skeleton) as Skeleton3D
 check(skel.get_bone_count()==53,"original skeleton retained")
 skel.force_update_all_bone_transforms()
 var a:Array=source.surface_get_arrays(0);var b:Array=node.mesh.surface_get_arrays(0)
 var mats:Array[Transform3D]=[]
 for k in range(node.skin.get_bind_count()):
  var bone:int=node.skin.get_bind_bone(k)
  if bone<0:bone=skel.find_bone(node.skin.get_bind_name(k))
  check(bone>=0,"original skin bind")
  mats.append(skel.get_bone_global_pose(bone)*node.skin.get_bind_pose(k))
 var old_y:=INF;var new_y:=INF
 for i in map:
  var old:int=map[i]
  var p0:=skin_point(a,old,mats,skel.global_transform)
  var p1:=skin_point(b,i,mats,skel.global_transform)
  var delta:=p0.distance_to(p1)
  max_pose_delta=maxf(max_pose_delta,delta)
  check(delta<.00009,"identical actual animated skin including chart seams")
  if foot and a[Mesh.ARRAY_VERTEX][old].y<.10:
   old_y=minf(old_y,p0.y);new_y=minf(new_y,p1.y)
 if foot:
  worst_sole_delta=maxf(worst_sole_delta,absf(old_y-new_y))
  min_old_floor=minf(min_old_floor,old_y-n.position.y)
  min_new_floor=minf(min_new_floor,new_y-n.position.y)
  check(absf(old_y-new_y)<.00009,"no new foot displacement/float/penetration")
func v3(v:Vector3)->Array:return [v.x,v.y,v.z]
func c3(c:Color)->Array:return [c.r,c.g,c.b]
func dump_actual(node:MeshInstance3D,local:Transform3D,camera:Camera3D)->Dictionary:
 var a:Array=node.mesh.surface_get_arrays(0);var v:PackedVector3Array=a[Mesh.ARRAY_VERTEX];var ns:PackedVector3Array=a[Mesh.ARRAY_NORMAL];var colors:PackedColorArray=a[Mesh.ARRAY_COLOR];var ta:PackedFloat32Array=a[Mesh.ARRAY_TANGENT]
 var mat:=node.mesh.surface_get_material(0) as StandardMaterial3D
 var skel:=node.get_node(node.skeleton) as Skeleton3D;skel.force_update_all_bone_transforms()
 var mats:Array[Transform3D]=[]
 for k in range(node.skin.get_bind_count()):
  var bone:int=node.skin.get_bind_bone(k)
  if bone<0:bone=skel.find_bone(node.skin.get_bind_name(k))
  mats.append(skel.get_bone_global_pose(bone)*node.skin.get_bind_pose(k))
 var verts:Array=[];var normals:Array=[];var tangents:Array=[];var cs:Array=[];var uvs:Array=[];var projection:Array=[]
 for i in range(v.size()):
  var point:=Vector3.ZERO;var norm:=Vector3.ZERO;var tangent:=Vector3.ZERO;var total:=0.0
  var tangent0:=Vector3(ta[4*i],ta[4*i+1],ta[4*i+2]) if ta.size()==v.size()*4 else Vector3.RIGHT
  for k in range(4):
   var w:float=a[Mesh.ARRAY_WEIGHTS][i*4+k];var bone:int=a[Mesh.ARRAY_BONES][i*4+k]
   if w>0.:
    point+=(mats[bone]*v[i])*w;norm+=(mats[bone].basis*ns[i])*w;tangent+=(mats[bone].basis*tangent0)*w;total+=w
  var world:Vector3=skel.global_transform*(point/total)
  var vn:Vector3=(local.basis*skel.global_basis*norm).normalized();var vt:Vector3=(local.basis*skel.global_basis*tangent).normalized()
  verts.append(v3(local*world));normals.append(v3(vn));tangents.append([vt.x,vt.y,vt.z,ta[4*i+3] if ta.size()==v.size()*4 else 1.]);cs.append(c3(colors[i]))
  if a[Mesh.ARRAY_TEX_UV]!=null:
   var uv:Vector2=a[Mesh.ARRAY_TEX_UV][i];uvs.append([uv.x,uv.y])
  var px:Vector2=camera.unproject_position(world);var camspace:Vector3=camera.global_transform.affine_inverse()*world
  projection.append([px.x,px.y,camspace.z])
 return {"name":str(node.name),"vertices":verts,"normals":normals,"tangents":tangents,"colors":cs,"uv":uvs,"indices":Array(a[Mesh.ARRAY_INDEX]),"albedo":mat.albedo_texture.resource_path if mat.albedo_texture!=null else "","normal":mat.normal_texture.resource_path if mat.normal_texture!=null else "","normal_scale":mat.normal_scale,"projection":projection}
func capture_actual(folder:String,originals:Array[ArrayMesh],lives:Array[MeshInstance3D]):
 var camera:Camera3D=m.get_viewport().get_camera_3d()
 var local:Transform3D=n.visual.global_transform.affine_inverse()
 var viewport_size:Vector2=m.get_viewport().get_visible_rect().size
 var eye:Vector3=local.basis*(camera.global_position-n.global_position)
 for before in [true,false]:
  var current:Array[Mesh]=[];var npc:Array=[];var player:Array=[]
  for i in range(3):
   current.append(lives[i].mesh)
   if before:lives[i].mesh=originals[i]
   npc.append(dump_actual(lives[i],local,camera))
   lives[i].mesh=current[i]
  for hero:MeshInstance3D in m.body_visual.find_children("*","MeshInstance3D",true,false):
   if hero.skin!=null:player.append(dump_actual(hero,local,camera))
  var tag:String="before" if before else "after"
  var out:=FileAccess.open(folder+"/"+tag+"-native.json",FileAccess.WRITE)
  out.store_string(JSON.stringify({"name":tag,"surfaces":npc,"player":player,"camera_eye":v3(eye),"viewport":[viewport_size.x,viewport_size.y],"camera_fov":camera.fov,"walked":walked,"nara_traveled":n.traveled,"clip":n.animation.current_animation,"clip_time":n.animation.current_animation_position}));out.close()
 print("CAP actual native camera ",viewport_size," local eye ",eye," player walk ",walked," Nara dispatch ",n.traveled)
func run():
 var path:="user://nara_medical_art_"+str(Time.get_ticks_usec())+".save"
 m=load("res://main.tscn").instantiate();m.local_save_test_path=path;root.add_child(m)
 await frames(hz)
 n=m.emergency
 check(n.art_loaded and n.medicalwear_loaded and n.model_triangles==10698 and n.model_surfaces==3 and n.mid_valid and n.mid_triangles==5348,"real Nara art and old exact levels")
 var base=load("res://assets/nara-medic.glb").instantiate()
 var originals:Array[ArrayMesh]=[];var lives:Array[MeshInstance3D]=[];var maps:Array[Dictionary]=[]
 for name in ["Mesh_0","Original_V138_head","Original_V138_pack"]:
  var old:MeshInstance3D=base.find_child(name,true,false)
  var live:MeshInstance3D=n.visual.find_child(name,true,false)
  check(live.skin==old.skin and live.get_parent().name==old.get_parent().name,"original skin and parent")
  var candidate:ArrayMesh=n.near_meshes[n.rig_meshes.find(live)]
  check(candidate.resource_path.begins_with("res://assets/nara/") and old.mesh.resource_path.begins_with("res://assets/nara-medic.glb::"),"isolated Nara native resources")
  originals.append(old.mesh);lives.append(live);maps.append(map_validate(old.mesh,candidate,old.mesh.surface_get_array_index_len(0)))
 check(n.visual.get_child(0).scale==Vector3.ONE*.96,"exact scale")
 var shapes=n.find_children("*","CollisionShape3D",true,false)
 check(shapes.size()==1 and shapes[0].shape is CapsuleShape3D and absf(shapes[0].shape.radius-.25)<.0001 and absf(shapes[0].shape.height-1.68)<.0001,"same capsule")
 var status:Dictionary=m.pilot_state.state.duplicate(true)
 m.weather.set_process(false);m.weather.apply_phase(0)
 m.quality.set_mode(0,false);await frames(hz)
 check(n.mid_active and n.selected_triangles==5348,"saving far exact old mid")
 for i in range(3):
  var near:Mesh=n.near_meshes[i];var mid:Mesh=n.mid_meshes[i];var a:Array=near.surface_get_arrays(0);var b:Array=mid.surface_get_arrays(0)
  for attr in [Mesh.ARRAY_VERTEX,Mesh.ARRAY_COLOR,Mesh.ARRAY_BONES,Mesh.ARRAY_WEIGHTS,Mesh.ARRAY_TEX_UV]:check(a[attr]==b[attr],"same exact mid vertex, skin, color and UV arrays "+str(attr))
  # Godot repacks octahedral normals/tangents on explicit mid reconstruction.
  for j in range(a[Mesh.ARRAY_NORMAL].size()):
   check(a[Mesh.ARRAY_NORMAL][j].dot(b[Mesh.ARRAY_NORMAL][j])>.99995,"mid normal quantization")
   var t1:=Vector3(a[Mesh.ARRAY_TANGENT][4*j],a[Mesh.ARRAY_TANGENT][4*j+1],a[Mesh.ARRAY_TANGENT][4*j+2])
   var t2:=Vector3(b[Mesh.ARRAY_TANGENT][4*j],b[Mesh.ARRAY_TANGENT][4*j+1],b[Mesh.ARRAY_TANGENT][4*j+2])
   check(t1.dot(t2)>.99995 and a[Mesh.ARRAY_TANGENT][4*j+3]==b[Mesh.ARRAY_TANGENT][4*j+3],"mid tangent quantization and handedness")
 m.quality.set_mode(2,false);await frames(hz/3)
 check(not n.mid_active and n.selected_triangles==10698,"high near old full count")
 for i in range(3):compare_pose(originals[i],lives[i],maps[i],i==0)
 for target:Vector2 in [Vector2(4.42,25.96),Vector2(3.1,25.96),Vector2(1.5,27.2),Vector2(1.5,30.),Vector2(1.5,33.3),Vector2(2.7,33.3),Vector2(2.7,31.5)]:
  await walk(target)
 var old_travel:float=n.traveled
 check(n.dispatch().contains("recibida"),"real medical response initiated")
 var motion:=0
 for i in range(hz*8):
  await frames(1)
  if n.animation.current_animation=="Walk" and n.traveled>old_travel+.15 and i%maxi(1,hz/2)==0:
   for j in range(3):
    if j==1 and n.close_head_active:
     check(lives[j].mesh.resource_path=="res://assets/nara/head-close-study.res" and n.selected_triangles==12398,"Alto-close separately bounded head; dedicated sculpt test validates geometry")
    else:compare_pose(originals[j],lives[j],maps[j],j==0)
   motion+=1
  if n.phase=="waiting":break
 check(motion>=3 and n.traveled>1. and n.phase=="waiting","actual Nara moving poses and rendezvous")
 m.quality.set_mode(0,false);await frames(hz/2);check(not n.mid_active and n.selected_triangles==10698,"near saving restores exact full")
 for i in range(3):compare_pose(originals[i],lives[i],maps[i],i==0)
 if OS.get_cmdline_user_args().size()>1:capture_actual(OS.get_cmdline_user_args()[1],originals,lives)
 check(status.credits==m.pilot_state.state.credits and status.xp==m.pilot_state.state.xp and status.resources==m.pilot_state.state.resources,"no art economic side effects")
 print("PASS Nara medical art ",hz," Hz ",checks," checks, ",walked,"m actual player touch, ",n.traveled,"m actual Nara dispatch, ",motion," moving samples; max skin delta ",max_pose_delta,"m sole delta ",worst_sole_delta,"m, old/new sole offsets ",min_old_floor,"/",min_new_floor)
 base.free();root.remove_child(m);m.free()
 for suffix in ["",".bak"]:DirAccess.remove_absolute(path+suffix)
 quit(0)
