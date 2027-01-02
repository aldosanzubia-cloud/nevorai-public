extends Node3D
## Original low-floor bidirectional civil shuttle. No exterior provider assets.
## 2 opaque material batches plus 4 low-poly rolling wheels; no new lights.
const ALBA:=Color("#e3d6ae")
const TEAL:=Color("#387b79")
const COPPER:=Color("#b58251")
const DARK:=Color("#30474a")
const GLASS:=Color("#365c68")
const WHEEL_R:=.24
var triangles:=0
var surfaces:=0
var wheels:Array[Node3D]=[]
var names:Array[Label3D]=[]
var wheel_angle:=0.0
var finish:SurfaceTool
var glass:SurfaceTool

func _ready()->void:
 name="AlbaCivilShuttleArt"
 var metal:=StandardMaterial3D.new();metal.vertex_color_use_as_albedo=true;metal.roughness=.55;metal.metallic=.15
 var window:=StandardMaterial3D.new();window.vertex_color_use_as_albedo=true;window.roughness=.27;window.metallic=.26
 finish=batch(metal);glass=batch(window)
 # Low mineral-colored cabin with clipped corners and two symmetric ends.
 prism(finish,.50,.99,.27,.55,.14,TEAL)
 prism(finish,.52,.93,.55,.83,.14,ALBA)
 prism(finish,.50,.87,1.37,1.48,.15,ALBA)
 prism(finish,.48,.85,1.48,1.53,.12,COPPER)
 # Dark sill and four upright cream corner pillars.
 for side in [-1,1]:
  for end in [-1,1]:
   box(finish,Vector3(side*.43,1.08,end*.70),Vector3(.13,.52,.14),ALBA)
   box(finish,Vector3(side*.45,.40,end*.76),Vector3(.15,.18,.35),DARK)
  box(finish,Vector3(side*.51,.68,0),Vector3(.024,.10,1.49),COPPER)
  box(finish,Vector3(side*.496,1.09,0),Vector3(.075,.46,.10),ALBA)
  # Four side windows, inset within the frame; door in center.
  for z in [-.35,.35]:
   box(glass,Vector3(side*.504,1.105,z),Vector3(.024,.43,.59),GLASS)
   box(finish,Vector3(side*.535,.60,z),Vector3(.022,.11,.43),TEAL)
  box(finish,Vector3(side*.535,.77,0),Vector3(.023,.20,.04),DARK)
  var label:=Label3D.new();label.text="ALBA";label.position=Vector3(side*.551,.698,.42)
  label.rotation.y=side*PI/2;label.font_size=28;label.pixel_size=.0023
  label.modulate=Color("#f8e7b5");label.outline_size=2;label.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
  add_child(label);names.append(label)
 for end in [-1,1]:
  box(glass,Vector3(0,1.105,end*.846),Vector3(.78,.43,.034),GLASS)
  box(finish,Vector3(0,.685,end*.92),Vector3(.74,.07,.035),COPPER)
  box(finish,Vector3(0,.36,end*.996),Vector3(.73,.12,.04),DARK)
  for x in [-.32,.32]:
   box(finish,Vector3(x,.57,end*.945),Vector3(.17,.10,.045),Color("#fff0bd"))
   box(finish,Vector3(x,.75,end*.929),Vector3(.10,.045,.035),Color("#d3a565"))
 _commit(finish,"CabinMineralAndCopper")
 _commit(glass,"OpaqueTealWindows",false)
 for side in [-1,1]:
  for end in [-1,1]:
   var pivot:=Node3D.new();pivot.position=Vector3(side*.45,.24,end*.65);add_child(pivot);wheels.append(pivot)
   var s:=batch(metal);wheel(s)
   var mesh:=MeshInstance3D.new();mesh.mesh=s.commit();mesh.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
   pivot.add_child(mesh);surfaces+=1

func batch(m:Material)->SurfaceTool:
 var s:=SurfaceTool.new();s.begin(Mesh.PRIMITIVE_TRIANGLES);s.set_material(m);return s
func tri(s:SurfaceTool,a:Vector3,b:Vector3,c:Vector3,hint:Vector3,color:Color)->void:
 var n:Vector3=(b-a).cross(c-a).normalized()
 if n.length_squared()<.5:return
 var points:Array[Vector3]=[a,c,b]
 if n.dot(hint)<0:n=-n;points=[a,b,c]
 for p in points:s.set_normal(n);s.set_color(color);s.add_vertex(p)
 triangles+=1
func quad(s:SurfaceTool,a:Vector3,b:Vector3,c:Vector3,d:Vector3,hint:Vector3,color:Color)->void:
 tri(s,a,b,c,hint,color);tri(s,a,c,d,hint,color)
func prism(s:SurfaceTool,x:float,z:float,y0:float,y1:float,cut:float,color:Color)->void:
 var rim:Array[Vector2]=[Vector2(-x+cut,-z),Vector2(x-cut,-z),Vector2(x,-z+cut),Vector2(x,z-cut),Vector2(x-cut,z),Vector2(-x+cut,z),Vector2(-x,z-cut),Vector2(-x,-z+cut)]
 for i in range(rim.size()):
  var a:=rim[i];var b:=rim[(i+1)%rim.size()]
  var p0:=Vector3(a.x,y0,a.y);var p1:=Vector3(b.x,y0,b.y);var q1:=Vector3(b.x,y1,b.y);var q0:=Vector3(a.x,y1,a.y)
  var normal:=Vector3(a.x+b.x,0,a.y+b.y).normalized()
  quad(s,p0,p1,q1,q0,normal,color)
  tri(s,Vector3(0,y1,0),q0,q1,Vector3.UP,color.lightened(.055))
  tri(s,Vector3(0,y0,0),p0,p1,Vector3.DOWN,color.darkened(.10))
func box(s:SurfaceTool,p:Vector3,size:Vector3,c:Color)->void:
 var h:=size*.5
 var a:=p+Vector3(-h.x,-h.y,-h.z);var b:=p+Vector3(h.x,-h.y,-h.z)
 var cc:=p+Vector3(h.x,h.y,-h.z);var d:=p+Vector3(-h.x,h.y,-h.z)
 var e:=p+Vector3(-h.x,-h.y,h.z);var f:=p+Vector3(h.x,-h.y,h.z)
 var g:=p+Vector3(h.x,h.y,h.z);var j:=p+Vector3(-h.x,h.y,h.z)
 quad(s,a,b,cc,d,Vector3.FORWARD,c);quad(s,e,f,g,j,Vector3.BACK,c)
 quad(s,a,e,j,d,Vector3.LEFT,c);quad(s,b,f,g,cc,Vector3.RIGHT,c)
 quad(s,d,cc,g,j,Vector3.UP,c.lightened(.05));quad(s,a,b,f,e,Vector3.DOWN,c.darkened(.1))
func wheel(s:SurfaceTool)->void:
 # Twelve segments, dark tread and concentric metal hubs in a single mesh.
 for i in range(12):
  var a:=TAU*i/12.;var b:=TAU*(i+1)/12.
  var u:=Vector3(0,cos(a),sin(a));var v:=Vector3(0,cos(b),sin(b))
  quad(s,u*WHEEL_R+Vector3.LEFT*.11,v*WHEEL_R+Vector3.LEFT*.11,v*WHEEL_R+Vector3.RIGHT*.11,u*WHEEL_R+Vector3.RIGHT*.11,(u+v).normalized(),Color("#273134"))
  for side in [-1,1]:
   var p:=Vector3(side*.11,0,0);var n:=Vector3(side,0,0)
   quad(s,p+u*WHEEL_R,p+v*WHEEL_R,p+v*.145,p+u*.145,n,Color("#384245"))
   quad(s,p+u*.145,p+v*.145,p+v*.072,p+u*.072,n,Color("#9fada7"))
   tri(s,p,p+u*.072,p+v*.072,n,COPPER)
func _commit(s:SurfaceTool,title:String,shadow:=true)->void:
 var mesh:=MeshInstance3D.new();mesh.name=title;mesh.mesh=s.commit()
 mesh.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_ON if shadow else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
 add_child(mesh);surfaces+=1
func update_motion(signed_metres:float,observer:Vector3)->void:
 wheel_angle=fposmod(wheel_angle+signed_metres/WHEEL_R,TAU)
 var close:=observer.distance_to(global_position)<14.
 if close and absf(signed_metres)>.0001:
  for pivot in wheels:pivot.rotation.x=wheel_angle
 for n in names:
  if n.visible!=close:n.visible=close
