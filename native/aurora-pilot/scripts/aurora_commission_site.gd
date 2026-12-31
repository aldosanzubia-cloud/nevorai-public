extends Node3D
## One bounded public pavilion. Created only after the player orders.
const State=preload("res://scripts/synthetic_state.gd")
var finished:=false
var installed:=0
var triangle_count:=0
var surface_count:=0
var collision_count:=0
var ground:Node3D
var marker:Label3D
var foundation:MeshInstance3D
var frame:MeshInstance3D
var roof:MeshInstance3D
var body:StaticBody3D
func setup(district:Node3D)->void:
 ground=district
 name="PavilionCommission"
 position=Vector3(State.COMMISSION_LOT.x,ground.ground_height(State.COMMISSION_LOT.x,State.COMMISSION_LOT.y),State.COMMISSION_LOT.y)
 marker=Label3D.new();marker.text="PABELLÓN · Obra encargada"
 marker.position=Vector3(0,2.75,0);marker.font_size=36;marker.pixel_size=.004;marker.outline_size=6;marker.billboard=BaseMaterial3D.BILLBOARD_ENABLED;add_child(marker)
func material(color:Color)->StandardMaterial3D:
 var m:=StandardMaterial3D.new();m.albedo_color=color;m.roughness=.84;m.vertex_color_use_as_albedo=true;return m
func face(s:SurfaceTool,a:Vector3,b:Vector3,c:Vector3,d:Vector3,n:Vector3,tint:Color)->void:
 var u:=a.distance_to(b)/1.2
 var v:=b.distance_to(c)/1.2
 for pair in [[a,Vector2.ZERO],[b,Vector2(u,0)],[c,Vector2(u,v)],[a,Vector2.ZERO],[c,Vector2(u,v)],[d,Vector2(0,v)]]:
  s.set_normal(n);s.set_color(tint);s.set_uv(pair[1]);s.add_vertex(pair[0])
 triangle_count+=2
func block(s:SurfaceTool,p:Vector3,size_:Vector3,tint:Color)->void:
 var h:=size_*.5
 var a:=p+Vector3(-h.x,-h.y,-h.z);var b:=p+Vector3(h.x,-h.y,-h.z)
 var c:=p+Vector3(h.x,h.y,-h.z);var d:=p+Vector3(-h.x,h.y,-h.z)
 var e:=p+Vector3(-h.x,-h.y,h.z);var f:=p+Vector3(h.x,-h.y,h.z)
 var g:=p+Vector3(h.x,h.y,h.z);var j:=p+Vector3(-h.x,h.y,h.z)
 face(s,a,b,c,d,Vector3.FORWARD,tint);face(s,f,e,j,g,Vector3.BACK,tint)
 face(s,e,a,d,j,Vector3.LEFT,tint);face(s,b,f,g,c,Vector3.RIGHT,tint)
 face(s,d,c,g,j,Vector3.UP,tint);face(s,e,f,b,a,Vector3.DOWN,tint)
func batch(stem:="")->SurfaceTool:
 var m:=material(Color.WHITE)
 if not stem.is_empty():
  m.albedo_texture=load("res://assets/scans/"+stem+"-color.jpg")
  m.normal_enabled=true
  m.normal_texture=load("res://assets/scans/"+stem+("-normal.webp" if stem=="concrete_pavement_02" else "-normal.png"))
  m.normal_scale=.35
  m.texture_filter=BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
 var s:=SurfaceTool.new();s.begin(Mesh.PRIMITIVE_TRIANGLES);s.set_material(m);return s
func add_batch(s:SurfaceTool,label:String)->MeshInstance3D:
 s.generate_tangents()
 var n:=MeshInstance3D.new();n.name=label;n.mesh=s.commit();n.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF;add_child(n);surface_count+=1;return n
func add_solid(p:Vector3,size_:Vector3)->void:
 var c:=CollisionShape3D.new();var shape:=BoxShape3D.new();shape.size=size_;c.shape=shape;c.position=p;body.add_child(c);collision_count+=1
func build_foundation()->void:
 var s:=batch("concrete_pavement_02")
 # Flat mineral pavers flush with ground; no raised trip edge or hidden blocker.
 # The validated site lies within 1.23 cm elevation variation.
 block(s,Vector3(0,-.015,0),Vector3(3.2,.065,2.7),Color("#d9d5c9"))
 for x in [-1.38,1.38]:
  for z in [-1.08,1.08]:
   block(s,Vector3(x,.015,z),Vector3(.32,.065,.32),Color("#b8b2a3"))
 foundation=add_batch(s,"StonePlinth")
func build_roof()->void:
 var s:=batch("wood_floor")
 body=StaticBody3D.new();body.name="PavilionSolid";body.collision_layer=1;body.collision_mask=2;add_child(body)
 for x in [-1.38,1.38]:
  for z in [-1.08,1.08]:
   block(s,Vector3(x,1.09,z),Vector3(.16,2.18,.16),Color("#c5b29a"))
   add_solid(Vector3(x,1.09,z),Vector3(.16,2.18,.16))
 for z in [-1.08,1.08]:
  block(s,Vector3(0,2.12,z),Vector3(2.93,.14,.14),Color("#d9c29e"))
 for x in [-1.38,1.38]:
  block(s,Vector3(x,2.12,0),Vector3(.14,.14,2.31),Color("#d9c29e"))
 frame=add_batch(s,"TimberFrame")
 var r:=batch()
 for za in [-.9,0,.9]:
  block(r,Vector3(0,2.27,za),Vector3(3.45,.14,.91),Color("#508979"))
 block(r,Vector3(0,2.35,0),Vector3(3.48,.06,.12),Color("#b19a6c"))
 roof=add_batch(r,"PatinatedRoof")
 add_solid(Vector3(0,2.27,0),Vector3(3.45,.14,2.71))
func sync(row:Dictionary)->void:
 if row.installed>=1 and installed==0:
  build_foundation()
  installed=1
 if row.installed==2 and not finished:
  build_roof()
  installed=2
  finished=true
 marker.text={"ordered":"PABELLÓN · Material en tránsito","foundation":"PABELLÓN · Base terminada","roof_loaded":"PABELLÓN · Cubierta en camino","complete":"PABELLÓN DEL MIRADOR"}.get(row.stage,"")

func covered(pos:Vector3)->bool:
 if not finished:return false
 var p:=pos-global_position
 return absf(p.x)<1.58 and absf(p.z)<1.22 and p.y>=-.12 and p.y<2.10
