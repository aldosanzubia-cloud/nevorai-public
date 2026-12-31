extends Node3D
## Clinic medical art: a single batched opaque mesh, original visual details
## placed within existing furniture footprints. No colliders, no extra lights.
const FLOOR:=.1858549304
const WHITE:=Color(.79,.89,.87)
const AQUA:=Color(.19,.65,.58)
const DARK:=Color(.075,.15,.19)
const STEEL:=Color(.23,.32,.35)
const AMBER:=Color(.94,.67,.29)
const INK:=Color(.045,.12,.15)
var triangles:=0
var st:SurfaceTool

func setup()->void:
 st=SurfaceTool.new()
 st.begin(Mesh.PRIMITIVE_TRIANGLES)
 var mat:=StandardMaterial3D.new()
 mat.vertex_color_use_as_albedo=true
 mat.roughness=.76
 mat.cull_mode=BaseMaterial3D.CULL_DISABLED
 st.set_material(mat)
 # The west-facing reception counter receives a clean ivory inset and a
 # turquoise institutional fascia, millimetres ahead of its existing face.
 cuboid(Vector3(9.254,FLOOR+.61,33.30),Vector3(.016,.69,1.77),WHITE)
 cuboid(Vector3(9.243,FLOOR+.63,33.30),Vector3(.010,.58,1.65),DARK)
 cuboid(Vector3(9.234,FLOOR+.63,32.71),Vector3(.006,.45,.43),AQUA)
 # Medical plus, ivory bright but not emissive. No extra light.
 cuboid(Vector3(9.226,FLOOR+.63,32.71),Vector3(.006,.29,.09),WHITE)
 cuboid(Vector3(9.223,FLOOR+.63,32.71),Vector3(.006,.09,.28),WHITE)
 cuboid(Vector3(9.235,FLOOR+.36,33.30),Vector3(.006,.036,1.66),AQUA)
 # Reception worktop tray and two sculpted supply cartridges.
 cuboid(Vector3(9.60,FLOOR+1.096,33.71),Vector3(.56,.032,.79),WHITE)
 cuboid(Vector3(9.60,FLOOR+1.13,33.71),Vector3(.50,.034,.70),STEEL)
 cuboid(Vector3(9.48,FLOOR+1.18,33.57),Vector3(.20,.12,.19),WHITE)
 cuboid(Vector3(9.48,FLOOR+1.24,33.57),Vector3(.17,.016,.16),AQUA)
 cuboid(Vector3(9.68,FLOOR+1.18,33.85),Vector3(.19,.12,.24),WHITE)
 cuboid(Vector3(9.68,FLOOR+1.24,33.85),Vector3(.16,.016,.20),AMBER)
 # Upgrade existing monitor's west face. Display is abstract, static
 # decorative diagnostics, not a real-time health claim or extra menu.
 cuboid(Vector3(9.442,1.58,32.82),Vector3(.012,.20,.57),INK)
 for z in [32.59,32.73,32.87,33.01]:
  cuboid(Vector3(9.432,1.60,z),Vector3(.006,.12,.003),Color(.15,.33,.34))
 for y in [1.53,1.58,1.63]:
  cuboid(Vector3(9.431,y,32.82),Vector3(.006,.003,.47),Color(.15,.33,.34))
 var line:=[Vector2(32.58,1.58),Vector2(32.68,1.58),Vector2(32.73,1.61),Vector2(32.77,1.55),Vector2(32.83,1.66),Vector2(32.88,1.54),Vector2(32.93,1.59),Vector2(33.03,1.59)]
 for i in range(line.size()-1):line_west(line[i],line[i+1],.009,9.426,AQUA.lightened(.35))
 # Cabinet south aisle side: brushed-front storage and drawer handles.
 cuboid(Vector3(11.525,FLOOR+.63,34.746),Vector3(1.12,.88,.010),STEEL)
 for i in range(3):
  var y:=FLOOR+.32+float(i)*.29
  cuboid(Vector3(11.525,y,34.737),Vector3(1.04,.25,.010),WHITE)
  cuboid(Vector3(11.525,y+.02,34.727),Vector3(.28,.025,.012),AQUA)
 # Existing exam-bed mattress gets a subtle folded cover, not new furniture.
 cuboid(Vector3(11.01,1.112,31.50),Vector3(.66,.024,.98),WHITE)
 cuboid(Vector3(11.03,1.128,31.50),Vector3(.045,.008,.96),AQUA)
 # Ground-level approach stripe and framed consultation position.
 # The height offset is 8mm; it neither modifies the actual floor nor
 # changes pathfinding. No collision or reward here.
 var c:=Vector3(8.60,FLOOR+.008,33.3)
 for z in [-.39,.39]:
  cuboid(c+Vector3(0,0,z),Vector3(.65,.008,.045),AQUA)
 for x in [-.32,.32]:
  cuboid(c+Vector3(x,0,0),Vector3(.045,.008,.80),AQUA)
 var mesh:=MeshInstance3D.new()
 mesh.name="ClinicMedicalArt"
 mesh.mesh=st.commit()
 mesh.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
 add_child(mesh)
 var label:=Label3D.new()
 label.name="ClinicReceptionSign"
 label.text="ATENCIÓN\nCLÍNICA"
 label.position=Vector3(9.220,FLOOR+.63,33.51)
 label.rotation.y=-PI*.5
 label.pixel_size=.0033
 label.font_size=52
 label.outline_size=4
 label.modulate=Color(.94,1.0,.98)
 label.billboard=BaseMaterial3D.BILLBOARD_DISABLED
 add_child(label)

func tri(a:Vector3,b:Vector3,c:Vector3,color:Color,normal:Vector3)->void:
 for v in [a,b,c]:
  st.set_color(color);st.set_normal(normal);st.add_vertex(v)
 triangles+=1

func quad(a:Vector3,b:Vector3,c:Vector3,d:Vector3,color:Color,normal:Vector3)->void:
 tri(a,b,c,color,normal);tri(a,c,d,color,normal)

func cuboid(c:Vector3,s:Vector3,color:Color)->void:
 var x:=s.x*.5;var y:=s.y*.5;var z:=s.z*.5
 var a:=c+Vector3(-x,-y,-z);var b:=c+Vector3(x,-y,-z)
 var d:=c+Vector3(-x,-y,z);var e:=c+Vector3(-x,y,-z)
 var f:=c+Vector3(x,y,-z);var g:=c+Vector3(x,y,z)
 var h:=c+Vector3(-x,y,z);var q:=c+Vector3(x,-y,z)
 quad(a,d,h,e,color.darkened(.07),Vector3.LEFT)
 quad(b,f,g,q,color.darkened(.12),Vector3.RIGHT)
 quad(a,e,f,b,color.darkened(.14),Vector3.FORWARD)
 quad(d,q,g,h,color.darkened(.05),Vector3.BACK)
 quad(e,h,g,f,color,Vector3.UP)
 quad(a,b,q,d,color.darkened(.17),Vector3.DOWN)

func line_west(a:Vector2,b:Vector2,width:float,x:float,color:Color)->void:
 var n:=Vector2(-(b-a).y,(b-a).x).normalized()*width*.5
 var p:=a+n;var q:=b+n;var r:=b-n;var s:=a-n
 quad(Vector3(x,p.y,p.x),Vector3(x,q.y,q.x),Vector3(x,r.y,r.x),Vector3(x,s.y,s.x),color,Vector3.LEFT)
