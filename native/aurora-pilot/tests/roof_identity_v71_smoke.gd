extends SceneTree
## V71 second pass checks pinned near/mid roof profiles and visual bounds.
var checks:=0
func _initialize():call_deferred("run")
func check(ok:bool,msg:String):
 checks+=1
 if not ok:push_error(msg);quit(1);assert(ok,msg)
func run():
 var m=load("res://main.tscn").instantiate();root.add_child(m)
 for _i in range(30):await physics_frame
 var art:Node3D=m.world.get_node_or_null("AuroraRoofIdentityV71")
 check(is_instance_valid(art) and art.mounted and art.get_child_count()==2 and art.triangles==822 and art.surfaces==4,"bounded original roofs")
 check(art.find_children("*","CollisionObject3D",true,false).is_empty() and art.find_children("*","Light3D",true,false).is_empty(),"no collision or lights")
 # Both near/mid authored roof tops have same 13 samples (tolerance
 # accounts for GLB quantified vertices). Profile is sourced from exact
 # imported mesh, not an unrelated fitted curve.
 for row in m.district_lod.assets:
  if row.node.name not in ["AuroraMarket","AuroraClinic"]:continue
  var market:bool=row.node.name=="AuroraMarket"
  var profile:Array=art.PROFILE_MARKET if market else art.PROFILE_CLINIC
  var half:=3.44 if market else 3.69
  for mesh:Mesh in [row.near,row.mid]:
   var found_surface:=false
   for i in range(mesh.get_surface_count()):
    if mesh.surface_get_material(i).resource_name!="Aurora standing-seam graphite alloy":continue
    found_surface=true
    var a:Array=mesh.surface_get_arrays(i)
    var points:PackedVector3Array=a[Mesh.ARRAY_VERTEX]
    for k in range(13):
     var x:=lerpf(-half,half,float(k)/12.)
     var best:float=-INF
     var lo:float=-INF;var hi:float=INF;var ylo:float=-INF;var yhi:float=-INF
     for p in points:
      if p.y<3.30:continue
      if absf(p.x-x)<.001:best=maxf(best,p.y)
      elif p.x<x:
       if p.x>lo+.001:lo=p.x;ylo=p.y
       elif absf(p.x-lo)<.001:ylo=maxf(ylo,p.y)
      else:
       if p.x<hi-.001:hi=p.x;yhi=p.y
       elif absf(p.x-hi)<.001:yhi=maxf(yhi,p.y)
     if not is_finite(best) and is_finite(lo) and is_finite(hi):
      best=lerpf(ylo,yhi,(x-lo)/(hi-lo))
     if mesh==row.near:
      check(is_finite(best) and absf(best-float(profile[k]))<.001,"near profile exact sample "+str(k))
     else:
      check(is_finite(best) and best<=float(profile[k])+.001 and float(profile[k])-best<.065,"mid profile under new skin, bounded chord "+str(k))
   check(found_surface,"existing curve")
 var tri:=0
 for node in art.get_children():
  var market:bool=node.name=="MarketCopperCanopy"
  check(node is MeshInstance3D and node.cast_shadow==GeometryInstance3D.SHADOW_CASTING_SETTING_OFF and node.mesh.get_surface_count()==2,"opaque batches no extra shadows")
  for i in range(node.mesh.get_surface_count()):
   var mat:StandardMaterial3D=node.get_active_material(i)
   var a:Array=node.mesh.surface_get_arrays(i)
   var verts:PackedVector3Array=a[Mesh.ARRAY_VERTEX]
   var ns:PackedVector3Array=a[Mesh.ARRAY_NORMAL]
   var uv:PackedVector2Array=a[Mesh.ARRAY_TEX_UV]
   check(mat.transparency==BaseMaterial3D.TRANSPARENCY_DISABLED and not mat.emission_enabled and mat.vertex_color_use_as_albedo and mat.vertex_color_is_srgb,"opaque")
   if i==1:
    check(mat.albedo_texture.resource_path in ["res://assets/scans/wood_floor-color.jpg","res://assets/scans/concrete_wall_009-color.jpg"],"existing texture")
    check(mat.albedo_texture.get_image().is_compressed() and mat.normal_texture.get_image().is_compressed(),"VRAM imports")
    var tangents:PackedFloat32Array=a[Mesh.ARRAY_TANGENT]
    check(tangents.size()==verts.size()*4,"complete tangent channel")
    for t in tangents:check(is_finite(t),"finite tangent")
   check(verts.size()==ns.size() and verts.size()==uv.size(),"all vertex channels")
   for k in range(verts.size()):
    var v:=verts[k]
    check(v.is_finite() and ns[k].is_finite() and uv[k].is_finite(),"finite vertex")
    if market:
     check(v.y>=3.087 and v.y<=4.477 and v.x>=4.514 and v.x<=12.141 and v.z>=22.149 and v.z<=28.251,"market canopy high, bounded")
    else:
     check(v.y>=2.924 and v.y<=4.282 and v.x>=5.659 and v.x<=13.091 and v.z>=30.249 and v.z<=36.351,"clinic above doorway, bounded crown")
   for k in range(0,verts.size(),3):
    var n:Vector3=(verts[k+1]-verts[k]).cross(verts[k+2]-verts[k])
    check(n.length()>.0000001 and n.dot(ns[k])<0,"nondegenerate clockwise triangle")
   tri+=verts.size()/3
 check(tri==822,"exact budget")
 print("PASS V71 roof ",checks," checks; 822 tris / 4 opaque surfaces, near/mid roof profile, exact mount bounds")
 root.remove_child(m);m.free();quit(0)
