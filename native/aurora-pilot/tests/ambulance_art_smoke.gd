extends SceneTree
## Original ambulance render geometry and bounded nonphysical animation.
var checks:=0
var failures:=0
func _initialize():call_deferred("run")
func check(value:bool,label:String)->void:
 checks+=1
 if not value:
  failures+=1
  push_error(label)
func run()->void:
 var art:=preload("res://scripts/aurora_ambulance_art.gd").new()
 root.add_child(art)
 await process_frame
 check(art.get_child_count()==9,"nine batched draw instances")
 check(art.triangle_count==1110 and art.surface_count==9,"exact visible triangle and draw budget")
 check(art.wheels.size()==4 and art.beacon_materials.size()==2,"four shared wheels, two alternately lit beacons")
 var lo:=Vector3(INF,INF,INF)
 var hi:=Vector3(-INF,-INF,-INF)
 var count:=0
 for child in art.get_children():
  check(child is MeshInstance3D,"art contains only mesh instances")
  if not child is MeshInstance3D:continue
  var mi:=child as MeshInstance3D
  check(mi.cast_shadow==GeometryInstance3D.SHADOW_CASTING_SETTING_OFF,"no extra shadow caster")
  for i in range(mi.mesh.get_surface_count()):
   var mat:=mi.mesh.surface_get_material(i) as StandardMaterial3D
   check(mat!=null and mat.vertex_color_use_as_albedo and mat.albedo_texture==null and mat.normal_texture==null,"opaque vertex material without extra textures")
   var a:=mi.mesh.surface_get_arrays(i)
   var verts:PackedVector3Array=a[Mesh.ARRAY_VERTEX]
   var normals:PackedVector3Array=a[Mesh.ARRAY_NORMAL]
   check(a[Mesh.ARRAY_INDEX]==null and verts.size()%3==0 and normals.size()==verts.size(),"explicit triangle stream")
   var colors:PackedColorArray=a[Mesh.ARRAY_COLOR]
   for j in range(verts.size()):
    var p:Vector3=mi.transform*verts[j]
    lo=lo.min(p);hi=hi.max(p)
    check(p.is_finite() and normals[j].is_finite() and absf(normals[j].length()-1.0)<.001 and colors[j].a==1.0,"finite positions, normals and opaque colors")
   for j in range(0,verts.size(),3):
    var n:Vector3=(verts[j+1]-verts[j]).cross(verts[j+2]-verts[j])
    check(n.length_squared()>1e-10 and n.normalized().dot(normals[j])<-.98,"clockwise outward triangles")
    count+=1
 check(lo.x>=-.60 and hi.x<=.60 and lo.y>=-.0001 and hi.y<=1.55 and lo.z>=-1.30 and hi.z<=1.30,"full visible envelope")
 check(count==1110,"measured actual triangles")
 for wheel in art.wheels:
  check(wheel.mesh==art.wheels[0].mesh,"shared tire geometry")
 art.set_emergency_active(true)
 check(art.beacon_materials[0].emission_energy_multiplier>1.0 and art.beacon_materials[1].emission_energy_multiplier<.04,"first beacon")
 art.set_motion(1.8,.30)
 check(art.beacon_materials[1].emission_energy_multiplier>1.0 and art.beacon_materials[0].emission_energy_multiplier<.04,"alternate beacon after .30s")
 var angle:=art.wheel_angle
 for wheel in art.wheels:
  check(absf(angle_difference(wheel.rotation.x,angle))<.0001 and is_equal_approx(wheel.position.y,art.WHEEL_RADIUS),"grounded synchronized wheel rotation")
 art.set_motion(0.0,.1)
 check(is_equal_approx(art.wheel_angle,angle),"stationary wheel doesn't rotate")
 art.set_motion(-1.8,.30)
 check(absf(angle_difference(art.wheel_angle,angle+1.8*.30/art.WHEEL_RADIUS))<.0001,"reverse travel spins tires opposite")
 art.set_emergency_active(false)
 check(art.beacon_materials[0].emission_energy_multiplier<.04 and art.beacon_materials[1].emission_energy_multiplier<.04,"inactive beacon not bright")
 # Real project sound settings, headless deliberately does not output audio.
 var foley:=preload("res://scripts/aurora_spatial_audio.gd").new()
 root.add_child(foley)
 art.configure_audio(foley)
 check(art.siren!=null and art.siren.stream is AudioStreamWAV and art.siren.max_polyphony==1,"one optional local warning voice")
 var clip:=art.siren.stream as AudioStreamWAV
 check(clip.data.size()==52920 and clip.mix_rate==22050 and clip.loop_mode==AudioStreamWAV.LOOP_FORWARD and clip.loop_end==26460,"bounded original PCM sweep")
 art.configure_audio(foley)
 check(art.get_child_count()==10,"configuration idempotent")
 art.set_emergency_active(true)
 art.set_motion(0.0,.1)
 check(not art.siren_active and not art.siren.playing,"no warning when stationary")
 art.set_motion(-1.8,.1)
 check(art.siren_active and art.siren.volume_db<-19.0 and not art.siren.playing,"normal mode moving warning, headless silent")
 var normal_db:float=art.siren.volume_db
 foley.mode=1;art.set_motion(1.8,.1)
 check(art.siren_active and art.siren.volume_db<normal_db,"soft mode quieter")
 foley.mode=0;art.set_motion(1.8,.1)
 check(not art.siren_active and art.siren.volume_db==-80.0,"silent mode applies immediately on update")
 foley.mode=2;foley.suspended=true;art.set_motion(1.8,.1)
 check(not art.siren_active,"suspended foley cannot sound")
 foley.suspended=false;art.set_motion(1.8,.1)
 check(art.siren_active,"normal moving restores warning")
 art.notification(Node.NOTIFICATION_APPLICATION_FOCUS_OUT)
 check(not art.siren_active and art.audio_paused,"focus loss immediate stop")
 art.set_motion(1.8,.1)
 check(not art.siren_active,"no restart while unfocused")
 art.notification(Node.NOTIFICATION_APPLICATION_FOCUS_IN)
 art.set_motion(1.8,.1)
 check(art.siren_active and not art.audio_paused,"focus restoration")
 art.set_emergency_active(false)
 check(not art.siren_active and art.siren.volume_db==-80.0,"cancelled dispatch immediate stop")
 print("PASS ambulance art: ",count," triangles; ",art.surface_count," surfaces, 4 shared rotating wheels, bounds ",lo," to ",hi,", ",checks," checks / ",failures," failures; no device FPS measurement")
 quit(0 if failures==0 else 1)
