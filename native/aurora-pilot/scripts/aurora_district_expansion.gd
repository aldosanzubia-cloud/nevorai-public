extends Node3D
## Ground support from the same authored visual context. Preserve the original
## pilot's flat collision footprint and gradually match actual landscape beyond it.
const WEST := -24.0
const EAST := 24.0
const NORTH := -21.0
const SOUTH := 55.0
# V43 keeps the old five chunks/bounds immutable and extends only a
# separately validated pocket of the exact authored terrain.
const EXTRA_EAST := 44.0
const EXTRA_NORTH := 30.0
const GROUND_STEP := .5
const CORE_WEST := -8.0
const CORE_EAST := 14.5
const CORE_NORTH := 13.0
const CORE_SOUTH := 39.0
const OUTER_STEP := 1.0
const OLD_WEST := -4.7
const OLD_EAST := 12.42
const OLD_NORTH := 19.9
const OLD_SOUTH := 30.1
const PILOT_Y := .13
const CONTEXT_SHA := "720b23febc401154d3ca0ddb84f4ff2148f4af953e7e4645f2dd367b3dd39e43"
var triangles: Array = []
var ground_faces := 0
var legacy_ground_faces := 0
var extra_ground_faces := 0
var east_pocket_enabled := false
var extra_max_grade := 0.0
var east_triangles: Array = []
var matched_context := false
var core_ground_faces := 0
var meteorite_crater:=false
const METEORITE_CENTER:=Vector2(20,-12)
const METEORITE_RADIUS:=3.0

func setup(has_context:bool)->void:
 matched_context=has_context and FileAccess.get_sha256("res://assets/context.json")==CONTEXT_SHA
 if matched_context:
  var content:Variant=JSON.parse_string(FileAccess.get_file_as_string("res://assets/context.json"))
  if content is Array:
   # The authored terrain and connected road have face indices 0..212.
   # Ignore retaining walls, road markings, decor and building furnishings.
   for raw in content.slice(0,213):
    if raw.get("material") not in ["earth","asphalt","paving"]:continue
    var points:Array=raw.p
    if points.size()<3:continue
    var a:=to_vec(points[0])
    for i in range(1,points.size()-1):
     var b:=to_vec(points[i]);var c:=to_vec(points[i+1])
     var minimum:=Vector2(minf(a.x,minf(b.x,c.x)),minf(a.z,minf(b.z,c.z)))
     var maximum:=Vector2(maxf(a.x,maxf(b.x,c.x)),maxf(a.z,maxf(b.z,c.z)))
     var row:=[a,b,c,minimum,maximum]
     if maximum.x>=EAST and minimum.x<=EXTRA_EAST and maximum.y>=EXTRA_NORTH and minimum.y<=SOUTH:
      east_triangles.append(row)
     if maximum.x<WEST or minimum.x>EAST or maximum.y<NORTH or minimum.y>SOUTH:continue
     triangles.append(row)
 make_ground()
 legacy_ground_faces=ground_faces
 if matched_context:
  make_east_pocket()

func to_vec(p:Array)->Vector3:
 return Vector3(p[0],p[1],p[2])

func ground_height(x:float,z:float)->float:
 if east_pocket_enabled and x>EAST and x<=EXTRA_EAST and z>=EXTRA_NORTH and z<=SOUTH:
  return authored_height(east_triangles,x,z)
 var d:=maxf(maxf(OLD_WEST-x,x-OLD_EAST),maxf(OLD_NORTH-z,z-OLD_SOUTH))
 if d<=0.0 or triangles.is_empty():return PILOT_Y
 var h:float=authored_height(triangles,x,z)
 if not is_finite(h):return PILOT_Y
 return lerpf(PILOT_Y,h,clampf(d/.8,0.0,1.0))+(meteorite_delta(x,z) if meteorite_crater else 0.0)

func authored_height(source:Array,x:float,z:float)->float:
 var h:float=-INF
 for t in source:
  var lo:Vector2=t[3];var hi:Vector2=t[4]
  if x<lo.x-.00001 or x>hi.x+.00001 or z<lo.y-.00001 or z>hi.y+.00001:continue
  var a:Vector3=t[0];var b:Vector3=t[1];var c:Vector3=t[2]
  var ab:=Vector2(b.x-a.x,b.z-a.z)
  var ac:=Vector2(c.x-a.x,c.z-a.z)
  var ap:=Vector2(x-a.x,z-a.z)
  var denom:=ab.cross(ac)
  if absf(denom)<.000001:continue
  var u:=ap.cross(ac)/denom;var v:=ab.cross(ap)/denom
  if u<-.00001 or v<-.00001 or u+v>1.00001:continue
  h=maxf(h,a.y+(b.y-a.y)*u+(c.y-a.y)*v)
 return h

func grid_axis(lo:float,hi:float,step:float)->Array[float]:
 var values:Array[float]=[lo]
 var v:=lo+step
 while v<hi-.000001:
  values.append(v)
  v+=step
 values.append(hi)
 return values

func make_ground()->void:
 # Keep V9's exact 4680 faces and ordering in its original rectangle. Four
 # attached regions share every edge vertex, so no T-junction at the seam.
 var core_x:=grid_axis(CORE_WEST,CORE_EAST,GROUND_STEP)
 var core_z:=grid_axis(CORE_NORTH,CORE_SOUTH,GROUND_STEP)
 var west_x:=grid_axis(WEST,CORE_WEST,OUTER_STEP)
 var east_x:=grid_axis(CORE_EAST,EAST,OUTER_STEP)
 var full_x:Array[float]=west_x.duplicate()
 full_x.append_array(core_x.slice(1))
 full_x.append_array(east_x.slice(1))
 make_chunk("ExpandedGround",core_x,core_z)
 core_ground_faces=ground_faces
 make_chunk("ExpandedGroundNorth",full_x,grid_axis(NORTH,CORE_NORTH,OUTER_STEP))
 make_chunk("ExpandedGroundSouth",full_x,grid_axis(CORE_SOUTH,SOUTH,OUTER_STEP))
 make_chunk("ExpandedGroundWest",west_x,core_z)
 make_chunk("ExpandedGroundEast",east_x,core_z)

# Exact seam: the old east core boundary is sampled every .5 m through
# z39, then the old southern chunk uses 1 m through z55. Match both grids.
# Validation is off-scene; if the pinned asset does not cover every sample,
# retain the original boundary rather than making an invisible drop.
func make_east_pocket()->void:
 var xs:=grid_axis(EAST,EXTRA_EAST,OUTER_STEP)
 var zs:=grid_axis(EXTRA_NORTH,CORE_SOUTH,GROUND_STEP)
 zs.append_array(grid_axis(CORE_SOUTH,SOUTH,OUTER_STEP).slice(1))
 # Verify coverage even between the physics grid vertices.
 for z in grid_axis(EXTRA_NORTH,SOUTH,GROUND_STEP):
  for x in grid_axis(EAST,EXTRA_EAST,GROUND_STEP):
   var h:=authored_height(east_triangles,x,z)
   if not is_finite(h) or h<-.5 or h>.9:return
 # Sample the exact old edge, not a new rounded approximation of it.
 var values:=PackedFloat32Array()
 for z in zs:
  for x in xs:
   var h:=authored_height(east_triangles,x,z)
   if x==EAST:
    var seam:=ground_height(x,z)
    if absf(h-seam)>.000001:return
    h=seam
   values.append(h)
 # Confirm both actual triangles per cell stay walkable before opening.
 var max_grade:=0.0
 var width:=xs.size()
 for j in range(zs.size()-1):
  for i in range(width-1):
   var n:=j*width+i
   var a:=values[n];var b:=values[n+1];var c:=values[n+width+1];var d:=values[n+width]
   var dx:=xs[i+1]-xs[i];var dz:=zs[j+1]-zs[j]
   var g1:=Vector2((b-a)/dx,(c-b)/dz).length()
   var g2:=Vector2((c-d)/dx,(d-a)/dz).length()
   max_grade=maxf(max_grade,maxf(g1,g2))
 if max_grade>.35:return
 extra_max_grade=max_grade
 east_pocket_enabled=true
 var before:=ground_faces
 make_chunk("ExpandedGroundEastPocket",xs,zs)
 extra_ground_faces=ground_faces-before

func make_chunk(name_:String,xs:Array[float],zs:Array[float])->void:
 var cols:=xs.size()-1
 var rows:=zs.size()-1
 var vertices:=PackedVector3Array()
 for z in zs:
  for x in xs:
   vertices.append(Vector3(x,ground_height(x,z),z))
 var faces:=PackedVector3Array()
 for j in range(rows):
  for i in range(cols):
   var n:=j*(cols+1)+i
   var a:=vertices[n];var b:=vertices[n+1]
   var c:=vertices[n+cols+2];var d:=vertices[n+cols+1]
   faces.append_array(PackedVector3Array([a,b,c,a,c,d]))
 var body:=StaticBody3D.new()
 body.name=name_
 body.collision_layer=1
 body.collision_mask=2
 var col:=CollisionShape3D.new()
 var sh:=ConcavePolygonShape3D.new()
 sh.set_faces(faces)
 sh.backface_collision=true
 col.shape=sh
 body.add_child(col)
 add_child(body)
 ground_faces+=faces.size()/3
 if not matched_context:
  var surface:=SurfaceTool.new()
  surface.begin(Mesh.PRIMITIVE_TRIANGLES)
  for vertex in faces:surface.add_vertex(vertex)
  surface.generate_normals()
  var visible_ground:=MeshInstance3D.new()
  visible_ground.mesh=surface.commit()
  var material:=StandardMaterial3D.new()
  material.albedo_color=Color(.18,.25,.22)
  material.cull_mode=BaseMaterial3D.CULL_DISABLED
  visible_ground.material_override=material
  body.add_child(visible_ground)

func meteorite_delta(x:float,z:float)->float:
 var radius:=Vector2(x,z).distance_to(METEORITE_CENTER)
 if radius>=METEORITE_RADIUS:return 0.0
 var t:=radius/METEORITE_RADIUS
 var bowl:float=-1.32*pow(1.0-smoothstep(.0,.71,t),1.6)
 var rim:float=.29*maxf(0.0,1.0-absf(t-.80)/.20)
 return bowl+rim

func prepare_meteorite()->Dictionary:
 if meteorite_crater or not matched_context:return {}
 var body:=get_node_or_null("ExpandedGroundNorth")
 if body==null or body.get_child_count()!=1:return {}
 var col:CollisionShape3D=body.get_child(0)
 var old:=col.shape as ConcavePolygonShape3D
 if old==null or body.collision_layer!=1:return {}
 var faces:=old.get_faces()
 var count:=0
 for i in range(faces.size()):
  var p:=faces[i]
  var delta:=meteorite_delta(p.x,p.z)
  if absf(delta)>.000001:
   faces[i].y+=delta
   count+=1
 if count==0:return {}
 var shape:=ConcavePolygonShape3D.new()
 shape.backface_collision=old.backface_collision
 shape.set_faces(faces)
 if shape.get_faces().size()!=faces.size():return {}
 return {"collider":col,"old":old,"replacement":shape}

func install_meteorite(prepared:Dictionary={})->bool:
 if meteorite_crater:return true
 if prepared.is_empty():prepared=prepare_meteorite()
 if prepared.is_empty():return false
 var col:CollisionShape3D=prepared.collider
 if not is_instance_valid(col) or col.shape!=prepared.old:return false
 col.shape=prepared.replacement
 meteorite_crater=true
 return true
