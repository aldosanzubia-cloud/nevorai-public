extends SceneTree
## Geometry/material and sign attachment only; headless is not a raster benchmark.
func _initialize():call_deferred("run")
func check(ok:bool,msg:String)->void:
 if not ok:push_error(msg);quit(1);assert(ok,msg)
func run()->void:
 var m=load("res://main.tscn").instantiate()
 root.add_child(m)
 for i in range(30):await physics_frame
 var art=m.world.get_node("AuroraEntryIdentity")
 check(art.triangles==110 and art.surfaces==3 and art.get_child_count()==2,"two small opaque identity batches")
 check(art.find_children("*","CollisionObject3D",true,false).is_empty() and art.find_children("*","Light3D",true,false).is_empty(),"no new physics or lights")
 for name in ["MarketEntryIdentity","ClinicEntryIdentity"]:
  var n:MeshInstance3D=art.get_node(name)
  var market:bool=name=="MarketEntryIdentity"
  check(n.cast_shadow==GeometryInstance3D.SHADOW_CASTING_SETTING_OFF and n.mesh.get_surface_count()==(2 if market else 1),"small surfaces, no new shadow pass")
  var count:=0
  for i in n.mesh.get_surface_count():
   var a:Array=n.mesh.surface_get_arrays(i)
   var verts:PackedVector3Array=a[Mesh.ARRAY_VERTEX];var normals:PackedVector3Array=a[Mesh.ARRAY_NORMAL]
   var mat:StandardMaterial3D=n.get_active_material(i)
   check(mat.transparency==BaseMaterial3D.TRANSPARENCY_DISABLED and not mat.emission_enabled and mat.vertex_color_use_as_albedo,"opaque colors, no emissive")
   if market and i==1:
    check(mat.albedo_texture.resource_path=="res://assets/scans/wood_floor-color.jpg" and mat.normal_texture.resource_path=="res://assets/scans/wood_floor-normal.png" and mat.normal_enabled,"existing compressed maps")
    check(mat.albedo_texture.get_image().is_compressed() and mat.normal_texture.get_image().is_compressed(),"existing VRAM import")
    var tangents:PackedFloat32Array=a[Mesh.ARRAY_TANGENT]
    check(tangents.size()==4*verts.size(),"full tangent channel")
    for k in range(tangents.size()):check(is_finite(tangents[k]),"finite tangent")
   for k in range(verts.size()):
    var v:=verts[k];check(v.is_finite() and normals[k].is_finite(),"finite points")
    if market:
     check(v.x>=5.233 and v.x<=5.294 and v.z>=24.707 and v.z<=27.221,"bounded market mount")
     if v.z>24.84 and v.z<27.08:check(v.y>2.624,"market opening clear")
    else:
     check(v.x>=5.054 and v.x<=5.749 and v.z>=31.899 and v.z<=34.701,"bounded clinic mount")
     check(not (v.z>32.08 and v.z<34.52),"clinic opening and prior sign clear")
   for k in range(0,verts.size(),3):
    var normal:Vector3=(verts[k+1]-verts[k]).cross(verts[k+2]-verts[k])
    check(normal.length()>.0000001 and normal.dot(normals[k])<0,"nondegenerate clockwise triangles")
   count+=verts.size()/3
  check(count==(50 if market else 60),"exact per-entry geometry")
 var market_sign:Label3D=m.world.get_node("AuroraMarket/MarketEntrySign")
 var clinic_sign:Label3D=m.world.get_node("AuroraClinic/ClinicFacadeSign")
 check(market_sign.text=="MERCADO DE LÚMINA" and market_sign.billboard==BaseMaterial3D.BILLBOARD_DISABLED and not market_sign.no_depth_test and market_sign.global_basis.z.dot(Vector3.LEFT)>.9999,"actual facade sign, not billboard")
 var rect:=market_sign.get_aabb()
 check(market_sign.global_position.y+rect.position.y>=2.820-.0001 and market_sign.global_position.y+rect.end.y<=2.904+.0001 and rect.size.x<1.46,"glyph AABB fits attached wood plaque")
 check(clinic_sign.text=="CLÍNICA DE LÚMINA" and clinic_sign.global_position.distance_to(Vector3(5.067,2.8658549304,33.3))<.00001,"clinic sign exact")
 m.district_lod.update(Vector3(-24,1,0),Vector3(-24,1,0),0)
 check(market_sign.is_visible_in_tree() and clinic_sign.is_visible_in_tree(),"labels still attached at LOD transition")
 print("PASS V23 Market50/2, Clinic60/1; original doorway and clinic label, market sign on wood plate, finite winding/tangents, no collision/light/shadow")
 quit(0)
