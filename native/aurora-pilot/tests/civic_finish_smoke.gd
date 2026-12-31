extends SceneTree
# Geometry/material contract only. Godot headless is not raster or Android FPS.
func _initialize():call_deferred("run")
func check(ok:bool,msg:String)->void:
 if not ok:push_error(msg);quit(1);assert(ok,msg)
func run()->void:
 var m=load("res://main.tscn").instantiate()
 root.add_child(m)
 for i in range(30):await physics_frame
 var c=m.civic_buildings
 check(c.triangle_count==772 and c.collision_count==26 and c.finish_triangles==288 and c.finish_surfaces==2,"bounded visual-only delta")
 var palette:Array=[]
 for id in ["depot","workshop"]:
  var holder:Node3D=c.get_node(id.capitalize())
  var layer:MeshInstance3D=holder.get_node("CivicFinish")
  var old:MeshInstance3D=holder.get_node("CivicMesh")
  check(layer.mesh.get_surface_count()==1 and old.mesh.get_surface_count()==(5 if id=="depot" else 4),"one finish surface, original material batches")
  var mat:StandardMaterial3D=layer.get_active_material(0)
  check(layer.cast_shadow==GeometryInstance3D.SHADOW_CASTING_SETTING_OFF and mat.transparency==BaseMaterial3D.TRANSPARENCY_DISABLED and not mat.emission_enabled and mat.vertex_color_use_as_albedo and mat.metallic==0 and mat.albedo_texture==null,"lightweight opaque detail")
  check(holder.find_children("*","CollisionShape3D",true,false).size()==13 and layer.get_child_count()==0,"no new colliders or nested effects")
  var arr:Array=layer.mesh.surface_get_arrays(0)
  var v:PackedVector3Array=arr[Mesh.ARRAY_VERTEX];var n:PackedVector3Array=arr[Mesh.ARRAY_NORMAL];var colors:PackedColorArray=arr[Mesh.ARRAY_COLOR]
  check(v.size()==432 and n.size()==v.size() and colors.size()==v.size(),"144 tris / complete normals and tint")
  var bounds:Rect2=c.BOUNDS[id];var top:float=c.floor_top(id);var z1:float=bounds.end.y
  var min_gap:=INF
  var tint_count:Dictionary={}
  for i in range(v.size()):
   check(v[i].is_finite() and n[i].is_finite() and is_equal_approx(n[i].length(),1.0),"finite geometry and normals")
   check(v[i].x>=bounds.position.x-.018 and v[i].x<=bounds.end.x+.018 and v[i].z>=bounds.position.y-.010 and v[i].z<=z1+.156,"trim reaches only existing building surfaces")
   if absf(v[i].x+12)<1.08 and v[i].z>z1-.004:check(v[i].y>=top+2.48,"door opening clear")
   tint_count[colors[i].to_html()]=true
  check(tint_count.size()>8,"varied opaque palette")
  palette.append(tint_count)
  for i in range(0,v.size(),3):
   var a:Vector3=v[i];var b:Vector3=v[i+1];var d:Vector3=v[i+2]
   check((b-a).cross(d-a).length()>.000001 and (b-a).cross(d-a).dot(n[i])<0,"no degenerate or inverted normal")
  var sign:Label3D=holder.get_node("CivicSign")
  check(sign.text==("DEPÓSITO" if id=="depot" else "TALLER") and is_equal_approx(sign.position.z,z1+.136) and sign.font_size==40,"readable text in front of fascia, unchanged name")
 check(palette[0]!=palette[1],"distinct warm depot and cool workshop palettes")
 print("PASS V22 original civic shell772, shapes26; two opaque finish surfaces288 tris, no shadow pass, doors open, valid winding/normal/vertex color, sign reposition only")
 quit(0)
