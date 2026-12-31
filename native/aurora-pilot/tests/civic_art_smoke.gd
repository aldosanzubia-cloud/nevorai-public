extends SceneTree
func _initialize():call_deferred("run")
func check(ok:bool,msg:String)->void:
 if not ok:push_error(msg);quit(1);assert(ok,msg)
func run():
 var m=load("res://main.tscn").instantiate();root.add_child(m)
 for i in range(30):await physics_frame
 var art=m.world.get_node("AuroraCivicArt")
 check(art.triangles==104 and art.batches==2 and art.get_child_count()==2,"bounded 104 facade triangles as 2 batches")
 check(art.find_children("*","CollisionObject3D",true,false).is_empty(),"no collision changes")
 for mesh in art.get_children():
  check(mesh.mesh.get_surface_count()==3 and mesh.cast_shadow==GeometryInstance3D.SHADOW_CASTING_SETTING_OFF,"three small materials per building, no shadow pass")
  var mineral=mesh.mesh.surface_get_material(0)
  check(mineral.albedo_texture.get_image().is_compressed() and mineral.normal_texture.get_image().is_compressed() and mineral.roughness_texture.get_image().is_compressed(),"reuse compressed PBR scans")
  var alpha:PackedColorArray=mesh.mesh.surface_get_arrays(2)[Mesh.ARRAY_COLOR]
  var lo:=1.0;var hi:=0.0
  for c in alpha:lo=minf(lo,c.a);hi=maxf(hi,c.a)
  check(lo<.001 and hi<=.151 and hi>.14,"subtle dirt fade")
  for i in range(3):
   for v in mesh.mesh.surface_get_arrays(i)[Mesh.ARRAY_VERTEX]:
    if String(mesh.name).begins_with("Market"):check(v.z<24.84 or v.z>27.08,"market doorway clear")
    else:check(v.z<32.08 or v.z>34.52,"clinic doorway clear")
 var market=m.world.get_node("AuroraMarket")
 var glass
 for i in range(market.mesh.get_surface_count()):
  var mat=market.mesh.surface_get_material(i)
  if mat.resource_name=="Aurora sealed architectural glazing":glass=mat
 check(glass!=null and is_equal_approx(glass.roughness,.29),"original market glaze subtler")
 print("PASS stage4 two spatial facade batches 104 tris, 6 material surfaces; existing compressed PBR, no occluding doors, physics or shadow pass")
 quit()
