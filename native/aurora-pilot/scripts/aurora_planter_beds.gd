extends Node3D
## Grounded dressing for the four exact authored outer planters.
## Same existing solid collider footprint and top, two opaque batches.
const CENTERS:=[Vector2(-6.5,7),Vector2(6.7,-1),Vector2(-6.8,-10),Vector2(6.8,-19)]
const HALF:=Vector2(.78,.70)
const BEVEL:=Vector2(.025,.025)
const INNER:=Vector2(.64,.56)
const SOIL_INSET:=.02
var beds:Array[Dictionary]=[]
var triangles:=0
var stone_triangles:=0
var soil_triangles:=0
var stone:SurfaceTool
var soil:SurfaceTool

func setup(terrain:Node3D)->void:
 stone=SurfaceTool.new();stone.begin(Mesh.PRIMITIVE_TRIANGLES)
 var mat:=StandardMaterial3D.new()
 mat.vertex_color_use_as_albedo=true
 mat.vertex_color_is_srgb=true
 mat.albedo_texture=load("res://assets/scans/concrete_wall_009-color.jpg")
 mat.normal_enabled=true
 mat.normal_texture=load("res://assets/scans/concrete_wall_009-normal.png")
 mat.normal_scale=.47
 mat.roughness=.86
 mat.roughness_texture=load("res://assets/scans/concrete_wall_009-rough.jpg")
 mat.roughness_texture_channel=BaseMaterial3D.TEXTURE_CHANNEL_RED
 mat.texture_filter=BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
 stone.set_material(mat)
 soil=SurfaceTool.new();soil.begin(Mesh.PRIMITIVE_TRIANGLES)
 var earth:=StandardMaterial3D.new()
 earth.vertex_color_use_as_albedo=true
 earth.vertex_color_is_srgb=true
 earth.albedo_texture=load("res://assets/terrain/aurora-earth-layers-v15.png")
 earth.roughness=.95
 earth.roughness_texture=load("res://assets/terrain/aurora-earth-orm-v15.png")
 earth.roughness_texture_channel=BaseMaterial3D.TEXTURE_CHANNEL_GREEN
 earth.texture_filter=BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
 soil.set_material(earth)
 for p in CENTERS:
  make_bed(terrain,p)
 stone.generate_tangents()
 var curb:=MeshInstance3D.new();curb.name="GroundedPlanterCurbs"
 curb.mesh=stone.commit();curb.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF;add_child(curb)
 var dirt:=MeshInstance3D.new();dirt.name="InsetPlanterSoil"
 dirt.mesh=soil.commit();dirt.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF;add_child(dirt)

func ring(c:Vector2,h:Vector2,y:float)->PackedVector3Array:
 return PackedVector3Array([Vector3(c.x-h.x,y,c.y-h.y),Vector3(c.x+h.x,y,c.y-h.y),Vector3(c.x+h.x,y,c.y+h.y),Vector3(c.x-h.x,y,c.y+h.y)])

func tri(st:SurfaceTool,a:Vector3,b:Vector3,c:Vector3,ca:Color,cb:Color,cc:Color,earth:=false)->void:
 var normal:Vector3=(c-a).cross(b-a).normalized()
 for row in [[a,ca],[b,cb],[c,cc]]:
  var v:Vector3=row[0]
  var uv:Vector2=Vector2(v.x,v.z)/1.8 if absf(normal.y)>.5 else Vector2(v.x if absf(normal.z)>absf(normal.x) else v.z,v.y)/.82
  if earth:uv=Vector2(v.x,v.z)/1.2
  st.set_uv(uv);st.set_normal(normal);st.set_color(row[1]);st.add_vertex(v)
 triangles+=1
 if earth:soil_triangles+=1
 else:stone_triangles+=1

func quad(st:SurfaceTool,a:Vector3,b:Vector3,c:Vector3,d:Vector3,low:Color,high:Color)->void:
 tri(st,a,b,c,low,low,high)
 tri(st,a,c,d,low,high,high)

func make_bed(terrain:Node3D,p:Vector2)->void:
 var center_y:float=terrain.ground_height(p.x,p.y)
 var low_y:=center_y
 # Sample the exact triangulated physical expansion surface at the
 # original footprint, then bury the outer stone edge by 2cm.
 for ix in range(5):
  for iz in range(5):
   var x:=p.x+lerpf(-HALF.x,HALF.x,float(ix)/4.0)
   var z:=p.y+lerpf(-HALF.y,HALF.y,float(iz)/4.0)
   low_y=minf(low_y,terrain.ground_height(x,z))
 low_y-=.02
 var top:=center_y+.28
 var soil_y:=top-SOIL_INSET
 beds.append({"center":p,"base":low_y,"top":top,"soil":soil_y})
 var bottom:=ring(p,HALF,low_y)
 var outer:=ring(p,HALF,top-.025)
 var cap:=ring(p,HALF-BEVEL,top)
 var inner:=ring(p,INNER,top)
 var dirt:=ring(p,INNER,soil_y)
 for i in range(4):
  var j:=(i+1)%4
  var wall_col:=Color(.75,.73,.66).lerp(Color(.61,.63,.60),.13*float(i))
  quad(stone,bottom[i],bottom[j],outer[j],outer[i],wall_col.darkened(.25),wall_col)
  quad(stone,outer[i],outer[j],cap[j],cap[i],wall_col,wall_col.lightened(.05))
  var rim_col:=Color(.80,.78,.71)
  quad(stone,cap[i],cap[j],inner[j],inner[i],rim_col,rim_col)
  quad(stone,dirt[j],dirt[i],inner[i],inner[j],wall_col.darkened(.22),rim_col.darkened(.12))
  var soil_col:=Color(.56,.47,.34)
  tri(soil,Vector3(p.x,soil_y,p.y),dirt[i],dirt[j],soil_col,soil_col.darkened(.15),soil_col.darkened(.15),true)
