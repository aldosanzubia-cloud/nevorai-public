extends Node3D
## The opted-in single event, visual effects are bounded, no camera shake or flashing.
const State=preload("res://scripts/synthetic_state.gd")
const CENTER:=Vector2(20,-12)
const TRIGGER:=Vector2(14.9,-12)
const WARNING:=8.0
const ENTRY_AXIS:=Vector3(9.0,18.0,3.5)
var ledger
var player:CharacterBody3D
var district:Node3D
var context:Node3D
var phone:Control
var audio_policy:Node
var impact_diagnostics:Node
var sound_count:=0
var phase:="idle"
var elapsed:=0.0
var post_time:=0.0
var supported:=false
var beacon:MeshInstance3D
var meteor:MeshInstance3D
var trail:MeshInstance3D
var ring:MeshInstance3D
var dark_rock:MeshInstance3D
var notice:Label3D
var rumble:AudioStreamPlayer3D
var shock:AudioStreamPlayer3D
var impact_count:=0
var shock_delay:=0.0
var shock_pending:=false
var shadow:MeshInstance3D
func setup(state,avatar:CharacterBody3D,expansion:Node3D,context_node:Node3D,phone_ui:Control,foley:Node=null,quality_diagnostics:Node=null)->void:
 ledger=state
 player=avatar
 district=expansion
 context=context_node
 phone=phone_ui
 audio_policy=foley
 impact_diagnostics=quality_diagnostics
 supported=is_instance_valid(context) and context.supports_meteorite() and district.matched_context
 if not supported:return
 if ledger.state.has("meteorite"):
  if install_crater():phase="complete"
  else:phase="error"
  return
 # Small location marker, no world geometry or physical colliders added before choice.
 var bm:=CylinderMesh.new()
 bm.top_radius=.20;bm.bottom_radius=.32;bm.height=.54;bm.radial_segments=8
 beacon=make_mesh(bm,Color("#a17c47"),world_at(TRIGGER,.27))
 notice=Label3D.new()
 notice.text="OBSERVACIÓN · Meteorito"
 notice.position=world_at(TRIGGER,1.35)
 notice.billboard=BaseMaterial3D.BILLBOARD_ENABLED
 notice.pixel_size=.004
 notice.font_size=27
 notice.outline_size=5
 add_child(notice)
 var stone:=SphereMesh.new()
 stone.radial_segments=12;stone.rings=6
 stone.radius=.4;stone.height=.8
 meteor=make_mesh(stone,Color("#bd672e"),Vector3.ZERO,true)
 var plume:=CylinderMesh.new()
 plume.top_radius=.08;plume.bottom_radius=.35;plume.height=3.8;plume.radial_segments=8
 trail=make_mesh(plume,Color("#ffae59"),Vector3.ZERO,true)
 trail.basis=Basis(Quaternion(Vector3.UP,ENTRY_AXIS.normalized()))
 trail.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
 meteor.visible=false;trail.visible=false
 # Low-contrast warning footprint conforms to the existing terrain.
 var warning_surface:=SurfaceTool.new()
 warning_surface.begin(Mesh.PRIMITIVE_TRIANGLES)
 for i in range(24):
  var a:=Vector2.from_angle(i*TAU/24.0);var b:=Vector2.from_angle((i+1)*TAU/24.0)
  for v in [CENTER+a*2.65,CENTER+b*2.65,CENTER+b*2.9,CENTER+a*2.65,CENTER+b*2.9,CENTER+a*2.9]:
   warning_surface.add_vertex(world_at(v,.045))
 warning_surface.generate_normals()
 shadow=MeshInstance3D.new()
 shadow.mesh=warning_surface.commit()
 var shadow_mat:=StandardMaterial3D.new()
 shadow_mat.albedo_color=Color(.17,.13,.09,.65)
 shadow_mat.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA
 shadow_mat.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
 shadow_mat.cull_mode=BaseMaterial3D.CULL_DISABLED
 shadow.material_override=shadow_mat
 shadow.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
 shadow.visible=false
 add_child(shadow)
 var rm:=TorusMesh.new()
 rm.inner_radius=.92;rm.outer_radius=1.03;rm.rings=16;rm.ring_segments=8
 ring=make_mesh(rm,Color("#c0a77f"),Vector3.ZERO)
 ring.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
 ring.visible=false
 rumble=make_audio(1.9,false)
 shock=make_audio(.65,true)

func world_at(p:Vector2,height:float)->Vector3:
 return Vector3(p.x,district.ground_height(p.x,p.y)+height,p.y)
func make_mesh(mesh:PrimitiveMesh,color:Color,at:Vector3,glow:=false)->MeshInstance3D:
 var node:=MeshInstance3D.new()
 var mat:=StandardMaterial3D.new()
 mat.albedo_color=color
 mat.roughness=.88
 if glow:
  mat.emission_enabled=true;mat.emission=color;mat.emission_energy_multiplier=.6
 node.mesh=mesh;node.material_override=mat;node.position=at
 add_child(node)
 return node
func make_audio(duration:float,impact:bool)->AudioStreamPlayer3D:
 # Deterministic original nonmusical wind/stone sound; bounded amplitude.
 var wav:=AudioStreamWAV.new()
 wav.format=AudioStreamWAV.FORMAT_16_BITS
 wav.mix_rate=16000
 var n:=roundi(duration*wav.mix_rate)
 var data:=PackedByteArray()
 data.resize(n*2)
 var rng:=RandomNumberGenerator.new();rng.seed=7129 if impact else 3901
 var filtered:=0.0
 for i in range(n):
  var t:=float(i)/wav.mix_rate
  filtered=lerpf(filtered,rng.randf_range(-1,1),.18 if impact else .065)
  var envelope:=pow(maxf(0.0,1.0-t/duration),1.55) if impact else sin(PI*t/duration)
  var tone:=sin(TAU*(53.0*t+7.0*t*t))
  data.encode_s16(i*2,roundi(32767.0*clampf((filtered*.52+tone*.15)*envelope,-.8,.8)))
 wav.data=data
 var source:=AudioStreamPlayer3D.new()
 source.stream=wav;source.position=world_at(CENTER,.8)
 source.max_distance=48
 source.unit_size=6
 source.volume_db=-13
 add_child(source)
 return source

func observation_ready()->bool:
 if not supported or phase!="idle" or not player.is_on_floor():return false
 var p:=Vector2(player.position.x,player.position.z)
 if p.distance_to(TRIGGER)>1.5 or p.distance_to(CENTER)<3.8:return false
 var query:=PhysicsRayQueryParameters3D.create(player.position+Vector3.UP,world_at(TRIGGER,.7),1)
 query.exclude=[player.get_rid()]
 return get_world_3d().direct_space_state.intersect_ray(query).is_empty()
func start()->bool:
 if not observation_ready():return false
 elapsed=0.0
 phase="warning"
 if is_instance_valid(impact_diagnostics):impact_diagnostics.arm_impact_diagnostics()
 shadow.visible=true
 beacon.visible=false
 notice.text="Evita la zona de caída"
 play_event_audio(rumble)
 return true
func hint()->String:
 if phase=="warning" or phase=="falling":
  return "ALERTA: meteorito · %.0f s · aléjate 4 m del impacto" % ceilf(maxf(0.0,WARNING-elapsed))
 if phase=="waiting_clear":return "Meteorito: aléjate del punto de impacto (4 m)."
 if phase=="impact":return "Impacto · terreno modificado"
 if phase=="error":return "Evento detenido · guardado no disponible"
 if phase=="complete" and Vector2(player.position.x,player.position.z).distance_to(CENTER)<9.0:return "Cráter persistente · impacto registrado"
 return ""
func phone_alert()->String:
 if phase in ["warning","falling","waiting_clear","impact","error"]:return hint()
 return ""
func prepare_crater()->Dictionary:
 if not context.supports_meteorite():return {}
 var collision:Dictionary=district.prepare_meteorite()
 var visual:Dictionary=context.prepare_meteorite(district)
 if collision.is_empty() or visual.is_empty():return {}
 return {"collision":collision,"visual":visual}

func install_crater(prepared:Dictionary={})->bool:
 if prepared.is_empty():prepared=prepare_crater()
 if prepared.is_empty():return false
 if not district.install_meteorite(prepared.collision):return false
 if not context.install_meteorite(district,prepared.visual):return false
 if not is_instance_valid(dark_rock):
  var rock:=SphereMesh.new()
  rock.radial_segments=8;rock.rings=4;rock.radius=.32;rock.height=.54
  dark_rock=make_mesh(rock,Color("#49362d"),world_at(CENTER,.18))
 return true

func _physics_process(dt:float)->void:
 if not supported:return
 update_audio_gate()
 if phase=="idle" and is_instance_valid(notice):notice.visible=Vector2(player.position.x,player.position.z).distance_to(TRIGGER)<12.0
 if is_instance_valid(phone):phone.set_event_alert(phone_alert())
 if phase=="warning" or phase=="falling" or phase=="waiting_clear":
  elapsed=minf(elapsed+dt,WARNING+.05)
  if elapsed>=4.0:
   phase="falling"
   var f:=clampf((elapsed-4.0)/4.0,0.0,1.0)
   var p:=ENTRY_AXIS*(1.0-f)+Vector3.UP*.1
   meteor.position=world_at(CENTER,.3)+p
   meteor.visible=true
   trail.position=meteor.position+ENTRY_AXIS.normalized()*1.95
   trail.visible=true
  if elapsed>=WARNING:
   # Pause the fictional event safely until the avatar clears the affected ground.
   if Vector2(player.position.x,player.position.z).distance_to(CENTER)<3.8:
    phase="waiting_clear"
    meteor.position=world_at(CENTER,3.8);trail.position=meteor.position+ENTRY_AXIS.normalized()*1.95
    return
   if is_instance_valid(impact_diagnostics):impact_diagnostics.begin_impact_diagnostics()
   var prepared:=prepare_crater()
   if prepared.is_empty():
    if is_instance_valid(impact_diagnostics):impact_diagnostics.abort_impact_diagnostics()
    phase="error";meteor.visible=false;trail.visible=false;shadow.visible=false;return
   if not ledger.meteorite_complete(State.METEORITE_EVENT,CENTER,elapsed,true):
    if is_instance_valid(impact_diagnostics):impact_diagnostics.abort_impact_diagnostics()
    phase="error";meteor.visible=false;trail.visible=false;shadow.visible=false;return
   if not install_crater(prepared):
    if is_instance_valid(impact_diagnostics):impact_diagnostics.abort_impact_diagnostics()
    phase="error";meteor.visible=false;trail.visible=false;shadow.visible=false;return
   if is_instance_valid(impact_diagnostics):impact_diagnostics.commit_impact_diagnostics()
   impact_count+=1
   phase="impact"
   post_time=0
   meteor.visible=false;trail.visible=false;shadow.visible=false
   notice.visible=false
   shock_delay=Vector2(player.position.x,player.position.z).distance_to(CENTER)/343.0
   shock_pending=audio_permitted()
   ring.position=world_at(CENTER,1.30)
   ring.visible=true
 elif phase=="impact":
  post_time+=dt
  if shock_pending and post_time>=shock_delay:
   shock_pending=false
   play_event_audio(shock)
  var spread:=1.0+post_time*3.0
  ring.scale=Vector3(spread,1.0,spread)
  ring.position.y=lerpf(ring.position.y,world_at(CENTER,1.6).y,minf(1.0,dt*2.5))
  if post_time>1.2:
   phase="complete"
   ring.visible=false

func audio_permitted()->bool:
 return is_instance_valid(audio_policy) and audio_policy.mode>0 and not audio_policy.suspended
func play_event_audio(voice:AudioStreamPlayer3D)->void:
 if not is_instance_valid(voice) or not audio_permitted():return
 voice.volume_db=-20.0 if audio_policy.mode==1 else -13.0
 sound_count+=1
 if audio_policy.audible_output:voice.play()
func update_audio_gate()->void:
 if not audio_permitted():
  shock_pending=false
  if is_instance_valid(rumble) and rumble.playing:rumble.stop()
  if is_instance_valid(shock) and shock.playing:shock.stop()
 else:
  for voice in [rumble,shock]:
   if is_instance_valid(voice):voice.volume_db=-20.0 if audio_policy.mode==1 else -13.0
func _notification(what:int)->void:
 if what in [NOTIFICATION_APPLICATION_FOCUS_OUT,NOTIFICATION_APPLICATION_PAUSED,NOTIFICATION_WM_WINDOW_FOCUS_OUT]:
  shock_pending=false
  if is_instance_valid(rumble):rumble.stop()
  if is_instance_valid(shock):shock.stop()
