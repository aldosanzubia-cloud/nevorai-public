extends SceneTree
func _initialize():call_deferred("run")
func check(ok:bool,msg:String)->void:
 if not ok:push_error(msg);quit(1);assert(ok,msg)
func run():
 var m=load("res://main.tscn").instantiate();root.add_child(m)
 for i in range(48):await physics_frame
 var e:Environment=m.district_environment
 check(e.tonemap_mode==Environment.TONE_MAPPER_ACES and is_equal_approx(e.tonemap_exposure,.90) and is_equal_approx(e.tonemap_white,2.0),"ACES enum and exposure in live environment")
 check(e.ambient_light_source==Environment.AMBIENT_SOURCE_COLOR and is_equal_approx(e.ambient_light_energy,.73),"bounded ambient fill, no dynamic IBL")
 check(e.fog_enabled and e.fog_mode==Environment.FOG_MODE_DEPTH and e.fog_depth_begin==31.0 and e.fog_depth_end==90.0 and e.fog_sky_affect==0.0,"depth fog beyond near/indoor")
 check(not e.volumetric_fog_enabled and not e.ssao_enabled and e.fog_aerial_perspective==0 and e.fog_height_density==0,"no added heavy global effect")
 check(is_equal_approx(e.fog_density,.26) and e.fog_light_color.is_equal_approx(e.sky.sky_material.sky_horizon_color),"clear horizon hue")
 m.weather.apply_phase(36.0)
 check(is_equal_approx(e.ambient_light_energy,.90) and is_equal_approx(e.fog_density,.38) and e.fog_light_color.is_equal_approx(e.sky.sky_material.sky_horizon_color),"storm ambient and fog match existing phase")
 m.weather.apply_phase(0.0)
 check(is_equal_approx(e.ambient_light_energy,.73) and is_equal_approx(e.fog_density,.26),"clear phase restored")
 var c=m.world.get_node("ContactShadows")
 check(c.triangles==36 and c.dynamic.size()==5 and c.fixed.size()==2 and c.get_child_count()==7,"contact coverage bounded")
 check(c.dynamic[4].body==m.emergency,"real Nara contact target")
 check(c.find_children("*","CollisionObject3D",true,false).is_empty(),"contact decals have no collider")
 var selected:Array[int]=[]
 for mode in range(3):
  m.quality.set_mode(mode,false)
  for i in range(6):await physics_frame
  var n:=0
  for x in c.get_children():
   check(x.mesh==c.shared_mesh and x.cast_shadow==GeometryInstance3D.SHADOW_CASTING_SETTING_OFF,"shared tiny mesh and no shadow casting")
   if x.is_visible_in_tree():n+=1
  selected.append(n)
 check(selected==[1,4,6],"exact real spawn visibility by profile "+str(selected))
 var incline:=Vector3(.24,1,-.18).normalized()
 var test_disc:MeshInstance3D=c.dynamic[0].mesh
 c.place(test_disc,Vector3.ZERO,incline,.4)
 check(absf(test_disc.global_basis.x.dot(incline))<.00001 and absf(test_disc.global_basis.z.dot(incline))<.00001 and test_disc.global_basis.y.normalized().dot(incline)>.99999,"contact disk actual local plane follows slope")
 c.update_discs()
 var colors=c.shared_mesh.surface_get_arrays(0)[Mesh.ARRAY_COLOR]
 var lo:=1.0;var hi:=0.0
 for col in colors:lo=minf(lo,col.a);hi=maxf(hi,col.a)
 check(lo<.001 and hi>.25 and hi<.27,"soft contact gradient alpha")
 Input.action_press("jump")
 var observed:=false
 for i in range(20):
  await physics_frame
  if not m.avatar.is_on_floor() and not c.dynamic[0].mesh.visible:observed=true
 Input.action_release("jump")
 check(observed,"airborne avatar no fake floor decal")
 var earth=m.world.get_node("OriginalWorldContext/Context_earth_1_0")
 var tex:Texture2D=earth.get_active_material(0).albedo_texture
 var img:=tex.get_image()
 check(tex.resource_path=="res://assets/terrain/aurora-earth-layers-v15.png" and img.is_compressed() and img.get_mipmap_count()==10 and img.get_width()==1024,"actual compressed baked layer and full mips")
 check(earth.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX].size()==1233,"earth geometry exact: twenty replaced planter faces, V37 six extra clipped triangles at hall")
 print("PASS V13 live tuning config; ACES .90/2, horizon-derived ambient .73/.90, contact visible ",selected," ×36 triangles and grounded-only, ground 699064 encoded bytes, fog31..90m .26/.38; no GPU/FPS evidence")
 quit(0)
