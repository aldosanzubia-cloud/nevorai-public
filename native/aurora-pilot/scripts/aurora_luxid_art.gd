extends Node3D
## Original Aurora lúxido: long ears, tapered muzzle, four paws, feathered
## comet tail and coloured dorsal plates. Seven opaque mesh batches; no asset,
## texture, material service, light or additional shadow caster.
const SILVER:=Color("#a8c7bf")
const CREAM:=Color("#e9dbc1")
const INK:=Color("#26383e")
const TEAL:=Color("#479b94")
const COPPER:=Color("#b87953")
const GOLD:=Color("#f5bf67")
var parts:Array[MeshInstance3D]=[]
var legs:Array[MeshInstance3D]=[]
var origins:Array[Vector3]=[]
var torso:MeshInstance3D
var head:MeshInstance3D
var tail:MeshInstance3D
var triangles:=0
var surfaces:=0
var phase:=0.0
var elapsed:=0.0
var gait:=0.0
var coat:=SILVER
var accent:=TEAL
var material:StandardMaterial3D

func setup(wild:bool)->void:
 if wild:coat=Color("#b89975");accent=Color("#597a81")
 material=StandardMaterial3D.new()
 material.vertex_color_use_as_albedo=true
 material.roughness=.88
 var s:=builder()
 # Long torso, deeper chest, tapered rump, soft throat and flank markings.
 oval(s,Vector3(0,.48,.04),Vector3(.205,.225,.44),coat,10,6)
 oval(s,Vector3(0,.49,-.28),Vector3(.20,.235,.19),coat,8,5)
 oval(s,Vector3(0,.38,-.18),Vector3(.18,.13,.27),CREAM,8,4)
 oval(s,Vector3(0,.58,-.34),Vector3(.145,.15,.16),coat,8,4)
 for side:float in [-1.0,1.0]:
  for j in range(3):
   oval(s,Vector3(side*(.185-j*.012),.55,.03+j*.105),Vector3(.024,.045,.055),accent,6,3)
 for j in range(3):
  oval(s,Vector3(0,.694-j*.015,.02+j*.11),Vector3(.075,.026,.075),accent,6,3)
 torso=finish(s,"Coat")
 # Head wears almond eye sockets, separate muzzle and large angled ears.
 s=builder()
 oval(s,Vector3(0,.025,-.04),Vector3(.176,.172,.205),coat,10,6)
 oval(s,Vector3(0,-.035,-.195),Vector3(.113,.087,.16),CREAM,8,4)
 oval(s,Vector3(0,-.012,-.337),Vector3(.073,.043,.038),INK,8,3)
 for side:float in [-1.0,1.0]:
  var ear_basis:=Basis(Vector3.FORWARD,-side*.22)
  oval(s,Vector3(side*.12,.195,.035),Vector3(.079,.205,.057),coat,8,5,ear_basis)
  oval(s,Vector3(side*.135,.216,-.002),Vector3(.045,.145,.028),accent,6,4,ear_basis)
  oval(s,Vector3(side*.132,.042,-.145),Vector3(.047,.040,.055),INK,8,4)
  oval(s,Vector3(side*.143,.049,-.175),Vector3(.021,.024,.027),GOLD,6,3)
  oval(s,Vector3(side*.151,.06,-.192),Vector3(.008,.009,.01),CREAM,5,2)
 head=finish(s,"Head")
 head.position=Vector3(0,.66,-.385)
 # Tapered bushy tail is feather shaped, not a cylindrical rod.
 s=builder()
 oval(s,Vector3(0,.015,.13),Vector3(.095,.092,.18),coat,8,5)
 oval(s,Vector3(0,.07,.34),Vector3(.13,.115,.22),accent,8,5,Basis(Vector3.RIGHT,-.2))
 oval(s,Vector3(0,.145,.49),Vector3(.087,.087,.14),CREAM,8,4,Basis(Vector3.RIGHT,-.38))
 tail=finish(s,"CometTail")
 tail.position=Vector3(0,.48,.36)
 # Each leg is one authored batch, pivoted at the shoulder or haunch.
 for z:float in [-.27,.28]:
  for side:float in [-1.0,1.0]:
   s=builder()
   oval(s,Vector3(0,-.12,.015 if z>0 else 0),Vector3(.081,.17,.087),coat,8,4)
   oval(s,Vector3(0,-.29,.028 if z>0 else .006),Vector3(.055,.135,.053),CREAM,6,4)
   oval(s,Vector3(0,-.422,-.024),Vector3(.073,.046,.105),INK,8,4)
   var limb:=finish(s,"Paw"+str(legs.size()))
   limb.position=Vector3(side*.137,.48,z)
   legs.append(limb);origins.append(limb.position)

func builder()->SurfaceTool:
 var s:=SurfaceTool.new()
 s.begin(Mesh.PRIMITIVE_TRIANGLES);s.set_material(material)
 return s

# Ellipsoid latitudes, explicit smooth normals and nondegenerate pole fans.
func ring(r:int,j:int,segments:int,rings:int)->Vector3:
 var phi:=PI*float(r)/rings
 var theta:=TAU*float(j)/segments
 return Vector3(sin(phi)*cos(theta),cos(phi),sin(phi)*sin(theta))

func face(s:SurfaceTool,u:Vector3,v:Vector3,w:Vector3,center:Vector3,radii:Vector3,color:Color,basis:Basis)->void:
 var a:=center+basis*(u*radii);var b:=center+basis*(v*radii);var c:=center+basis*(w*radii)
 # Godot's outward front faces use clockwise winding.
 if (b-a).cross(c-a).dot(basis*(u+v+w))>0:
  var swap:=v;v=w;w=swap
 for p in [u,v,w]:
  s.set_color(color)
  s.set_normal((basis*(p/radii)).normalized())
  s.add_vertex(center+basis*(p*radii))

func oval(s:SurfaceTool,center:Vector3,radii:Vector3,color:Color,segments:int,rings:int,basis:=Basis.IDENTITY)->void:
 for j in range(segments):
  face(s,Vector3.UP,ring(1,j,segments,rings),ring(1,j+1,segments,rings),center,radii,color,basis)
  for i in range(1,rings-1):
   var a:=ring(i,j,segments,rings);var b:=ring(i+1,j,segments,rings)
   var c:=ring(i+1,j+1,segments,rings);var d:=ring(i,j+1,segments,rings)
   face(s,a,b,c,center,radii,color,basis)
   face(s,a,c,d,center,radii,color,basis)
  face(s,Vector3.DOWN,ring(rings-1,j+1,segments,rings),ring(rings-1,j,segments,rings),center,radii,color,basis)

func finish(s:SurfaceTool,label:String)->MeshInstance3D:
 s.index()
 var m:=MeshInstance3D.new()
 m.name=label;m.mesh=s.commit()
 m.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
 add_child(m)
 parts.append(m)
 var arr:=m.mesh.surface_get_arrays(0)
 triangles+=int(arr[Mesh.ARRAY_INDEX].size()/3);surfaces+=1
 return m

func animate(dt:float,speed:float,near_player:bool,paused:bool)->void:
 if paused:return
 elapsed+=dt
 phase=fposmod(phase+speed*dt*TAU/.64,TAU)
 gait=move_toward(gait,clampf(speed/.8,0.0,1.0),dt*7.0)
 torso.position.y=.013*sin(elapsed*2.6)+.014*gait*(1.0-cos(phase*2.0))
 head.position.y=.66+torso.position.y
 head.rotation.x=.04*sin(elapsed*1.4)+.04*gait*sin(phase)
 tail.rotation.y=(.26+(.20 if near_player else 0.0))*sin(elapsed*2.9+phase*.25)
 tail.rotation.x=.07*sin(elapsed*1.6)
 for i in range(4):
  var angle:=phase+(PI if i in [1,2] else 0.0)
  var lift:=maxf(0.0,sin(angle))*.055*gait
  legs[i].position=origins[i]+Vector3(0,lift,0)
  legs[i].rotation.x=sin(angle)*.27*gait
