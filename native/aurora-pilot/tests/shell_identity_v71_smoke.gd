extends SceneTree
## Both imported LODs must match the pinned source geometry in desktop and
## Android resources. No raw GLB is necessary in the exported package.
var checks:=0
var main
const Identity=preload("res://scripts/aurora_shell_identity_v71.gd")
const Facade=preload("res://scripts/aurora_facade_relief_v71.gd")
const Roof=preload("res://scripts/aurora_roof_identity_v71.gd")
func _initialize():call_deferred("run")
func check(ok:bool,msg:String):
 checks+=1
 if not ok:push_error(msg);quit(1);assert(ok,msg)
func reject_both(market:MeshInstance3D,clinic:MeshInstance3D,rows:Array[Dictionary],label:String):
 check(not Identity.matches(market,clinic,rows),label+" identity denied")
 var f:=Facade.new();var r:=Roof.new()
 check(not f.setup(market,clinic,rows) and not f.mounted and f.get_child_count()==0,label+" facade denied before art")
 check(not r.setup(market,clinic,rows) and not r.mounted and r.get_child_count()==0,label+" roof denied before art")
 f.free();r.free()
func mutate(mesh:Mesh)->ArrayMesh:
 var replacement:=ArrayMesh.new()
 for i in range(mesh.get_surface_count()):
  var arrays:Array=mesh.surface_get_arrays(i)
  if i==0:
   var changed:PackedVector3Array=arrays[Mesh.ARRAY_VERTEX]
   changed[0]+=Vector3(.012,.007,0.0)
   arrays[Mesh.ARRAY_VERTEX]=changed
  replacement.add_surface_from_arrays(mesh.surface_get_primitive_type(i),arrays)
  replacement.surface_set_material(i,mesh.surface_get_material(i))
 return replacement
func run():
 main=load("res://main.tscn").instantiate();root.add_child(main)
 # _ready registers the exact near/mid pair and mounts both art components.
 var market:MeshInstance3D=main.world.get_node("AuroraMarket")
 var clinic:MeshInstance3D=main.world.get_node("AuroraClinic")
 var rows:Array[Dictionary]=main.district_lod.assets
 check(Identity.matches(market,clinic,rows),"actual certified imported shell pair")
 var facade:Node3D=main.world.get_node_or_null("AuroraFacadeReliefV71")
 var roof:Node3D=main.world.get_node_or_null("AuroraRoofIdentityV71")
 check(is_instance_valid(facade) and facade.mounted and facade.triangles==730 and facade.surfaces==5,"real facade mounted, budget unchanged")
 check(is_instance_valid(roof) and roof.mounted and roof.triangles==822 and roof.surfaces==4,"real roof mounted, budget unchanged")
 var pair_rows:Array[Dictionary]=[]
 for row in rows:
  if row.node in [market,clinic]:pair_rows.append(row)
 check(pair_rows.size()==2,"real registered pair")
 for row in pair_rows:
  var node:MeshInstance3D=row.node
  var original_near:Mesh=row.near
  var original_mid:Mesh=row.mid
  var original_current:Mesh=node.mesh
  check(original_near is ArrayMesh and original_mid is ArrayMesh,"actual imported near/mid")
  for key in ["near","mid"]:
   var original:Mesh=row[key]
   var changed:=mutate(original)
   check(Identity.fingerprint(changed)!=Identity.fingerprint(original),"changed vertex differs")
   row[key]=changed
   if key=="near":node.mesh=changed
   reject_both(market,clinic,rows,str(node.name)+" modified "+key)
   row[key]=original
   node.mesh=original_current
   check(Identity.matches(market,clinic,rows),"restored exact imported mesh")
  node.mesh=original_mid
  check(Identity.matches(market,clinic,rows),"certified mid is eligible")
  node.mesh=original_current
  var old_basis:=node.basis
  node.scale=Vector3(1.01,1,1)
  reject_both(market,clinic,rows,"wrong scale")
  node.basis=old_basis
  node.material_override=StandardMaterial3D.new()
  reject_both(market,clinic,rows,"material override")
  node.material_override=null
  var old_position:=node.position
  node.position+=Vector3(.4,0,0)
  var f:=Facade.new();var r:=Roof.new()
  check(not f.setup(market,clinic,rows) and not r.setup(market,clinic,rows),"original position contract still enforced")
  f.free();r.free();node.position=old_position
 check(Identity.matches(market,clinic,rows),"original exact complete pair restored")
 var absent:Array[Dictionary]=[]
 for row in rows:
  if row.node!=market:absent.append(row)
 reject_both(market,clinic,absent,"missing registered Market LOD")
 var old:Mesh=market.mesh
 market.mesh=BoxMesh.new()
 reject_both(market,clinic,rows,"fallback box")
 market.mesh=old
 check(Identity.matches(market,clinic,rows),"all final meshes restored")
 print("PASS V71 imported shell identity ",checks," checks; raw GLB present ",FileAccess.file_exists(Identity.RAW),"; actual near/mid fingerprints pinned, facade 730/5 and roof 822/4 mounted, tampered meshes fail closed")
 # Allow scene initialization and then release all resources.
 await physics_frame
 root.remove_child(main);main.free();quit(0)
