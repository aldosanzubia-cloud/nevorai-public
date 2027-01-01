extends SceneTree
## Compare actual loaded V46 mesh streams, not a standalone concept model.
const Source=preload("res://assets/explorer-lod.glb")
const Tailor=preload("res://scripts/aurora_civic_tailoring.gd")
var checks:=0
func _initialize():call_deferred("run")
func require(ok:bool,msg:String):
 checks+=1
 if not ok:push_error(msg);quit(1);assert(ok,msg)
func extents(points:PackedVector3Array,filter:Callable)->AABB:
 var result:=AABB()
 var init:=false
 for p in points:
  if not filter.call(p):continue
  if not init:result=AABB(p,Vector3.ZERO);init=true
  else:result=result.expand(p)
 return result
func run():
 var main=load("res://main.tscn").instantiate()
 root.add_child(main)
 for i in range(40):await physics_frame
 var original:=Source.instantiate()
 root.add_child(original)
 var meshes=original.find_children("*","MeshInstance3D",true,false)
 var body:PackedVector3Array=meshes[0].mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
 var head:PackedVector3Array=meshes[1].mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
 var foot_filter:=func(p:Vector3):return p.y<.105 and p.x>0
 var foot_before:=extents(body,foot_filter)
 require(foot_before.size.x>.13 and foot_before.size.z>.22,"actual original boot")
 var arts:Array=[main.bank.banker_art,main.city_hall.officer_art,main.police_officer.officer_art]
 for art in arts:
  require(is_instance_valid(art) and art.loaded and art.surfaces==2 and art.triangle_levels==[10554,5670,2834,1360],"all four unchanged LODs, no added surfaces")
  var factor:=Vector3(1.025,1.0,.99) if art.role=="banker" else (Vector3(1.035,.99,1.02) if art.role=="police" else Vector3(.945,1.015,.965))
  var old_head:=PackedVector3Array()
  var pivot:=Vector3(0,1.585,0)
  for p in head:old_head.append((p-pivot)*factor+pivot)
  var old_head_box:=extents(old_head,func(_p):return true)
  for mi in range(2):
   var points:PackedVector3Array=body if mi==0 else head
   var base:Array=meshes[mi].mesh.surface_get_arrays(0)
   var changed:=0
   var fixed:=0
   var max_delta:=0.0
   var shoulder_gain:=0.0
   for level in range(4):
    var alt:Array=art.mesh_levels[mi][level].surface_get_arrays(0)
    require(alt[Mesh.ARRAY_BONES]==base[Mesh.ARRAY_BONES] and alt[Mesh.ARRAY_WEIGHTS]==base[Mesh.ARRAY_WEIGHTS],"exact same skin streams")
    if level>0:
     var near:Array=art.mesh_levels[mi][0].surface_get_arrays(0)
     require(alt[Mesh.ARRAY_VERTEX]==near[Mesh.ARRAY_VERTEX] and alt[Mesh.ARRAY_NORMAL]==near[Mesh.ARRAY_NORMAL] and alt[Mesh.ARRAY_COLOR]==near[Mesh.ARRAY_COLOR],"all index LODs share exact tailoring")
     continue
    var updated:PackedVector3Array=alt[Mesh.ARRAY_VERTEX]
    for j in range(points.size()):
     var p:Vector3=points[j]
     var q:Vector3=updated[j]
     var n:Vector3=alt[Mesh.ARRAY_NORMAL][j]
     var delta:=q.distance_to(p)
     max_delta=maxf(delta,max_delta)
     require(q.is_finite() and n.is_finite() and absf(n.length()-1.0)<.002,"finite unit normal")
     if delta>.00001:changed+=1
     else:fixed+=1
     if mi==0:
      require(absf(q.y-p.y)<.00001,"exact original body Y including foot sole")
      if p.y>=.195 and (p.y<=1.16 or p.y>=1.45 or absf(p.x)<=.08 or absf(p.x)>=.41):require(delta<.00001,"untouched body beyond local support")
      if p.y>1.28 and p.y<1.385 and absf(p.x)>.18 and absf(p.x)<.29:shoulder_gain=maxf(shoulder_gain,absf(q.x)-absf(p.x))
     elif p.y<=1.466:require(delta<.00001,"neck seam fixed")
    require(max_delta<.075 and changed>100 and fixed>100,"bounded nontrivial vertex modification")
    if mi==0:
     var foot_after:=extents(updated,foot_filter)
     require(foot_after.size.x<foot_before.size.x*.85 and foot_after.size.z<foot_before.size.z*.86,"boot visibly slimmer and shorter")
     require(foot_after.position.y==foot_before.position.y,"sole level unchanged")
     require(shoulder_gain>.018,"upper jacket genuinely wider")
     print(art.role," boot ",foot_before.size," -> ",foot_after.size," shoulder max outward ",shoulder_gain," m")
    else:
     var new_box:=extents(updated,func(_p):return true)
     var top_before:=PackedVector3Array()
     var top_after:=PackedVector3Array()
     for j in range(head.size()):
      if head[j].y>=1.63:top_before.append(old_head[j]);top_after.append(updated[j])
     var old_top:=extents(top_before,func(_p):return true)
     var new_top:=extents(top_after,func(_p):return true)
     require(new_box.size.x<old_head_box.size.x*.97 and new_box.size.y<old_head_box.size.y*.91 and new_top.size.x<old_top.size.x*.90,"smaller head and narrower upper cranium versus V45; jaw preserved")
     print(art.role," head ",old_head_box.size," -> ",new_box.size)
   print(art.role," mesh ",mi," changed ",changed," fixed ",fixed," max displacement ",max_delta)
 require(main.bank.banker_art.mesh_levels[0][0].surface_get_arrays(0)[Mesh.ARRAY_COLOR]!=main.city_hall.officer_art.mesh_levels[0][0].surface_get_arrays(0)[Mesh.ARRAY_COLOR] and main.bank.banker_art.mesh_levels[0][0].surface_get_arrays(0)[Mesh.ARRAY_COLOR]!=main.police_officer.officer_art.mesh_levels[0][0].surface_get_arrays(0)[Mesh.ARRAY_COLOR],"roles retain distinct uniforms")
 print("PASS V46 civic tailoring ",checks," stream/shape assertions, no handset FPS")
 quit()
