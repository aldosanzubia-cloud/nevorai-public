extends Node3D
## Original bounded facade finishes. Two spatial batches, three surfaces in
## each: scanned mineral, solid trim, translucent grime. No collision/lights.
var triangles:=0
var batches:=0
var mineral:SurfaceTool
var trim:SurfaceTool
var dirt:SurfaceTool
const FRAME:=Color(.30,.36,.36)
const MORTAR:=Color(.62,.64,.60)
func setup(market:MeshInstance3D,clinic:MeshInstance3D)->void:
 if is_instance_valid(market):
  # Author's shared near/mid material resource remains shared, same geometry.
  for i in range(market.mesh.get_surface_count()):
   var mat:=market.mesh.surface_get_material(i) as StandardMaterial3D
   if mat!=null and mat.resource_name=="Aurora sealed architectural glazing":
    mat.albedo_color=Color(.43,.50,.53,mat.albedo_color.a)
    mat.roughness=.29
  begin_batch()
  # West-facing market panels from the authored glass coordinates; retain door.
  window(5.504,22.91,24.18,.9648,2.3548)
  window(5.504,27.16,27.69,1.0248,2.2948)
  base_strip(5.326,22.39,24.72,.2148)
  base_strip(5.326,27.20,28.01,.2148)
  end_batch("MarketExteriorFinish")
 if is_instance_valid(clinic):
  begin_batch()
  # Actual context glazing x=5.78, window bounds from context faces 705..714.
  window(5.758,30.775,31.825,1.286,2.236)
  window(5.758,34.775,35.825,1.286,2.236)
  base_strip(5.775,30.55,31.98,.2259)
  base_strip(5.775,34.62,36.05,.2259)
  end_batch("ClinicExteriorFinish")
func begin_batch()->void:
 var stone:=StandardMaterial3D.new()
 stone.vertex_color_use_as_albedo=true
 stone.vertex_color_is_srgb=true
 stone.albedo_texture=load("res://assets/scans/concrete_wall_009-color.jpg")
 stone.normal_enabled=true
 stone.normal_texture=load("res://assets/scans/concrete_wall_009-normal.png")
 stone.normal_scale=.38
 stone.roughness_texture=load("res://assets/scans/concrete_wall_009-rough.jpg")
 stone.roughness_texture_channel=BaseMaterial3D.TEXTURE_CHANNEL_RED
 stone.roughness=.90
 stone.cull_mode=BaseMaterial3D.CULL_DISABLED
 var metal:=StandardMaterial3D.new()
 metal.vertex_color_use_as_albedo=true
 metal.vertex_color_is_srgb=true
 metal.roughness=.70
 metal.cull_mode=BaseMaterial3D.CULL_DISABLED
 var stain:=StandardMaterial3D.new()
 stain.vertex_color_use_as_albedo=true
 stain.vertex_color_is_srgb=true
 stain.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA
 stain.roughness=1
 stain.cull_mode=BaseMaterial3D.CULL_DISABLED
 mineral=SurfaceTool.new();mineral.begin(Mesh.PRIMITIVE_TRIANGLES);mineral.set_material(stone)
 trim=SurfaceTool.new();trim.begin(Mesh.PRIMITIVE_TRIANGLES);trim.set_material(metal)
 dirt=SurfaceTool.new();dirt.begin(Mesh.PRIMITIVE_TRIANGLES);dirt.set_material(stain)
func end_batch(label:String)->void:
 mineral.generate_tangents()
 var shared:=mineral.commit()
 trim.commit(shared)
 dirt.commit(shared)
 var node:=MeshInstance3D.new()
 node.name=label
 node.mesh=shared
 node.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
 add_child(node)
 batches+=1
func plane(st:SurfaceTool,x:float,z0:float,z1:float,y0:float,y1:float,c0:Color,c1:Color)->void:
 var a:=Vector3(x,y0,z0);var b:=Vector3(x,y0,z1)
 var c:=Vector3(x,y1,z1);var d:=Vector3(x,y1,z0)
 for i in [0,1,2,0,2,3]:
  var v:Vector3=[a,b,c,d][i]
  st.set_normal(Vector3.LEFT);st.set_uv(Vector2(v.z/1.8,v.y/1.8))
  st.set_color(c0 if i<2 else c1);st.add_vertex(v)
 triangles+=2
func window(x:float,z0:float,z1:float,y0:float,y1:float)->void:
 # Four face-fixed aluminum trims + central mullion and a mineral sill.
 var w:=.045
 plane(trim,x,z0-w,z0+w,y0-w,y1+w,FRAME,FRAME)
 plane(trim,x,z1-w,z1+w,y0-w,y1+w,FRAME,FRAME)
 plane(trim,x,z0+w,z1-w,y0-w,y0+w,FRAME,FRAME)
 plane(trim,x,z0+w,z1-w,y1-w,y1+w,FRAME,FRAME)
 var z:float=(z0+z1)*.5
 plane(trim,x-.002,z-.022,z+.022,y0+w,y1-w,FRAME,FRAME)
 plane(mineral,x-.008,z0-.065,z1+.065,y0-.072,y0-.005,MORTAR,MORTAR)
func base_strip(x:float,z0:float,z1:float,y:float)->void:
 plane(mineral,x,z0,z1,y,y+.16,Color(.60,.61,.56),Color(.84,.84,.79))
 plane(trim,x-.003,z0,z1,y+.153,y+.171,Color(.47,.48,.44),Color(.58,.58,.53))
 # Uneven narrow foot grime, fades upward and tapers near the ends.
 for i in range(5):
  var a:float=lerpf(z0,z1,float(i)/5)
  var b:float=lerpf(z0,z1,float(i+1)/5)
  var opacity:float=[.06,.13,.095,.15,.07][i]
  plane(dirt,x-.005,a,b,y,y+.12+float(i%2)*.028,Color(.20,.18,.13,opacity),Color(.20,.18,.13,0))
