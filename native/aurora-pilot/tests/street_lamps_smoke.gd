extends SceneTree
## The exact V41 street-furniture replacement, tested in the real scene.
var checks:=0
var failures:=0
func _initialize():call_deferred("run")
func check(ok:bool,msg:String):
 checks+=1
 if not ok:
  failures+=1
  push_error(msg)
func run():
 var m=load("res://main.tscn").instantiate()
 root.add_child(m)
 for i in range(30):await physics_frame
 var ctx=m.world.get_node("OriginalWorldContext")
 var lamps=m.world.get_node("AuroraStreetLamps")
 check(m.street_lamps==lamps and m.weather.street_lamps==lamps,"one actual fixture node wired into weather")
 check(ctx.removed_street_lamp_faces==84 and ctx.replace_street_lamps,"exact authored lamp replacement")
 check(lamps.triangles==864 and lamps.surfaces==2 and lamps.get_child_count()==2,"four fixtures in two batches")
 var counts:=[0,0,0,0]
 var lower_bounds:=[Vector3(INF,INF,INF),Vector3(INF,INF,INF),Vector3(INF,INF,INF),Vector3(INF,INF,INF)]
 var upper_bounds:=[Vector3(-INF,-INF,-INF),Vector3(-INF,-INF,-INF),Vector3(-INF,-INF,-INF),Vector3(-INF,-INF,-INF)]
 var count:=0
 for child in lamps.get_children():
  check(child is MeshInstance3D and child.cast_shadow==GeometryInstance3D.SHADOW_CASTING_SETTING_OFF,"opaque mesh no extra shadow caster")
  var mat:StandardMaterial3D=child.mesh.surface_get_material(0)
  check(mat.transparency==BaseMaterial3D.TRANSPARENCY_DISABLED and mat.albedo_texture==null and mat.normal_texture==null,"no texture costs or transparent surface")
  var a:Array=child.mesh.surface_get_arrays(0)
  var vs:PackedVector3Array=a[Mesh.ARRAY_VERTEX]
  var ns:PackedVector3Array=a[Mesh.ARRAY_NORMAL]
  check(a[Mesh.ARRAY_INDEX]==null and vs.size()%3==0 and ns.size()==vs.size(),"explicit triangle stream")
  for j in range(0,vs.size(),3):
   var normal:Vector3=(vs[j+1]-vs[j]).cross(vs[j+2]-vs[j])
   check(normal.length_squared()>1e-12 and normal.normalized().dot(ns[j])<-.98,"finite nondegenerate clockwise triangle and outward normal")
   count+=1
  for j in range(vs.size()):
   var p:Vector3=vs[j]
   var index:=int(p.z>20.0)*2+int(p.x>0.0)
   var center:Vector2=lamps.CENTERS[index]
   var inward:float=(p.x-center.x)*(-1.0 if p.x>0.0 else 1.0)
   counts[index]+=1
   lower_bounds[index]=lower_bounds[index].min(p)
   upper_bounds[index]=upper_bounds[index].max(p)
   check(p.is_finite() and ns[j].is_finite() and absf(ns[j].length()-1.0)<.001,"finite authored vertices and normals")
   check(p.y>=.074 and p.y<=3.58 and absf(p.z-center.y)<=.121 and inward>=-.068 and inward<=.831,"same pole/head placement envelope")
   if p.y<3.2:
    check(absf(p.x-center.x)<=.068 and absf(p.z-center.y)<=.068,"pole stays inside .14m collision footprint")
 check(count==864 and counts==[648,648,648,648],"all actual triangles counted across four equal fixtures")
 for i in range(4):
  check(is_equal_approx(lower_bounds[i].y,.075) and upper_bounds[i].y>3.54,"base reaches into pavement, full overhead lamp")
 # Generated siblings may be auto-named by Godot, so check the exact shapes
 # and center positions across actual static bodies instead of names.
 var unchanged:=0
 for node in m.world.get_children():
  if not node is StaticBody3D:continue
  for sh in node.get_children():
   if not sh is CollisionShape3D or not sh.shape is BoxShape3D:continue
   if sh.shape.size==Vector3(.14,3.3,.14) and absf(absf(node.position.x)-4.7)<.001 and node.position.z in [15.0,25.0]:
    check(is_equal_approx(node.position.y,1.76),"original collider geometry and origin")
    unchanged+=1
 check(unchanged==4,"four original pole colliders preserved")
 var light_count:int=m.find_children("*","Light3D",true,false).size()
 check(lamps.find_children("*","Light3D",true,false).is_empty(),"no new dynamic lights")
 m.weather.apply_phase(0.0)
 var prev:float=lamps.diffuser_material.emission_energy_multiplier
 check(is_equal_approx(prev,.035),"clear phase subdued lens")
 for t in [12.0,15.0,17.0,20.0,28.0,35.0]:
  m.weather.apply_phase(t)
  var v:float=lamps.diffuser_material.emission_energy_multiplier
  check(v>=prev and v<=.721,"smooth bounded weather-brightening")
  prev=v
 check(is_equal_approx(prev,.72),"storm self-lit diffuser")
 m.weather.apply_phase(70.0)
 check(is_equal_approx(lamps.diffuser_material.emission_energy_multiplier,.035),"clear again")
 check(m.find_children("*","Light3D",true,false).size()==light_count,"weather does not add lights")
 check(lamps.get_node("StreetLampDiffusers").mesh.surface_get_material(0)==lamps.diffuser_material,"weather changes actual renderer resource")
 print("PASS V41 street lamps: ",checks," checks / ",failures," failures; 864 triangles, 2 surfaces; no device FPS")
 quit(1 if failures else 0)
