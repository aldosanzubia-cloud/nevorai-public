extends Node3D
## Original north-tree branch fan geometry. Reuses the project's existing
## branch-v28.png alpha-scissor texture, no images or other external assets.
## All points authored in the existing context's world coordinates.
## Caller must replace only context leaf faces 1239 and 1241..1245 on
## the exact pinned context. This node adds no collision, gameplay or light.
const CARD_TEXTURE := "res://assets/scans/branch-v28.png"
const BASES: Array[Vector3] = [
 Vector3(-6.87,3.44,8.02), # original left fork root, inside legacy trunk
 Vector3(-7.47,4.51,8.62), # original left fork tip
 Vector3(-6.94,4.15,8.31), # original main fork tip
 Vector3(-6.78,2.79,7.70), # original main/right fork joint
 Vector3(-5.98,4.28,8.37), # original right fork tip
]
# [legacy attachment index, twig tip, leafy fan direction, card width/height,
#  rotation of the fan across its stem, local warmth].
# Different lobes have different aspect ratios and orientations. Cards are
# attached by their actual atlas stem location (u=.5,v=.85), not floating.
const LOBES := [
 [1,Vector3(-7.48,4.53,8.28),Vector3(-.28,.94,-.34),.83,1.04,.25,.92],
 [1,Vector3(-7.24,4.62,8.70),Vector3(-.18,.96,.20),.93,1.03,.91,.98],
 [0,Vector3(-7.05,3.86,8.37),Vector3(-.28,.75,.52),.96,.99,.51,.87],
 [2,Vector3(-6.95,4.65,7.97),Vector3(.05,.95,-.31),.89,1.01,.45,.98],
 [2,Vector3(-6.68,4.58,8.65),Vector3(.15,.89,.41),.94,1.01,.18,.94],
 [2,Vector3(-6.67,3.92,8.74),Vector3(.21,.76,.54),.91,.96,1.04,.87],
 [3,Vector3(-6.35,3.72,7.90),Vector3(.45,.75,-.48),.91,1.00,.63,.89],
 [4,Vector3(-5.81,4.50,7.99),Vector3(.31,.90,-.30),.97,1.06,.43,.98],
 [4,Vector3(-5.46,4.58,8.10),Vector3(.57,.82,-.03),.96,1.05,.98,.96],
 [4,Vector3(-5.35,4.07,7.90),Vector3(.72,.67,-.20),.98,.98,.14,.89],
 [4,Vector3(-5.93,4.45,8.68),Vector3(.38,.82,.40),.91,1.03,.70,.96],
 [4,Vector3(-5.56,3.93,8.32),Vector3(.64,.73,.20),.97,.97,.34,.90],
]
var twigs:MeshInstance3D
var foliage:MeshInstance3D
var near_mesh:ArrayMesh
var far_mesh:ArrayMesh
var twig_triangles:=0
var near_triangles:=0
var far_triangles:=0
var near_card_area:=0.0
var far_card_area:=0.0
var near_active:=true
var twig_material:StandardMaterial3D
var leaf_material:StandardMaterial3D

func setup()->void:
 if is_instance_valid(foliage):return
 name="AuroraNorthCanopy"
 twig_material=StandardMaterial3D.new()
 twig_material.vertex_color_use_as_albedo=true
 twig_material.roughness=.95
 leaf_material=StandardMaterial3D.new()
 leaf_material.vertex_color_use_as_albedo=true
 leaf_material.vertex_color_is_srgb=true
 leaf_material.albedo_texture=load(CARD_TEXTURE)
 leaf_material.roughness=.88
 leaf_material.metallic=0.0
 leaf_material.cull_mode=BaseMaterial3D.CULL_DISABLED
 leaf_material.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
 leaf_material.alpha_scissor_threshold=.35
 leaf_material.texture_filter=BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
 var twig_st:=SurfaceTool.new()
 twig_st.begin(Mesh.PRIMITIVE_TRIANGLES)
 twig_st.set_material(twig_material)
 var near_st:=SurfaceTool.new();near_st.begin(Mesh.PRIMITIVE_TRIANGLES);near_st.set_material(leaf_material)
 var far_st:=SurfaceTool.new();far_st.begin(Mesh.PRIMITIVE_TRIANGLES);far_st.set_material(leaf_material)
 for i in range(LOBES.size()):
  var spec:Array=LOBES[i]
  var origin:Vector3=BASES[spec[0]]
  var tip:Vector3=spec[1]
  var outward:Vector3=(spec[2] as Vector3).normalized()
  var width:float=spec[3];var height:float=spec[4];var rot:float=spec[5];var tone:float=spec[6]
  # No unsupported independent planes: every fan is physically attached to
  # a tapered woody twig which starts inside the existing fork.
  add_twig(twig_st,origin,tip,i)
  var first_area:=add_card(near_st,tip,outward,width,height,rot,tone)
  near_card_area+=first_area
  near_triangles+=4
  # Second lobe card turns around the identical stem so the crown has
  # volumetric depth without a full density of overlapping rectangles.
  near_card_area+=add_card(near_st,tip,outward,width*.94,height*.96,rot+1.27,tone*.96)
  near_triangles+=4
  # A single rotated fan per branch preserves all lobe locations, less
  # coverage for distance / low quality. Alternate orientation across lobes.
  var far_rot:=rot+(1.27 if i%2==1 else 0.0)
  far_card_area+=add_card(far_st,tip,outward,width,height,far_rot,tone)
  far_triangles+=4
 twigs=MeshInstance3D.new()
 twigs.name="NorthCrownTwigs"
 twigs.mesh=twig_st.commit()
 twigs.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
 add_child(twigs)
 near_mesh=near_st.commit()
 far_mesh=far_st.commit()
 foliage=MeshInstance3D.new()
 foliage.name="NorthCrownLeaves"
 foliage.mesh=near_mesh
 foliage.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
 add_child(foliage)

func set_near(enabled:bool)->void:
 if not is_instance_valid(foliage) or near_active==enabled:return
 near_active=enabled
 foliage.mesh=near_mesh if enabled else far_mesh

func twig_tri(st:SurfaceTool,a:Vector3,b:Vector3,c:Vector3,tint:Color,outward:Vector3)->void:
 var normal:Vector3=(c-a).cross(b-a).normalized()
 var vs:Array=[a,b,c]
 if normal.dot(outward)<0:
  normal=-normal
  vs=[a,c,b]
 for v:Vector3 in vs:
  st.set_normal(normal);st.set_color(tint);st.add_vertex(v)
 twig_triangles+=1

func add_twig(st:SurfaceTool,origin:Vector3,tip:Vector3,index:int)->void:
 var axis:Vector3=(tip-origin).normalized()
 # Two stages of taper; slight curved mid-joint, buried attachment.
 var side:Vector3=axis.cross(Vector3.UP).normalized()
 if side.length_squared()<.001:side=axis.cross(Vector3.RIGHT).normalized()
 var mid:=origin.lerp(tip,.53)+side*(.032*sin(float(index)*2.3))
 var points:Array[Vector3]=[origin,mid,tip]
 var radii:Array[float]=[.046 if index%3==0 else .036,.025,.011]
 var right:Vector3=axis.cross(Vector3.UP).normalized()
 if right.length_squared()<.001:right=axis.cross(Vector3.RIGHT).normalized()
 var forward:=axis.cross(right).normalized()
 var rings:Array[PackedVector3Array]=[]
 for i in range(points.size()):
  var ring:=PackedVector3Array()
  for j in range(4):
   var a:=TAU*j/4.0
   ring.append(points[i]+(right*cos(a)+forward*sin(a))*radii[i])
  rings.append(ring)
 for i in range(2):
  for j in range(4):
   var k:=(j+1)%4
   var a:=rings[i][j];var b:=rings[i][k];var c:=rings[i+1][k];var d:=rings[i+1][j]
   var outward:=((a+b+c+d)*.25-points[i].lerp(points[i+1],.5)).normalized()
   var tint:=Color(.26,.17,.10).lerp(Color(.41,.29,.16),.35+.13*sin(float(j*3+index)))
   twig_tri(st,a,b,c,tint,outward)
   twig_tri(st,a,c,d,tint,outward)

func leaf_tri(st:SurfaceTool,a:Vector3,b:Vector3,c:Vector3,ua:Vector2,ub:Vector2,uc:Vector2,tint:Color)->float:
 var normal:Vector3=(c-a).cross(b-a).normalized()
 # Preserve the bent card light gradient; a slight upward component
 # reduces card-like harsh contrast under the existing skylight.
 var lit:=normal.lerp(Vector3.UP,.18).normalized()
 for row in [[a,ua],[b,ub],[c,uc]]:
  st.set_normal(lit);st.set_uv(row[1]);st.set_color(tint);st.add_vertex(row[0])
 return (b-a).cross(c-a).length()*.5

func add_card(st:SurfaceTool,anchor:Vector3,up:Vector3,width:float,height:float,rotation:float,tone:float)->float:
 var right:Vector3=Vector3.UP.cross(up).normalized()
 if right.length_squared()<.001:right=Vector3.RIGHT
 right=right.rotated(up,rotation).normalized()
 var normal:Vector3=right.cross(up).normalized()
 # At v=.85 the actual opaque green/brown stem is exactly at anchor.
 # Subtract the folded strip interpolation at that UV, not the analytic
 # sine value, so a real mesh sample touches the woody twig tip.
 var p:Array[PackedVector3Array]=[]
 var rows:Array[float]=[1.0,.48,0.0]
 var stem_t:=(1.0-.85)/(1.0-.48)
 var fold_anchor:=.075*sin(PI*(1.0-.48))*stem_t
 # The lower triangle also interpolates two different half-widths.
 # Remove that small lateral bias at UV(.5,.85) exactly.
 var width_anchor:=width*.06*stem_t
 for i in range(3):
  var v:float=rows[i]
  var center:=anchor+up*height*(.85-v)+normal*(height*(.075*sin(PI*(1.0-v))-fold_anchor))-right*width_anchor
  var w:=width*([.88,1.0,.94][i] as float)*.5
  p.append(PackedVector3Array([center-right*w,center+right*w]))
 var area:=0.0
 var tint:=Color(tone*.99,tone,tone*.94)
 for i in range(2):
  var ya:float=rows[i];var yb:float=rows[i+1]
  var rowtint:=tint.lerp(Color(.98,.99,.91),.055*float(i))
  area+=leaf_tri(st,p[i][0],p[i][1],p[i+1][1],Vector2(0,ya),Vector2(1,ya),Vector2(1,yb),rowtint)
  area+=leaf_tri(st,p[i][0],p[i+1][1],p[i+1][0],Vector2(0,ya),Vector2(1,yb),Vector2(0,yb),rowtint)
 return area
