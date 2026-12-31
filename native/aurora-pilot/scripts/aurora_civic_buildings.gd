extends Node3D
## Two modest civic interiors; no new game-state contract or external assets.
const APPROACHES:Dictionary={"depot":Vector2(-12,2.8),"workshop":Vector2(-12,41.3)}
const STATIONS:Dictionary={"depot":Vector2(-12,-1.2),"workshop":Vector2(-12,38.4)}
const BOUNDS:Dictionary={"depot":Rect2(-15,-5,6,6),"workshop":Rect2(-15,35.7,6,4.3)}
var heights:Dictionary={}
var terrain:Node3D
var surfaces:Array[SurfaceTool]=[]
var face_counts:Array[int]=[]
var materials:Array[StandardMaterial3D]=[]
var collision_count:=0
var triangle_count:=0
const Finish=preload("res://scripts/aurora_civic_finish.gd")
var finish_triangles:=0
var finish_surfaces:=0
const CONCRETE:=0
const WOOD:=1
const TRIM:=2
const GLASS:=3
const ACCENT:=4

func setup(expansion:Node3D)->void:
 terrain=expansion
 name="CivicBuildings"
 materials=[scan_mat("concrete_wall_009",.85),scan_mat("wood_floor",.7),base_mat(Color(.30,.34,.34),.55,.25),base_mat(Color(.26,.40,.43),.1,.0),base_mat(Color(.42,.45,.29),.83,0)]
 for id in BOUNDS:
  build(id)

func base_mat(c:Color,rough:float,metal:float)->StandardMaterial3D:
 var m:=StandardMaterial3D.new()
 m.albedo_color=c
 m.roughness=rough
 m.metallic=metal
 m.vertex_color_use_as_albedo=true
 return m

func scan_mat(stem:String,rough:float)->StandardMaterial3D:
 var m:=base_mat(Color.WHITE,rough,0)
 m.albedo_texture=load("res://assets/scans/"+stem+"-color.jpg")
 m.normal_enabled=true
 m.normal_texture=load("res://assets/scans/"+stem+"-normal.png")
 m.normal_scale=.4
 m.texture_filter=BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
 return m

func floor_top(id:String)->float:
 return float(heights.get(id,0.0))

func inside_id(pos:Vector3)->String:
 for id in BOUNDS:
  var r:Rect2=BOUNDS[id]
  if r.grow(-.20).has_point(Vector2(pos.x,pos.z)) and pos.y>=floor_top(id)-.14 and pos.y<floor_top(id)+2.75:return id
 return ""

func inside_building(pos:Vector3)->bool:
 return not inside_id(pos).is_empty()

func quad(k:int,a:Vector3,b:Vector3,c:Vector3,d:Vector3,n:Vector3,tint:Color)->void:
 var s:=surfaces[k]
 var u:=a.distance_to(b)*.5
 var v:=b.distance_to(c)*.5
 for p in [[a,Vector2(0,0)],[b,Vector2(u,0)],[c,Vector2(u,v)],[a,Vector2(0,0)],[c,Vector2(u,v)],[d,Vector2(0,v)]]:
  s.set_normal(n);s.set_color(tint);s.set_uv(p[1]);s.add_vertex(p[0])
 face_counts[k]+=2
 triangle_count+=2

func solid(body:StaticBody3D,p:Vector3,size:Vector3)->void:
 var shape:=BoxShape3D.new();shape.size=size
 var c:=CollisionShape3D.new();c.position=p;c.shape=shape
 body.add_child(c)
 collision_count+=1

func block(body:StaticBody3D,k:int,p:Vector3,size:Vector3,tint:=Color.WHITE,collide:=false)->void:
 var h:=size*.5
 var a:=p+Vector3(-h.x,-h.y,-h.z);var b:=p+Vector3(h.x,-h.y,-h.z)
 var c:=p+Vector3(h.x,h.y,-h.z);var d:=p+Vector3(-h.x,h.y,-h.z)
 var e:=p+Vector3(-h.x,-h.y,h.z);var f:=p+Vector3(h.x,-h.y,h.z)
 var g:=p+Vector3(h.x,h.y,h.z);var j:=p+Vector3(-h.x,h.y,h.z)
 quad(k,a,b,c,d,Vector3.FORWARD,tint)
 quad(k,f,e,j,g,Vector3.BACK,tint)
 quad(k,e,a,d,j,Vector3.LEFT,tint)
 quad(k,b,f,g,c,Vector3.RIGHT,tint)
 quad(k,d,c,g,j,Vector3.UP,tint)
 quad(k,e,f,b,a,Vector3.DOWN,tint)
 if collide:solid(body,p,size)

func build(id:String)->void:
 var r:Rect2=BOUNDS[id]
 var z0:=r.position.y;var z1:=r.end.y;var zm:=(z0+z1)*.5;var depth:=r.size.y
 var top:float=-INF
 for ix in range(13):
  for iz in range(13):top=maxf(top,terrain.ground_height(r.position.x+r.size.x*ix/12.0,z0+depth*iz/12.0))
 top+=.075
 heights[id]=top
 var holder:=Node3D.new();holder.name=id.capitalize();add_child(holder)
 var body:=StaticBody3D.new();body.name="CivicCollision";body.collision_layer=1;body.collision_mask=2;holder.add_child(body)
 surfaces.clear();face_counts.clear()
 for i in materials.size():
  var s:=SurfaceTool.new();s.begin(Mesh.PRIMITIVE_TRIANGLES);s.set_material(materials[i]);surfaces.append(s);face_counts.append(0)
 var depot:=id=="depot"
 var tint:=Color(.77,.69,.56) if depot else Color(.61,.73,.72)
 var accent:=Color(.94,.75,.35) if depot else Color(.43,.78,.83)
 # Foundations, high-ceiling opaque concrete elevations with unblocked 2.2m door.
 block(body,CONCRETE,Vector3(-12,top-.36,zm),Vector3(6,.72,depth),Color(.64,.62,.59),true)
 block(body,CONCRETE,Vector3(-12,top+1.48,z0+.09),Vector3(6,2.96,.18),tint,true)
 for x in [-14.91,-9.09]:
  block(body,CONCRETE,Vector3(x,top+1.48,zm),Vector3(.18,2.96,depth-.36),tint,true)
 for x in [-14.05,-9.95]:
  block(body,CONCRETE,Vector3(x,top+1.48,z1-.09),Vector3(1.90,2.96,.18),tint,true)
 block(body,CONCRETE,Vector3(-12,top+2.72,z1-.09),Vector3(2.2,.48,.18),tint,true)
 block(body,TRIM,Vector3(-12,top+3.07,zm),Vector3(6.12,.22,depth+.12),Color(.70,.69,.63),true)
 # Establish separate silhouettes: warehouse ventilator ridge versus industrial workshop monitor.
 if depot:
  block(body,TRIM,Vector3(-12,top+3.37,zm),Vector3(1.25,.38,depth-1.0),Color(.73,.69,.55))
  block(body,ACCENT,Vector3(-12,top+3.61,zm),Vector3(1.43,.10,depth-1.0),accent)
 else:
  block(body,TRIM,Vector3(-12,top+3.38,zm-.15),Vector3(3.6,.40,1.25),Color(.68,.75,.72))
  block(body,GLASS,Vector3(-12,top+3.40,zm+.49),Vector3(3.45,.22,.09),Color(.90,.94,.97))
  block(body,TRIM,Vector3(-12,top+3.61,zm-.15),Vector3(3.76,.11,1.39))
  for x in [-13.0,-12.0,-11.0]:
   block(body,TRIM,Vector3(x,top+3.40,zm+.55),Vector3(.06,.22,.035))
 # Visual facade elements: frames, opaque reflective-style sky glass and jambs, curb/plinth.
 for x in [-14.02,-9.98]:
  block(body,TRIM,Vector3(x,top+1.52,z1+.012),Vector3(1.35,1.10,.055))
  block(body,GLASS,Vector3(x,top+1.52,z1+.048),Vector3(1.19,.94,.04),Color(.88,.91,.89))
  block(body,TRIM,Vector3(x,top+1.52,z1+.078),Vector3(.055,.94,.04))
  block(body,TRIM,Vector3(x,top+.17,z1+.02),Vector3(1.85,.28,.04))
 for x in [-13.13,-10.87]:
  block(body,TRIM,Vector3(x,top+1.18,z1+.04),Vector3(.12,2.36,.14))
 block(body,ACCENT,Vector3(-12,top+2.59,z1+.045),Vector3(2.15,.22,.09),accent)
 # Interior secondary furnishing, solid and outside aisle.
 for x in [-14.10,-9.9]:
  block(body,WOOD if depot else TRIM,Vector3(x,top+.54,z0+.8),Vector3(1.05,1.08,.84),Color(.86,.83,.76),true)
  block(body,TRIM,Vector3(x,top+1.13,z0+.8),Vector3(1.12,.10,.90))
  if depot:
   block(body,WOOD,Vector3(x,top+.40,z0+2.05),Vector3(.88,.80,.76),Color(.86,.81,.64),true)
  else:
   block(body,TRIM,Vector3(x,top+.38,z0+2.05),Vector3(.9,.76,.65),Color(.81,.84,.86),true)
  block(body,ACCENT,Vector3(x,top+1.18,z0+.8),Vector3(.45,.12,.37),accent)
 # Ramp has continuous terrain-to-threshold collision, sampled far ends and inset approach.
 var far_z:float=APPROACHES[id].y
 var a:=Vector3(-13.06,top,z1-.025);var b:=Vector3(-10.94,top,z1-.025)
 var c:=Vector3(-10.94,terrain.ground_height(-10.94,far_z)+.012,far_z)
 var d:=Vector3(-13.06,terrain.ground_height(-13.06,far_z)+.012,far_z)
 quad(CONCRETE,a,b,c,d,Vector3.UP,Color(.75,.74,.70))
 var shape:=ConcavePolygonShape3D.new();shape.backface_collision=true;shape.set_faces(PackedVector3Array([a,b,c,a,c,d]))
 var ramp:=CollisionShape3D.new();ramp.shape=shape;body.add_child(ramp);collision_count+=1
 # Roof overhang and stripe are decorative; door stays physically open.
 block(body,ACCENT,Vector3(-12,top+2.47,z1+.39),Vector3(2.75,.11,.85),accent)
 var panel:=Label3D.new();panel.name="CivicSign";panel.text="DEPÓSITO" if depot else "TALLER"
 panel.font_size=40;panel.pixel_size=.0055;panel.modulate=Color(.91,.88,.77);panel.outline_size=2;panel.position=Vector3(-12,top+2.77,z1+.136);holder.add_child(panel)
 var mesh:=ArrayMesh.new()
 for i in surfaces.size():
  if face_counts[i]>0:
   surfaces[i].generate_tangents();surfaces[i].commit(mesh)
 var vis:=MeshInstance3D.new();vis.name="CivicMesh";vis.mesh=mesh;holder.add_child(vis)

 # Independent facade detail batch: existing PBR geometry and colliders persist.
 var finish=Finish.new()
 var layer:=MeshInstance3D.new();layer.name="CivicFinish";layer.mesh=finish.build(id,r,top)
 layer.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
 holder.add_child(layer)
 finish_triangles+=finish.triangles
 finish_surfaces+=layer.mesh.get_surface_count()
