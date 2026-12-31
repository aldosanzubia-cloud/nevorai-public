extends SceneTree
var m
var walked:=0.0
func _initialize():call_deferred("run")
func check(ok:bool,msg:String):
 if not ok:push_error(msg);quit(1);assert(ok,msg)
func touch(i:int,p:Vector2,pressed:bool):
 var e:=InputEventScreenTouch.new();e.index=i;e.position=p;e.pressed=pressed
 m.get_viewport().push_input(e,true)
func drag(i:int,p:Vector2,r:Vector2):
 var e:=InputEventScreenDrag.new();e.index=i;e.position=p;e.relative=r
 m.get_viewport().push_input(e,true)
func frames(n:int):
 for i in range(n):await physics_frame
func walk(dir:Vector2,stop:Callable):
 var h:Control=m.touch_hud;var p:Vector2=h.safe_rect.position+h.safe_rect.size*Vector2(.20,.82);var r:Vector2=dir*70.0*h.scale_ui
 touch(12,p,true);drag(12,p+r,r);check(m.move_id==12,"touch joystick")
 var got:=false
 var last:Vector3=m.avatar.position
 for i in range(900):
  await physics_frame
  var step:=last.distance_to(m.avatar.position);check(step<.25 and m.recovery_count==0,"continuous movement")
  walked+=step;last=m.avatar.position
  if stop.call():got=true;break
 touch(12,p+r,false);await frames(15)
 check(got and m.avatar.is_on_floor(),"milestone "+str(m.avatar.position))
func walk_x(x:float):
 var more:bool=x>m.avatar.position.x
 await walk(Vector2(0,-1 if more else 1),func():return m.avatar.position.x>=x if more else m.avatar.position.x<=x)
func walk_z(z:float):
 var more:bool=z>m.avatar.position.z
 await walk(Vector2(1 if more else -1,0),func():return m.avatar.position.z>=z if more else m.avatar.position.z<=z)
func load_world(path:String):
 m=load("res://main.tscn").instantiate()
 m.local_save_test_path=path
 root.add_child(m)
 await frames(45)
func capture_faces()->Dictionary:
 var out:Dictionary={}
 for b in m.expansion.get_children():out[String(b.name)]=b.get_child(0).shape.get_faces()
 return out
func ray_y(x:float,z:float)->float:
 var q:=PhysicsRayQueryParameters3D.create(Vector3(x,7,z),Vector3(x,-3,z),1)
 var r:Dictionary=m.avatar.get_world_3d().direct_space_state.intersect_ray(q)
 return r.position.y if not r.is_empty() else INF
func run():
 var path:="user://meteor_"+str(Time.get_ticks_usec())+".save"
 await load_world(path)
 check(m.meteorite.supported,"expected context earth mesh supported; actual "+str(m.world.get_node("OriginalWorldContext").meteorite_earth_start))
 m.weather.set_process(false)
 m.weather.apply_phase(0.0)
 var active_soil:Material=m.meteorite.context.meteorite_earth_mesh.get_active_material(0)
 check(active_soil==m.weather._soil_surface.mat and active_soil.albedo_texture.resource_path.ends_with("aurora-earth-layers-v15.png") and active_soil.roughness_texture.resource_path.ends_with("aurora-earth-orm-v15.png"),"V15 exact soil texture/ORM")
 check(active_soil.roughness_texture_channel==BaseMaterial3D.TEXTURE_CHANNEL_GREEN and active_soil.texture_filter==BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC,"V15 material filter and channel")
 var before:=capture_faces()
 var old:Dictionary=m.pilot_state.state.duplicate(true)
 var y0:=ray_y(20,-12)
 var orig_earth:PackedVector3Array=m.meteorite.context.meteorite_earth_mesh.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
 var earth_before:int=orig_earth.size()
 var orig_color:PackedColorArray=m.meteorite.context.meteorite_earth_mesh.mesh.surface_get_arrays(0)[Mesh.ARRAY_COLOR]
 var cut:int=m.meteorite.context.meteorite_earth_start
 check(not m.meteorite.start(),"remote activation not allowed")
 await walk_x(0)
 await walk_z(-12)
 await walk_x(14.2)
 check(m.offer_btn.visible and m.offer_btn.text=="Observar meteorito","meteorite contextual action at "+str(m.avatar.position))
 old=m.pilot_state.state.duplicate(true)
 var p:Vector2=m.offer_btn.get_global_rect().get_center()
 touch(99,p,true);touch(99,p,false)
 await frames(8)
 check(m.meteorite.phase=="warning" and m.pilot_state.state==old,"warning with no save mutation "+m.meteorite.phase+" "+str(m.pilot_state.state.schema_version))
 check(m.phone.event_alert.contains("ALERTA"),"local in-game phone alert")
 await frames(280)
 check(m.meteorite.phase=="falling" and m.meteorite.meteor.visible and not m.pilot_state.state.has("meteorite"),"visible falling no save")
 await frames(250)
 check(m.meteorite.phase in ["impact","complete"] and m.pilot_state.state.schema_version==7,"impact persisted")
 await frames(85)
 var y1:=ray_y(20,-12)
 check(y0-y1>.8,"actual terrain floor lowered "+str([y0,y1]))
 check(m.meteorite.context.meteorite_visual!=null and m.meteorite.context.meteorite_earth_mesh.mesh.surface_get_array_len(0)==earth_before-6,"exact visual face count")
 var remaining:PackedVector3Array=m.meteorite.context.meteorite_earth_mesh.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
 for i in range(remaining.size()):check(remaining[i]==orig_earth[i if i<cut else i+6],"old visual vertex exact")
 var crater_mat:Material=m.meteorite.context.meteorite_visual.get_active_material(0)
 check(crater_mat==active_soil and m.meteorite.context.meteorite_earth_mesh.get_active_material(0)==active_soil,"same active wet/dry resource for crater and earth")
 var dry_color:Color=crater_mat.albedo_color
 m.weather.apply_phase(38.0)
 check(absf(crater_mat.roughness-.76)<.0001 and crater_mat.albedo_color.r<dry_color.r*.70 and m.meteorite.context.meteorite_earth_mesh.get_active_material(0)==crater_mat,"crater follows wet soil")
 m.weather.apply_phase(0.0)
 check(absf(crater_mat.roughness-.95)<.0001 and crater_mat.albedo_color==dry_color,"crater follows exact dry restore")
 var crater_vertices:PackedVector3Array=m.meteorite.context.meteorite_visual.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
 var crater_colors:PackedColorArray=m.meteorite.context.meteorite_visual.mesh.surface_get_arrays(0)[Mesh.ARRAY_COLOR]
 for i in range(crater_vertices.size()):
  var q:Vector3=crater_vertices[i]
  if Vector2(q.x,q.z).distance_to(Vector2(20,-12))>=3.0:
   var expected:Color=m.meteorite.context.meteorite_original_tint(Vector2(q.x,q.z),orig_earth.slice(cut,cut+6),orig_color.slice(cut,cut+6))
   check(absf(crater_colors[i].r-expected.r)<.005 and absf(crater_colors[i].g-expected.g)<.005 and absf(crater_colors[i].b-expected.b)<.005,"seam tint bounded to 1 byte")
 var max_diff:=0.0
 for p3 in crater_vertices:
  if Vector2(p3.x,p3.z).distance_to(Vector2(20,-12))<2.9:max_diff=maxf(max_diff,absf(p3.y-ray_y(p3.x,p3.z)))
 check(max_diff<.005,"new visual agrees with physical terrain "+str(max_diff))
 for k in old:
  if k!="schema_version":check(m.pilot_state.state[k]==old[k],"old key retained: "+k)
 var after:=capture_faces()
 var changed:=0
 for key in before:
  if key!="ExpandedGroundNorth":check(before[key]==after[key],"nonaffected chunk identical")
  else:
   check(before[key].size()==after[key].size(),"same collision faces")
   for i in range(before[key].size()):
    if before[key][i]!=after[key][i]:
     var v:Vector3=before[key][i]
     check(Vector2(v.x,v.z).distance_to(Vector2(20,-12))<3.0 and v.x==after[key][i].x and v.z==after[key][i].z,"localized only")
     changed+=1
 check(changed>0,"local north chunk actual changed")
 # Walk into the crater using actual touch, no teleport. Exact floor should remain reachable.
 await walk_x(19.4)
 check(m.avatar.position.y<y0-.65,"actual walk down crater "+str(m.avatar.position))
 await walk_x(14.0)
 var saved:Dictionary=m.pilot_state.state.duplicate(true)
 var bytes:=FileAccess.get_file_as_bytes(path)
 root.remove_child(m);m.free()
 await load_world(path)
 check(m.pilot_state.state==saved and FileAccess.get_file_as_bytes(path)==bytes,"exact impact reload")
 check(capture_faces()==after and absf(ray_y(20,-12)-y1)<.001 and m.meteorite.phase=="complete","collision exact reload")
 check(not m.meteorite.start(),"one impact only")
 check(m.meteorite.context.meteorite_visual.get_active_material(0)==m.weather._soil_surface.mat,"shared weather material restored on reload")
 print("PASS meteorite touch ",walked," m, changed ",changed," collision vertex occurrences; floor ",y0," -> ",y1,"; exact reload and old chunks")
 root.remove_child(m);m.free()
 for suffix in ["",".bak"]:DirAccess.remove_absolute(path+suffix)
 quit(0)
