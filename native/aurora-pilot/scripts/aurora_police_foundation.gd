extends Node3D
## V44 site grading: the original six ground collision meshes remain untouched.
## Site transforms align the audited V42 open-front station to the east parcel.
## All calculations use actual physical triangles and the original rendered terrain.
const StationScene = preload("res://scenes/aurora_police_station.tscn")
const CENTER := Vector2(35.0,38.5)
const YAW := -PI*.5
const RAMP_START := 6.65
const RAMP_END := 10.35 # x=24.65, wholly inside the newly authorized pocket
const RAMP_LEFT := -2.60
const RAMP_RIGHT := 1.00
const FOOTPRINT := Rect2(Vector2(-6.8,-5.26),Vector2(13.0,11.91))
const EXTENSION_BOTTOM := -0.4 # world height; verified below all site ground

var station:Node3D
var support_body:StaticBody3D
var connector_body:StaticBody3D
var triangles:=0
var surfaces:=0
var collider_count:=0
var base_height:=0.0
var terrain_min:=0.0
var terrain_max:=0.0
var connector_max_grade:=0.0
var connector_faces:=PackedVector3Array()
var _physical:Array[PackedVector3Array]=[]
var _visual:Array[PackedVector3Array]=[]

# Cardinal transform only, derived from Godot yaw -PI/2. The site is evaluated
# before adding it to the world tree, so use exact numeric coordinates.
func _local_to_plot(p:Vector2)->Vector2:
 return Vector2(CENTER.x-p.y,CENTER.y+p.x)

func _plot_to_local(p:Vector3)->Vector3:
 return Vector3(p.z-CENTER.y,p.y,CENTER.x-p.x)

# Clip triangles to a footprint, carrying Y by linear interpolation to include
# every actual extreme of every intersected physical/rendered terrain triangle.
func _clip(poly:PackedVector3Array, axis:int, edge:float, keep_greater:bool)->PackedVector3Array:
 var out:=PackedVector3Array()
 if poly.is_empty():return out
 var a:=poly[-1]
 var inside_a:=a[axis]>=edge if keep_greater else a[axis]<=edge
 for b in poly:
  var inside_b:=b[axis]>=edge if keep_greater else b[axis]<=edge
  if inside_a!=inside_b:
   out.append(a.lerp(b,(edge-a[axis])/(b[axis]-a[axis])))
  if inside_b:out.append(b)
  a=b
  inside_a=inside_b
 return out

func _range(rect:Rect2, faces:Array[PackedVector3Array])->Vector2:
 var lo:=INF
 var hi:=-INF
 for face in faces:
  var clipped:=_clip(face,0,rect.position.x,true)
  clipped=_clip(clipped,0,rect.end.x,false)
  clipped=_clip(clipped,2,rect.position.y,true)
  clipped=_clip(clipped,2,rect.end.y,false)
  for p in clipped:
   lo=minf(lo,p.y)
   hi=maxf(hi,p.y)
 return Vector2(lo,hi)

# Keep the tiny set of triangles touching the connector. The validation
# samples thousands of points, so never scan the entire new parcel each time.
func _near_connector(faces:Array[PackedVector3Array])->Array[PackedVector3Array]:
 var result:Array[PackedVector3Array]=[]
 for f in faces:
  var xmin:=minf(f[0].x,minf(f[1].x,f[2].x))
  var xmax:=maxf(f[0].x,maxf(f[1].x,f[2].x))
  var zmin:=minf(f[0].z,minf(f[1].z,f[2].z))
  var zmax:=maxf(f[0].z,maxf(f[1].z,f[2].z))
  if xmax>=RAMP_LEFT-.0001 and xmin<=RAMP_RIGHT+.0001 and zmax>=RAMP_START-.0001 and zmin<=RAMP_END+.0001:
   result.append(f)
 return result

func _height(faces:Array[PackedVector3Array],point:Vector2)->float:
 var top:=-INF
 for f in faces:
  var a:=Vector2(f[0].x,f[0].z)
  var b:=Vector2(f[1].x,f[1].z)-a
  var c:=Vector2(f[2].x,f[2].z)-a
  var denom:=b.cross(c)
  if absf(denom)<.0000001:continue
  var q:=point-a
  var u:=q.cross(c)/denom
  var v:=b.cross(q)/denom
  if u<-.00001 or v<-.00001 or u+v>1.00001:continue
  top=maxf(top,f[0].y+(f[1].y-f[0].y)*u+(f[2].y-f[0].y)*v)
 return top

func _ground(p:Vector2)->float:
 var physical:=_height(_physical,p)
 var visual:=_height(_visual,p)
 if not is_finite(physical) or not is_finite(visual):return -INF
 return maxf(physical,visual)

func _material(stem:String,normal_name:String,rough_name:String,rough_channel:int)->StandardMaterial3D:
 var mat:=StandardMaterial3D.new()
 mat.albedo_texture=load("res://assets/scans/"+stem+"-color.jpg")
 mat.normal_texture=load("res://assets/scans/"+normal_name)
 mat.roughness_texture=load("res://assets/scans/"+rough_name)
 mat.roughness_texture_channel=rough_channel
 mat.normal_enabled=true
 mat.normal_scale=.42
 mat.roughness=.8
 mat.texture_filter=BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
 return mat

func _emit(st:SurfaceTool,a:Vector3,b:Vector3,c:Vector3,n:Vector3,terrain_uv:bool=false)->void:
 var order:=[a,c,b] if (b-a).cross(c-a).dot(n)>0 else [a,b,c]
 for v:Vector3 in order:
  st.set_normal(n)
  if terrain_uv:st.set_uv(Vector2(v.x,v.z)/1.8)
  elif absf(n.x)>.5:st.set_uv(Vector2(v.z,v.y)/1.8)
  else:st.set_uv(Vector2(v.x,v.y)/1.8)
  st.add_vertex(v)

func _quad(st:SurfaceTool,a:Vector3,b:Vector3,c:Vector3,d:Vector3,n:Vector3)->void:
 _emit(st,a,b,c,n)
 _emit(st,a,c,d,n)

func _support(st:SurfaceTool,x0:float,x1:float,z0:float,z1:float,top:float)->void:
 var bottom:=EXTENSION_BOTTOM-base_height
 # Four exposed vertical faces; original station slabs cap them exactly.
 var a:=Vector3(x0,bottom,z0)
 var b:=Vector3(x1,bottom,z0)
 var c:=Vector3(x1,bottom,z1)
 var d:=Vector3(x0,bottom,z1)
 var h:=Vector3.UP*(top-bottom)
 _quad(st,a,b,b+h,a+h,Vector3.FORWARD)
 _quad(st,b,c,c+h,b+h,Vector3.RIGHT)
 _quad(st,c,d,d+h,c+h,Vector3.BACK)
 _quad(st,d,a,a+h,d+h,Vector3.LEFT)
 var shape:=BoxShape3D.new()
 shape.size=Vector3(x1-x0,top-bottom,z1-z0)
 var col:=CollisionShape3D.new()
 col.shape=shape
 col.position=Vector3((x0+x1)*.5,(top+bottom)*.5,(z0+z1)*.5)
 support_body.add_child(col)
 collider_count+=1

func _body(label:String)->StaticBody3D:
 var body:=StaticBody3D.new()
 body.name=label
 body.collision_layer=1
 body.collision_mask=6
 add_child(body)
 return body

func _commit(st:SurfaceTool,label:String)->void:
 st.generate_tangents()
 var mesh:=st.commit()
 var inst:=MeshInstance3D.new()
 inst.name=label
 inst.mesh=mesh
 inst.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
 add_child(inst)
 triangles+=mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX].size()/3
 surfaces+=1

func _connector_tri(st:SurfaceTool,a:Vector3,b:Vector3,c:Vector3,n:Vector3,top:bool)->void:
 _emit(st,a,b,c,n,top)
 # Identical exact physical mesh surface; explicit clockwise winding.
 if (b-a).cross(c-a).dot(n)>0:connector_faces.append_array(PackedVector3Array([a,c,b]))
 else:connector_faces.append_array(PackedVector3Array([a,b,c]))

func setup(expansion:Node3D)->bool:
 if not expansion.east_pocket_enabled or not expansion.matched_context:return false
 var body:=expansion.get_node_or_null("ExpandedGroundEastPocket")
 if body==null or body.get_child_count()==0:return false
 var shape=body.get_child(0).shape
 if not shape is ConcavePolygonShape3D:return false
 var faces:PackedVector3Array=shape.get_faces()
 # Restrict scanning to local parcel: both source lists are small, no physics
 # state dependence and no modifications to existing shapes.
 for i in range(0,faces.size(),3):
  var f:=PackedVector3Array()
  for j in range(3):f.append(_plot_to_local(faces[i+j]))
  _physical.append(f)
 for row in expansion.east_triangles:
  _visual.append(PackedVector3Array([_plot_to_local(row[0]),_plot_to_local(row[1]),_plot_to_local(row[2])]))
 var physical_bounds:=_range(FOOTPRINT,_physical)
 var rendered_bounds:=_range(FOOTPRINT,_visual)
 terrain_min=minf(physical_bounds.x,rendered_bounds.x)
 terrain_max=maxf(physical_bounds.y,rendered_bounds.y)
 if not is_finite(terrain_min) or not is_finite(terrain_max) or terrain_min<EXTENSION_BOTTOM+.03:return false
 # All slabs remain above max terrain, including low exterior apron and
 # exact existing V42 ramp toe. Round UP (1cm) with 4cm clearance.
 base_height=ceilf((terrain_max+.04)*100.)*.01
 if base_height<.0 or base_height>.9:return false
 _physical=_near_connector(_physical)
 _visual=_near_connector(_visual)
 if _physical.is_empty() or _visual.is_empty():return false
 var cols:=12
 var rows:=8
 var top_grid:=PackedVector3Array()
 var outer:=PackedFloat32Array()
 for i in range(cols+1):
  var x:=lerpf(RAMP_LEFT,RAMP_RIGHT,float(i)/cols)
  var y:=_ground(Vector2(x,RAMP_END))
  if not is_finite(y):return false
  outer.append(y+.012-base_height)
 # Meet existing toe exactly; outermost edge is 12mm above actual terrain.
 # Every interior grid vertex is lifted above terrain where necessary, but
 # never alter the toe/outer edge. Check maximum grades before constructing.
 for j in range(rows+1):
  var t:=float(j)/rows
  var z:=lerpf(RAMP_START,RAMP_END,t)
  for i in range(cols+1):
   var x:=lerpf(RAMP_LEFT,RAMP_RIGHT,float(i)/cols)
   var yg:=_ground(Vector2(x,z))
   if not is_finite(yg):return false
   var h:=lerpf(0.0,outer[i],t)
   if j>0 and j<rows:h=maxf(h,yg+.012-base_height)
   if h+base_height<yg+.008:return false
   top_grid.append(Vector3(x,h,z))
 var width:=cols+1
 for j in range(rows):
  for i in range(cols):
   var index:=j*width+i
   var a:=top_grid[index];var b:=top_grid[index+1]
   var c:=top_grid[index+width+1];var d:=top_grid[index+width]
   for f in [[a,b,c],[a,c,d]]:
    var normal:Vector3=(f[2]-f[0]).cross(f[1]-f[0]).normalized()
    if normal.y<=0:return false
    var grade:=Vector2(normal.x,normal.z).length()/normal.y
    connector_max_grade=maxf(connector_max_grade,grade)
    # Validate every triangle against terrain on a tight sample lattice.
    for r in range(5):
     for s in range(5-r):
      var p:Vector3=f[0]+(f[1]-f[0])*float(r)*.25+(f[2]-f[0])*float(s)*.25
      if p.y+base_height<_ground(Vector2(p.x,p.z))+.003:return false
 if connector_max_grade>.25:return false
 name="AuroraPoliceFoundation"
 position=Vector3(CENTER.x,base_height,CENTER.y)
 rotation.y=YAW
 support_body=_body("FoundationSupports")
 var supports:=SurfaceTool.new()
 supports.begin(Mesh.PRIMITIVE_TRIANGLES)
 supports.set_material(_material("concrete_wall_009","concrete_wall_009-normal.png","concrete_wall_009-rough.jpg",BaseMaterial3D.TEXTURE_CHANNEL_RED))
 # Both main slabs and low approach aprons/landing retain their original
 # dimensions. Additional foundation walls are fully beneath their surfaces.
 _support(supports,-6.60,1.80,-5.20,4.40,-.45)
 _support(supports,1.80,6.20,-5.20,3.60,-.45)
 _support(supports,-6.80,-2.82,4.40,6.10,-.25)
 _support(supports,1.22,6.20,3.60,6.10,-.25)
 _support(supports,-2.60,1.00,4.40,5.15,-.25)
 _support(supports,-2.60,1.00,5.15,6.65,-.25)
 _support(supports,-2.82,-2.60,4.40,6.65,-.25)
 _support(supports,1.00,1.22,4.40,6.65,-.25)
 _commit(supports,"FoundationStone")
 var paving:=SurfaceTool.new()
 paving.begin(Mesh.PRIMITIVE_TRIANGLES)
 paving.set_material(_material("concrete_pavement_02","concrete_pavement_02-normal.webp","concrete_pavement_02-arm.jpg",BaseMaterial3D.TEXTURE_CHANNEL_GREEN))
 for j in range(rows):
  for i in range(cols):
   var index:=j*width+i
   var a:=top_grid[index];var b:=top_grid[index+1]
   var c:=top_grid[index+width+1];var d:=top_grid[index+width]
   _connector_tri(paving,a,b,c,(c-a).cross(b-a).normalized(),true)
   _connector_tri(paving,a,c,d,(d-a).cross(c-a).normalized(),true)
 # Side retaining surfaces, buried down to EXTENSION_BOTTOM. No curb or
 # lip across the walkable entry. End wall at toe remains under old slab.
 var bottom:=EXTENSION_BOTTOM-base_height
 for j in range(rows):
  for i in [0,cols]:
   var a:=top_grid[j*width+i];var b:=top_grid[(j+1)*width+i]
   var c:=Vector3(b.x,bottom,b.z);var d:=Vector3(a.x,bottom,a.z)
   var normal:=Vector3.LEFT if i==0 else Vector3.RIGHT
   _connector_tri(paving,a,b,c,normal,false)
   _connector_tri(paving,a,c,d,normal,false)
 for i in range(cols):
  var a:=top_grid[rows*width+i];var b:=top_grid[rows*width+i+1]
  var c:=Vector3(b.x,bottom,b.z);var d:=Vector3(a.x,bottom,a.z)
  _connector_tri(paving,a,b,c,Vector3.BACK,false)
  _connector_tri(paving,a,c,d,Vector3.BACK,false)
 _commit(paving,"AccessPaving")
 connector_body=_body("AccessSupport")
 var ramp_shape:=ConcavePolygonShape3D.new()
 ramp_shape.backface_collision=true
 ramp_shape.set_faces(connector_faces)
 var ramp_col:=CollisionShape3D.new()
 ramp_col.shape=ramp_shape
 connector_body.add_child(ramp_col)
 collider_count+=1
 station=StationScene.instantiate()
 add_child(station)
 _physical.clear()
 _visual.clear()
 return true
