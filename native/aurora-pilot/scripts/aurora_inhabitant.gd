extends CharacterBody3D
## Session-local inhabitant. Movement is physical; no fake persistent economy.
const ARRIVE:=.18
var citizen_name:=""
var occupation:=""
var species:=""
var stations:Array[Vector2]=[]
var player:CharacterBody3D
var weather:Node
var visual:Node3D
var label:Label3D
var left_joint:Node3D
var right_joint:Node3D
var crown:Node3D
var station_index:=1
var reached_stations:=0
var dwell:=0.0
var gait:=0.0
var float_phase:=0.0
var duty:="Patrulla"
var paused_for_player:=false
var rain_active:=false
var greetings:=0
var travelled:=0.0
var model_triangles:=0
var model_surfaces:=0
var escort:Node3D

func setup(kind:String,points:Array[Vector2],avatar:CharacterBody3D,weather_node:Node,ground_y:float)->void:
 species=kind
 citizen_name="T-07" if kind=="robot" else "Aylin"
 occupation="Auxiliar municipal" if kind=="robot" else "Guardiana de la lluvia"
 stations=points
 player=avatar
 weather=weather_node
 position=Vector3(points[0].x,ground_y+.07,points[0].y)

func _ready()->void:
 collision_layer=4
 collision_mask=3
 floor_snap_length=.28
 var c:=CollisionShape3D.new()
 var sh:=CapsuleShape3D.new()
 sh.radius=.24
 sh.height=1.65
 c.shape=sh
 c.position.y=.825
 add_child(c)
 visual=Node3D.new()
 add_child(visual)
 if species=="robot":build_robot()
 else:build_astral()
 label=Label3D.new()
 label.position.y=1.96
 label.pixel_size=.0035
 label.font_size=30
 label.outline_size=6
 label.billboard=BaseMaterial3D.BILLBOARD_ENABLED
 label.visible=false
 add_child(label)
 update_label()

func material(color:Color,metallic:=0.0,glow:=false)->StandardMaterial3D:
 var m:=StandardMaterial3D.new()
 m.albedo_color=color
 m.metallic=metallic
 m.roughness=.44 if metallic>.1 else .76
 if glow:
  m.emission_enabled=true
  m.emission=color
  m.emission_energy_multiplier=.65
 return m

func piece(mesh:PrimitiveMesh,mat:StandardMaterial3D,at:Vector3,host:Node3D)->MeshInstance3D:
 var n:=MeshInstance3D.new()
 n.mesh=mesh
 n.material_override=mat
 n.position=at
 host.add_child(n)
 for si in range(mesh.get_surface_count()):
  var a:=mesh.surface_get_arrays(si)
  model_triangles+=a[Mesh.ARRAY_INDEX].size()/3 if a[Mesh.ARRAY_INDEX]!=null else a[Mesh.ARRAY_VERTEX].size()/3
  model_surfaces+=1
 return n

func cube(size_:Vector3,mat:StandardMaterial3D,at:Vector3,host:Node3D)->MeshInstance3D:
 var mesh:=BoxMesh.new()
 mesh.size=size_
 return piece(mesh,mat,at,host)

func prism(r1:float,r2:float,h:float,mat:StandardMaterial3D,at:Vector3,host:Node3D,segments:=8)->MeshInstance3D:
 var mesh:=CylinderMesh.new()
 mesh.top_radius=r1
 mesh.bottom_radius=r2
 mesh.height=h
 mesh.radial_segments=segments
 mesh.rings=1
 return piece(mesh,mat,at,host)

func joint(at:Vector3)->Node3D:
 var n:=Node3D.new()
 n.position=at
 visual.add_child(n)
 return n

func build_robot()->void:
 var shell:=material(Color("#b2d4cb"),.9)
 shell.roughness=.4
 var alloy:=material(Color("#243b44"),.65)
 var amber:=material(Color("#ffae4e"),.15,true)
 var optic:=material(Color("#50ead7"),.35,true)
 # Compact service automaton with visible visor, pack, knee joints and feet.
 prism(.225,.19,.52,shell,Vector3(0,1.0,0),visual)
 cube(Vector3(.24,.26,.13),alloy,Vector3(0,1.03,.15),visual)
 cube(Vector3(.15,.075,.025),amber,Vector3(0,1.10,-.214),visual)
 prism(.12,.14,.12,alloy,Vector3(0,1.31,0),visual)
 cube(Vector3(.37,.28,.30),shell,Vector3(0,1.49,0),visual)
 cube(Vector3(.30,.105,.025),alloy,Vector3(0,1.51,-.16),visual)
 for x in [-.075,.075]:cube(Vector3(.07,.046,.018),optic,Vector3(x,1.51,-.18),visual)
 for side in [-1,1]:
  var n:=joint(Vector3(side*.135,.68,0))
  if side==-1:left_joint=n
  else:right_joint=n
  prism(.066,.085,.46,alloy,Vector3(0,-.23,0),n,6)
  cube(Vector3(.17,.14,.26),shell,Vector3(0,-.59,-.045),n)
  prism(.065,.075,.42,shell,Vector3(side*.285,1.00,0),visual,6)
  cube(Vector3(.115,.12,.105),alloy,Vector3(side*.285,.72,0),visual)

func build_astral()->void:
 var robe:=material(Color("#483766"))
 var silver:=material(Color("#c0a4e7"),.2)
 var heart:=material(Color("#83ead1"),.05,true)
 # Floating faceted robe and a ring of four rotating crystals.
 prism(.12,.31,.70,robe,Vector3(0,.65,0),visual,6)
 prism(.23,.12,.32,silver,Vector3(0,1.12,0),visual,6)
 prism(.035,.12,.15,silver,Vector3(0,1.40,0),visual,6)
 prism(.11,.035,.17,silver,Vector3(0,1.56,0),visual,6)
 cube(Vector3(.13,.085,.025),heart,Vector3(0,1.15,-.21),visual)
 crown=joint(Vector3(0,1.48,0))
 for i in range(4):
  var theta:=i*TAU/4.0
  var at:=Vector3(cos(theta)*.37,.04,sin(theta)*.37)
  prism(0.0,.075,.18,heart,at+Vector3(0,.09,0),crown,4)
  prism(.075,0.0,.18,heart,at-Vector3(0,.09,0),crown,4)

func horizontal()->Vector2:return Vector2(position.x,position.z)
func player_distance()->float:
 if not is_instance_valid(player):return INF
 return horizontal().distance_to(Vector2(player.position.x,player.position.z))
func talk_ready()->bool:
 return player_distance()<=1.9 and absf(position.y-player.position.y)<.55
func dialogue()->String:
 if not talk_ready():return ""
 greetings+=1
 if species=="robot":
  return "T-07: Registré lluvia. Reviso la seguridad del paseo." if rain_active else ("T-07: Soy auxiliar municipal. Todo en orden." if greetings==1 else "T-07: Ya nos conocemos. Continúo la ronda.")
 return "Aylin: La lluvia despierta las raíces de Aurora." if rain_active else ("Aylin: Escucho el viento entre las praderas." if greetings==1 else "Aylin: Te reconozco. El paisaje cambia cada día.")

func update_label()->void:
 label.text="%s · %s\n%s" % [citizen_name,occupation,duty]

func _physics_process(dt:float)->void:
 if not is_instance_valid(player) or stations.size()<3:return
 var raining:bool=weather.rain_strength>.30 if is_instance_valid(weather) else false
 if raining!=rain_active:
  rain_active=raining
  station_index=0 if raining else 1
  dwell=0
 var before:=horizontal()
 var distance:=player_distance()
 var goal:=stations[station_index]
 var delta:=goal-before
 var wish:=Vector2.ZERO
 paused_for_player=distance<1.6
 var old_duty:=duty
 if is_instance_valid(escort) and escort.phase=="active":
  duty="Protege la resonancia" if player_distance()<=escort.RANGE else "Espera compañía"
  wish=escort.wish(dt)
 elif paused_for_player:
  duty="Saluda al visitante"
 elif delta.length()>ARRIVE:
  duty=("Inspección de lluvia" if species=="robot" else "Busca suelo húmedo") if rain_active else ("Ronda municipal" if species=="robot" else "Cuida la pradera")
  var step:=before+delta.normalized()*.62
  var p:=Vector2(player.position.x,player.position.z)
  if step.distance_to(p)>.67:
   wish=delta.normalized()*minf(1.15 if species=="robot" else .88,delta.length()/maxf(dt,.001))
 elif is_on_floor():
  duty=("Revisa el entorno" if species=="robot" else "Observa la naturaleza")
  dwell+=dt
  if dwell>=1.8:
   reached_stations+=1
   dwell=0
   # During rain alternate the two designated stations instead of the long loop.
   station_index=(1 if station_index==0 else 0) if rain_active else (station_index+1)%stations.size()
 velocity.x=move_toward(velocity.x,wish.x,7.0*dt)
 velocity.z=move_toward(velocity.z,wish.y,7.0*dt)
 if not is_on_floor():velocity.y-=9.8*dt
 move_and_slide()
 var moved:=horizontal()-before
 travelled+=moved.length()
 if moved.length()>.001:
  visual.rotation.y=lerp_angle(visual.rotation.y,atan2(-moved.x,-moved.y),minf(1,dt*10))
 gait+=moved.length()*7.0
 if species=="robot":
  var amount:=.27 if moved.length()>.002 else 0.0
  left_joint.rotation.x=lerpf(left_joint.rotation.x,sin(gait)*amount,minf(1,dt*10))
  right_joint.rotation.x=lerpf(right_joint.rotation.x,-sin(gait)*amount,minf(1,dt*10))
 else:
  crown.rotation.y+=dt*(1.05 if rain_active else .55)
  float_phase=fposmod(float_phase+dt*1.25,TAU)
  visual.position.y=.08+.027*sin(float_phase)
 if old_duty!=duty:update_label()
 label.visible=distance<8.0
