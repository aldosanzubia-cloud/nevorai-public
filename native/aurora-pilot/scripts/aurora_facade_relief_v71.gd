extends Node3D
## V71 Aurora civic architecture: hand-authored surface-mounted relief on the
## existing Market/Clinic. Broad mineral plinths, bronze/teal accents and deep
## visual louver bays make each building identifiable on the opening street.
## No new materials on shared imported LOD resources; no lights, collision,
## navigation, state, alpha or shadow draws. All geometry above the pavement.
const MINERAL_MAP:="res://assets/scans/concrete_wall_009-color.jpg"
const MINERAL_NORMAL:="res://assets/scans/concrete_wall_009-normal.png"
const MINERAL_ROUGH:="res://assets/scans/concrete_wall_009-rough.jpg"
const WOOD_MAP:="res://assets/scans/wood_floor-color.jpg"
const WOOD_NORMAL:="res://assets/scans/wood_floor-normal.png"
const WOOD_ROUGH:="res://assets/scans/wood_floor-rough.jpg"
const MARKET_BRONZE:=Color("#bb9567")
const MARKET_DARK:=Color("#374446")
const MARKET_WOOD:=Color("#bf9a75")
const MARKET_STONE:=Color("#d1c1a2")
const CLINIC_TEAL:=Color("#477f7a")
const CLINIC_BLUE:=Color("#263e46")
const CLINIC_STONE:=Color("#e1e3d7")
const CLINIC_PALE:=Color("#a6c5bd")
var triangles:=0
var surfaces:=0
var mounted:=false
var mineral:SurfaceTool
var wood:SurfaceTool
var trim:SurfaceTool

func material(color_map:String,normal_map:String,rough_map:String,roughness:float)->StandardMaterial3D:
 var m:=StandardMaterial3D.new()
 m.vertex_color_use_as_albedo=true
 m.vertex_color_is_srgb=true
 m.roughness=roughness
 m.metallic=0
 if not color_map.is_empty():
  m.albedo_texture=load(color_map);m.normal_texture=load(normal_map);m.normal_enabled=true;m.normal_scale=.37
  m.roughness_texture=load(rough_map);m.roughness_texture_channel=BaseMaterial3D.TEXTURE_CHANNEL_RED
  m.texture_filter=BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
 return m

func begin(m:Material)->SurfaceTool:
 var s:=SurfaceTool.new();s.begin(Mesh.PRIMITIVE_TRIANGLES);s.set_material(m);return s
func face(s:SurfaceTool,a:Vector3,b:Vector3,c:Vector3,d:Vector3,hint:Vector3,tint:Color)->void:
 var n:Vector3=(b-a).cross(c-a).normalized()
 if n.dot(hint)<0:n=-n
 var points:Array=[a,c,b,a,d,c] if (b-a).cross(c-a).dot(n)>0 else [a,b,c,a,c,d]
 var shade:Color=tint.lightened(.06) if n.y>.5 else (tint.darkened(.13) if n.y<-.5 else tint)
 for p:Vector3 in points:
  s.set_normal(n)
  var an:=n.abs()
  s.set_uv((Vector2(p.x,p.z) if an.y>.5 else (Vector2(p.z,p.y) if an.x>.5 else Vector2(p.x,p.y)))/1.55)
  s.set_color(shade);s.add_vertex(p)
 triangles+=2
## Rectangular cladding with only visible five faces. u measures horizontal
## position along existing wall, y vertical. West-facing front or south side.
func relief(s:SurfaceTool,side:bool,plane:float,depth:float,u0:float,u1:float,y0:float,y1:float,tint:Color)->void:
 var outward:=Vector3.BACK if side else Vector3.LEFT
 var a:=Vector3(u0,y0,plane) if side else Vector3(plane,y0,u0)
 var b:=Vector3(u1,y0,plane) if side else Vector3(plane,y0,u1)
 var c:=Vector3(u1,y1,plane) if side else Vector3(plane,y1,u1)
 var d:=Vector3(u0,y1,plane) if side else Vector3(plane,y1,u0)
 var e:=a+outward*depth;var f:=b+outward*depth;var g:=c+outward*depth;var h:=d+outward*depth
 var axis:=Vector3.RIGHT if side else Vector3.BACK
 face(s,e,f,g,h,outward,tint)
 face(s,a,b,f,e,Vector3.DOWN,tint)
 face(s,d,h,g,c,Vector3.UP,tint)
 face(s,a,e,h,d,-axis,tint)
 face(s,b,c,g,f,axis,tint)

func finish(label:String,with_wood:bool)->bool:
 mineral.generate_tangents()
 var mesh:=mineral.commit()
 if mesh==null or mesh.get_surface_count()!=1:return false
 trim.commit(mesh)
 if with_wood:
  wood.generate_tangents()
  wood.commit(mesh)
 if mesh.get_surface_count()!=(3 if with_wood else 2):return false
 var v:=MeshInstance3D.new();v.name=label;v.mesh=mesh
 v.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
 add_child(v);surfaces+=mesh.get_surface_count()
 return true

func setup(market:MeshInstance3D,clinic:MeshInstance3D,lod_rows:Array[Dictionary])->bool:
 if mounted or not is_instance_valid(market) or not is_instance_valid(clinic):return false
 # Only exact original imported shells/placements. Never decorate fallback
 # boxes or another user's changed asset with hard-coded attachment planes.
 if not preload("res://scripts/aurora_shell_identity_v71.gd").matches(market,clinic,lod_rows):return false
 if FileAccess.get_sha256("res://assets/context.json")!="720b23febc401154d3ca0ddb84f4ff2148f4af953e7e4645f2dd367b3dd39e43":return false
 if market.position.distance_to(Vector3(8.7,.1748,25.2))>.02 or clinic.position.distance_to(Vector3(9.4,.1858549304,33.3))>.02:return false
 mineral=begin(material(MINERAL_MAP,MINERAL_NORMAL,MINERAL_ROUGH,.88))
 trim=begin(material("","","",.62))
 wood=begin(material(WOOD_MAP,WOOD_NORMAL,WOOD_ROUGH,.80))
 # Market's existing front wall; no added geometry in door z24.84..27.08.
 # The wood fields are below its original glazing; the upper band lies
 # alongside the existing entry plaque, not in front of the sign.
 for wing in [Vector2(22.92,24.18),Vector2(27.18,27.68)]:
  relief(mineral,false,5.399,.014,wing.x,wing.y,.42,.82,MARKET_STONE)
  relief(wood,false,5.385,.012,wing.x+.055,wing.y-.055,.48,.75,MARKET_WOOD)
  relief(trim,false,5.373,.006,wing.x+.04,wing.y-.04,.76,.79,MARKET_BRONZE)
  relief(trim,false,5.399,.018,wing.x,wing.y,2.43,2.59,MARKET_DARK)
  relief(trim,false,5.381,.009,wing.x+.06,wing.y-.06,2.48,2.55,MARKET_BRONZE)
 # South side: broad, physically nonopening louver-like wooden panels on
 # the existing wall plane. Three bays break the monolithic warehouse side.
 # Depth extends at most 35 mm beyond the previous visual shell.
 for u in [6.78,8.70,10.62]:
  relief(mineral,true,28.221,.015,u-.83,u+.83,.53,2.71,MARKET_STONE)
  relief(trim,true,28.235,.010,u-.72,u+.72,.74,2.56,MARKET_DARK)
  for i in range(5):
   var x:float=u-.57+float(i)*.285
   relief(wood,true,28.244,.011,x-.093,x+.093,.85,2.44,MARKET_WOOD)
  relief(trim,true,28.244,.011,u-.72,u+.72,2.48,2.55,MARKET_BRONZE)
  relief(trim,true,28.244,.011,u-.72,u+.72,.75,.81,MARKET_BRONZE)
 if not finish("MarketArchitecturalRelief",true):return false
 mineral=begin(material(MINERAL_MAP,MINERAL_NORMAL,MINERAL_ROUGH,.88))
 trim=begin(material("","","",.64))
 # Clinic wings remain cooler and lighter: broad pale service plates
 # and recessed teal bands under and above the existing glass.
 for wing in [Vector2(30.775,31.825),Vector2(34.775,35.825)]:
  relief(mineral,false,5.849,.014,wing.x,wing.y,.55,1.17,CLINIC_STONE)
  relief(trim,false,5.835,.011,wing.x+.035,wing.y-.035,.65,.79,CLINIC_TEAL)
  relief(trim,false,5.825,.007,wing.x+.095,wing.y-.095,.695,.745,CLINIC_PALE)
  relief(mineral,false,5.849,.014,wing.x,wing.y,2.32,2.70,CLINIC_STONE)
  relief(trim,false,5.835,.011,wing.x+.04,wing.y-.04,2.42,2.57,CLINIC_TEAL)
  relief(trim,false,5.825,.007,wing.x+.09,wing.y-.09,2.46,2.51,CLINIC_PALE)
 # Side facade bears solid air-screen panels, not additional windows.
 # Repeating mineral sash, dark opening-like recess and horizontal
 # variations provide silhouette depth and an unmistakable medical palette.
 for u in [7.15,9.40,11.65]:
  relief(mineral,true,36.321,.015,u-.97,u+.97,.51,2.77,CLINIC_STONE)
  relief(trim,true,36.335,.010,u-.85,u+.85,1.06,2.59,CLINIC_BLUE)
  for i in range(5):
   var y:=1.22+float(i)*.265
   relief(trim,true,36.344,.011,u-.76,u+.76,y,y+.115,CLINIC_PALE if i%2==0 else CLINIC_TEAL)
  relief(trim,true,36.335,.010,u-.85,u+.85,.72,.84,CLINIC_TEAL)
 if not finish("ClinicArchitecturalRelief",false):return false
 mounted=triangles==730 and surfaces==5
 return mounted
