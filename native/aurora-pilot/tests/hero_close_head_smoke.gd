extends SceneTree
## V72 visual-only hero resource test: same original near/LOD triangles,
## skin attributes and actual movement, with finite chart tangents.
var hz:=60
var m
var checks:=0
var walked:=0.0
var max_pose_delta:=0.0
var worst_sole_delta:=0.0
var min_old_floor:=INF
var min_new_floor:=INF
var src_body:ArrayMesh
var src_pack:ArrayMesh
var live_body:MeshInstance3D
var live_pack:MeshInstance3D
var body_map:Dictionary
var pack_map:Dictionary
var moving_samples:=0
var original_head:ArrayMesh
var close_head:MeshInstance3D
var neck_pairs:Array=[]
var neck_delta:=0.0
var high_samples:=0
var head_checks:=0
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
  if i==int(hz/3) and is_instance_valid(live_body):
   check(m.touch_move.length()>.12,"sample actual moving pose")
   compare_pose(src_body,live_body,body_map,true);compare_pose(src_pack,live_pack,pack_map,false)
   moving_samples+=1
   check_head_pose()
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
  check(t!=null and t.resource_path.begins_with("res://assets/hero/atlas-v72-") and t.get_image().is_compressed() and t.get_image().has_mipmaps() and t.get_width()==1024 and t.get_height()==512,"existing imported compressed texture")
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
  min_old_floor=minf(min_old_floor,old_y-m.avatar.position.y)
  min_new_floor=minf(min_new_floor,new_y-m.avatar.position.y)
  check(absf(old_y-new_y)<.00009,"no new foot displacement/float/penetration")
func check_head_pose()->void:
 check(m.hero_close_active and close_head.mesh==m.hero_close_art.detailed,"actual near Alto native camera, sculpt selected")
 var skel:=close_head.get_node(close_head.skeleton) as Skeleton3D
 skel.force_update_all_bone_transforms()
 var mats:Array[Transform3D]=[]
 for k in range(close_head.skin.get_bind_count()):
  var bone:int=close_head.skin.get_bind_bone(k)
  if bone<0:bone=skel.find_bone(close_head.skin.get_bind_name(k))
  mats.append(skel.get_bone_global_pose(bone)*close_head.skin.get_bind_pose(k))
 var a:Array=original_head.surface_get_arrays(0);var b:Array=close_head.mesh.surface_get_arrays(0)
 for pair in neck_pairs:
  var p0:=skin_point(a,pair[0],mats,skel.global_transform);var p1:=skin_point(b,pair[1],mats,skel.global_transform)
  neck_delta=maxf(neck_delta,p0.distance_to(p1))
  check(p0.distance_to(p1)<.00009,"original neck world skin invariant")
  head_checks+=1
 high_samples+=1

func run():
 var path:="user://v72_hero_"+str(Time.get_ticks_usec())+".save"
 m=load("res://main.tscn").instantiate();m.local_save_test_path=path;root.add_child(m)
 await frames(hz)
 var actual:Node3D=m.body_visual.get_child(0)
 var base=load("res://assets/explorer-lod.glb").instantiate()
 var ob:MeshInstance3D=base.find_child("Mesh_0",true,false);var op:MeshInstance3D=base.find_child("Original_V138_pack",true,false)
 var cb:MeshInstance3D=actual.find_child("Mesh_0",true,false);var cp:MeshInstance3D=actual.find_child("Original_V138_pack",true,false)
 check(m.hero_loaded and cb.mesh.resource_path=="res://assets/hero/body-v72.res" and cp.mesh.resource_path=="res://assets/hero/pack-v72.res","actual player material loaded")
 check(ob.mesh.resource_path.begins_with("res://assets/explorer-lod.glb::") and op.mesh.resource_path.begins_with("res://assets/explorer-lod.glb::"),"original GLB remains untouched for NPC")
 check(actual.find_child("Original_V138_head",true,false).mesh==base.find_child("Original_V138_head",true,false).mesh,"identical original head in default profile")
 check(m.hero_close_loaded and not m.hero_close_active,"guard mounted, default legacy")
 close_head=actual.find_child("Original_V138_head",true,false);original_head=close_head.mesh
 var guard=m.hero_close_art
 var d:Array=guard.detailed.surface_get_arrays(0);var o:Array=original_head.surface_get_arrays(0)
 check(d[Mesh.ARRAY_INDEX].size()/3==1770 and guard.detailed.get_surface_count()==1 and guard.detailed.surface_get_material(0)==original_head.surface_get_material(0),"exact head cap and existing material")
 var near:PackedVector3Array=d[Mesh.ARRAY_VERTEX];var old:PackedVector3Array=o[Mesh.ARRAY_VERTEX]
 for k in range(near.size()):
  check(near[k].is_finite() and d[Mesh.ARRAY_NORMAL][k].is_finite() and absf(d[Mesh.ARRAY_NORMAL][k].length()-1.)<.002,"finite geometry normals")
  check(d[Mesh.ARRAY_BONES][k*4]==6 and absf(d[Mesh.ARRAY_WEIGHTS][k*4]-1.)<1e-6,"exact rigid original head bone")
  for j in range(1,4):check(absf(d[Mesh.ARRAY_WEIGHTS][k*4+j])<1e-6,"no blended weight added")
 for k in range(0,d[Mesh.ARRAY_INDEX].size(),3):
  var a:int=d[Mesh.ARRAY_INDEX][k];var b:int=d[Mesh.ARRAY_INDEX][k+1];var c:int=d[Mesh.ARRAY_INDEX][k+2]
  var cross:Vector3=(near[b]-near[a]).cross(near[c]-near[a])
  check(cross.length()>1e-8 and cross.dot(d[Mesh.ARRAY_NORMAL][a]+d[Mesh.ARRAY_NORMAL][b]+d[Mesh.ARRAY_NORMAL][c])<0.,"clockwise nondegenerate actual head")
 for i in range(old.size()):
  if old[i].y>1.472:continue
  var found:=-1
  for j in range(near.size()):
   if old[i].distance_to(near[j])<.000001:found=j;break
  check(found>=0,"all original indexed neck vertices preserved")
  check(o[Mesh.ARRAY_COLOR][i]==d[Mesh.ARRAY_COLOR][found],"exact neck color")
  neck_pairs.append([i,found])
 check(neck_pairs.size()==192,"original 33 unique neck points")
 check(guard.update(2,true,4.7),"near enter")
 check(guard.update(2,true,5.3),"hysteresis retains near")
 check(not guard.update(2,true,5.9),"exit far")
 check(not guard.update(2,true,5.3),"hysteresis retains far")
 check(guard.update(2,true,4.7),"re-enter")
 check(not guard.update(2,false,1.0),"invalid camera falls back")
 check(guard.update(2,true,4.7),"near valid")
 check(not guard.update(1,true,1.0) and close_head.mesh==original_head,"balanced exact")
 check(not guard.update(0,true,1.0),"Ahorro original")
 check(base.find_child("Original_V138_head",true,false).mesh==original_head,"other GLB instance untouched")
 check(cb.skin==ob.skin and cp.skin==op.skin and actual.scale==Vector3.ONE*.95,"original skins and scale retained")
 var mapping_body:=map_validate(ob.mesh,cb.mesh,29298)
 var mapping_pack:=map_validate(op.mesh,cp.mesh,432)
 src_body=ob.mesh;src_pack=op.mesh;live_body=cb;live_pack=cp;body_map=mapping_body;pack_map=mapping_pack
 compare_pose(ob.mesh,cb,mapping_body,true);compare_pose(op.mesh,cp,mapping_pack,false)
 var state:Dictionary=m.pilot_state.state.duplicate(true)
 m.weather.set_process(false);m.weather.apply_phase(0)
 m.quality.set_mode(2,false);await frames(4);check_head_pose()
 for target:Vector2 in [Vector2(4.42,25.96),Vector2(7.25,25.96),Vector2(3.1,25.96),Vector2(1.5,27.2),Vector2(1.5,30.0),Vector2(1.5,33.3),Vector2(4.55,33.3),Vector2(1.5,33.3)]:
  await walk(target)
  compare_pose(ob.mesh,cb,mapping_body,true);compare_pose(op.mesh,cp,mapping_pack,false);check_head_pose()
 check(moving_samples>=4,"at least four actual moving animation poses")
 check(state.credits==m.pilot_state.state.credits and state.xp==m.pilot_state.state.xp and state.gear==m.pilot_state.state.gear and state.resources==m.pilot_state.state.resources,"player economy unchanged")
 check(high_samples>=9 and neck_delta<.00009,"actual native moving head pose invariants")
 m.quality.set_mode(0,false);await frames(4);check(close_head.mesh==original_head and not m.hero_close_active,"actual lower profile restores exact old mesh")
 print("HEAD_CLOSE ",hz,"Hz poses ",high_samples," neck probes ",head_checks," max neck skin delta ",neck_delta,"; no extra textures/surfaces")
 print("STATE_SHA ",JSON.stringify(m.pilot_state.state).sha256_text()," SAVE_SHA ",FileAccess.get_file_as_bytes(path).hex_encode().sha256_text())
 print("PASS V72 hero ",hz," Hz ",checks," checks, ",walked," m, max skin delta ",max_pose_delta," m; moving samples ",moving_samples,"; old/new sole min floor offset ",min_old_floor," / ",min_new_floor,"; worst sole delta ",worst_sole_delta)
 base.free();root.remove_child(m);m.free()
 for suffix in ["",".bak"]:DirAccess.remove_absolute(path+suffix)
 quit(0)
