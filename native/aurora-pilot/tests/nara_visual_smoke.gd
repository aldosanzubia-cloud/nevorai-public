extends SceneTree
var m
var n
func _initialize():call_deferred("run")
func check(ok:bool,msg:String):
 if not ok:push_error(msg);quit(1);assert(ok,msg)
func frames(count:int):
 for i in range(count):await process_frame
func touch(i:int,p:Vector2,pressed:bool):
 var e:=InputEventScreenTouch.new();e.index=i;e.position=p;e.pressed=pressed;m.get_viewport().push_input(e,true)
func drag(i:int,p:Vector2,r:Vector2):
 var e:=InputEventScreenDrag.new();e.index=i;e.position=p;e.relative=r;m.get_viewport().push_input(e,true)
func walk(dir:Vector2,stop:Callable,limit:int=1800):
 var h:Control=m.touch_hud
 var p:Vector2=h.safe_rect.position+h.safe_rect.size*Vector2(.20,.82);var r:Vector2=dir*70.0*h.scale_ui
 touch(12,p,true);drag(12,p+r,r)
 check(m.move_id==12,"actual touch joystick input")
 var got:=false
 for i in range(limit):
  var old:Vector3=m.avatar.position
  await physics_frame
  check(m.avatar.position.distance_to(old)<.25 and m.recovery_count==0,"physical continuous path")
  if stop.call():got=true;break
 touch(12,p+r,false)
 for i in range(12):await physics_frame
 check(got and m.avatar.is_on_floor(),"physical walking milestone")
func observe(count:int)->int:
 var prev:float=n.animation.current_animation_position
 var changes:=0
 for i in range(count):
  await process_frame
  var now:float=n.animation.current_animation_position
  if not is_equal_approx(now,prev):changes+=1
  prev=now
 return changes
func run():
 m=load("res://main.tscn").instantiate()
 m.local_save_test_path="user://nara-v14-"+str(Time.get_ticks_usec())+".save"
 root.add_child(m)
 await frames(30)
 n=m.emergency
 check(n.art_loaded and n.rig_meshes.size()==3 and n.model_triangles==10698 and n.model_surfaces==3,"same authored detail as explorer")
 var skeleton=n.visual.find_children("*","Skeleton3D",true,false)
 check(skeleton.size()==1 and skeleton[0].get_bone_count()==53,"53-joint existing licensed rig")
 check(n.animation.has_animation("Idle") and n.animation.has_animation("Walk"),"real locomotion")
 check(n.mid_valid and n.mid_triangles==5348 and n.near_meshes.size()==3,"explicit imported mid 5348 triangles")
 for i in range(n.near_meshes.size()):
  var near_mesh:Mesh=n.near_meshes[i]
  var mid_mesh:Mesh=n.mid_meshes[i]
  check(near_mesh.surface_get_material(0)==mid_mesh.surface_get_material(0),"same material resource")
  var a:Array=near_mesh.surface_get_arrays(0)
  var b:Array=mid_mesh.surface_get_arrays(0)
  for attr in [Mesh.ARRAY_VERTEX,Mesh.ARRAY_COLOR,Mesh.ARRAY_BONES,Mesh.ARRAY_WEIGHTS]:
   check(a[attr]==b[attr],"same exact skinned vertex/color data; only index list changes")
  check(b[Mesh.ARRAY_INDEX].size()<a[Mesh.ARRAY_INDEX].size(),"fewer actual selected triangles")
 # Costume includes only body and pack: test actual linear vertex paints,
 # excluding the inherited head (skin, eyes and hair are not paint).
 var costume_max:=0.0
 var sea_green:=0
 var reflectors:=0
 for idx in [0,2]:
  var colors:PackedColorArray=n.near_meshes[idx].surface_get_arrays(0)[Mesh.ARRAY_COLOR]
  for color in colors:
   costume_max=maxf(costume_max,maxf(color.r,maxf(color.g,color.b)))
   if color.g>.2 and color.g>color.r*2.0 and color.g>color.b:sea_green+=1
   if color.r>.5 and color.g>.6 and color.b>.5:reflectors+=1
 check(costume_max<=.85 and sea_green>500 and reflectors>100,"original teal uniform/ivory yoke+cuffs and bounded paint, no flat pure white")
 check(n.marker_triangles==144 and n.marker_surfaces==6,"contact markers unchanged")
 var shapes=n.find_children("*","CollisionShape3D",true,false)
 check(shapes.size()==1 and shapes[0].shape is CapsuleShape3D and is_equal_approx(shapes[0].shape.radius,.25) and is_equal_approx(shapes[0].shape.height,1.68),"original collision capsule")
 # Move away along central road by real touch. Select each actual quality.
 await walk(Vector2(0,1),func():return m.avatar.position.x<=0)
 await walk(Vector2(-1,0),func():return m.avatar.position.z<=8)
 m.quality.set_mode(0,false);await frames(30)
 check(n.mid_active and n.selected_triangles==5348 and n.far_idle,"saving far actual mid mesh plus idle cadence")
 var low:int=await observe(120)
 check(low==30,"saving far 15 updates/sec")
 m.quality.set_mode(1,false);await frames(30)
 check(n.mid_active and n.selected_triangles==5348 and n.far_idle,"balanced far actual mid")
 var med:int=await observe(120)
 check(med==30,"balanced far idle cadence")
 m.quality.set_mode(2,false);await frames(5)
 check(not n.mid_active and n.selected_triangles==10698 and not n.far_idle,"Alto far exact full mesh and cadence")
 var high:int=await observe(120)
 check(high==120,"Alto full updates")
 m.quality.set_mode(0,false);await frames(30)
 check(n.mid_active,"back to saving")
 # Approach the clinic via actual touch; near must restore original mesh.
 await walk(Vector2(1,0),func():return m.avatar.position.z>=32)
 await frames(5)
 check(not n.mid_active and n.selected_triangles==10698 and not n.far_idle,"near actual full geometry and cadence")
 for i in range(n.rig_meshes.size()):check(n.rig_meshes[i].mesh==n.near_meshes[i],"exact source mesh resource restored")
 var near_count:int=await observe(120)
 check(near_count==120,"near motion cadence")
 # Real response begins a blended Walk from actual physical displacement.
 await walk(Vector2(0,-1),func():return m.avatar.position.x>=2.7)
 await walk(Vector2(-1,0),func():return m.avatar.position.z<=31.5)
 var old_travel:float=n.traveled
 check(n.dispatch().contains("recibida"),"real response initiated")
 await frames(40)
 check(n.animation.current_animation=="Walk" and n.traveled>old_travel+.15 and not n.far_idle,"natural blended Walk from physical responder movement")
 check(n.animation.current_animation_position>0.01,"actual animation advances")
 n.cancel()
 print("PASS Nara visual: 53 bones, 10698→5348 explicit selected triangles, unchanged vertex+skin attrs/material/collision, real touch near restores original; 120 callbacks pose updates far ",low,"/",med," high ",high," near ",near_count,"; costume peak ",costume_max," teal ",sea_green," reflective ",reflectors,"; no FPS claim")
 quit(0)
