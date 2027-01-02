extends "res://scripts/aurora_luxid_art.gd"
## Original NÉVORAI velaria. Shared mesh-authoring math only; distinct
## anatomy: paired swept feather fans, mineral mantle, forked tail and crest.
## Four opaque vertex-coloured batches. No light, texture or extra shadow.
const BONE:=Color("#e5d6bd")
const SLATE:=Color("#354554")
const JADE:=Color("#447f82")
const MOSS:=Color("#8db3a2")
const EMBER:=Color("#e69e63")
var wing_left:MeshInstance3D
var wing_right:MeshInstance3D
var mantle:MeshInstance3D
var rudder:MeshInstance3D
var clock:=0.0
var flap:=0.0
var spread:=0.0
var fold:=0.0

func build_velaria(variant:bool)->void:
 coat=Color("#688da5") if variant else MOSS
 accent=Color("#c69b76") if variant else JADE
 material=StandardMaterial3D.new()
 material.vertex_color_use_as_albedo=true
 material.roughness=.82
 var s:=builder()
 # Streamlined body, distinct head and mineral collar.
 oval(s,Vector3(0,0,.03),Vector3(.112,.125,.235),coat,10,6)
 oval(s,Vector3(0,-.048,-.04),Vector3(.105,.091,.173),BONE,8,4)
 oval(s,Vector3(0,.056,-.205),Vector3(.099,.105,.126),coat,8,5)
 oval(s,Vector3(0,.038,-.306),Vector3(.052,.034,.084),SLATE,8,3)
 oval(s,Vector3(0,.146,-.17),Vector3(.043,.075,.08),accent,6,4,Basis(Vector3.RIGHT,-.36))
 for side:float in [-1.,1.]:
  oval(s,Vector3(side*.079,.085,-.261),Vector3(.026,.027,.035),SLATE,6,4)
  oval(s,Vector3(side*.092,.088,-.278),Vector3(.013,.014,.018),EMBER,6,3)
  oval(s,Vector3(side*.062,-.105,.09),Vector3(.025,.052,.039),SLATE,6,3)
  oval(s,Vector3(side*.063,-.146,.054),Vector3(.035,.021,.065),SLATE,6,3)
 for j in range(3):
  oval(s,Vector3(0,.118-j*.01,-.065+j*.085),Vector3(.053,.018,.044),accent,6,3)
 mantle=finish(s,"MineralMantle")
 # Thick tapered wing roots and articulated overlapping primary feathers.
 # Each feather has colour variation and a slightly swept living silhouette.
 for side:float in [-1.,1.]:
  s=builder()
  oval(s,Vector3(side*.13,0,.015),Vector3(.165,.043,.145),coat,8,4)
  for j in range(5):
   var f:=float(j)/4.0
   var length:=lerpf(.285,.153,f)
   var center:=Vector3(side*(.30+.005*j),-.008-.008*f,-.035+.09*j)
   var turn:=Basis(Vector3.UP,side*(.38+.12*f))
   var ink:=accent.lerp(SLATE,.24*f)
   oval(s,center,Vector3(length,.025,.057),ink,7,4,turn)
   oval(s,center+Vector3(side*length*.53,.003,.018),Vector3(length*.35,.017,.036),BONE.lerp(EMBER,.27*f),6,3,turn)
  var wing:=finish(s,"LeftFeatherFan" if side<0 else "RightFeatherFan")
  wing.position.x=side*.095
  if side<0:wing_left=wing
  else:wing_right=wing
 s=builder()
 for side:float in [-1.,1.]:
  oval(s,Vector3(side*.066,0,.12),Vector3(.066,.025,.17),accent,8,4,Basis(Vector3.UP,side*.26))
  oval(s,Vector3(side*.122,0,.235),Vector3(.044,.017,.09),BONE,6,3,Basis(Vector3.UP,side*.26))
 rudder=finish(s,"ForkedRudder");rudder.position.z=.205

func pose(dt:float,speed:float,perched:bool,alert:bool,paused:bool)->void:
 if paused:return
 clock+=dt
 spread=move_toward(spread,0.0 if perched else 1.0,dt*2.6)
 fold=lerpf(1.0,0.0,spread)
 flap=fposmod(flap+dt*TAU*(3.2 if alert else 2.5),TAU)
 var flutter:=sin(flap)*spread*(.36 if alert else .28)
 # When cruising, alternate a shallow glide with small live wing strokes.
 flutter*=lerpf(.28,1.0,.5+.5*sin(clock*1.5)) if speed>.8 else 1.0
 wing_left.rotation=Vector3(0,fold*1.42,-flutter-fold*.14)
 wing_right.rotation=Vector3(0,-fold*1.42,flutter+fold*.14)
 rudder.rotation.x=.08*sin(clock*2.8)*spread
 rudder.rotation.y=.11*sin(clock*1.6)*spread
 mantle.rotation.x=.025*sin(clock*1.8)
