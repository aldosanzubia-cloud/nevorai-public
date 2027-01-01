extends Node3D
## Session-local consequence of a fictional energy incident. The relay and
## spare parts are deliberately low, nonblocking scenery in a side clearing.
## No inventory, rewards, health changes, saving, or external dependencies.
const SITE:=Vector2(-21.2,53.0)
const CACHE:=Vector2(-18.0,53.3)
const ACTION_RANGE:=1.7
const SHOW_RANGE:=15.0
var player:CharacterBody3D
var district:Node3D
var root:Node3D
var intact_root:Node3D
var broken_root:Node3D
var cache_root:Node3D
var carry_root:Node3D
var stage:="idle"
var repaired:=0
var damaged:=0
var blocked:=false
var driving:=false

func setup(hero:CharacterBody3D,terrain:Node3D)->void:
 name="IncursionRecovery"
 player=hero;district=terrain

func feet(p:Vector2)->Vector3:return Vector3(p.x,district.ground_height(p.x,p.y)+.035,p.y)
func point()->Vector2:return Vector2(player.position.x,player.position.z)
func material(color:Color,energy:=0.0)->StandardMaterial3D:
 var mat:=StandardMaterial3D.new()
 mat.albedo_color=color;mat.roughness=.88
 if energy>0.0:
  mat.emission_enabled=true;mat.emission=color;mat.emission_energy_multiplier=energy
 return mat
func make_group(parent:Node3D,value:String,p:Vector3)->Node3D:
 var n:=Node3D.new();n.name=value;parent.add_child(n);n.position=p;return n
func piece(parent:Node3D,mesh:PrimitiveMesh,mat:StandardMaterial3D,pos:Vector3,rot:=Vector3.ZERO)->MeshInstance3D:
 var n:=MeshInstance3D.new();n.mesh=mesh;n.material_override=mat
 n.position=pos;n.rotation=rot;n.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
 parent.add_child(n);return n
func box(parent:Node3D,size:Vector3,mat:StandardMaterial3D,pos:Vector3,rot:=Vector3.ZERO)->MeshInstance3D:
 var m:=BoxMesh.new();m.size=size
 return piece(parent,m,mat,pos,rot)
func cylinder(parent:Node3D,r0:float,r1:float,height:float,mat:StandardMaterial3D,pos:Vector3)->void:
 var m:=CylinderMesh.new();m.top_radius=r0;m.bottom_radius=r1;m.height=height;m.radial_segments=10;m.rings=1
 piece(parent,m,mat,pos)
func label(parent:Node3D,value:String,pos:Vector3,color:Color)->void:
 var n:=Label3D.new();n.text=value;n.position=pos;n.font_size=32;n.pixel_size=.0032;n.outline_size=6
 n.modulate=color;n.billboard=BaseMaterial3D.BILLBOARD_ENABLED
 parent.add_child(n)
func crate(parent:Node3D,mat:StandardMaterial3D,trim:StandardMaterial3D,size:Vector3)->void:
 box(parent,size,mat,Vector3.ZERO)
 for x in [-.32,.32]:
  box(parent,Vector3(.045,size.y+.012,size.z+.012),trim,Vector3(size.x*x,0,0))
 box(parent,Vector3(size.x*.35,.03,size.z*.36),trim,Vector3(0,size.y*.5+.01,0))
func build()->void:
 if is_instance_valid(root):return
 root=make_group(self,"RelayClearing",Vector3.ZERO)
 intact_root=make_group(root,"RestoredRelay",feet(SITE))
 broken_root=make_group(root,"DamagedRelay",feet(SITE))
 cache_root=make_group(root,"SpareParts",feet(CACHE)+Vector3.UP*.19)
 carry_root=make_group(self,"CarriedSpare",Vector3.ZERO)
 var metal:=material(Color("#657b83"))
 var base:=material(Color("#3b474c"))
 var scar:=material(Color("#55404e"))
 var dark:=material(Color("#35323d"))
 var glow:=material(Color("#78e2c0"),.45)
 var injured:=material(Color("#dc946f"),.22)
 var cargo:=material(Color("#a57e52"))
 var trim:=material(Color("#ded8bc"))
 # Common octagonal civic footing with very different intact and broken shapes.
 cylinder(intact_root,.38,.47,.13,base,Vector3.UP*.045)
 box(intact_root,Vector3(.26,.65,.26),metal,Vector3.UP*.42)
 box(intact_root,Vector3(.4,.12,.40),metal,Vector3.UP*.77)
 cylinder(intact_root,.18,.22,.17,glow,Vector3.UP*.89)
 label(intact_root,"BALIZA RESTAURADA",Vector3.UP*1.18,Color("#b3f0cc"))
 cylinder(broken_root,.38,.47,.13,scar,Vector3.UP*.045)
 box(broken_root,Vector3(.26,.30,.26),dark,Vector3.UP*.23,Vector3(0,0,.24))
 # Bent upper fixture and detached panel, resting on the existing ground.
 box(broken_root,Vector3(.27,.56,.27),metal,Vector3(.38,.23,.01),Vector3(0,.35,-1.22))
 box(broken_root,Vector3(.37,.13,.34),injured,Vector3(.57,.12,.24),Vector3(0,.35,.17))
 box(broken_root,Vector3(.16,.06,.14),dark,Vector3(-.42,.065,.25),Vector3(0,.5,.12))
 box(broken_root,Vector3(.18,.07,.12),scar,Vector3(-.56,.07,-.18),Vector3(0,.85,.17))
 # Low translucent effects, lights, shadow casters and colliders are avoided.
 # Small opaque ground fragments follow the authored slope at their own points.
 for offset in [Vector2(.28,-.43),Vector2(.58,-.27),Vector2(-.50,-.34)]:
  var here:Vector2=SITE+offset
  box(broken_root,Vector3(.20,.025,.10),scar,feet(here)-broken_root.position+Vector3.UP*.015,Vector3(0,offset.x*4.0,0))
 label(broken_root,"BALIZA DAÑADA",Vector3.UP*.9,Color("#f2b89c"))
 crate(cache_root,cargo,trim,Vector3(.52,.32,.40))
 label(cache_root,"REPUESTOS",Vector3.UP*.53,Color("#f4d59a"))
 crate(carry_root,cargo,trim,Vector3(.33,.25,.27))
 sync_visuals()

func impact()->void:
 # Repeated unresolved incursions never accumulate debris or spare parts.
 if stage=="damaged" or stage=="carrying":return
 stage="damaged";damaged+=1
 build();sync_visuals()

func in_range(p:Vector2)->bool:
 if blocked or driving or not player.is_on_floor() or point().distance_to(p)>ACTION_RANGE:return false
 var target:=feet(p)
 if absf(player.position.y-target.y)>.55:return false
 var query:=PhysicsRayQueryParameters3D.create(player.global_position+Vector3.UP*1.1,target+Vector3.UP*.62,1)
 query.exclude=[player.get_rid()]
 return get_world_3d().direct_space_state.intersect_ray(query).is_empty()

func ready_action()->String:
 if stage=="damaged" and in_range(CACHE):return "recovery_collect"
 if stage=="carrying":
  if in_range(SITE):return "recovery_repair"
  if in_range(CACHE):return "recovery_return"
 return ""
func interact(action:String)->String:
 if action!=ready_action() or action.is_empty():return ""
 match action:
  "recovery_collect":
   stage="carrying";sync_visuals()
   return "Repuestos recogidos · Puedes restaurar la baliza o devolverlos."
  "recovery_return":
   stage="damaged";sync_visuals()
   return "Repuestos devueltos · Puedes seguir explorando."
  "recovery_repair":
   stage="restored";repaired+=1;sync_visuals()
   return "Baliza restaurada · La pradera recuperó su señal."
 return ""

func hint()->String:
 if blocked or driving:return ""
 if stage=="damaged" and point().distance_to(CACHE)<=4.0:return "Baliza dañada · Repuestos %.0f m" % point().distance_to(CACHE)
 if stage=="carrying" and point().distance_to(SITE)<=5.0:return "Restauración opcional · Baliza %.0f m" % point().distance_to(SITE)
 if stage=="restored" and point().distance_to(SITE)<=3.0:return "Baliza restaurada · Señal recuperada"
 return ""

func step(paused:bool,vehicle:bool)->void:
 blocked=paused;driving=vehicle
 if is_instance_valid(root):sync_visuals()
func sync_visuals()->void:
 if not is_instance_valid(root):return
 root.visible=point().distance_to(SITE)<=SHOW_RANGE and not driving
 broken_root.visible=stage in ["damaged","carrying"]
 cache_root.visible=stage=="damaged"
 intact_root.visible=stage=="restored"
 carry_root.visible=stage=="carrying" and not driving
 # The replacement is a small local carried kit, not a new inventory item.
 if carry_root.visible:
  var visual:=player.get_node_or_null("ExplorerVisual") as Node3D
  var yaw:=visual.rotation.y if is_instance_valid(visual) else 0.0
  carry_root.position=player.position+Vector3(.43,.89,.16).rotated(Vector3.UP,yaw)
  carry_root.rotation.y=yaw
