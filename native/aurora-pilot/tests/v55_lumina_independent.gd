extends SceneTree
# Independent V55 visual-only coverage. All expected fingerprints originate
# from the exact V54 public checkout (753faf11...), not from V55 generation.
var m
var o
var hz:=60
var checks:=0
var travelled:=0.0
var path:String
const BASE_MESH={
 "MineralPaving":"15f3655fac791e5261627e25fc82661f0849fdc05674e7747e63c89fc76df638",
 "FramedConcrete":"a976a57803b781111f696dd1893b7ff40c5c1a0f7c6337da69046d991097435c",
}
const DETAILS={
 0:[2970,"5d4c7ee2d75191ce491a905e24bafca830952a5476945bff5d1e73049dedb708"],
 1:[2970,"adc440196ff83ba9c16a08a053127aa4dd8f33cef846ec0b3faae730a4c55213"],
 2:[11880,"3462108b5c8883e43c5d588144a3fde6adfef93bd7e255e9174c8da0f40d6fea"],
 3:[2970,"06d1a70c4178925fa5d1d6ed03975210f7afc35386b35c1f499454b1adcb40a0"],
 4:[2970,"31d45f861130bd337b55bd03607ae50217756a0e5b4f88dd5d2b47c4862b985e"],
}
const BASE_MAT={
 "MineralPaving":"87446480b5ff580ea678f925137c277bcafdd55d7840af089f48a516d0ac0341",
 "FramedConcrete":"0e0b3a06fe3d3d42b78fed17af6bdc25750ee6bb21d21709006589ed9b7eb176",
 "CivicInstrument":"d345ad7d1414bcf906194ae74d8d5edbacb908466f5f35a0ff76b62d9b03ea04",
}
func _initialize():
 var args:=OS.get_cmdline_user_args()
 if not args.is_empty():hz=clampi(int(args[0]),30,60)
 Engine.physics_ticks_per_second=hz
 call_deferred("run")
func fp(d:Variant)->String:return var_to_bytes(d).hex_encode().sha256_text()
func check(ok:bool,msg:String)->void:
 checks+=1
 if not ok:push_error(msg);quit(1);assert(ok,msg)
func mat_fingerprint(mat:StandardMaterial3D)->String:
 return fp([mat.albedo_color,mat.albedo_texture.resource_path if mat.albedo_texture else "",mat.roughness,mat.metallic,mat.normal_enabled,mat.normal_scale,mat.normal_texture.resource_path if mat.normal_texture else "",mat.roughness_texture.resource_path if mat.roughness_texture else "",mat.texture_filter,mat.cull_mode,mat.transparency,mat.vertex_color_use_as_albedo,mat.vertex_color_is_srgb])
func roof(x:float)->float:
 return lerpf(3.11,3.40,(x-13.20)/.85) if x<=14.05 else lerpf(3.40,3.11,(x-14.05)/2.45)
func vertex_key(p:Vector3)->String:
 return "%d,%d,%d"%[roundi(p.x*10000),roundi(p.y*10000),roundi(p.z*10000)]
func probe_geometry():
 var meshes=o.find_children("*","MeshInstance3D",true,false)
 check(meshes.size()==3 and o.surfaces==3,"only 3 original render batches")
 var shape_data:Array=[]
 for col:CollisionShape3D in o.find_children("*","CollisionShape3D",true,false):
  shape_data.append([col.transform,col.disabled,col.shape.get_class(),col.shape.size if col.shape is BoxShape3D else col.shape.get_faces()])
 check(shape_data.size()==11 and o.collider_count==11 and fp(shape_data)=="dca151aa420ac0c4d5cb84530d60ed18181214c209585df68fd2a44a6963a6aa","exact 11 shapes and positions/layers")
 check(fp([o._solid.collision_layer,o._solid.collision_mask,o._solid.transform])=="f1c67995f43463032c2395275e72724721c2f50fb616f1578dc8a219e7e58b94","exact body transform and collision mask/layer")
 check(fp(o.ramp_faces)=="510f96aa571b2b6caf28375cfeaaa2ac242fc1517054474c72623d3077d437b0","ramp faces identical")
 check(fp(o.transform)=="b42f03f5ca082f0952f86dd4c80ce4ef5a6d2debb0eedfc21a4d18ac9fa3b025","world mount unchanged")
 var sign_:Label3D=o.get_node("ObservatorySign")
 check(fp([sign_.transform,sign_.text,sign_.font_size,sign_.pixel_size,sign_.outline_size,sign_.modulate])=="93a57a92dcb41921492b261c993fd586e99713c2d8e77ebe2b6f56b2f57f5198","original entrance sign exact")
 check(o.find_children("*","Light3D",true,false).is_empty(),"no added lights")
 var new_count:=0
 var additions:PackedVector3Array
 var low:=Vector3(INF,INF,INF)
 var high:=Vector3(-INF,-INF,-INF)
 var colors:Dictionary={}
 var left_mount:=false
 var right_mount:=false
 var old_tris:=0
 for mi:MeshInstance3D in meshes:
  check(mi.mesh.get_surface_count()==1 and mi.transform==Transform3D.IDENTITY and mi.cast_shadow==GeometryInstance3D.SHADOW_CASTING_SETTING_OFF,"same opaque shadowless batch "+str(mi.name))
  var arr:Array=mi.mesh.surface_get_arrays(0)
  check(BASE_MAT.has(str(mi.name)) and mat_fingerprint(mi.mesh.surface_get_material(0))==BASE_MAT[str(mi.name)],"unchanged material "+str(mi.name))
  var v:PackedVector3Array=arr[Mesh.ARRAY_VERTEX]
  if BASE_MESH.has(str(mi.name)):
   check(fp(arr)==BASE_MESH[str(mi.name)],"exact old full array fingerprint "+str(mi.name));old_tris+=v.size()/3
   continue
  check(str(mi.name)=="CivicInstrument","only CivicInstrument may append")
  old_tris+=990
  for i in DETAILS:
   var expected:Array=DETAILS[i]
   check(arr[i].size()>=expected[0] and fp(arr[i].slice(0,expected[0]))==expected[1],"exact old prefix including tangent, normal, color, UV channel "+str(i))
  var n:PackedVector3Array=arr[Mesh.ARRAY_NORMAL]
  var uv:PackedVector2Array=arr[Mesh.ARRAY_TEX_UV]
  var tangent:PackedFloat32Array=arr[Mesh.ARRAY_TANGENT]
  var col:PackedColorArray=arr[Mesh.ARRAY_COLOR]
  new_count=(v.size()-2970)/3
  additions=v.slice(2970)
  check(v.size()%3==0 and v.size()==n.size() and v.size()==uv.size() and col.size()==v.size() and tangent.size()==v.size()*4,"all new attributes complete")
  for i in range(2970,v.size()):
   var p:=v[i]
   low=low.min(p);high=high.max(p)
   check(p.is_finite() and n[i].is_finite() and uv[i].is_finite() and absf(n[i].length()-1.0)<.005,"finite new positions/normal/uv")
   var t:=Vector3(tangent[i*4],tangent[i*4+1],tangent[i*4+2])
   check(t.is_finite() and absf(t.length()-1.)<.01 and absf(t.dot(n[i]))<.02,"finite new tangent orthogonal")
   check(p.x>=13.20 and p.x<=16.50 and p.z>=16.60 and p.z<=21.0,"new detail inside original roof footprint")
   check(p.y>=roof(p.x)-.16 and p.y<=4.60,"all addition above roof except mount insertion")
   # Central ring occupies z 18.4..19.2, roof ridge beneath p.y3.3..4.26.
   check(p.z<18.35 or p.z>19.25,"new paired collectors clear of old central ring footprint")
   if absf(p.y-roof(p.x))<=.09:
    if p.z<18.35:left_mount=true
    if p.z>19.25:right_mount=true
   colors[str(col[i])]=true
  for i in range(2970,v.size(),3):
   var cross:Vector3=(v[i+1]-v[i]).cross(v[i+2]-v[i])
   check(cross.length_squared()>1e-14 and cross.dot(n[i])<0,"nondegenerate outward-facing new triangle")
 check(old_tris==1168 and new_count==70 and o.triangles==1238,"exact additive geometry, bounded <=1400")
 check(low.distance_to(Vector3(13.855,3.27,17.08))<.003 and high.distance_to(Vector3(14.405,4.43,20.52))<.003,"expected exact mounted detail bounds")
 check(left_mount and right_mount and high.z-low.z>1.0 and colors.size()>=2,"paired mounted elements and original mineral palette")
 # Reflection symmetry and watertight mount/body geometry. The inset face
 # remains a separate opaque overlay; its 3 triangles are intentionally flat.
 var mirrored:Dictionary={}
 var right:Dictionary={}
 var left_points:Dictionary={}
 var right_points:Dictionary={}
 for i in range(0,105,3):
  var a:Array[String]=[];var b:Array[String]=[]
  for j in range(3):
   a.append(vertex_key(Vector3(additions[i+j].x,additions[i+j].y,37.6-additions[i+j].z)))
   b.append(vertex_key(additions[105+i+j]))
  for vk in a:left_points[vk]=true
  for vk in b:right_points[vk]=true
  a.sort();b.sort()
  mirrored[str(a)]=true;right[str(b)]=true
 check(mirrored.size()==35 and right.size()==35 and left_points==right_points,"35 unique triangles per side and exact mirrored geometry vertices (box face triangulation may differ)")
 for base in [0,105]:
  for range_ in [[base,base+36],[base+36,base+96]]:
   var edges:Dictionary={}
   for i in range(range_[0],range_[1],3):
    for j in range(3):
     var ends:Array[String]=[vertex_key(additions[i+j]),vertex_key(additions[i+(j+1)%3])]
     ends.sort()
     edges[str(ends)]=int(edges.get(str(ends),0))+1
   for k in edges:check(edges[k]==2,"closed manifold plinth and prism mesh")
  # Mount box and prism overlap by 1 cm; the prism bottom is contained
  # in mount footprint. Actual plinth intersects the pitched roof.
  var mount:PackedVector3Array=additions.slice(base,base+36)
  var prism:PackedVector3Array=additions.slice(base+36,base+96)
  var mount_min:=Vector3(INF,INF,INF);var mount_max:=Vector3(-INF,-INF,-INF)
  var body_min:=Vector3(INF,INF,INF);var body_max:=Vector3(-INF,-INF,-INF)
  for p in mount:mount_min=mount_min.min(p);mount_max=mount_max.max(p)
  for p in prism:body_min=body_min.min(p);body_max=body_max.max(p)
  check(absf(mount_max.y-body_min.y-.01)<.002 and mount_min.x<body_min.x and mount_max.x>body_max.x and mount_min.z<body_min.z and mount_max.z>body_max.z,"collector supported by plinth")
  check(mount_min.y<roof(14.13) and mount_max.y>roof(14.13),"physical roof intersects mount center")
 print("V55 DELTA ",new_count," triangles; new local bounds ",low," .. ",high," colors ",colors.size())
 for mode in range(3):
  m.quality.set_mode(mode,false)
  check(o.triangles==1168+new_count and o.surfaces==3,"identical bounded profile geometry")
 var space:PhysicsDirectSpaceState3D=m.avatar.get_world_3d().direct_space_state
 # Actual unchanged roof and entrance collision coverage in independent probes.
 for x in [13.4,13.8,14.05,14.3,14.7,15.1,15.5,16.1,16.4]:
  for i in range(21):
   var z:=lerpf(16.72,20.88,i/20.0)
   var hit:Dictionary=space.intersect_ray(PhysicsRayQueryParameters3D.create(o.to_global(Vector3(x,4.8,z)),o.to_global(Vector3(x,.7,z)),1))
   check(not hit.is_empty() and o.is_ancestor_of(hit.collider),"physical roof exists")
   check(absf(o.to_local(hit.position).y-roof(x))<.013,"new art creates no new roof collider")
 for z in [18.2,18.5,18.8,19.1,19.4]:
  for y in [.7,1.2,1.7,2.2,2.55]:
   check(space.intersect_ray(PhysicsRayQueryParameters3D.create(o.to_global(Vector3(17.8,y,z)),o.to_global(Vector3(16.15,y,z)),1)).is_empty(),"native open entrance preserved")
func step():
 var p:Vector3=m.avatar.position
 await physics_frame
 var q:Vector3=m.avatar.position
 var d:=Vector2(q.x-p.x,q.z-p.z).length()
 travelled+=d
 check(d<.25 and q.y>-1.2 and m.recovery_count==0,"continuous touch movement no recovery")
func frames(n:int):
 for i in range(n):await step()
func touch(p:Vector2,pressed:bool):
 var e:=InputEventScreenTouch.new();e.index=31;e.position=p;e.pressed=pressed;m.get_viewport().push_input(e,true)
func drag(p:Vector2,d:Vector2):
 var e:=InputEventScreenDrag.new();e.index=31;e.position=p;e.relative=d;m.get_viewport().push_input(e,true)
func walk(target:Vector2):
 var h:Control=m.touch_hud
 var p:Vector2=h.safe_rect.position+h.safe_rect.size*Vector2(.20,.82)
 var previous:=Vector2.ZERO
 touch(p,true)
 var found:=false
 for i in range(hz*30):
  var current:=Vector2(m.avatar.position.x,m.avatar.position.z)
  var delta:=target-current
  if delta.length()<.11:found=true;break
  var local:=Vector3(delta.x,0,delta.y).rotated(Vector3.UP,-m.camera_rig.smoothed_yaw)
  var d:Vector2=Vector2(local.x,local.z).normalized()*70.0*h.scale_ui*clampf(delta.length()*1.75,.40,1.0)
  drag(p+d,d-previous);previous=d
  check(m.move_id==31 and m.touch_move.length()>.12,"real screen joystick")
  await step()
 touch(p+previous,false);await frames(ceili(hz*.35))
 check(found and m.avatar.is_on_floor() and m.move_id<0 and Vector2(m.avatar.position.x,m.avatar.position.z).distance_to(target)<.30,"milestone "+str(target))
func local_walk(x:float,z:float):
 var target:Vector3=o.to_global(Vector3(x,.53,z))
 await walk(Vector2(target.x,target.z))
func click_offer():
 var p:Vector2=m.offer_btn.get_global_rect().get_center()
 touch(p,true);touch(p,false)
 await frames(4)
func run():
 path="user://v55_lumina_qa_"+str(Time.get_ticks_usec())+".save"
 m=load("res://main.tscn").instantiate();m.local_save_test_path=path;root.add_child(m)
 await frames(hz)
 o=m.observatory
 check(is_instance_valid(o) and o.enabled,"native observatory setup")
 probe_geometry()
 m.weather.set_process(false);m.weather.apply_phase(0)
 await walk(Vector2(0,m.avatar.position.z))
 await walk(Vector2(0,4.0))
 await walk(Vector2(11.2,4.0))
 await local_walk(17.9,18.8)
 check(not o.covered(m.avatar.position),"outside remains outside")
 await local_walk(15.95,18.8)
 check(o.inside(m.avatar.position) and m.covered_civic_space(m.avatar.position),"inside shelter")
 await local_walk(14.80,18.8)
 check(o.interaction_ready(m.avatar) and m.offer_btn.visible and m.offer_btn.text=="Consultar clima","live console unobstructed")
 var saved:Dictionary=m.pilot_state.state.duplicate(true)
 var bytes:PackedByteArray=FileAccess.get_file_as_bytes(path)
 await click_offer()
 check(m.dialogue_label.text=="Observatorio · Despejado · Sin impacto registrado","clear console output")
 m.weather.apply_phase(38)
 m.weather._process(0.0);await frames(hz)
 check(o.readout.visible and o.readout_weather.text=="CLIMA · TORMENTA ELÉCTRICA","mounted storm readout")
 check(not m.weather._rain.emitting and m.audio.inside_any_shelter(m.avatar.position),"climate and audio shelter unchanged")
 await click_offer()
 check(m.dialogue_label.text=="Observatorio · Tormenta eléctrica · Sin impacto registrado","storm console output")
 check(m.pilot_state.state==saved and FileAccess.get_file_as_bytes(path)==bytes,"interior read-only, exact save bytes")
 await local_walk(17.9,18.8)
 check(not o.covered(m.avatar.position) and not o.interaction_ready(m.avatar),"real exit")
 print("PASS independent V55 ",hz,"Hz ",checks," checks, real touch ",travelled,"m; headless geometry/physics only, no phone FPS or raster")
 quit(0)
