extends Node3D
const State=preload("res://scripts/synthetic_state.gd")
## Original physical discovery marker, no external assets, no reward logic here.
var visual:MeshInstance3D
var near_label:Label3D
var ring:MeshInstance3D
var glow:StandardMaterial3D
var light:OmniLight3D
var elapsed:=0.0
var recorded:=false
func _ready()->void:
 name="LuminaEcho"
 position=Vector3(State.ECHO_POINT.x,.15,State.ECHO_POINT.y)
 var base:=MeshInstance3D.new()
 var b:=CylinderMesh.new()
 b.top_radius=.38;b.bottom_radius=.48;b.height=.20;b.radial_segments=8
 base.mesh=b;base.position.y=.10
 var stone:=StandardMaterial3D.new()
 stone.albedo_color=Color(.12,.20,.23);stone.metallic=.35;stone.roughness=.49
 base.material_override=stone;add_child(base)
 ring=MeshInstance3D.new()
 var r:=TorusMesh.new()
 r.inner_radius=.34;r.outer_radius=.44;r.rings=12;r.ring_segments=6
 ring.mesh=r;ring.position.y=.24
 ring.material_override=stone;add_child(ring)
 visual=MeshInstance3D.new()
 var crystal:=SphereMesh.new()
 crystal.radius=.23;crystal.height=.90;crystal.radial_segments=6;crystal.rings=2
 visual.mesh=crystal;visual.position.y=.78
 glow=StandardMaterial3D.new()
 glow.albedo_color=Color(.05,.68,.88);glow.metallic=.38;glow.roughness=.25
 glow.emission_enabled=true;glow.emission=Color(.06,.75,.95);glow.emission_energy_multiplier=1.8
 visual.material_override=glow;add_child(visual)
 light=OmniLight3D.new()
 light.position.y=.85;light.light_color=Color(.12,.72,1.0);light.light_energy=.8;light.omni_range=2.8;light.shadow_enabled=false
 add_child(light)
 near_label=Label3D.new();near_label.text="Eco lumínico";near_label.position.y=1.55
 near_label.billboard=BaseMaterial3D.BILLBOARD_ENABLED;near_label.font_size=36;near_label.outline_size=8;near_label.pixel_size=.004
 near_label.visible=false;add_child(near_label)
func set_recorded(done:bool)->void:
 if recorded==done:return
 recorded=done
 if not is_instance_valid(visual):return
 visual.visible=not done;light.visible=not done
 near_label.text="Eco registrado" if done else "Eco lumínico"
func update_proximity(distance:float,owns_scanner:bool)->void:
 if is_instance_valid(near_label):near_label.visible=distance<9.0 and owns_scanner
func _process(dt:float)->void:
 if recorded or not is_instance_valid(visual):return
 elapsed=fmod(elapsed+dt,TAU*3.0)
 visual.rotation.y=elapsed*.52
 visual.position.y=.78+sin(elapsed*1.7)*.065
 glow.emission_energy_multiplier=1.6+.3*sin(elapsed*2.3)
