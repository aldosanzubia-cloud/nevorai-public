extends Node3D
## V66 optional fictional, session-only circuit. Three animated spectral
## fragments to reach on foot. No collision bodies, ledger or saved state.
const START:=Vector2(-6.0,-12.0)
const BASES:Array[Vector2]=[Vector2(-10.5,-15.0),Vector2(-8.0,-17.5),Vector2(-4.5,-15.0)]
const LIMIT:=22.0
const START_RANGE:=1.8
const CAPTURE_RANGE:=.80
const FIELD_RANGE:=11.0
const DISPLAY_RANGE:=13.0
const DRIFT:=.72
const SPEED:=1.65
const AMBER:=Color("#ffcf68")
const BLUE:=Color("#7199bd")
const GREEN:=Color("#71edc0")
const VIOLET:=Color("#c59df4")
var player:CharacterBody3D
var terrain:Node3D
var priority_guard:Callable
var enabled:=false
var phase:="idle"
var progress:=0
var elapsed:=0.0
var remaining:=0.0
var attempts:=0
var wins:=0
var result_timer:=0.0
var paused:=false
var start_marker:Node3D
var start_label:Label3D
var start_material:StandardMaterial3D
var fragment_nodes:Array[Node3D]=[]
var fragment_gems:Array[MeshInstance3D]=[]
var fragment_labels:Array[Label3D]=[]
var fragment_materials:Array[StandardMaterial3D]=[]
var ring_mesh:ArrayMesh
var gem_mesh:ArrayMesh
var triangles:=0
var surfaces:=0
var ring_triangles:=0
var gem_triangles:=0

func setup(actor:CharacterBody3D,ground:Node3D,guard:Callable)->bool:
 if enabled or not is_instance_valid(ground) or not ground.matched_context:return false
 # Authored terrain: check dense samples along every actual swept target path.
 # No generated floor, new collider, clipping or teleport on this field.
 for p in [START]+BASES:
  for i in range(13):
   var at:Vector2=p+Vector2(lerpf(-DRIFT,DRIFT,float(i)/12.0),0)
   var h:float=ground.ground_height(at.x,at.y)
   if not is_finite(h):return false
   for delta:Vector2 in [Vector2(.8,0),Vector2(-.8,0),Vector2(0,.8),Vector2(0,-.8)]:
    var nh:float=ground.ground_height(at.x+delta.x,at.y+delta.y)
    if not is_finite(nh) or absf(nh-h)>.18:return false
 player=actor;terrain=ground;priority_guard=guard
 name="AstralResonance"
 ring_mesh=make_ring()
 gem_mesh=make_gem()
 start_marker=Node3D.new();start_marker.name="ResonanceStart";add_child(start_marker)
 start_marker.position=feet(START)
 start_material=mat(VIOLET,.68)
 put_mesh(start_marker,ring_mesh,start_material,Vector3.UP*.10,Vector3.ONE*1.35)
 put_mesh(start_marker,gem_mesh,start_material,Vector3.UP*1.0,Vector3(.88,1.25,.88))
 start_label=label(start_marker,"PRUEBA DE RESONANCIA\n3 fragmentos · 22 s",Vector3.UP*2.05)
 for i in range(BASES.size()):
  var n:=Node3D.new();n.name="AstralFragment"+str(i+1);add_child(n)
  n.position=feet(BASES[i])
  var material:=mat(BLUE,.32)
  fragment_nodes.append(n);fragment_materials.append(material)
  put_mesh(n,ring_mesh,material,Vector3.UP*.085,Vector3.ONE)
  fragment_gems.append(put_mesh(n,gem_mesh,material,Vector3.UP*.82,Vector3.ONE*.66))
  fragment_labels.append(label(n,str(i+1),Vector3.UP*1.58))
 enabled=true
 sync_visuals()
 return true

func make_ring()->ArrayMesh:
 var st:=SurfaceTool.new();st.begin(Mesh.PRIMITIVE_TRIANGLES)
 # Opaque broken luminous glyph, drawn above the terrain. Alternating gaps
 # distinguish this as spectral light rather than a solid decorative prop.
 for i in range(24):
  if i%4==3:continue
  var a:=float(i)*TAU/24.0
  var b:=float(i+1)*TAU/24.0
  var outer_a:=Vector3(cos(a)*.80,0,sin(a)*.80)
  var outer_b:=Vector3(cos(b)*.80,0,sin(b)*.80)
  var inner_a:=Vector3(cos(a)*.68,0,sin(a)*.68)
  var inner_b:=Vector3(cos(b)*.68,0,sin(b)*.68)
  for p:Vector3 in [outer_a,outer_b,inner_a,inner_a,outer_b,inner_b]:
   st.set_normal(Vector3.UP);st.add_vertex(p)
  ring_triangles+=2
 return st.commit()

func make_gem()->ArrayMesh:
 var st:=SurfaceTool.new();st.begin(Mesh.PRIMITIVE_TRIANGLES)
 # Original faceted bipyramid with a small equatorial cut profile.
 var top:=Vector3(0,.62,0);var bottom:=Vector3(0,-.52,0)
 for i in range(6):
  var a:=Vector3(cos(float(i)*TAU/6.0)*.38,.03,sin(float(i)*TAU/6.0)*.38)
  var b:=Vector3(cos(float(i+1)*TAU/6.0)*.38,.03,sin(float(i+1)*TAU/6.0)*.38)
  for t:Array in [[top,a,b],[bottom,b,a]]:
   # Godot clockwise; normals point outward.
   var n:Vector3=(t[2]-t[0]).cross(t[1]-t[0]).normalized()
   for p:Vector3 in t:
    st.set_normal(n);st.add_vertex(p)
   gem_triangles+=1
 return st.commit()

func mat(color:Color,energy:float)->StandardMaterial3D:
 var m:=StandardMaterial3D.new()
 m.albedo_color=color;m.emission_enabled=true;m.emission=color
 m.emission_energy_multiplier=energy;m.roughness=.55
 m.cull_mode=BaseMaterial3D.CULL_DISABLED
 return m
func put_mesh(parent:Node3D,mesh:ArrayMesh,material:StandardMaterial3D,at:Vector3,scale_value:Vector3)->MeshInstance3D:
 var n:=MeshInstance3D.new();n.mesh=mesh;n.material_override=material
 n.position=at;n.scale=scale_value;n.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
 parent.add_child(n)
 surfaces+=mesh.get_surface_count()
 triangles+=int(mesh.surface_get_array_len(0)/3)
 return n
func label(parent:Node3D,caption:String,at:Vector3)->Label3D:
 var n:=Label3D.new();n.text=caption;n.position=at;n.font_size=36
 n.pixel_size=.0042;n.outline_size=7;n.modulate=Color("#efefff")
 n.billboard=BaseMaterial3D.BILLBOARD_ENABLED
 parent.add_child(n);return n
func feet(p:Vector2)->Vector3:
 return Vector3(p.x,terrain.ground_height(p.x,p.y),p.y)
func player_point()->Vector2:
 return Vector2(player.position.x,player.position.z)
func target_position()->Vector2:
 if progress<0 or progress>=fragment_nodes.size():return START
 return Vector2(fragment_nodes[progress].position.x,fragment_nodes[progress].position.z)
func blocked_now()->bool:
 return priority_guard.is_valid() and bool(priority_guard.call())
func can_reach(p:Vector2,distance:float)->bool:
 if not player.is_on_floor() or player_point().distance_to(p)>distance:return false
 var at:=feet(p)
 if absf(player.position.y-at.y)>.35:return false
 var ray:=PhysicsRayQueryParameters3D.create(player.global_position+Vector3.UP*.88,at+Vector3.UP*.82,1)
 ray.exclude=[player.get_rid()]
 return player.get_world_3d().direct_space_state.intersect_ray(ray).is_empty()

func ready_action()->String:
 if not enabled or blocked_now():return ""
 if phase=="active":
  return "Cancelar resonancia" if player_point().distance_to(START)<=FIELD_RANGE else ""
 if can_reach(START,START_RANGE):return "Iniciar resonancia"
 return ""
func interact()->String:
 var action:=ready_action()
 if action=="Cancelar resonancia":
  finish("aborted")
  return "Resonancia cancelada · Puedes explorar libremente."
 if action!="Iniciar resonancia":return ""
 phase="active";progress=0;elapsed=0.0;remaining=LIMIT
 attempts+=1;result_timer=0.0;paused=false
 for i in range(BASES.size()):fragment_nodes[i].position=feet(BASES[i])
 sync_visuals()
 return "Enciende los tres fragmentos en orden, acercándote a cada luz móvil."
func finish(outcome:String)->void:
 if phase!="active":return
 phase=outcome;result_timer=5.0;paused=false
 if outcome=="success":wins+=1
 sync_visuals()
func hint()->String:
 if not enabled or blocked_now() or player_point().distance_to(START)>FIELD_RANGE:return ""
 if phase=="active":
  return "Resonancia %d/3 · %ds · Sigue la luz %d" % [progress,ceili(remaining),progress+1]
 if result_timer>0.0:
  if phase=="success":return "¡Constelación encendida! · 3/3"
  if phase=="failed":return "Tiempo agotado · Puedes reintentar"
  if phase=="aborted":return "Resonancia cancelada · Exploración libre"
 return ""

func step(dt:float,blocked:bool,driving:bool)->void:
 if not enabled or dt<=0.0 or dt>.1:return
 paused=blocked or blocked_now()
 if phase=="active" and (driving or player_point().distance_to(START)>FIELD_RANGE):
  finish("aborted");return
 if paused:
  sync_visuals();return
 if phase!="active":
  result_timer=maxf(0.0,result_timer-dt)
  sync_visuals();return
 elapsed=minf(LIMIT,elapsed+dt);remaining=maxf(0.0,LIMIT-elapsed)
 if remaining<=.00001:
  remaining=0.0;finish("failed");return
 fragment_nodes[progress].position=feet(BASES[progress]+Vector2(sin(elapsed*SPEED)*DRIFT,0))
 if can_reach(target_position(),CAPTURE_RANGE):
  progress+=1
  if progress==BASES.size():
   finish("success");return
  # Next ring immediately has the same deterministic drift clock.
  fragment_nodes[progress].position=feet(BASES[progress]+Vector2(sin(elapsed*SPEED)*DRIFT,0))
 sync_visuals()

func paint(m:StandardMaterial3D,c:Color,energy:float)->void:
 if m.albedo_color!=c:m.albedo_color=c;m.emission=c
 if not is_equal_approx(m.emission_energy_multiplier,energy):m.emission_energy_multiplier=energy
func sync_visuals()->void:
 if not enabled:return
 var close:=player_point().distance_to(START)<=DISPLAY_RANGE
 start_marker.visible=close
 if phase=="active":
  start_marker.visible=false
 else:
  var celebration:=phase=="success" and result_timer>0.0
  start_marker.scale=Vector3.ONE*(1.18 if celebration else 1.0)
  paint(start_material,GREEN if celebration else VIOLET,.86 if celebration else .68)
  var caption:="CONSTELACIÓN ENCENDIDA\n3/3 · ¡REINTENTA!" if celebration else "PRUEBA DE RESONANCIA\n3 fragmentos · 22 s"
  if start_label.text!=caption:start_label.text=caption
 for i in range(fragment_nodes.size()):
  var visible_now:=close and (phase=="active" or (phase=="success" and result_timer>0.0))
  if fragment_nodes[i].visible!=visible_now:fragment_nodes[i].visible=visible_now
  if not visible_now:continue
  var captured:=i<progress
  var target:=i==progress and phase=="active"
  var color:=GREEN if captured else (AMBER if target else BLUE)
  paint(fragment_materials[i],color,.95 if target else (.8 if captured else .32))
  var anim:=elapsed*3.2+float(i)*.8
  fragment_gems[i].rotation.y=anim
  fragment_gems[i].position.y=.86+sin(anim)*.12
  fragment_gems[i].scale=Vector3.ONE*(.84 if target or captured else .50)
  var title:=("✓ %d"%[i+1]) if captured else (("SIGUE LA LUZ %d"%[i+1]) if target else str(i+1))
  if fragment_labels[i].text!=title:fragment_labels[i].text=title
