extends Node3D
## Cheap projected grounding impressions; not real SSAO/IBL.
## A single shared 36-triangle vertex-alpha mesh. No texture, lights, collision,
## raycasts or dynamic shader. Characters contact only their actual floor.
const SIDES:=12
var avatar:CharacterBody3D
var quality:Node
var terrain:Node3D
var shared_mesh:ArrayMesh
var dynamic:Array[Dictionary]=[]
var fixed:Array[Dictionary]=[]
var triangles:=0
var _elapsed:=0.0
func setup(actor:CharacterBody3D,owner:Node,ground:Node3D,resident:CharacterBody3D,citizens:Array,stone:Node3D)->void:
 avatar=actor;quality=owner;terrain=ground
 build_mesh()
 character(actor,.40)
 character(resident,.37)
 for c in citizens:
  if c is CharacterBody3D:character(c,.43)
 var tree:=Vector2(8.43,41.4)
 static_disc(tree,.74,null)
 if is_instance_valid(stone):
  static_disc(Vector2(stone.global_position.x,stone.global_position.z),.70,stone)
 update_discs()
func build_mesh()->void:
 var material:=StandardMaterial3D.new()
 material.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
 material.vertex_color_use_as_albedo=true
 material.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA
 material.cull_mode=BaseMaterial3D.CULL_DISABLED
 var s:=SurfaceTool.new();s.begin(Mesh.PRIMITIVE_TRIANGLES);s.set_material(material)
 for i in range(SIDES):
  var u:=Vector2.from_angle(TAU*float(i)/SIDES)
  var v:=Vector2.from_angle(TAU*float(i+1)/SIDES)
  for data in [[Vector2.ZERO,.26],[u*.48,.19],[v*.48,.19],[u*.48,.19],[u,0.0],[v,0.0],[u*.48,.19],[v,0.0],[v*.48,.19]]:
   var p:Vector2=data[0];var a:float=data[1]
   s.set_color(Color(.06,.085,.075,a));s.set_normal(Vector3.UP);s.add_vertex(Vector3(p.x,0,p.y))
  triangles+=3
 shared_mesh=s.commit()
func make_disc()->MeshInstance3D:
 var m:=MeshInstance3D.new();m.mesh=shared_mesh
 m.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
 m.visible=false
 add_child(m)
 return m
func character(body:CharacterBody3D,radius:float)->void:
 dynamic.append({"body":body,"mesh":make_disc(),"radius":radius})
func static_disc(p:Vector2,radius:float,source:Node3D)->void:
 var pos:=Vector3(p.x,terrain.ground_height(p.x,p.y),p.y)
 const D:=.35
 var dx:float=(terrain.ground_height(p.x+D,p.y)-terrain.ground_height(p.x-D,p.y))/(2*D)
 var dz:float=(terrain.ground_height(p.x,p.y+D)-terrain.ground_height(p.x,p.y-D))/(2*D)
 var n:=Vector3(-dx,1,-dz).normalized()
 var m:=make_disc()
 place(m,pos,n,radius)
 fixed.append({"mesh":m,"pos":pos,"source":source})
func place(m:MeshInstance3D,p:Vector3,n:Vector3,r:float)->void:
 if n.length_squared()<.1:return
 m.global_transform=Transform3D(Basis(Quaternion(Vector3.UP,n.normalized()))*Basis.from_scale(Vector3(r,1,r)),p+n*.016)
func _physics_process(dt:float)->void:
 # Actor contact transforms at 30Hz; visibility reflects quality at same cadence.
 _elapsed+=dt
 if _elapsed>=1.0/30.0:
  _elapsed=fmod(_elapsed,1.0/30.0)
  update_discs()
func update_discs()->void:
 if not is_instance_valid(avatar) or not is_instance_valid(quality):return
 var mode:int=quality.current_mode
 var reach:=22.0 if mode==1 else 36.0
 for item in dynamic:
  var body:CharacterBody3D=item.body
  var m:MeshInstance3D=item.mesh
  var near:=is_instance_valid(body) and body.global_position.distance_squared_to(avatar.global_position)<=reach*reach
  var enabled:=near and body.is_on_floor() and (mode>0 or body==avatar)
  m.visible=enabled
  if enabled:place(m,body.global_position,body.get_floor_normal(),item.radius)
 for item in fixed:
  var m:MeshInstance3D=item.mesh
  var source:Node3D=item.source
  m.visible=mode>0 and avatar.global_position.distance_squared_to(item.pos)<=reach*reach and (source==null or source.is_visible_in_tree())
