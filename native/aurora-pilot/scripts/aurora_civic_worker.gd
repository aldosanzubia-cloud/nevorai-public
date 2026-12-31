extends CharacterBody3D
var worker_id:=""
var citizen_name:=""
var occupation:=""
var route:Array[Vector2]=[]
var player:CharacterBody3D
var visual:Node3D
var label:Label3D
var cargo:MeshInstance3D
var legs:Array[Node3D]=[]
var gait:=0.0
var duty:="En espera"
var travelled:=0.0
var model_triangles:=0
var model_surfaces:=0
var project
func configure(id:String,avatar:CharacterBody3D,at:Vector3,controller)->void:
 worker_id=id
 citizen_name="Oren" if id=="oren" else "Maia"
 occupation="Recolector municipal" if id=="oren" else "Constructora municipal"
 player=avatar
 project=controller
 position=at
func _ready()->void:
 collision_layer=4
 collision_mask=3
 floor_snap_length=.32
 floor_max_angle=deg_to_rad(48)
 var c:=CollisionShape3D.new()
 var sh:=CapsuleShape3D.new()
 sh.radius=.21
 sh.height=1.5
 c.shape=sh
 c.position.y=.75
 add_child(c)
 visual=Node3D.new()
 add_child(visual)
 var coat:=Color("#82623e") if worker_id=="oren" else Color("#425f83")
 var trim:=Color("#e3b76a") if worker_id=="oren" else Color("#e89458")
 var pants:=Color("#293b42")
 var skin:=Color("#bb8c68") if worker_id=="oren" else Color("#916c55")
 box(Vector3(.36,.43,.23),coat,Vector3(0,1.04,0),visual)
 box(Vector3(.32,.16,.21),pants,Vector3(0,.745,0),visual)
 prism(.13,.12,.22,skin,Vector3(0,1.39,0),visual)
 if worker_id=="oren":
  # Forest worker's broad sun hat and permanent canvas side pouch.
  prism(.145,.16,.08,trim,Vector3(0,1.54,0),visual)
  prism(.215,.215,.035,trim,Vector3(0,1.49,0),visual)
  box(Vector3(.13,.22,.18),pants,Vector3(.24,.78,.10),visual)
 else:
  # Builder's high helmet, forward visor and utility tool belt.
  prism(.13,.175,.12,trim,Vector3(0,1.55,0),visual)
  box(Vector3(.34,.043,.13),trim,Vector3(0,1.49,-.12),visual)
  box(Vector3(.37,.055,.23),Color("#584e41"),Vector3(0,.84,0),visual)
  box(Vector3(.06,.16,.08),Color("#b2b3a6"),Vector3(-.20,.79,.04),visual)
 box(Vector3(.075,.04,.02),pants,Vector3(0,1.40,-.127),visual)
 box(Vector3(.27,.07,.025),trim,Vector3(0,1.12,-.126),visual)
 for side in [-1,1]:
  var joint:=Node3D.new()
  visual.add_child(joint)
  joint.position=Vector3(side*.095,.69,0)
  legs.append(joint)
  box(Vector3(.14,.54,.155),pants,Vector3(0,-.25,0),joint)
  box(Vector3(.15,.13,.24),Color("#272928"),Vector3(0,-.59,-.04),joint)
  box(Vector3(.115,.38,.14),coat,Vector3(side*.235,1.03,0),visual)
  box(Vector3(.105,.11,.10),skin,Vector3(side*.235,.79,0),visual)
 cargo=box(Vector3(.28,.31,.24),Color("#ba9356"),Vector3(0,1.0,.24),visual)
 cargo.visible=false
 label=Label3D.new()
 label.font_size=30
 label.outline_size=5
 label.pixel_size=.003
 label.position.y=1.91
 label.billboard=BaseMaterial3D.BILLBOARD_ENABLED
 add_child(label)
func piece(mesh:PrimitiveMesh,color:Color,at:Vector3,host:Node3D)->MeshInstance3D:
 var n:=MeshInstance3D.new()
 var material:=StandardMaterial3D.new()
 material.albedo_color=color
 material.roughness=.82
 n.mesh=mesh
 n.material_override=material
 n.position=at
 host.add_child(n)
 for i in range(mesh.get_surface_count()):
  var a:=mesh.surface_get_arrays(i)
  model_triangles+=a[Mesh.ARRAY_INDEX].size()/3
  model_surfaces+=1
 return n
func box(size_:Vector3,color:Color,at:Vector3,host:Node3D)->MeshInstance3D:
 var mesh:=BoxMesh.new()
 mesh.size=size_
 return piece(mesh,color,at,host)
func prism(top:float,bottom:float,height:float,color:Color,at:Vector3,host:Node3D)->MeshInstance3D:
 var mesh:=CylinderMesh.new()
 mesh.top_radius=top
 mesh.bottom_radius=bottom
 mesh.height=height
 mesh.radial_segments=8
 mesh.rings=1
 return piece(mesh,color,at,host)
func horizontal()->Vector2:return Vector2(position.x,position.z)
func talk_ready()->bool:
 if not is_instance_valid(player) or not player.is_on_floor() or not is_on_floor() or horizontal().distance_to(Vector2(player.position.x,player.position.z))>1.9 or absf(player.position.y-position.y)>.5:return false
 var q:=PhysicsRayQueryParameters3D.create(player.global_position+Vector3.UP*1.1,global_position+Vector3.UP*1.1,1)
 q.exclude=[player.get_rid(),get_rid()]
 return get_world_3d().direct_space_state.intersect_ray(q).is_empty()
func dialogue()->String:
 if not talk_ready():return ""
 return project.converse(self)
func _physics_process(dt:float)->void:
 var before:=horizontal()
 var direction:=Vector2.ZERO
 if not route.is_empty():
  var offset:=route[0]-before
  if offset.length()<.12 and is_on_floor():route.pop_front()
  if not route.is_empty():direction=(route[0]-before).normalized()
 if direction!=Vector2.ZERO:
  var ahead:=before+direction*.45
  if ahead.distance_to(Vector2(player.position.x,player.position.z))<.54:direction=Vector2.ZERO
 velocity.x=direction.x*2.05
 velocity.z=direction.y*2.05
 if not is_on_floor():velocity.y-=9.8*dt
 else:velocity.y=-.05
 move_and_slide()
 travelled+=horizontal().distance_to(before)
 if direction!=Vector2.ZERO:
  visual.rotation.y=lerp_angle(visual.rotation.y,atan2(-direction.x,-direction.y),minf(1.0,dt*12.0))
  gait+=dt*9.0
 for i in range(legs.size()):legs[i].rotation.x=lerpf(legs[i].rotation.x,sin(gait+i*PI)*.46 if direction!=Vector2.ZERO else 0.0,minf(1.0,dt*14))
 label.visible=horizontal().distance_to(Vector2(player.position.x,player.position.z))<7
 label.text=citizen_name+" · "+occupation+"\n"+duty
