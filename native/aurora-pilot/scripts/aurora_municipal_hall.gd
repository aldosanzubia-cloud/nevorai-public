extends Node3D
## Enclosed, physically traversable municipal hall. The existing terrain
## remains the collision floor; its exact triangles are clipped to this
## parcel and resurfaced, so the desk and patrol stay at their old elevation.
const WEST:float=-8.0
const EAST:float=-2.65
const NORTH:float=9.5
const SOUTH:float=14.55
const WALL:float=.22
const ENTRY_N:float=10.85
const ENTRY_S:float=13.75
const ENTRY_TOP:float=2.78
const ROOF_BOTTOM:float=3.22
const BASE:float=-.03
const FLOOR_SKIN:float=.008
const CUT_CONTEXT_FACES:Array[int]=[71,83,173,174,175,178,179,180,218,221,241,242,245,247,359,361]
var terrain:Node3D
var automatic_door:Node3D
var structure:StaticBody3D
var art_mesh:MeshInstance3D
var structural_mesh:MeshInstance3D
var floor_triangles:=0
var floor_faces:=PackedVector3Array()
var structure_triangles:=0
var colliders:=0
var surfaces:=0

# Planar clipping of an existing triangle with interpolated original Y.
# axis=0 x, axis=2 z, keep positive means >= bound, else <=.
static func clip_plane(poly:PackedVector3Array,axis:int,bound:float,positive:bool)->PackedVector3Array:
 var result:=PackedVector3Array()
 if poly.is_empty():return result
 var prev:=poly[poly.size()-1]
 var was_in:bool=prev[axis]>=bound if positive else prev[axis]<=bound
 for curr:Vector3 in poly:
  var is_in:bool=curr[axis]>=bound if positive else curr[axis]<=bound
  if is_in!=was_in:
   var d:float=curr[axis]-prev[axis]
   if absf(d)>1e-8:
    var v:=prev.lerp(curr,(bound-prev[axis])/d)
    v[axis]=bound
    result.append(v)
  if is_in:result.append(curr)
  prev=curr
  was_in=is_in
 return result

static func inside_polygon(poly:PackedVector3Array)->PackedVector3Array:
 for step:Array in [[0,WEST,true],[0,EAST,false],[2,NORTH,true],[2,SOUTH,false]]:
  poly=clip_plane(poly,step[0],step[1],step[2])
 return poly

static func outside_polygons(poly:PackedVector3Array)->Array[PackedVector3Array]:
 # Partition the outside into disjoint strips, preserving original edges.
 var rest:=poly
 var out:Array[PackedVector3Array]=[]
 for step:Array in [[0,WEST,true],[0,EAST,false],[2,NORTH,true],[2,SOUTH,false]]:
  var outside:=clip_plane(rest,step[0],step[1],not step[2])
  if outside.size()>=3:out.append(outside)
  rest=clip_plane(rest,step[0],step[1],step[2])
  if rest.size()<3:break
 return out

func covered(feet:Vector3)->bool:
 if not feet.is_finite() or not is_instance_valid(terrain):return false
 if feet.x<=WEST+WALL or feet.x>=EAST or feet.z<=NORTH+WALL or feet.z>=SOUTH-WALL:return false
 if feet.x>=EAST-WALL and (feet.z<=ENTRY_N or feet.z>=ENTRY_S):return false
 var h:=ground_y(feet.x,feet.z)
 var ceiling:=ENTRY_TOP if feet.x>=EAST-WALL else ROOF_BOTTOM
 # Character feet are really above the original collider and head below
 # the relevant ceiling, rather than under the floor or atop the roof.
 return is_finite(h) and feet.y>=h-.04 and feet.y<=ceiling-1.65

func ground_y(x:float,z:float)->float:
 for i:int in range(0,floor_faces.size(),3):
  var a:=floor_faces[i]
  var b:=floor_faces[i+1]
  var c:=floor_faces[i+2]
  var ab:=Vector2(b.x-a.x,b.z-a.z)
  var ac:=Vector2(c.x-a.x,c.z-a.z)
  var ap:=Vector2(x-a.x,z-a.z)
  var det:=ab.cross(ac)
  if absf(det)<1e-8:continue
  var u:=ap.cross(ac)/det
  var v:=ab.cross(ap)/det
  if u>=-1e-5 and v>=-1e-5 and u+v<=1.00001:return a.y+(b.y-a.y)*u+(c.y-a.y)*v
 return NAN

func _material(stem:String="",normal_name:String="",rough_name:String="",roughness_:float=.8,channel:int=0)->StandardMaterial3D:
 var m:=StandardMaterial3D.new()
 m.vertex_color_use_as_albedo=true
 m.vertex_color_is_srgb=true
 m.roughness=roughness_
 if not stem.is_empty():
  m.albedo_texture=load("res://assets/scans/"+stem+"-color.jpg")
  m.normal_enabled=true
  m.normal_texture=load("res://assets/scans/"+normal_name)
  m.normal_scale=.42
  m.roughness_texture=load("res://assets/scans/"+rough_name)
  m.roughness_texture_channel=channel
  m.texture_filter=BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
 return m

func _batch(m:Material)->SurfaceTool:
 var st:=SurfaceTool.new()
 st.begin(Mesh.PRIMITIVE_TRIANGLES)
 st.set_material(m)
 return st

func _quad(st:SurfaceTool,c:Vector3,u:Vector3,v:Vector3,n:Vector3,color:Color,scale_:float=1.5)->void:
 var points:=[c-u-v,c+u-v,c+u+v,c-u+v]
 var order:=[0,2,1,0,3,2] if u.cross(v).dot(n)>0.0 else [0,1,2,0,2,3]
 var uv:=[Vector2.ZERO,Vector2(u.length()*2/scale_,0),Vector2(u.length()*2/scale_,v.length()*2/scale_),Vector2(0,v.length()*2/scale_)]
 for i:int in order:
  st.set_normal(n)
  st.set_uv(uv[i])
  st.set_color(color)
  st.add_vertex(points[i])
 structure_triangles+=2

func _box(st:SurfaceTool,min_:Vector3,max_:Vector3,tint:Color,solid:bool=true)->void:
 var c:=(max_+min_)*.5
 var h:=(max_-min_)*.5
 _quad(st,c+Vector3(h.x,0,0),Vector3(0,0,h.z),Vector3(0,h.y,0),Vector3.RIGHT,tint)
 _quad(st,c-Vector3(h.x,0,0),Vector3(0,0,h.z),Vector3(0,h.y,0),Vector3.LEFT,tint)
 _quad(st,c+Vector3(0,h.y,0),Vector3(h.x,0,0),Vector3(0,0,h.z),Vector3.UP,tint)
 _quad(st,c-Vector3(0,h.y,0),Vector3(h.x,0,0),Vector3(0,0,h.z),Vector3.DOWN,tint)
 _quad(st,c+Vector3(0,0,h.z),Vector3(h.x,0,0),Vector3(0,h.y,0),Vector3.BACK,tint)
 _quad(st,c-Vector3(0,0,h.z),Vector3(h.x,0,0),Vector3(0,h.y,0),Vector3.FORWARD,tint)
 if solid:
  var col:=CollisionShape3D.new()
  var box:=BoxShape3D.new()
  box.size=max_-min_
  col.shape=box
  col.position=c
  structure.add_child(col)
  colliders+=1

func _floor(st:SurfaceTool)->void:
 for body_name:String in ["ExpandedGroundNorth","ExpandedGround"]:
  var body:=terrain.get_node_or_null(body_name)
  if body==null:continue
  var col:=body.get_child(0) as CollisionShape3D
  if col==null or not col.shape is ConcavePolygonShape3D:continue
  var points:PackedVector3Array=col.shape.get_faces()
  for i:int in range(0,points.size(),3):
   var a:=points[i]
   var b:=points[i+1]
   var c:=points[i+2]
   if maxf(a.x,maxf(b.x,c.x))<WEST or minf(a.x,minf(b.x,c.x))>EAST or maxf(a.z,maxf(b.z,c.z))<NORTH or minf(a.z,minf(b.z,c.z))>SOUTH:continue
   var poly:=inside_polygon(PackedVector3Array([a,b,c]))
   if poly.size()<3:continue
   for j:int in range(1,poly.size()-1):
    var n:Vector3=(poly[j]-poly[0]).cross(poly[j+1]-poly[0])
    if n.length_squared()<1e-9:continue
    n=n.normalized()
    var verts:=[poly[0],poly[j],poly[j+1]] if n.y<0 else [poly[0],poly[j+1],poly[j]]
    if n.y<0:n=-n
    floor_faces.append_array(PackedVector3Array(verts))
    for v:Vector3 in verts:
     st.set_normal(n)
     st.set_color(Color("#a9b0ab"))
     st.set_uv(Vector2(v.x,v.z)/1.8)
     st.add_vertex(v+Vector3.UP*FLOOR_SKIN)
    floor_triangles+=1

func _flank(st:SurfaceTool,trim:SurfaceTool,glass:SurfaceTool,z:float,outer:float)->void:
 # Two genuinely framed glazed apertures in each thick side wall.
 var za:=z
 var zb:=z+WALL
 var pale:=Color("#b5b4a6")
 var dark:=Color("#3e585d")
 var sill:=1.16
 var lintel:=2.54
 _box(st,Vector3(WEST,BASE,za),Vector3(EAST,sill,zb),pale)
 _box(st,Vector3(WEST,lintel,za),Vector3(EAST,ROOF_BOTTOM,zb),pale)
 for span:Array in [[WEST,-7.22],[-5.38,-4.91],[-3.07,EAST]]:
  _box(st,Vector3(span[0],sill,za),Vector3(span[1],lintel,zb),pale)
 for span:Array in [[-7.22,-5.38],[-4.91,-3.07]]:
  var x0:float=span[0]
  var x1:float=span[1]
  # Pane occupies the true aperture (solid thin glass), not a painted wall.
  _box(glass,Vector3(x0,sill,z+.098),Vector3(x1,lintel,z+.122),Color(.57,.72,.74,.39))
  # Bronze frame faces sit only on glass edge, within wall thickness.
  for xx:float in [x0+.025,(x0+x1)*.5,x1-.025]:
   _box(trim,Vector3(xx-.025,sill,z+.06),Vector3(xx+.025,lintel,z+.16),dark,false)
  for yy:float in [sill+.025,lintel-.025]:
   _box(trim,Vector3(x0,yy-.025,z+.06),Vector3(x1,yy+.025,z+.16),dark,false)
 # Narrow structural base band inset on outer concrete wall.
 var face_z:float=za if outer<0 else zb
 _quad(trim,Vector3((WEST+EAST)*.5,.285,face_z+outer*.002),Vector3((EAST-WEST)*.5,0,0),Vector3(0,.16,0),Vector3(0,0,outer),dark)

func setup(ground:Node3D, actor:CharacterBody3D=null)->void:
 terrain=ground
 name="MunicipalHallBuilding"
 structure=StaticBody3D.new()
 structure.name="MunicipalHallStructure"
 structure.collision_layer=1
 structure.collision_mask=2
 add_child(structure)
 var floor:=_batch(_material("concrete_pavement_02","concrete_pavement_02-normal.webp","concrete_pavement_02-arm.jpg",.82,BaseMaterial3D.TEXTURE_CHANNEL_GREEN))
 var stone:=_batch(_material("concrete_wall_009","concrete_wall_009-normal.png","concrete_wall_009-rough.jpg",.87,BaseMaterial3D.TEXTURE_CHANNEL_RED))
 var trim:=_batch(_material("", "", "", .56))
 var glass_mat:=_material("","","",.22)
 glass_mat.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA
 glass_mat.cull_mode=BaseMaterial3D.CULL_DISABLED
 var glass:=_batch(glass_mat)
 _floor(floor)
 var pale:=Color("#b9b7a8")
 var slate:=Color("#465c64")
 var gold:=Color("#bf9e61")
 _flank(stone,trim,glass,NORTH,-1.0)
 _flank(stone,trim,glass,SOUTH-WALL,1.0)
 _box(stone,Vector3(WEST,BASE,NORTH+WALL),Vector3(WEST+WALL,ROOF_BOTTOM,SOUTH-WALL),pale)
 # Open east portal and full header, matching the solid silhouette.
 _box(stone,Vector3(EAST-WALL,BASE,NORTH+WALL),Vector3(EAST,ROOF_BOTTOM,ENTRY_N),pale)
 _box(stone,Vector3(EAST-WALL,BASE,ENTRY_S),Vector3(EAST,ROOF_BOTTOM,SOUTH-WALL),pale)
 _box(stone,Vector3(EAST-WALL,ENTRY_TOP,ENTRY_N),Vector3(EAST,ROOF_BOTTOM,ENTRY_S),slate)
 _box(stone,Vector3(WEST,ROOF_BOTTOM,NORTH),Vector3(EAST,3.44,SOUTH),slate)
 # A narrow raised parapet, physically solid and wholly in the parcel.
 for z:float in [NORTH,SOUTH-.12]:
  _box(trim,Vector3(WEST,3.44,z),Vector3(EAST,3.62,z+.12),slate)
 for x:float in [WEST,EAST-.12]:
  _box(trim,Vector3(x,3.44,NORTH+.12),Vector3(x+.12,3.62,SOUTH-.12),slate)
 # Portal jambs and thin fascia attached to the original structural faces.
 for z:float in [ENTRY_N-.03,ENTRY_S+.03]:
  _quad(trim,Vector3(EAST+.002,1.46,z),Vector3(0,0,.027),Vector3(0,1.28,0),Vector3.RIGHT,gold)
 _quad(trim,Vector3(EAST+.002,3.03,(ENTRY_N+ENTRY_S)*.5),Vector3(0,0,(ENTRY_S-ENTRY_N)*.5),Vector3(0,.145,0),Vector3.RIGHT,slate)
 # Lobby roof lining, seams and warm wainscot with no collision volume.
 for z:float in [NORTH+WALL+.003,SOUTH-WALL-.003]:
  var n:=Vector3.BACK if z<12.0 else Vector3.FORWARD
  _quad(trim,Vector3((WEST+EAST)*.5,.70,z),Vector3((EAST-WEST-.44)*.5,0,0),Vector3(0,.37,0),n,Color("#7b8276"))
  _quad(trim,Vector3((WEST+EAST)*.5,.33,z),Vector3((EAST-WEST-.44)*.5,0,0),Vector3(0,.025,0),n,gold)
 for x:float in [-7.2,-6.1,-5.0,-3.9,-2.8]:
  _quad(trim,Vector3(x,ROOF_BOTTOM-.003,(NORTH+SOUTH)*.5),Vector3(.013,0,0),Vector3(0,0,(SOUTH-NORTH-.44)*.5),Vector3.DOWN,Color("#9ca9a6"))
 _quad(trim,Vector3(WEST+WALL+.003,1.75,(NORTH+SOUTH)*.5),Vector3(0,0,.73),Vector3(0,.47,0),Vector3.RIGHT,slate)
 floor.generate_tangents()
 var mesh:=floor.commit()
 floor.clear()
 stone.generate_tangents()
 structural_mesh=MeshInstance3D.new()
 structural_mesh.name="MunicipalHallOpaqueStructureMesh"
 structural_mesh.mesh=stone.commit()
 structural_mesh.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_ON
 add_child(structural_mesh)
 trim.commit(mesh)
 glass.commit(mesh)
 art_mesh=MeshInstance3D.new()
 art_mesh.name="MunicipalHallFinishedMesh"
 art_mesh.mesh=mesh
 art_mesh.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
 add_child(art_mesh)
 surfaces=mesh.get_surface_count()+structural_mesh.mesh.get_surface_count()
 var label:=Label3D.new()
 label.name="MunicipalHallFaçadeSign"
 label.text="AYUNTAMIENTO DE AURORA"
 label.position=Vector3(EAST+.008,3.035,(ENTRY_N+ENTRY_S)*.5)
 label.rotation.y=PI*.5
 label.font_size=44
 label.pixel_size=.0038
 label.outline_size=2
 label.modulate=Color("#eee5cb")
 label.billboard=BaseMaterial3D.BILLBOARD_DISABLED
 label.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
 add_child(label)
 var interior:=Label3D.new()
 interior.name="MunicipalHallInteriorSign"
 interior.text="SERVICIO CIUDADANO\nAURORA"
 interior.position=Vector3(WEST+WALL+.008,1.78,(NORTH+SOUTH)*.5)
 interior.rotation.y=PI*.5
 interior.font_size=36
 interior.pixel_size=.0035
 interior.outline_size=2
 interior.modulate=Color("#eee5cb")
 interior.billboard=BaseMaterial3D.BILLBOARD_DISABLED
 interior.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
 add_child(interior)
 automatic_door=preload("res://scripts/aurora_municipal_door.gd").new()
 add_child(automatic_door)
 automatic_door.setup(actor)
