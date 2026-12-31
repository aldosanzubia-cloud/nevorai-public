extends Node3D
## Original, collision-free wayfinding landscape for the expanded Aurora district.
## Paths live outside the historical 585m² core and follow authored terrain.
## One mesh with distinct stone and original artwork surfaces; no lights or collisions.
const HALF_WIDTH := .88
const EDGE := .16
const STEP := .85
const CLEARANCE := .035
const ROUTES := [
 [Vector2(.5,8),Vector2(.5,-4),Vector2(.5,-17.3)],
 [Vector2(.5,6),Vector2(-7.0,6),Vector2(-11.5,8.5),Vector2(-19.4,12),Vector2(-19.4,23),Vector2(-18,24)],
 [Vector2(-18,24),Vector2(-18,41.7),Vector2(-12,41.7),Vector2(-6,45),Vector2(.5,45)],
 [Vector2(.5,6),Vector2(7,4),Vector2(20.9,4),Vector2(21,12),Vector2(18,16),Vector2(18,24)],
 [Vector2(18,24),Vector2(18,40),Vector2(12,45),Vector2(6,45),Vector2(.5,45)],
 [Vector2(.5,40),Vector2(.5,45),Vector2(.5,48.4)]
]
var district:Node3D
var triangle_count:=0
var route_length:=0.0
var samples:=PackedVector3Array()
var surf:SurfaceTool
var paving:SurfaceTool
const TILE_METRES:=1.8
var route_points:Array=[]
func setup(terrain:Node3D)->void:
 district=terrain
 surf=SurfaceTool.new()
 surf.begin(Mesh.PRIMITIVE_TRIANGLES)
 var material:=StandardMaterial3D.new()
 material.albedo_color=Color.WHITE
 material.vertex_color_use_as_albedo=true
 material.roughness=.86
 material.cull_mode=BaseMaterial3D.CULL_DISABLED
 surf.set_material(material)
 paving=SurfaceTool.new()
 paving.begin(Mesh.PRIMITIVE_TRIANGLES)
 var stone:=StandardMaterial3D.new()
 stone.vertex_color_use_as_albedo=true
 stone.vertex_color_is_srgb=true
 stone.albedo_texture=load("res://assets/scans/concrete_pavement_02-color.jpg")
 stone.normal_enabled=true
 stone.normal_texture=load("res://assets/scans/concrete_pavement_02-normal.webp")
 stone.normal_scale=.42
 stone.roughness=.80
 stone.roughness_texture=load("res://assets/scans/concrete_pavement_02-arm.jpg")
 stone.roughness_texture_channel=BaseMaterial3D.TEXTURE_CHANNEL_GREEN
 stone.texture_filter=BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
 stone.cull_mode=BaseMaterial3D.CULL_DISABLED
 paving.set_material(stone)
 for i in range(ROUTES.size()):
  make_route(ROUTES[i],i)
 make_mosaic(Vector2(.5,50.1))
 var node:=MeshInstance3D.new()
 node.name="AuroraTrailAndCompass"
 var combined:=surf.commit()
 paving.generate_tangents()
 paving.commit(combined)
 node.mesh=combined
 node.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
 add_child(node)

func surface_point(p:Vector2,height_offset:float=CLEARANCE)->Vector3:
 return Vector3(p.x,district.ground_height(p.x,p.y)+height_offset,p.y)

func vertex(p:Vector2,c:Color,offset:float=CLEARANCE)->void:
 var v:=surface_point(p,offset)
 surf.set_color(c)
 surf.set_normal(Vector3.UP)
 surf.add_vertex(v)
 samples.append(v)

func quad(a:Vector2,b:Vector2,c:Vector2,d:Vector2,color:Color,offset:float=CLEARANCE)->void:
 for p in [a,b,c,a,c,d]:vertex(p,color,offset)
 triangle_count+=2

func stone_quad(a:Vector2,b:Vector2,c:Vector2,d:Vector2,color:Color,offset:float)->void:
 # Same sampled vertices as the original path; UVs are continuous through bends.
 for tri in [[a,b,c],[a,c,d]]:
  var p0:=surface_point(tri[0],offset)
  var p1:=surface_point(tri[1],offset)
  var p2:=surface_point(tri[2],offset)
  var n:Vector3=(p1-p0).cross(p2-p0).normalized()
  if n.y<0:n=-n
  for v:Vector3 in [p0,p1,p2]:
   paving.set_normal(n)
   paving.set_uv(Vector2(v.x,v.z)/TILE_METRES)
   paving.set_color(color);paving.add_vertex(v)
   samples.append(v)
 triangle_count+=2

func make_route(anchors:Array,path_id:int)->void:
 # Sample each segment; smooth mitred corners avoid a visible gap.
 var center:Array[Vector2]=[]
 for i in range(anchors.size()-1):
  var a:Vector2=anchors[i];var b:Vector2=anchors[i+1]
  var length:=a.distance_to(b)
  route_length+=length
  var count:=ceili(length/STEP)
  for j in range(count):center.append(a.lerp(b,float(j)/count))
 center.append(anchors.back())
 route_points.append(center)
 var section:Array=[]
 for i in range(center.size()):
  var before:=center[maxi(0,i-1)]
  var after:=center[mini(center.size()-1,i+1)]
  var normal:=Vector2(-(after-before).y,(after-before).x).normalized()
  var left:=center[i]-normal*HALF_WIDTH
  var right:=center[i]+normal*HALF_WIDTH
  section.append([left,center[i]-normal*(HALF_WIDTH-EDGE),center[i]+normal*(HALF_WIDTH-EDGE),right])
 for i in range(section.size()-1):
  var a:Array=section[i];var b:Array=section[i+1]
  # Warm aggregate paving, cyan patina edging. Subtle alternating panels.
  var tone:=.018*float((i+path_id)%3)-.018
  var aggregate:=Color(.84+tone,.86+tone,.82+tone)
  var copper:=Color(.34,.56,.51)
  var offset:=CLEARANCE+float(path_id)*.001
  quad(a[0],b[0],b[1],a[1],copper,offset)
  stone_quad(a[1],b[1],b[2],a[2],aggregate,offset)
  quad(a[2],b[2],b[3],a[3],copper,offset)

func make_mosaic(center:Vector2)->void:
 # The Mirador's "Rosa de Horizonte": a low-profile bronze/cyan orientation
 # artwork built into the ground, open on every side. No obstacle or trigger.
 var outer:=1.65
 var inner:=1.38
 var sides:=24
 for i in range(sides):
  var a:=Vector2.from_angle(float(i)*TAU/sides)
  var b:=Vector2.from_angle(float(i+1)*TAU/sides)
  quad(center+a*outer,center+b*outer,center+b*inner,center+a*inner,Color(.45,.62,.56),.040)
  quad(center+a*inner,center+b*inner,center+b*.08,center+a*.08,Color(.27,.32,.29),.041)
 for i in range(8):
  var dir:=Vector2.from_angle(float(i)*TAU/8)
  var normal:=Vector2(-dir.y,dir.x)
  var reach:=1.14 if i%2==0 else .73
  var color:=Color(.70,.56,.32) if i%2==0 else Color(.43,.70,.63)
  for p in [center+dir*reach,center+normal*.16,center+dir*.12,center+dir*reach,center+dir*.12,center-normal*.16]:
   vertex(p,color,.047)
  triangle_count+=2
