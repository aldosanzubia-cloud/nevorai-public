extends RefCounted
## V71 mount contract for the exact authored imported market/clinic shells.
## The raw GLB is an editor input, not an Android runtime resource. The
## compiled PackedScene has the same four actual near/mid mesh fingerprints.
## Always validate the registered meshes; a raw source file, if available,
## provides a second independent check, never an alternate way around them.
const RAW:="res://assets/aurora-district.glb"
const RAW_SHA:="b7a002f5ad76301376dfe01e163271ff1f4d4f241881d099821ffce56b224d31"
const MARKET_NEAR:="b40ac8e4e0f719f5fa3ee007b5fed25c9bdbcd48872bceaa251624cb03560876"
const MARKET_MID:="07886020609eb0d6df4c30cda4275eefe3f70738c6431bf49fc28b5b3b3c877f"
const CLINIC_NEAR:="403f473e1734e734e71b04675cb5e2ffc5ac1e194d23ec57003136a0248c8402"
const CLINIC_MID:="0892c3764b3cc821ef0a185f68fc037d7d70a01610d3f523982ae840e85696e5"

# Hash canonical CPU arrays rather than serialized .scn bytes (export
# remapping/texture formats and data compression may differ). Include every
# array channel, primitive order and material name for each authored surface.
static func fingerprint(mesh:Mesh)->String:
 if not mesh is ArrayMesh or mesh.get_surface_count()<1:return ""
 var rows:Array=[]
 for i in range(mesh.get_surface_count()):
  var material:Material=mesh.surface_get_material(i)
  var arrays:Array=mesh.surface_get_arrays(i)
  if arrays.size()!=Mesh.ARRAY_MAX or not arrays[Mesh.ARRAY_VERTEX] is PackedVector3Array or arrays[Mesh.ARRAY_VERTEX].is_empty():return ""
  rows.append([mesh.surface_get_primitive_type(i),material.resource_name if material else "",arrays])
 return var_to_bytes(rows).hex_encode().sha256_text()

static func registered_shell(node:MeshInstance3D,rows:Array[Dictionary],near_sha:String,mid_sha:String)->bool:
 if not is_instance_valid(node) or node.material_override!=null or not node.basis.is_equal_approx(Basis.IDENTITY):return false
 var found:=false
 for row:Dictionary in rows:
  if row.get("node")!=node:continue
  if found or row.get("kind")!="building":return false
  found=true
  var near:Mesh=row.get("near")
  var mid:Mesh=row.get("mid")
  if near==null or mid==null or near==mid or node.mesh not in [near,mid]:return false
  for i in range(node.mesh.get_surface_count()):
   if node.get_surface_override_material(i)!=null:return false
  if fingerprint(near)!=near_sha or fingerprint(mid)!=mid_sha:return false
 return found

static func matches(market:MeshInstance3D,clinic:MeshInstance3D,rows:Array[Dictionary])->bool:
 if FileAccess.file_exists(RAW) and FileAccess.get_sha256(RAW)!=RAW_SHA:return false
 return registered_shell(market,rows,MARKET_NEAR,MARKET_MID) and registered_shell(clinic,rows,CLINIC_NEAR,CLINIC_MID)
