extends SceneTree
## Alto-close only face study: exact original neck and skin; actual native
## touch, real paramedic dispatch, old profiles, quality/hysteresis and pose.
var hz:=60
var m
var n
var checks:=0
var walked:=0.0
var max_neck_delta:=0.0
var max_projection_delta:=0.0
var neck_map:Dictionary={}
var observed_high:=0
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

func support_triangle(p:Vector3,a:Vector3,b:Vector3,c:Vector3)->bool:
 var u:=b-a;var v:=c-a;var w:=p-a
 var uu:=u.dot(u);var uv:=u.dot(v);var vv:=v.dot(v);var wu:=w.dot(u);var wv:=w.dot(v)
 var den:=uu*vv-uv*uv
 if absf(den)<1e-16:return false
 var x:float=(wu*vv-wv*uv)/den;var y:float=(wv*uu-wu*uv)/den
 return x>=-.0005 and y>=-.0005 and x+y<=1.0005 and (a+u*x+v*y).distance_to(p)<.000003
func validate_geometry(base:ArrayMesh,high:ArrayMesh):
 var before:Array=base.surface_get_arrays(0);var after:Array=high.surface_get_arrays(0)
 var old:PackedVector3Array=before[Mesh.ARRAY_VERTEX];var new:PackedVector3Array=after[Mesh.ARRAY_VERTEX]
 var src_idx:PackedInt32Array=before[Mesh.ARRAY_INDEX];var idx:PackedInt32Array=after[Mesh.ARRAY_INDEX]
 var ns:PackedVector3Array=after[Mesh.ARRAY_NORMAL];var uv:PackedVector2Array=after[Mesh.ARRAY_TEX_UV];var tangents:PackedFloat32Array=after[Mesh.ARRAY_TANGENT]
 check(base.get_surface_count()==1 and high.get_surface_count()==1 and idx.size()==7464 and src_idx.size()==2364,"one head surface 788 to 2488")
 check(new.size()==1752 and base.get_aabb().grow(.00002).encloses(high.get_aabb()),"same local envelope; UV chart vertices")
 for i in range(new.size()):
  check(new[i].is_finite() and ns[i].is_finite() and uv[i].is_finite() and uv[i].x>=0 and uv[i].x<=1 and uv[i].y>=0 and uv[i].y<=1,"finite bounded vertex/UV")
  check(after[Mesh.ARRAY_BONES][4*i]==6 and absf(after[Mesh.ARRAY_WEIGHTS][4*i]-1.)<.00001 and absf(after[Mesh.ARRAY_WEIGHTS][4*i+1]+after[Mesh.ARRAY_WEIGHTS][4*i+2]+after[Mesh.ARRAY_WEIGHTS][4*i+3])<.00001,"exact original head bone influence")
  var t:=Vector3(tangents[4*i],tangents[4*i+1],tangents[4*i+2])
  check(t.is_finite() and absf(t.length()-1.)<.001 and absf(t.dot(ns[i]))<.002 and absf(absf(tangents[4*i+3])-1.)<.001,"orthonormal tangent")
 for i in range(0,idx.size(),3):
  var a:int=idx[i];var b:int=idx[i+1];var c:int=idx[i+2]
  var normal:Vector3=(new[b]-new[a]).cross(new[c]-new[a])
  check(normal.length()>1e-8 and absf((uv[b]-uv[a]).cross(uv[c]-uv[a]))>1e-12,"nondegenerate UV and triangle")
  check(normal.normalized().dot((ns[a]+ns[b]+ns[c]).normalized())<.02,"correct native clockwise winding")
 var neck_unique:Dictionary={}
 for i in range(old.size()):
  if old[i].y>1.472:continue
  var nearest:=-1;var dist:=INF
  for j in range(new.size()):
   var delta:=old[i].distance_to(new[j])
   if delta<dist:dist=delta;nearest=j
  check(nearest>=0 and dist<.000001,"exact original neck contact vertices")
  neck_map[i]=nearest;neck_unique[old[i]]=true
 check(neck_unique.size()==33,"33 original locked neck points")
 var tested:Dictionary={}
 for i in range(new.size()):
  var q:=new[i]
  if q.y>1.472 or tested.has(q):continue
  tested[q]=true
  var found:=false
  for t in range(0,src_idx.size(),3):
   if support_triangle(q,old[src_idx[t]],old[src_idx[t+1]],old[src_idx[t+2]]):found=true;break
  check(found,"all new below-neck-cut vertices remain on old triangle support")
 print("HEAD neck source unique ",neck_unique.size()," high support unique ",tested.size())
 var mat:=high.surface_get_material(0) as StandardMaterial3D
 check(mat==base.surface_get_material(0) and mat.albedo_texture!=null and mat.normal_texture!=null and mat.roughness_texture!=null,"exact established live material, no extra texture or pass")
func skin_world(node:MeshInstance3D,mesh:ArrayMesh)->PackedVector3Array:
 var a:Array=mesh.surface_get_arrays(0)
 var skel:=node.get_node(node.skeleton) as Skeleton3D
 skel.force_update_all_bone_transforms()
 var mats:Array[Transform3D]=[]
 for i in range(node.skin.get_bind_count()):
  var bone:int=node.skin.get_bind_bone(i)
  if bone<0:bone=skel.find_bone(node.skin.get_bind_name(i))
  mats.append(skel.get_bone_global_pose(bone)*node.skin.get_bind_pose(i))
 var out:=PackedVector3Array()
 for i in range(a[Mesh.ARRAY_VERTEX].size()):
  var local:=Vector3.ZERO;var total:=0.
  for j in range(4):
   var w:float=a[Mesh.ARRAY_WEIGHTS][4*i+j]
   if w>0.:
    local+=(mats[a[Mesh.ARRAY_BONES][4*i+j]]*a[Mesh.ARRAY_VERTEX][i])*w;total+=w
  out.append(skel.global_transform*(local/total))
 return out
func projected_bounds(v:PackedVector3Array,camera:Camera3D)->Rect2:
 var result:=Rect2(camera.unproject_position(v[0]),Vector2.ZERO)
 for p in v:result=result.expand(camera.unproject_position(p))
 return result
func compare_pose(head:MeshInstance3D,base:ArrayMesh,high:ArrayMesh):
 var before:=skin_world(head,base);var after:=skin_world(head,high)
 for i in neck_map:
  var j:int=neck_map[i];var d:float=before[i].distance_to(after[j])
  max_neck_delta=maxf(max_neck_delta,d);check(d<.000001,"same physically skinned neck during actual animation")
 var cam:Camera3D=m.get_viewport().get_camera_3d()
 var a:=projected_bounds(before,cam);var b:=projected_bounds(after,cam)
 var delta:=maxf(a.position.distance_to(b.position),a.end.distance_to(b.end))
 if n.close_head_active and cam.global_position.distance_to(n.global_position)>3.0:
  max_projection_delta=maxf(max_projection_delta,delta)
  check(delta<3.,"same pose native camera envelope differs by <3 pixels at normal close distance")
func capture(folder:String,head:MeshInstance3D,base:ArrayMesh,high:ArrayMesh):
 var camera:Camera3D=m.get_viewport().get_camera_3d()
 var local:Transform3D=n.visual.global_transform.affine_inverse()
 var viewport_size:Vector2=m.get_viewport().get_visible_rect().size
 for before in [true,false]:
  head.mesh=base if before else high
  var npc:Array=[];var player:Array=[]
  for part:MeshInstance3D in n.rig_meshes:npc.append(dump_actual(part,local,camera))
  for hero:MeshInstance3D in m.body_visual.find_children("*","MeshInstance3D",true,false):
   if hero.skin!=null:player.append(dump_actual(hero,local,camera))
  var tag:String="before" if before else "after"
  var f:=FileAccess.open(folder+"/"+tag+"-native.json",FileAccess.WRITE)
  f.store_string(JSON.stringify({"name":tag,"surfaces":npc,"player":player,"viewport":[viewport_size.x,viewport_size.y],"camera_eye":v3(local.basis*(camera.global_position-n.global_position)),"camera_fov":camera.fov,"walked":walked,"nara_traveled":n.traveled,"clip":n.animation.current_animation,"clip_time":n.animation.current_animation_position}));f.close()
 head.mesh=high
func run():
 var path:="user://nara_close_head_"+str(Time.get_ticks_usec())+".save"
 m=load("res://main.tscn").instantiate();m.local_save_test_path=path;root.add_child(m)
 await frames(hz)
 n=m.emergency
 check(n.medicalwear_loaded and n.close_head_loaded and n.model_triangles==10698 and n.mid_triangles==5348 and n.model_surfaces==3,"existing original Nara near/mid and new guarded high")
 var head:MeshInstance3D=n.close_head_art.node
 var base:ArrayMesh=n.close_head_art.original
 var high:ArrayMesh=n.close_head_art.detailed
 validate_geometry(base,high)
 var orig=load("res://assets/nara-medic.glb").instantiate()
 var original_head:MeshInstance3D=orig.find_child("Original_V138_head",true,false)
 check(head.skin==original_head.skin and n.visual.get_child(0).scale==Vector3.ONE*.96,"unchanged actual rig skin and scale")
 var skel:Skeleton3D=head.get_node(head.skeleton)
 check(skel.get_bone_count()==53 and n.animation.has_animation("Idle") and n.animation.has_animation("Walk"),"original skeleton clips")
 var other_parts:Array=[]
 for part:MeshInstance3D in n.rig_meshes:
  if part!=head:other_parts.append([part,part.mesh,n.near_meshes[n.rig_meshes.find(part)]])
 var state:Dictionary=m.pilot_state.state.duplicate(true)
 m.weather.set_process(false);m.weather.apply_phase(0)
 m.quality.set_mode(0,false);await frames(hz)
 check(n.mid_active and not n.close_head_active and n.selected_triangles==5348 and head.mesh==n.mid_meshes[n.rig_meshes.find(head)],"Ahorro exact original 394-triangle distant head")
 m.quality.set_mode(2,false);await frames(hz/3)
 check(not n.mid_active and not n.close_head_active and n.selected_triangles==10698 and head.mesh==base,"Alto far unchanged")
 for target:Vector2 in [Vector2(4.42,25.96),Vector2(3.1,25.96),Vector2(1.5,27.2),Vector2(1.5,30.),Vector2(1.5,33.3),Vector2(2.7,33.3),Vector2(2.7,31.5)]:
  await walk(target)
 check(n.dispatch().contains("recibida"),"actual service initiated")
 var movement:=0
 for i in range(hz*8):
  await frames(1)
  if n.animation.current_animation=="Walk" and i%maxi(1,hz/3)==0:
   compare_pose(head,base,high)
   movement+=1
   if n.close_head_active:
    check(head.mesh==high and n.selected_triangles==12398,"Alto close only 1700 triangle increment")
    observed_high+=1
  if n.phase=="waiting":break
 check(movement>=3 and n.phase=="waiting" and n.traveled>1.,"actual Nara dispatch and moving rig poses")
 await frames(hz/3)
 check(n.close_head_active and head.mesh==high and n.selected_triangles==12398,"native close camera and actual player trigger high")
 for entry in other_parts:check(entry[0].mesh==entry[2],"body and bag meshes exactly untouched at high")
 compare_pose(head,base,high)
 if OS.get_cmdline_user_args().size()>1:capture(OS.get_cmdline_user_args()[1],head,base,high)
 m.quality.set_mode(0,false);await frames(hz/4)
 check(not n.close_head_active and head.mesh==base and n.selected_triangles==10698,"Ahorro close base exactly")
 m.quality.set_mode(1,false);await frames(hz/4)
 check(not n.close_head_active and head.mesh==base and n.selected_triangles==10698,"Equilibrado close base exactly")
 m.quality.set_mode(2,false);await frames(hz/4)
 check(n.close_head_active and head.mesh==high,"Alto restored")
 # Direct deterministic threshold control on actual loaded mesh; no teleport.
 var art=n.close_head_art
 check(art.update(2,true,4.3,5.6,false) and head.mesh==high,"hold within exit hysteresis")
 check(not art.update(2,true,4.3,6.16,false) and head.mesh==base,"leave camera outer boundary")
 check(not art.update(2,true,3.0,5.6,false) and head.mesh==base,"no immediate reentry")
 check(art.update(2,true,3.0,4.99,false) and head.mesh==high,"enter smaller camera boundary")
 check(not art.update(2,true,4.76,4.9,false) and head.mesh==base,"leave player outer boundary")
 check(not art.update(2,true,4.2,4.9,false) and head.mesh==base,"player hysteresis avoids toggle")
 check(art.update(2,true,3.7,4.9,false),"enter player inner boundary")
 check(not art.update(2,false,3.7,4.9,false) and head.mesh==base,"missing camera fallback")
 await frames(hz/4)
 for target:Vector2 in [Vector2(1.5,31.5),Vector2(1.5,30.),Vector2(1.5,27.2),Vector2(1.5,24.)]:
  await walk(target)
 check(not n.close_head_active and head.mesh==base and n.selected_triangles==10698,"actual departure restores far standard; no high outside threshold")
 check(state.credits==m.pilot_state.state.credits and state.xp==m.pilot_state.state.xp and state.resources==m.pilot_state.state.resources,"art-only no economy side effects")
 print("PASS Nara close ",hz," Hz ",checks," checks; ",walked,"m touch, ",n.traveled,"m dispatch; ",movement," moving poses, high during ",observed_high,"; max neck delta ",max_neck_delta,"m; max native projected envelope delta ",max_projection_delta,"px")
 orig.free();root.remove_child(m);m.free()
 for suffix in ["",".bak"]:DirAccess.remove_absolute(path+suffix)
 quit(0)
