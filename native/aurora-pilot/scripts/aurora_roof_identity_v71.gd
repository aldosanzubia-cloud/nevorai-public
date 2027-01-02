extends Node3D
## V71 second architectural pass: original copper market roof and pale
## service spine for clinic. Roof skin follows the pinned authored 12
## segment profiles; no collider, lighting, state, transparent layer or
## imported mesh/LOD resource changes. All additions above head height.
const PROFILE_MARKET:=[3.38,3.62223,3.82394,3.99065,4.11588,4.19362,4.22,4.19362,4.11588,3.99065,3.82394,3.62223,3.38]
const PROFILE_CLINIC:=[3.46,3.58976,3.69782,3.78714,3.85422,3.89587,3.91,3.89587,3.85422,3.78714,3.69782,3.58976,3.46]
const COPPER:=Color("#a77952")
const PATINA:=Color("#53706a")
const DARK_COPPER:=Color("#755b48")
const BRONZE:=Color("#c4a577")
const MARKET_WOOD:=Color("#d2a77c")
const CLINIC_TEAL:=Color("#386a72")
const CLINIC_DARK:=Color("#263d46")
const CLINIC_PALE:=Color("#c9dbd4")
const CLINIC_IVORY:=Color("#e1e7e0")
const SKIN_OFFSET:=.025
var triangles:=0
var surfaces:=0
var mounted:=false
var metal:SurfaceTool
var scan:SurfaceTool

func material(color_map:="",
 normal_map:="",rough_map:="",roughness:=.68)->StandardMaterial3D:
 var m:=StandardMaterial3D.new()
 m.vertex_color_use_as_albedo=true;m.vertex_color_is_srgb=true
 m.roughness=roughness;m.metallic=0
 if color_map!="":
  m.albedo_texture=load(color_map);m.normal_texture=load(normal_map);m.normal_enabled=true;m.normal_scale=.34
  m.roughness_texture=load(rough_map);m.roughness_texture_channel=BaseMaterial3D.TEXTURE_CHANNEL_RED
  m.texture_filter=BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
 return m
func begin(m:Material)->SurfaceTool:
 var s:=SurfaceTool.new();s.begin(Mesh.PRIMITIVE_TRIANGLES);s.set_material(m);return s
func quad(s:SurfaceTool,a:Vector3,b:Vector3,c:Vector3,d:Vector3,hint:Vector3,tint:Color)->void:
 var n:Vector3=(b-a).cross(c-a).normalized()
 if n.dot(hint)<0:n=-n
 var order:Array=[a,c,b,a,d,c] if (b-a).cross(c-a).dot(n)>0 else [a,b,c,a,c,d]
 var shade:=tint.darkened(.15) if n.y<-.5 else tint
 for p:Vector3 in order:
  s.set_normal(n)
  var an:=n.abs()
  s.set_uv((Vector2(p.x,p.z) if an.y>.5 else (Vector2(p.z,p.y) if an.x>.5 else Vector2(p.x,p.y)))/1.5)
  s.set_color(shade);s.add_vertex(p)
 triangles+=2
func profile_point(origin:Vector3,half:float,profile:Array,i:int,z:float,offset:float)->Vector3:
 return origin+Vector3(lerpf(-half,half,float(i)/12.),float(profile[i])+offset,z)
## Piecewise shape matches both actual LODs at original authored ridge.
func curved_field(s:SurfaceTool,o:Vector3,half:float,p:Array,z0:float,z1:float,off:float,tint:Color,bounded_variation:=false)->void:
 for i in range(12):
  var col:=tint.lightened(float(i%3)*.012) if bounded_variation else tint
  quad(s,profile_point(o,half,p,i,z0,off),profile_point(o,half,p,i+1,z0,off),profile_point(o,half,p,i+1,z1,off),profile_point(o,half,p,i,z1,off),Vector3.UP,col)
## Close the 25 mm skin lip against the original eave at each end.
## This prevents an open/floating edge when the camera looks upward.
func eave_closure(s:SurfaceTool,o:Vector3,half:float,p:Array,z0:float,z1:float,tint:Color)->void:
 for i in [0,12]:
  quad(s,profile_point(o,half,p,i,z0,0),profile_point(o,half,p,i,z1,0),profile_point(o,half,p,i,z1,SKIN_OFFSET),profile_point(o,half,p,i,z0,SKIN_OFFSET),Vector3.LEFT if i==0 else Vector3.RIGHT,tint)
## Standing seams anchored to the curved skin; raised top and two visible
## walls. No unsupported spines or cross-wall overhang.
func rib(s:SurfaceTool,o:Vector3,half:float,p:Array,z:float,wide:float,rise:float,tint:Color)->void:
 var l:=z-wide*.5;var r:=z+wide*.5
 curved_field(s,o,half,p,l,r,SKIN_OFFSET+rise,tint)
 for i in range(12):
  for j in range(2):
   var z0:=l if j==0 else r
   quad(s,profile_point(o,half,p,i,z0,SKIN_OFFSET),profile_point(o,half,p,i+1,z0,SKIN_OFFSET),profile_point(o,half,p,i+1,z0,SKIN_OFFSET+rise),profile_point(o,half,p,i,z0,SKIN_OFFSET+rise),Vector3.FORWARD if j==0 else Vector3.BACK,tint.darkened(.16))
 # Endcaps meet the skin on each end, never protruding past physical roof.
 for i in [0,12]:
  quad(s,profile_point(o,half,p,i,l,SKIN_OFFSET),profile_point(o,half,p,i,r,SKIN_OFFSET),profile_point(o,half,p,i,r,SKIN_OFFSET+rise),profile_point(o,half,p,i,l,SKIN_OFFSET+rise),Vector3.LEFT if i==0 else Vector3.RIGHT,tint.darkened(.14))
## Cladding above existing curved edge. Texture lies in the vertical x/y plane.
func curved_edge(s:SurfaceTool,o:Vector3,half:float,p:Array,z:float,lower:float,upper:float,tint:Color)->void:
 for i in range(12):
  quad(s,profile_point(o,half,p,i,z,lower),profile_point(o,half,p,i+1,z,lower),profile_point(o,half,p,i+1,z,upper),profile_point(o,half,p,i,z,upper),Vector3.BACK if z>0 else Vector3.FORWARD,tint)
func west_panel(s:SurfaceTool,x:float,z0:float,z1:float,y0:float,y1:float,color:Color)->void:
 quad(s,Vector3(x,y0,z0),Vector3(x,y0,z1),Vector3(x,y1,z1),Vector3(x,y1,z0),Vector3.LEFT,color)
func finish(name_:String)->bool:
 var mesh:=metal.commit()
 if mesh==null or mesh.get_surface_count()!=1:return false
 scan.generate_tangents();scan.commit(mesh)
 if mesh.get_surface_count()!=2:return false
 var n:=MeshInstance3D.new();n.name=name_;n.mesh=mesh
 n.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF;add_child(n);surfaces+=2
 return true

func setup(market:MeshInstance3D,clinic:MeshInstance3D,lod_rows:Array[Dictionary])->bool:
 if mounted or not is_instance_valid(market) or not is_instance_valid(clinic):return false
 if not preload("res://scripts/aurora_shell_identity_v71.gd").matches(market,clinic,lod_rows):return false
 if FileAccess.get_sha256("res://assets/context.json")!="720b23febc401154d3ca0ddb84f4ff2148f4af953e7e4645f2dd367b3dd39e43":return false
 var o:Vector3=market.position
 var q:Vector3=clinic.position
 if o.distance_to(Vector3(8.7,.1747753592,25.2))>.001 or q.distance_to(Vector3(9.4,.1858549304,33.3))>.001:return false
 metal=begin(material("","","",.58))
 scan=begin(material("res://assets/scans/wood_floor-color.jpg","res://assets/scans/wood_floor-normal.png","res://assets/scans/wood_floor-rough.jpg",.8))
 # Full roof field: oxidized copper as identity distinct from gray roofs.
 # Strong central patinated band, not a solar panel or false skylight.
 curved_field(metal,o,3.44,PROFILE_MARKET,-3.04,-1.05,SKIN_OFFSET,COPPER,true)
 eave_closure(metal,o,3.44,PROFILE_MARKET,-3.04,-1.05,COPPER)
 curved_field(metal,o,3.44,PROFILE_MARKET,-1.05,1.05,SKIN_OFFSET,PATINA,true)
 eave_closure(metal,o,3.44,PROFILE_MARKET,-1.05,1.05,PATINA)
 curved_field(metal,o,3.44,PROFILE_MARKET,1.05,3.04,SKIN_OFFSET,COPPER,true)
 eave_closure(metal,o,3.44,PROFILE_MARKET,1.05,3.04,COPPER)
 for z:float in [-2.97,-1.47,0.,1.47,2.97]:
  rib(metal,o,3.44,PROFILE_MARKET,z,.080,.055,BRONZE if absf(z)>.1 else DARK_COPPER)
 for z:float in [-3.05,3.05]:
  curved_edge(scan,o,3.44,PROFILE_MARKET,z,-.115,SKIN_OFFSET,MARKET_WOOD)
 # Copper upper lip across the existing overhanging west canopy + warm
 # wooden fascia. Exact authored face starts x4.53, y3.085..3.215.
 var canopy:Array[Vector2]=[Vector2(4.53,3.214775),Vector2(4.71,3.154775),Vector2(5.06,3.124775),Vector2(5.48,3.164775)]
 for i in range(canopy.size()-1):
  var a:Vector2=canopy[i];var b:Vector2=canopy[i+1]
  quad(metal,Vector3(a.x,a.y+.018,22.16),Vector3(b.x,b.y+.018,22.16),Vector3(b.x,b.y+.018,28.24),Vector3(a.x,a.y+.018,28.24),Vector3.UP,COPPER)
 west_panel(scan,4.518,22.18,28.22,3.091,3.207,MARKET_WOOD)
 west_panel(metal,4.515,22.17,28.23,3.088,3.112,BRONZE)
 west_panel(metal,4.515,22.17,28.23,3.196,3.218,BRONZE)
 if not finish("MarketCopperCanopy"):return false
 metal=begin(material("","","",.62))
 scan=begin(material("res://assets/scans/concrete_wall_009-color.jpg","res://assets/scans/concrete_wall_009-normal.png","res://assets/scans/concrete_wall_009-rough.jpg",.86))
 # Clinic's cool roof fields and clean central strip, broad outer edge.
 curved_field(metal,q,3.69,PROFILE_CLINIC,-3.04,-1.40,SKIN_OFFSET,CLINIC_TEAL,true)
 eave_closure(metal,q,3.69,PROFILE_CLINIC,-3.04,-1.40,CLINIC_TEAL)
 curved_field(metal,q,3.69,PROFILE_CLINIC,-1.40,1.40,SKIN_OFFSET,CLINIC_PALE,true)
 eave_closure(metal,q,3.69,PROFILE_CLINIC,-1.40,1.40,CLINIC_PALE)
 curved_field(metal,q,3.69,PROFILE_CLINIC,1.40,3.04,SKIN_OFFSET,CLINIC_TEAL,true)
 eave_closure(metal,q,3.69,PROFILE_CLINIC,1.40,3.04,CLINIC_TEAL)
 for z:float in [-3.05,3.05]:
  curved_edge(scan,q,3.69,PROFILE_CLINIC,z,-.125,SKIN_OFFSET,CLINIC_IVORY)
 for z:float in [-2.94,2.94]:
  rib(metal,q,3.69,PROFILE_CLINIC,z,.12,.035,CLINIC_PALE)
 # Solid, low-profile architectural crown: a sealed roof-service housing,
 # attached to the actual ridge. The stepped shoulders follow the old
 # roof height; a pale face distinguishes the clinic silhouette.
 var x0:float=q.x-.615;var x1:float=q.x+.615
 var base_y:float=q.y+3.89587+SKIN_OFFSET
 var top_y:float=q.y+3.91+.185
 var z0:float=q.z-1.95;var z1:float=q.z+1.95
 quad(metal,Vector3(x0,top_y,z0),Vector3(x1,top_y,z0),Vector3(x1,top_y,z1),Vector3(x0,top_y,z1),Vector3.UP,CLINIC_PALE)
 quad(metal,Vector3(x0,base_y,z0),Vector3(x0,base_y,z1),Vector3(x0,top_y,z1),Vector3(x0,top_y,z0),Vector3.LEFT,CLINIC_DARK)
 quad(metal,Vector3(x1,base_y,z0),Vector3(x1,base_y,z1),Vector3(x1,top_y,z1),Vector3(x1,top_y,z0),Vector3.RIGHT,CLINIC_DARK)
 for z:float in [z0,z1]:
  quad(metal,Vector3(x0,base_y,z),Vector3(x1,base_y,z),Vector3(x1,top_y,z),Vector3(x0,top_y,z),Vector3.FORWARD if z==z0 else Vector3.BACK,CLINIC_IVORY)
 # Original medical cross: replace no geometry, preserve existing contour
 # and signage. Opaque pale insets just outside original front face.
 west_panel(metal,5.661,32.89,33.71,3.065,3.255,CLINIC_PALE)
 west_panel(metal,5.660,33.20,33.40,2.925,3.405,CLINIC_IVORY)
 if not finish("ClinicTealCrown"):return false
 mounted=triangles<=1500 and surfaces==4
 return mounted
