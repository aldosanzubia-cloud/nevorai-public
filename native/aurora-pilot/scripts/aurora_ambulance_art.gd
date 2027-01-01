extends Node3D
## Original low-cost Aurora ambulance. Presentation only: its dispatcher owns
## the route, swept physical envelope and aid. Local -Z points forward; ground y=0.
const ENVELOPE:=Vector3(1.20,1.55,2.60)
const WHEEL_RADIUS:=.225
const WHITE:=Color("#d7ded9")
const LOWER:=Color("#647b80")
const DARK:=Color("#27373e")
const TRIM:=Color("#345158")
const GLASS:=Color("#24465b")
const RED:=Color("#de6848")
const TEAL:=Color("#3e9c91")
const CREAM:=Color("#f2d9a3")
var triangle_count:=0
var surface_count:=0
var wheels:Array[MeshInstance3D]=[]
# Both immutable wheel meshes are authored once. Only their resource reference
# changes with distance; the body, wheel transforms and dispatch stay intact.
var near_wheel_mesh:ArrayMesh
var far_wheel_mesh:ArrayMesh
var far_active:=false
var far_triangles:=0
var selected_triangles:=0
var lod_mode:=-1
var beacon_materials:Array[StandardMaterial3D]=[]
var active:=false
var beacon_phase:=0.0
var wheel_angle:=0.0
var foley:Node
var siren:AudioStreamPlayer3D
var siren_active:=false
var audio_paused:=false

func _ready()->void:
 name="AuroraAmbulanceArt"
 build()

func material(roughness:float,metallic:=0.0)->StandardMaterial3D:
 var m:=StandardMaterial3D.new()
 m.vertex_color_use_as_albedo=true
 m.roughness=roughness
 m.metallic=metallic
 m.metallic_specular=.38
 return m

func batch(m:StandardMaterial3D)->SurfaceTool:
 var s:=SurfaceTool.new()
 s.begin(Mesh.PRIMITIVE_TRIANGLES)
 s.set_material(m)
 return s

# Godot clockwise triangle winding with explicit outward normal. Cross product
# establishes a candidate geometric plane which the outward hint fixes.
func tri(s:SurfaceTool,a:Vector3,b:Vector3,c:Vector3,out:Vector3,col:Color)->void:
 var n:Vector3=(b-a).cross(c-a).normalized()
 if n.length_squared()<.5:return
 var ps:Array[Vector3]=[a,c,b]
 if n.dot(out)<0.0:
  n=-n
  ps=[a,b,c]
 for p in ps:
  s.set_normal(n)
  s.set_color(col)
  s.add_vertex(p)

func quad(s:SurfaceTool,a:Vector3,b:Vector3,c:Vector3,d:Vector3,out:Vector3,col:Color)->void:
 tri(s,a,b,c,out,col)
 tri(s,a,c,d,out,col)

func box(s:SurfaceTool,p:Vector3,size:Vector3,col:Color)->void:
 var h:=size*.5
 var a:=p+Vector3(-h.x,-h.y,-h.z)
 var b:=p+Vector3(h.x,-h.y,-h.z)
 var c:=p+Vector3(h.x,h.y,-h.z)
 var d:=p+Vector3(-h.x,h.y,-h.z)
 var e:=p+Vector3(-h.x,-h.y,h.z)
 var f:=p+Vector3(h.x,-h.y,h.z)
 var g:=p+Vector3(h.x,h.y,h.z)
 var j:=p+Vector3(-h.x,h.y,h.z)
 quad(s,a,b,c,d,Vector3.FORWARD,col)
 quad(s,e,f,g,j,Vector3.BACK,col)
 quad(s,a,e,j,d,Vector3.LEFT,col)
 quad(s,b,f,g,c,Vector3.RIGHT,col)
 quad(s,d,c,g,j,Vector3.UP,col)
 quad(s,a,b,f,e,Vector3.DOWN,col)

func finish(s:SurfaceTool,part_name:String,at:=Vector3.ZERO)->MeshInstance3D:
 return attach_mesh(s.commit(),part_name,at)

func attach_mesh(mesh:ArrayMesh,part_name:String,at:Vector3)->MeshInstance3D:
 var mi:=MeshInstance3D.new()
 mi.name=part_name
 mi.mesh=mesh
 mi.position=at
 mi.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
 add_child(mi)
 for i in range(mesh.get_surface_count()):
  var a:=mesh.surface_get_arrays(i)
  triangle_count+=(a[Mesh.ARRAY_INDEX].size() if a[Mesh.ARRAY_INDEX]!=null else a[Mesh.ARRAY_VERTEX].size())/3
  surface_count+=1
 return mi

# Eight chamfered cross-section vertices. Varying heights at the five
# longitudinal stations make a sloped cab windshield and softened rear shell.
func ring(z:float,w:float,h:float)->Array[Vector3]:
 return [
  Vector3(-w+.08,.30,z),Vector3(w-.08,.30,z),
  Vector3(w,.41,z),Vector3(w,h-.15,z),
  Vector3(w-.08,h,z),Vector3(-w+.08,h,z),
  Vector3(-w,h-.15,z),Vector3(-w,.41,z)
 ]

func side_panel(s:SurfaceTool,side:float,y0:float,y1:float,z0:float,z1:float,col:Color,offset:=.0)->void:
 var x:=side*(.54+offset)
 quad(s,Vector3(x,y0,z0),Vector3(x,y0,z1),Vector3(x,y1,z1),Vector3(x,y1,z0),Vector3(side,0,0),col)

func build()->void:
 var shell:=batch(material(.40,.12))
 var glazing:=batch(material(.23,.12))
 var detail:=batch(material(.76,.05))
 var stations:Array=[ring(-1.24,.48,.86),ring(-.90,.54,.95),ring(-.56,.54,1.42),ring(1.00,.54,1.42),ring(1.25,.49,1.36)]
 for k in range(stations.size()-1):
  var a:Array=stations[k]
  var b:Array=stations[k+1]
  for i in range(8):
   var j:=(i+1)%8
   var hint:Vector3=(a[i]+a[j])*.5-Vector3(0,.79,a[i].z)
   var col:=LOWER if i in [0,1,7] else WHITE
   # The upper sloping nose is painted white under the separate windshield.
   quad(shell,a[i],a[j],b[j],b[i],hint,col)
 for k in [0,stations.size()-1]:
  var r:Array=stations[k]
  var center:=Vector3(0,.65 if k==0 else .83,r[0].z)
  var out:=Vector3.FORWARD if k==0 else Vector3.BACK
  for i in range(8):
   tri(shell,center,r[i],r[(i+1)%8],out,WHITE)
 # Front and rear bumper protectors, shallow roof ridge and entry step.
 box(detail,Vector3(0,.365,-1.255),Vector3(.97,.14,.08),DARK)
 box(detail,Vector3(0,.365,1.265),Vector3(.98,.14,.068),DARK)
 box(shell,Vector3(0,1.431,.42),Vector3(.69,.035,1.02),WHITE)
 # Rounded cab glass follows the upper sloped ring panel exactly.
 quad(glazing,Vector3(-.415,.986,-.875),Vector3(.415,.986,-.875),Vector3(.40,1.381,-.59),Vector3(-.40,1.381,-.59),Vector3(0,1,-1),GLASS)
 for side in [-1.0,1.0]:
  # Driver window: slanted front corner, two rows of coherent side livery.
  var x:float=side*.543
  quad(glazing,Vector3(x,.82,-.80),Vector3(x,.82,-.12),Vector3(x,1.22,-.12),Vector3(x,1.14,-.57),Vector3(side,0,0),GLASS)
  side_panel(glazing,side,.91,1.22,.18,.87,GLASS,.003)
  side_panel(detail,side,.795,.845,-.17,-.10,TRIM,.008)
  side_panel(detail,side,.795,.845,.79,.91,TRIM,.008)
  side_panel(shell,side,.545,.635,-.89,.99,RED,.004)
  side_panel(shell,side,.647,.675,-.89,.99,TEAL,.004)
  # Turquoise plus (fictional civic marking; not the protected red cross).
  side_panel(shell,side,.735,.885,.36,.47,TEAL,.006)
  side_panel(shell,side,.785,.835,.27,.56,TEAL,.007)
  # Panel seams and wheel arch overlays are offset a few millimetres only.
  side_panel(detail,side,.69,1.25,-.115,-.104,TRIM,.005)
  side_panel(detail,side,.69,1.25,.085,.097,TRIM,.005)
  side_panel(detail,side,.69,1.25,.955,.966,TRIM,.005)
  box(detail,Vector3(side*.57,.90,-.83),Vector3(.055,.085,.13),DARK)
  box(glazing,Vector3(side*.57,.91,-.89),Vector3(.045,.05,.015),GLASS.lightened(.20))
  # Rear opaque doors and taillamps; front unlit headlamp geometry.
  box(glazing,Vector3(side*.23,1.13,1.254),Vector3(.29,.22,.014),GLASS)
  box(shell,Vector3(side*.30,.72,-1.246),Vector3(.25,.085,.018),CREAM)
  box(shell,Vector3(side*.41,.82,1.254),Vector3(.08,.23,.024),RED)
  box(detail,Vector3(side*.105,.83,1.26),Vector3(.10,.035,.022),TRIM)
 box(detail,Vector3(0,.54,-1.249),Vector3(.45,.075,.023),TRIM)
 box(detail,Vector3(0,.79,1.254),Vector3(.018,.64,.012),TRIM)
 # Beacon mounts are on top of the chamfered roof, within 1.55m envelope.
 box(detail,Vector3(0,1.461,-.34),Vector3(.81,.026,.17),DARK)
 finish(shell,"AmbulancePaint")
 finish(glazing,"AmbulanceGlass")
 finish(detail,"AmbulanceTrim")
 build_wheels()
 for i in range(2):
  var col:=RED if i==0 else Color("#75c9cf")
  var m:=material(.30,.0)
  m.emission_enabled=true
  m.emission=col
  m.emission_energy_multiplier=.03
  beacon_materials.append(m)
  var s:=batch(m)
  var side:float=-1.0 if i==0 else 1.0
  box(s,Vector3(side*.213,1.502,-.34),Vector3(.378,.066,.145),col)
  # Small repeaters on rear door, same material / single draw per side.
  box(s,Vector3(side*.35,1.005,1.265),Vector3(.11,.05,.025),col)
  finish(s,"AmbulanceBeacon%d"%i)
 # Near geometry is the original exact V39 model. Far only replaces wheels.
 far_triangles=triangle_count+4*(mesh_triangles(far_wheel_mesh)-mesh_triangles(near_wheel_mesh))
 selected_triangles=triangle_count
 set_emergency_active(false)

func mesh_triangles(mesh:ArrayMesh)->int:
 # Both wheel meshes have one explicit triangle stream.
 return int(mesh.surface_get_array_len(0)/3)

func update_lod(player:Vector3,view:Vector3,mode:int)->void:
 var use_far:=false
 # Invalid or missing observer data must not force simplified detail.
 if player.is_finite() and view.is_finite() and (mode==0 or mode==1):
  var distance_squared:=minf(global_position.distance_squared_to(player),global_position.distance_squared_to(view))
  var enter_m:=13.0 if mode==0 else 18.0
  var exit_m:=10.5 if mode==0 else 15.0
  # Changing quality recomputes using the new entry threshold.
  use_far=distance_squared>exit_m*exit_m if far_active and lod_mode==mode else distance_squared>=enter_m*enter_m
 lod_mode=mode
 if use_far==far_active:return
 far_active=use_far
 for wheel in wheels:
  wheel.mesh=far_wheel_mesh if far_active else near_wheel_mesh
 selected_triangles=far_triangles if far_active else triangle_count

func wheel_ring(s:SurfaceTool,x0:float,x1:float,r0:float,r1:float,col:Color,segments:=12)->void:
 for i in range(segments):
  var u:=TAU*float(i)/segments
  var v:=TAU*float(i+1)/segments
  quad(s,Vector3(x0,cos(u)*r0,sin(u)*r0),Vector3(x0,cos(v)*r0,sin(v)*r0),Vector3(x1,cos(v)*r1,sin(v)*r1),Vector3(x1,cos(u)*r1,sin(u)*r1),Vector3(0,cos((u+v)*.5),sin((u+v)*.5)),col)

func tyre_cap(s:SurfaceTool,x:float,sign_:float,r0:float,r1:float,col:Color,segments:=12)->void:
 for i in range(segments):
  var u:=TAU*float(i)/segments
  var v:=TAU*float(i+1)/segments
  if r0==0.0:
   tri(s,Vector3(x,0,0),Vector3(x,cos(u)*r1,sin(u)*r1),Vector3(x,cos(v)*r1,sin(v)*r1),Vector3(sign_,0,0),col)
  else:
   quad(s,Vector3(x,cos(u)*r0,sin(u)*r0),Vector3(x,cos(u)*r1,sin(u)*r1),Vector3(x,cos(v)*r1,sin(v)*r1),Vector3(x,cos(v)*r0,sin(v)*r0),Vector3(sign_,0,0),col)

func build_wheels()->void:
 # Shared mesh. Four instances rotate around local X, real travel distance
 # determines revolutions, with no contact physics or additional body.
 var wheel_material:=material(.83,.02)
 var s:=batch(wheel_material)
 wheel_ring(s,-.075,-.055,.201,WHEEL_RADIUS,DARK)
 wheel_ring(s,-.055,.055,WHEEL_RADIUS,WHEEL_RADIUS,Color("#20282d"))
 wheel_ring(s,.055,.075,WHEEL_RADIUS,.201,DARK)
 for side in [-1.0,1.0]:
  var x:float=side*.075
  tyre_cap(s,x,side,.115,.201,Color("#303f45"))
  tyre_cap(s,x+side*.002,side,0.0,.115,Color("#70888a"))
  tyre_cap(s,x+side*.003,side,0.0,.041,TRIM)
  for j in range(3):
   var angle:=TAU*float(j)/3.0
   var c:=Vector3(x+side*.004,cos(angle)*.072,sin(angle)*.072)
   var d:=Vector3(0,cos(angle),sin(angle))
   var t:=Vector3(0,-sin(angle),cos(angle))*.016
   quad(s,c-d*.042-t,c+d*.042-t,c+d*.042+t,c-d*.042+t,Vector3(side,0,0),DARK)
 near_wheel_mesh=s.commit()
 # Eight segments preserve cardinal silhouette and radius. The tiny spokes
 # are below useful pixel detail at the entry distances; retain hubcap and
 # tyre sidewall colors, bevels, width and material all unchanged.
 var far:=batch(wheel_material)
 wheel_ring(far,-.075,-.055,.201,WHEEL_RADIUS,DARK,8)
 wheel_ring(far,-.055,.055,WHEEL_RADIUS,WHEEL_RADIUS,Color("#20282d"),8)
 wheel_ring(far,.055,.075,WHEEL_RADIUS,.201,DARK,8)
 for side in [-1.0,1.0]:
  var x:float=side*.075
  tyre_cap(far,x,side,.115,.201,Color("#303f45"),8)
  tyre_cap(far,x+side*.002,side,0.0,.115,Color("#70888a"),8)
  tyre_cap(far,x+side*.003,side,0.0,.041,TRIM,8)
 far_wheel_mesh=far.commit()
 for side in [-1.0,1.0]:
  for z in [-.84,.84]:
   var wheel:=attach_mesh(near_wheel_mesh,"Wheel%d"%wheels.size(),Vector3(side*.52,WHEEL_RADIUS,z))
   wheels.append(wheel)

func set_emergency_active(value:bool)->void:
 if active==value and not beacon_materials.is_empty():return
 active=value
 if not active:_stop_siren()
 beacon_phase=0.0
 update_beacons()

func update_beacons()->void:
 for i in range(beacon_materials.size()):
  var lit:=active and (int(beacon_phase*4.0)%2)==i
  beacon_materials[i].emission_energy_multiplier=1.15 if lit else .03

func set_motion(speed:float,dt:float)->void:
 # Clock is driven by dispatch fixed update, no independent process.
 if not is_finite(speed) or not is_finite(dt) or dt<0.0:return
 wheel_angle=fposmod(wheel_angle-clampf(speed,-30.0,30.0)*dt/WHEEL_RADIUS,TAU)
 for wheel in wheels:wheel.rotation.x=wheel_angle
 if active:
  beacon_phase=fposmod(beacon_phase+dt,1.0)
  update_beacons()
 _update_siren(speed)

# Optional original nonmusical warning SFX: a looped mono 1.2-second
# continuous frequency sweep. No file, remote call, permission, music or
# independent dispatch path. Own voice respects existing local sound controls.
func configure_audio(existing_foley:Node)->void:
 if not is_instance_valid(existing_foley) or is_instance_valid(siren):return
 foley=existing_foley
 const RATE:=22050
 const DURATION:=1.2
 var frames:=roundi(RATE*DURATION)
 var pcm:=PackedByteArray()
 pcm.resize(frames*2)
 for i in range(frames):
  var t:=float(i)/RATE
  var phase:=TAU*700.0*t+150.0*DURATION*(1.0-cos(TAU*t/DURATION))
  var sound:=.26*sin(phase)+.055*sin(phase*2.0)
  pcm.encode_s16(i*2,roundi(sound*32767.0))
 var wav:=AudioStreamWAV.new()
 wav.format=AudioStreamWAV.FORMAT_16_BITS
 wav.mix_rate=RATE
 wav.stereo=false
 wav.data=pcm
 wav.loop_mode=AudioStreamWAV.LOOP_FORWARD
 wav.loop_begin=0
 wav.loop_end=frames
 siren=AudioStreamPlayer3D.new()
 siren.name="AmbulanceWarning"
 siren.stream=wav
 siren.unit_size=3.5
 siren.max_distance=19.0
 siren.max_polyphony=1
 siren.max_db=0.0
 siren.volume_db=-80.0
 add_child(siren)

func _stop_siren()->void:
 siren_active=false
 if is_instance_valid(siren):
  siren.stop()
  siren.volume_db=-80.0

func _update_siren(speed:float)->void:
 if not is_instance_valid(siren):return
 if not active or absf(speed)<.15 or not is_instance_valid(foley) or audio_paused or foley.suspended or foley.mode<=0:
  _stop_siren()
  return
 var gain:=.44 if foley.mode==1 else .78
 siren_active=true
 siren.volume_db=-19.0+linear_to_db(gain)
 if foley.audible_output and not siren.playing:siren.play()

func _notification(what:int)->void:
 if what in [NOTIFICATION_APPLICATION_FOCUS_OUT,NOTIFICATION_APPLICATION_PAUSED,NOTIFICATION_WM_WINDOW_FOCUS_OUT]:
  audio_paused=true
  _stop_siren()
 elif what in [NOTIFICATION_APPLICATION_FOCUS_IN,NOTIFICATION_APPLICATION_RESUMED,NOTIFICATION_WM_WINDOW_FOCUS_IN]:
  audio_paused=false
