extends Node3D
## Optional fictional local weather observation; session-only, no damage.
## Visual-only physical footprint, no collision, force, damage, reward or save.
const A:=Vector2(-9.5,-17.8)
const B:=Vector2(-7.5,-15.5)
const OBSERVE:=Vector2(-1.0,-16.2)
const REFUGE:=Vector2(-20.25,-2.05)
const OBS_ACTION:="Observar tornado"
const REFUGE_ACTION:="Iniciar en refugio"
const CANCEL_ACTION:="Cancelar tornado"
const ACTIONS:=[OBS_ACTION,REFUGE_ACTION,CANCEL_ACTION]
const WARNING:=9.0
const WAIT_LIMIT:=20.0
const CLIMAX:=12.0
const AFTERMATH:=10.0
const RISK:=3.15
const HEIGHT:=9.3
const DUST_COUNT:=24
var terrain:Node3D
var hall:Node3D
var setup_seconds:=.70
var attempted_validation:=false
var choice:=""
var successful:=false
var completed_runs:=0
var result_seconds:=0.
var cloud:MeshInstance3D
var cloud_mat:StandardMaterial3D
var shelter_notice:Label3D
var observer_ground_y:=0.
var phase:="idle"
var elapsed:=0.0
var total:=0.0
var intensity:=0.0
var reduced_motion:=false
var paused_for_priority:=false
var route_valid:=false
var clearance_checks:=0
var hazard:Vector2=A
var exposed_seconds:=0.0
var sheltered_seconds:=0.0
var safe_seconds:=0.0
var stops:=0
var art:Node3D
var shell:MeshInstance3D
var ribbons:MeshInstance3D
var dust:MultiMeshInstance3D
var wake:MeshInstance3D
var warning_trace:MeshInstance3D
var warning_mat:StandardMaterial3D
var wake_mat:StandardMaterial3D
var shell_mat:StandardMaterial3D
var ribbon_mat:StandardMaterial3D
var dust_mat:StandardMaterial3D
var triangles:=0
var visible_dust:=0
var notice:Label3D
var last_message:=""
var visual_tick:=0.0

func setup(ground:Node3D,station:Node3D)->bool:
 if not is_instance_valid(ground) or not ground.matched_context or not is_instance_valid(station) or not station.enabled:return false
 terrain=ground;hall=station;name="AuroraTornadoEvent"
 art=Node3D.new();art.name="TransientFunnel";add_child(art)
 shell_mat=material(Color(.56,.60,.64,.88),true)
 shell_mat.cull_mode=BaseMaterial3D.CULL_BACK
 cloud_mat=material(Color(.59,.62,.65,.65),true)
 cloud_mat.cull_mode=BaseMaterial3D.CULL_BACK
 ribbon_mat=material(Color(.68,.71,.73,.38),true)
 dust_mat=material(Color(.73,.64,.50,.49),true)
 wake_mat=material(Color(.47,.42,.34,.22),true)
 warning_mat=material(Color(.77,.63,.36,.58),true)
 warning_mat.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
 build_funnel()
 build_cloud()
 build_dust()
 build_wake()
 build_warning()
 notice=Label3D.new();notice.text="OBSERVACIÓN · Viento de Aurora";notice.font_size=26;notice.outline_size=5;notice.pixel_size=.0048
 notice.billboard=BaseMaterial3D.BILLBOARD_ENABLED;notice.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
 notice.position=ground_at(OBSERVE,1.8);add_child(notice)
 observer_ground_y=ground_at(OBSERVE).y
 shelter_notice=Label3D.new();shelter_notice.text="REFUGIO · Viento de Aurora";shelter_notice.font_size=25;shelter_notice.pixel_size=.0042
 shelter_notice.outline_size=5;shelter_notice.billboard=BaseMaterial3D.BILLBOARD_ENABLED;shelter_notice.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
 shelter_notice.position=Vector3(REFUGE.x,hall.HALL_CENTER.y+hall.FLOOR+1.65,REFUGE.y);add_child(shelter_notice)
 notice.visible=false;shelter_notice.visible=false
 art.visible=false;wake.visible=false;warning_trace.visible=false
 return true

func ground_at(p:Vector2,offset:=0.)->Vector3:
 return Vector3(p.x,terrain.ground_height(p.x,p.y)+offset,p.y)

func material(col:Color,translucent:bool)->StandardMaterial3D:
 var m:=StandardMaterial3D.new()
 m.albedo_color=col;m.vertex_color_use_as_albedo=true;m.roughness=1.;m.metallic=0.0
 m.cull_mode=BaseMaterial3D.CULL_DISABLED
 if translucent:m.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA
 return m

func add_tri(st:SurfaceTool,a:Vector3,b:Vector3,c:Vector3,col:Color)->void:
 var n:Vector3=(c-a).cross(b-a).normalized()
 for v in [a,b,c]:
  st.set_normal(n);st.set_color(col);st.add_vertex(v)
 triangles+=1

func mesh_node(st:SurfaceTool,m:Material,n:String,owner:Node3D)->MeshInstance3D:
 var v:=MeshInstance3D.new();v.mesh=st.commit();v.material_override=m;v.name=n
 v.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF;owner.add_child(v)
 return v

# Curved visible column. Broad cap, narrow irregular foot, continuous twisting
# corrugations, layered helix strips; no particle explosion or flashing light.
func profile(t:float)->float:
 return .38+2.47*pow(clampf(t,0.,1.),1.55)+.21*sin(t*PI)
func funnel_point(t:float,a:float,radius_scale:=1.0)->Vector3:
 var r:=profile(t)*(1.0+.11*sin(a*3.-t*8.)+.065*cos(a*5.+t*9.))*radius_scale
 return Vector3(.60*sin(t*2.8)+r*cos(a),t*HEIGHT,.38*sin(t*4.2)+r*sin(a))
func cloud_vertex(st:SurfaceTool,t:float,a:float)->void:
 var slope:=(2.42*1.62*pow(clampf(t,.001,1.),.62)+.20*PI*cos(t*PI))/HEIGHT
 var normal:=Vector3(cos(a),-slope,sin(a)).normalized()
 var band:=sin(a*3.-t*8.1)+.36*sin(a*5.+t*9.3)
 var shade:=clampf(.82+.073*band+.035*cos(t*TAU*2.0),.68,.97)
 var tint:=Color(shade,shade*.99,shade*.98).lerp(Color(.75,.83,.89),t*.34)
 tint.a=.55+.42*smoothstep(.02,.32,t)*(1.-.65*smoothstep(.72,1.,t))
 st.set_normal(normal);st.set_color(tint);st.add_vertex(funnel_point(t,a))
func cloud_triangle(st:SurfaceTool,a:Vector2,b:Vector2,c:Vector2)->void:
 for p in [a,b,c]:cloud_vertex(st,p.x,p.y)
 triangles+=1
func build_funnel()->void:
 var st:=SurfaceTool.new();st.begin(Mesh.PRIMITIVE_TRIANGLES)
 for ring in range(16):
  var t:=ring/16.;var u:=(ring+1)/16.
  for j in range(20):
   var a:=j*TAU/20.+t*1.6;var b:=(j+1)*TAU/20.+t*1.6
   var c:=j*TAU/20.+u*1.6;var d:=(j+1)*TAU/20.+u*1.6
   cloud_triangle(st,Vector2(t,a),Vector2(u,c),Vector2(t,b))
   cloud_triangle(st,Vector2(t,b),Vector2(u,c),Vector2(u,d))
 shell=mesh_node(st,shell_mat,"CloudColumn",art)
 var spiral:=SurfaceTool.new();spiral.begin(Mesh.PRIMITIVE_TRIANGLES)
 for arm in range(3):
  for i in range(28):
   var t:=.02+i*.94/28.;var u:=.02+(i+1)*.94/28.
   var a:=arm*TAU/3.+t*TAU*2.3;var b:=arm*TAU/3.+u*TAU*2.3
   var p:=funnel_point(t,a,1.12);var q:=funnel_point(t,a+.48,1.16)
   var r:=funnel_point(u,b,1.12);var s:=funnel_point(u,b+.48,1.16)
   var color:=Color(.89,.91,.92,.25+.50*sin(t*PI))
   add_tri(spiral,p,r,q,color);add_tri(spiral,q,r,s,color)
 ribbons=mesh_node(spiral,ribbon_mat,"HelicalDustBands",art)

func cloud_point(r:float,a:float)->Vector3:
 var t:=clampf(r,0.,1.)
 var radius:float=(.30+4.15*t)*(1.+.14*sin(a*5.+t*2.4)+.07*cos(a*7.))
 var y:=HEIGHT-.28+.82*sin(t*PI)+.30*sin(a*4.+t*4.6)*sin(t*PI)
 return Vector3(.60+radius*cos(a),y,.25+radius*sin(a))
func cap_vertex(st:SurfaceTool,r:float,a:float)->void:
 var p:=cloud_point(r,a)
 var radial:=Vector3(cos(a),-.28,sin(a)).normalized()
 var tone:=.77+.10*sin(a*5.+r*7.)+.055*cos(a*3.-r*4.)
 var fade:=.72*(1.-smoothstep(.63,1.,r))
 st.set_normal(radial.lerp(Vector3.DOWN,.65).normalized());st.set_color(Color(tone,tone*.99,tone*.98,fade));st.add_vertex(p)
func cap_triangle(st:SurfaceTool,a:Vector2,b:Vector2,c:Vector2)->void:
 for p in [a,b,c]:cap_vertex(st,p.x,p.y)
 triangles+=1
func build_cloud()->void:
 # A broad, irregular hanging cloud skirt connects the upper funnel to the
 # surrounding storm sky. Soft edge, bounded geometry (180 triangles), no
 # volumetric volume or new texture. Its lower-facing surface is visible below.
 var st:=SurfaceTool.new();st.begin(Mesh.PRIMITIVE_TRIANGLES)
 # Close the center into the funnel instead of leaving a bright aperture.
 for j in range(20):
  var a:=j*TAU/20.;var b:=(j+1)*TAU/20.
  st.set_normal(Vector3.DOWN);st.set_color(Color(.78,.80,.82,.78));st.add_vertex(Vector3(.60,HEIGHT-.45,.25))
  cap_vertex(st,0.,b);cap_vertex(st,0.,a);triangles+=1
 for r in range(4):
  var a0:=r/4.;var a1:=(r+1)/4.
  for j in range(20):
   var a:=j*TAU/20.;var b:=(j+1)*TAU/20.
   cap_triangle(st,Vector2(a0,a),Vector2(a0,b),Vector2(a1,a))
   cap_triangle(st,Vector2(a0,b),Vector2(a1,b),Vector2(a1,a))
 cloud=mesh_node(st,cloud_mat,"LowCloudTransition",art)

func build_dust()->void:
 var st:=SurfaceTool.new();st.begin(Mesh.PRIMITIVE_TRIANGLES)
 var c:=Color(1,1,1,.7)
 add_tri(st,Vector3(-.21,0,0),Vector3(.20,.05,0),Vector3(-.12,.14,0),c)
 add_tri(st,Vector3(0,0,-.21),Vector3(0,.06,.20),Vector3(0,.13,-.12),c)
 var mm:=MultiMesh.new();mm.transform_format=MultiMesh.TRANSFORM_3D;mm.use_colors=true;mm.mesh=st.commit()
 mm.instance_count=DUST_COUNT;mm.visible_instance_count=0
 dust=MultiMeshInstance3D.new();dust.multimesh=mm;dust.material_override=dust_mat
 dust.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF;art.add_child(dust)

func build_wake()->void:
 # Non-colliding, terrain-aligned aftermath mark; 2 narrow soft rings.
 var st:=SurfaceTool.new();st.begin(Mesh.PRIMITIVE_TRIANGLES)
 for ring in range(2):
  var radius:=.9+ring*.63
  for i in range(24):
   var a:=i*TAU/24.;var b:=(i+1)*TAU/24.
   var p:=ground_at(B+Vector2.from_angle(a)*radius,.032)
   var q:=ground_at(B+Vector2.from_angle(b)*radius,.032)
   var r:=ground_at(B+Vector2.from_angle(a)*(radius+.16),.032)
   var s:=ground_at(B+Vector2.from_angle(b)*(radius+.16),.032)
   var c:=Color(1,1,1,.7+.18*sin(i*2.2+ring))
   add_tri(st,p,r,q,c);add_tri(st,q,r,s,c)
 wake=mesh_node(st,wake_mat,"TemporaryDustTrace",self)

func build_warning()->void:
 # Terrain-conforming safety capsule, soft amber dashed outline. No collision.
 var st:=SurfaceTool.new();st.begin(Mesh.PRIMITIVE_TRIANGLES)
 var forward:=(B-A).normalized();var side:=Vector2(-forward.y,forward.x)
 var angle:=forward.angle()
 var c:=Color(.96,.89,.72,.72)
 for endpoint in [A,B]:
  var start_angle:=angle+PI/2. if endpoint==A else angle-PI/2.
  for i in range(12):
   var a:=start_angle+PI*i/12.;var b:=start_angle+PI*(i+.72)/12.
   var p:=ground_at(endpoint+Vector2.from_angle(a)*RISK,.047)
   var q:=ground_at(endpoint+Vector2.from_angle(b)*RISK,.047)
   var r:=ground_at(endpoint+Vector2.from_angle(a)*(RISK-.16),.047)
   var t:=ground_at(endpoint+Vector2.from_angle(b)*(RISK-.16),.047)
   add_tri(st,p,r,q,c);add_tri(st,q,r,t,c)
 for sign in [-1.,1.]:
  var p:=ground_at(A+side*RISK*sign,.047);var q:=ground_at(B+side*RISK*sign,.047)
  var r:=ground_at(A+side*(RISK-.16)*sign,.047);var t:=ground_at(B+side*(RISK-.16)*sign,.047)
  add_tri(st,p,r,q,c);add_tri(st,q,r,t,c)
 warning_trace=mesh_node(st,warning_mat,"WarningCorridor",self)

# Real ground support, no near path feature in the surveyed risk footprint.
# This runs once on actual world geometry, not per frame.
func validate_route()->bool:
 if not is_inside_tree():return false
 clearance_checks=0
 var space:=get_world_3d().direct_space_state
 for i in range(15):
  var center:=A.lerp(B,i/14.)
  for j in range(9):
   var p:=center if j==0 else center+Vector2.from_angle((j-1)*TAU/8.)*2.4
   var g:=ground_at(p)
   var ray:=PhysicsRayQueryParameters3D.create(g+Vector3.UP*2.,g-Vector3.UP*.4,1)
   var hit:=space.intersect_ray(ray);clearance_checks+=1
   if hit.is_empty() or absf(hit.position.y-g.y)>.11 or hit.normal.y<.90:return false
   # No solid scenic object in a vertical 1.4m local column above ground.
   var high:=PhysicsRayQueryParameters3D.create(g+Vector3.UP*.16,g+Vector3.UP*1.6,1)
   clearance_checks+=1
   if not space.intersect_ray(high).is_empty():return false
 var shelter_at:=Vector3(REFUGE.x,hall.HALL_CENTER.y+hall.FLOOR,REFUGE.y)
 var probe:=PhysicsRayQueryParameters3D.create(shelter_at+Vector3.UP*.8,shelter_at-Vector3.UP*.25,1)
 var support:=space.intersect_ray(probe);clearance_checks+=1
 if support.is_empty() or absf(support.position.y-shelter_at.y)>.06 or not hall.covered(shelter_at+Vector3.UP*.035):return false
 route_valid=true
 return true

func active()->bool:return phase in ["warning","waiting_safe","climax","aftermath"]
func safe_observer(player:Vector3,grounded:bool)->bool:
 var p:=Vector2(player.x,player.z)
 return grounded and p.distance_to(OBSERVE)<=2.2 and absf(player.y-terrain.ground_height(p.x,p.y))<.18 and Geometry2D.get_closest_point_to_segment(p,A,B).distance_to(p)>RISK+.8
func safe_shelter(player:Vector3,grounded:bool)->bool:
 return grounded and is_instance_valid(hall) and hall.covered(player)
func shelter_choice_ready(player:Vector3,grounded:bool)->bool:
 return safe_shelter(player,grounded) and Vector2(player.x,player.z).distance_to(REFUGE)<=1.65
func ready_action(player:Vector3,grounded:bool,priority:bool)->String:
 if priority or not route_valid:return ""
 if active():return CANCEL_ACTION
 if phase!="idle":return ""
 if safe_observer(player,grounded):return OBS_ACTION
 if shelter_choice_ready(player,grounded):return REFUGE_ACTION
 return ""
func interact(action:String,player:Vector3,grounded:bool,priority:bool)->String:
 if action!=ready_action(player,grounded,priority) or action.is_empty():return ""
 if action==CANCEL_ACTION:
  cancel();return "Tornado cancelado. Sin cambios en tu partida."
 if phase!="idle":return ""
 choice="refuge" if action==REFUGE_ACTION else "observe"
 phase="warning";elapsed=0.;total=0.;hazard=A;exposed_seconds=0.;sheltered_seconds=0.;safe_seconds=0.;intensity=0.;successful=false
 return "Viento de Aurora · Aviso voluntario. Permanece en la estación." if choice=="refuge" else "Viento de Aurora · Aviso voluntario. Mantente junto a la señal."
func cancel()->bool:
 if not active():return false
 stops+=1;phase="idle";choice="";elapsed=0.;intensity=0.;hide_effect();return true
func pause_presentation()->void:
 paused_for_priority=true;hide_effect()
func hide_effect()->void:
 art.visible=false;wake.visible=false;warning_trace.visible=false;visible_dust=0;dust.multimesh.visible_instance_count=0
func local_wind(player:Vector3,sheltered:bool)->Vector2:
 if sheltered or paused_for_priority or phase not in ["warning","climax"]:return Vector2.ZERO
 var delta:=Vector2(player.x,player.z)-hazard
 var strength:=clampf(1.-delta.length()/15.,0.,1.)*intensity
 return Vector2(-delta.y,delta.x).normalized()*strength
func hint(player:Vector3,grounded:bool)->String:
 if paused_for_priority and active():return "Tornado · observación en pausa"
 var sheltered:=safe_shelter(player,grounded)
 var observer:=safe_observer(player,grounded)
 if phase=="idle":return ""
 if phase=="warning":return "Tornado · aviso %ds · %s"%[ceili(WARNING-elapsed),"Permanece en estación" if choice=="refuge" else "Mantén distancia"]
 if phase=="waiting_safe":return "Vuelve a la señal o al interior de estación · %ds"%ceili(WAIT_LIMIT-elapsed)
 if phase=="climax":
  if sheltered:return "Tornado · Refugio %.0f/8 s"%minf(8.,sheltered_seconds+safe_seconds)
  if observer:return "Tornado · Observación %.0f/8 s"%minf(8.,sheltered_seconds+safe_seconds)
  return "Tornado · Vuelve a la señal segura"
 if phase=="aftermath":return "Viento disipándose · Huella temporal"
 if phase=="complete":return ("Observación registrada · Sin cambios de partida" if successful else "Observación incompleta · Puedes repetir") if result_seconds>0. else ""
 return ""
func step(dt:float,player:Vector3,grounded:bool,priority:bool,quality_mode:=1,reduced:=false)->void:
 if not attempted_validation:
  setup_seconds-=dt
  if setup_seconds<=0.:
   attempted_validation=true
   validate_route()
  return
 if not route_valid:return
 reduced_motion=reduced
 notice.visible=phase=="idle" and Vector2(player.x,player.z).distance_to(OBSERVE)<12.
 shelter_notice.visible=phase=="idle" and safe_shelter(player,grounded)
 paused_for_priority=priority
 if priority:
  hide_effect()
  return
 if phase=="idle":return
 if phase=="complete":
  result_seconds=maxf(0.,result_seconds-dt)
  if not successful and result_seconds<=0.:phase="idle";choice=""
  return
 dt=clampf(dt,0.,.10);total+=dt
 var p:=Vector2(player.x,player.z)
 var sheltered:=safe_shelter(player,grounded)
 var observer:=safe_observer(player,grounded)
 if phase=="warning":
  elapsed=minf(WARNING,elapsed+dt);intensity=.12*smoothstep(0.,WARNING,elapsed)
  if elapsed>=WARNING:phase="waiting_safe";elapsed=0.
 elif phase=="waiting_safe":
  if sheltered or observer:phase="climax";elapsed=0.
  else:
   elapsed+=dt
   if elapsed>=WAIT_LIMIT:cancel();return
 elif phase=="climax":
  elapsed=minf(CLIMAX,elapsed+dt)
  hazard=A.lerp(B,smoothstep(0.,1.,elapsed/CLIMAX))
  intensity=smoothstep(0.,2.3,elapsed)*(1.-.76*smoothstep(CLIMAX-2.2,CLIMAX,elapsed))
  if sheltered:sheltered_seconds+=dt
  elif p.distance_to(hazard)<RISK:exposed_seconds+=dt
  elif observer:safe_seconds+=dt
  if elapsed>=CLIMAX:phase="aftermath";elapsed=0.;intensity=.24
 elif phase=="aftermath":
  elapsed=minf(AFTERMATH,elapsed+dt);intensity=.24*(1.-smoothstep(0.,4.2,elapsed))
  if elapsed>=AFTERMATH:
   successful=sheltered_seconds+safe_seconds>=8. and exposed_seconds<=.1
   completed_runs+=1 if successful else 0
   phase="complete";intensity=0.;result_seconds=5.
 _pose(player,quality_mode)
 last_message=hint(player,grounded)

func _pose(player:Vector3,quality_mode:int)->void:
 warning_trace.visible=phase in ["warning","waiting_safe"]
 var active:=phase in ["climax","aftermath"] and intensity>.013
 art.visible=active
 wake.visible=phase=="aftermath" and elapsed<AFTERMATH
 wake_mat.albedo_color.a=.22*(1.-smoothstep(2.,AFTERMATH,elapsed)) if wake.visible else 0.
 if not active:
  visible_dust=0;dust.multimesh.visible_instance_count=0;return
 art.position=ground_at(hazard,.025)
 # Gradual capped spin; reduced mode leaves geometry stable and dust absent.
 var amount:=.24+.76*sqrt(maxf(0.,intensity))
 art.scale=Vector3(.66+.34*amount,amount,.66+.34*amount)
 art.rotation.y=0. if reduced_motion else fposmod(total*.80,TAU)
 ribbons.rotation.y=0. if reduced_motion else fposmod(-total*.36,TAU)
 ribbons.visible=quality_mode>0 and not reduced_motion
 var shell_alpha:=BaseMaterial3D.TRANSPARENCY_DISABLED if quality_mode==0 else BaseMaterial3D.TRANSPARENCY_ALPHA
 if shell_mat.transparency!=shell_alpha:shell_mat.transparency=shell_alpha
 cloud.rotation.y=0. if reduced_motion else fposmod(total*.14,TAU)
 cloud_mat.albedo_color.a=.58*intensity
 shell_mat.albedo_color=Color(.49,.53,.56,.84).lerp(Color(.68,.70,.72,.72),1.-intensity)
 ribbon_mat.albedo_color.a=.32*intensity
 visible_dust=0 if reduced_motion or player.distance_to(art.position)>30. else (12 if quality_mode==0 else DUST_COUNT)
 dust.multimesh.visible_instance_count=visible_dust
 for i in range(visible_dust):
  var t:=fposmod(i*.618+total*.62,1.)
  var a:=i*2.399+total*(1.3+t)
  var radius:=.65+1.55*(1.-t)
  var pos:=Vector3(cos(a)*radius,.12+t*1.85,sin(a)*radius)
  var basis:=Basis(Vector3.UP,a)*Basis(Vector3.RIGHT,t*.9)
  dust.multimesh.set_instance_transform(i,Transform3D(basis.scaled(Vector3.ONE*(.55+t*.75)),pos))
  dust.multimesh.set_instance_color(i,Color(1,1,1,.4+.6*sin(t*PI)))
