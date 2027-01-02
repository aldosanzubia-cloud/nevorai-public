extends Node3D
## Native airborne wildlife: two different individuals, independent bounded
## circuits, short ground rests and a brief retreat when a player approaches.
## No ownership, input, interaction prompt, physical blocker or persistence.
const Art=preload("res://scripts/aurora_velaria_art.gd")
const FIELD:=Rect2(-15.0,24.0,7.0,10.0)
const ROOSTS:=[Vector2(-13.6,25.8),Vector2(-13.9,30.0)]
const RADII:=[Vector2(1.0,1.20),Vector2(.78,.95)]
var identity:=""
var avatar:CharacterBody3D
var terrain:Node3D
var art:Node3D
var label:Label3D
var roost:=Vector2.ZERO
var radius:=Vector2.ZERO
var phase:=0.0
var elapsed:=0.0
var timer:=0.0
var mode:="Descansa"
var alerted:=false
var reaction_count:=0
var circuit_count:=0
var rest_count:=0
var travelled:=0.0
var heading:=0.0
var speed:=0.0
var index:=0
var rest_y:=0.0
var height:=0.0
var blocked_steps:=0
var ground_corners:=PackedFloat32Array()

func setup(player:CharacterBody3D,ground:Node3D,n:int)->bool:
 if not ground.matched_context:return false
 avatar=player;terrain=ground;index=n
 identity="Auria" if n==0 else "Senda"
 name=identity
 roost=ROOSTS[n];radius=RADII[n];phase=PI if n else 0.0
 # Cache a local four-corner support plane once. The authored meadow
 # is gently graded, and the saved crater is on the other side of Aurora.
 # Refuse to spawn if the actual context is no longer close to that surface.
 for corner in [Vector2(-1,-1),Vector2(1,-1),Vector2(-1,1),Vector2(1,1)]:
  var p:Vector2=roost+corner*radius
  ground_corners.append(terrain.ground_height(p.x,p.y))
 for dx in [-1.0,0.0,1.0]:
  for dz in [-1.0,0.0,1.0]:
   var p:=roost+Vector2(dx,dz)*radius
   if absf(ground_at(p)-terrain.ground_height(p.x,p.y))>.015:return false
 rest_y=ground_at(roost)+.167
 height=.167
 global_position=Vector3(roost.x,rest_y,roost.y)
 art=Art.new();add_child(art);art.build_velaria(n==1)
 art.pose(.5,0,true,false,false)
 label=Label3D.new();label.name="VelariaName";label.text=identity+" · Velaria"
 label.position.y=.34;label.billboard=BaseMaterial3D.BILLBOARD_ENABLED
 label.font_size=24;label.pixel_size=.0035;label.outline_size=3
 label.modulate=Color("#f0d9ae");label.visible=false;add_child(label)
 timer=1.6+float(n)*2.4
 return true

func point()->Vector2:return Vector2(global_position.x,global_position.z)
func player_distance()->float:return point().distance_to(Vector2(avatar.global_position.x,avatar.global_position.z))
func ground_at(p:Vector2)->float:
 var uv:Vector2=((p-roost)/radius+Vector2.ONE)*.5
 uv=uv.clamp(Vector2.ZERO,Vector2.ONE)
 return lerpf(lerpf(ground_corners[0],ground_corners[1],uv.x),lerpf(ground_corners[2],ground_corners[3],uv.x),uv.y)
func flight_target()->Vector3:
 var p:=roost+Vector2(cos(phase),sin(phase))*radius
 var y:=ground_at(p)+1.48+float(index)*.34+.13*sin(phase*2.0)
 return Vector3(p.x,y,p.y)

func step(dt:float,suspended:bool,raining:bool)->void:
 if suspended:
  label.visible=false
  return
 var before:=global_position
 var distance:=player_distance()
 var threat:=distance<1.4 and absf(avatar.global_position.y-global_position.y)<1.9
 if threat and not alerted:
  alerted=true;reaction_count+=1
 if distance>2.4:alerted=false
 elapsed+=dt
 timer-=dt
 # Flight remains local even when approached: no chase or enticement.
 # Rain causes an independent landing rather than an endless orbit.
 if mode=="Descansa" and ((timer<=0.0 and not raining) or (threat and not raining)):
  mode="Despega";timer=0.0
 elif mode=="Vuela" and (raining or (timer<=0.0 and not threat)):
  mode="Aterriza";timer=0.0
 elif mode=="Aterriza" and threat and not raining:
  mode="Despega";timer=0.0
 var goal:=Vector3(roost.x,rest_y,roost.y)
 if mode=="Despega":
  goal.y=ground_at(roost)+maxf(1.48+float(index)*.34,1.8 if alerted else 0.0)
 elif mode=="Vuela":
  var old:=phase
  phase=fposmod(phase+dt*(1.34 if alerted else .76),TAU)
  if phase<old:circuit_count+=1
  goal=flight_target()
  if alerted:goal.y+=.33
 elif mode=="Aterriza":
  # First return above the roost, then lower vertically onto its real ground.
  if point().distance_to(roost)>.08:goal.y=maxf(global_position.y,ground_at(roost)+1.2)
 var delta:=goal-global_position
 var cap:=1.85 if alerted else 1.35
 if mode=="Descansa":cap=.45
 if delta.length()>.001:
  var next:=global_position+delta.limit_length(cap*dt)
  if FIELD.has_point(Vector2(next.x,next.z)):
   global_position=next
  else:blocked_steps+=1
 if mode=="Despega" and global_position.distance_to(goal)<.05:
  mode="Vuela";timer=11.0
 if mode=="Aterriza" and global_position.distance_to(Vector3(roost.x,rest_y,roost.y))<.021:
  mode="Descansa";timer=4.5+float(index);rest_count+=1
 var motion:=global_position-before
 travelled+=motion.length();speed=motion.length()/maxf(dt,.001)
 height=global_position.y-ground_at(point())
 var flat:=Vector2(motion.x,motion.z)
 if flat.length()>.0001:heading=lerp_angle(heading,atan2(-flat.x,-flat.y),minf(dt*7.,1.))
 art.rotation.y=heading
 art.pose(dt,speed,mode=="Descansa",alerted,false)
 label.visible=distance<3.2 and absf(avatar.global_position.y-global_position.y)<2.5
 var text:=identity+" · Velaria\n"+("Alerta" if alerted else mode)
 if label.text!=text:label.text=text
