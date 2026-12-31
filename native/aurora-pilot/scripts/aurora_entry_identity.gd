extends Node3D
## Small authored entry trims on existing physical buildings. No doors, solids,
## lights or extra shadow pass. All coordinates are in established district space.
var triangles:=0
var surfaces:=0
var tint:SurfaceTool
var wood:SurfaceTool
const MARKET_Z:=25.96
const CLINIC_Z:=33.3
const BRONZE:=Color("#b79a67")
const DARK_BRONZE:=Color("#786341")
const TEAL:=Color("#4b9b8e")
const DARK_TEAL:=Color("#326963")
const IVORY:=Color("#d1dfd7")
func start_tint()->void:
 var material:=StandardMaterial3D.new()
 material.albedo_color=Color.WHITE
 material.vertex_color_use_as_albedo=true
 material.roughness=.72
 material.metallic=.0
 tint=SurfaceTool.new();tint.begin(Mesh.PRIMITIVE_TRIANGLES);tint.set_material(material)
func start_wood()->void:
 var material:=StandardMaterial3D.new()
 material.albedo_color=Color.WHITE
 material.vertex_color_use_as_albedo=true
 material.roughness=.82
 material.albedo_texture=load("res://assets/scans/wood_floor-color.jpg")
 material.normal_enabled=true
 material.normal_texture=load("res://assets/scans/wood_floor-normal.png")
 material.normal_scale=.3
 material.texture_filter=BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
 wood=SurfaceTool.new();wood.begin(Mesh.PRIMITIVE_TRIANGLES);wood.set_material(material)
func face(s:SurfaceTool,a:Vector3,b:Vector3,c:Vector3,d:Vector3,n:Vector3,lo:Color,hi:Color)->void:
 var u:=a.distance_to(b)*.8;var v:=b.distance_to(c)*.8
 for p in [[a,Vector2.ZERO,lo],[b,Vector2(u,0),lo],[c,Vector2(u,v),hi],[a,Vector2.ZERO,lo],[c,Vector2(u,v),hi],[d,Vector2(0,v),hi]]:
  s.set_normal(n);s.set_uv(p[1]);s.set_color(p[2]);s.add_vertex(p[0])
 triangles+=2
func relief(s:SurfaceTool,x0:float,x1:float,z0:float,z1:float,y0:float,y1:float,lo:Color,hi:Color)->void:
 # Five sides; back meets the existing visible wall. No unseen rear face.
 var a:=Vector3(x0,y0,z1);var b:=Vector3(x0,y0,z0);var c:=Vector3(x0,y1,z0);var d:=Vector3(x0,y1,z1)
 var e:=Vector3(x1,y0,z1);var f:=Vector3(x1,y0,z0);var g:=Vector3(x1,y1,z0);var h:=Vector3(x1,y1,z1)
 # Clockwise face winding in Godot.
 face(s,a,b,c,d,Vector3.LEFT,lo,hi)
 face(s,b,f,g,c,Vector3.FORWARD,lo.darkened(.14),hi.darkened(.12))
 face(s,e,a,d,h,Vector3.BACK,lo.darkened(.12),hi.darkened(.10))
 face(s,d,c,g,h,Vector3.UP,hi.lightened(.12),hi.lightened(.12))
 face(s,b,a,e,f,Vector3.DOWN,lo.darkened(.15),lo.darkened(.15))
func batch(name_:String,mesh:ArrayMesh)->void:
 var n:=MeshInstance3D.new();n.name=name_;n.mesh=mesh
 n.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
 add_child(n);surfaces+=mesh.get_surface_count()
func setup(market:MeshInstance3D,clinic:MeshInstance3D)->void:
 if is_instance_valid(market):
  start_tint()
  # Mounted on the actual bronze/mineral jamb outside the 2.24m clear opening.
  relief(tint,5.263,5.293,24.708,24.774,.31,2.59,DARK_BRONZE,BRONZE)
  relief(tint,5.263,5.293,27.166,27.220,.31,2.59,DARK_BRONZE,BRONZE)
  # Small matching line either side of the existing stone badge.
  relief(tint,5.238,5.252,24.78,25.59,2.76,2.795,DARK_BRONZE,BRONZE)
  relief(tint,5.238,5.252,26.33,27.14,2.76,2.795,DARK_BRONZE,BRONZE)
  start_wood()
  # Upper horizontal plate over the existing badge (not a new canopy).
  relief(wood,5.234,5.253,25.23,26.69,2.820,2.904,Color(.44,.38,.29),Color(.68,.59,.45))
  wood.generate_tangents()
  var shell:=tint.commit();wood.commit(shell)
  batch("MarketEntryIdentity",shell)
  var sign:=Label3D.new()
  sign.name="MarketEntrySign";sign.text="MERCADO DE LÚMINA";sign.font_size=32;sign.pixel_size=.00170
  sign.outline_size=0;sign.modulate=Color(.95,.92,.82);sign.billboard=BaseMaterial3D.BILLBOARD_DISABLED
  sign.rotation.y=-PI*.5;market.add_child(sign)
  sign.global_position=Vector3(5.229,2.862,MARKET_Z)
 if is_instance_valid(clinic):
  start_tint()
  # Refined health-service markers on the actual side piers, not the path.
  relief(tint,5.723,5.748,32.03,32.067,.36,2.60,DARK_TEAL,TEAL)
  relief(tint,5.723,5.748,34.533,34.570,.36,2.60,DARK_TEAL,TEAL)
  # Existing fascia lettering and medical cross stay in place. Only its ends
  # get subtle matching identity markers, mounted directly on the canopy face.
  relief(tint,5.059,5.077,31.90,32.07,2.826,2.904,DARK_TEAL,TEAL)
  relief(tint,5.059,5.077,34.53,34.70,2.826,2.904,DARK_TEAL,TEAL)
  relief(tint,5.055,5.060,31.94,32.03,2.844,2.887,IVORY,IVORY)
  relief(tint,5.055,5.060,34.57,34.66,2.844,2.887,IVORY,IVORY)
  batch("ClinicEntryIdentity",tint.commit())
