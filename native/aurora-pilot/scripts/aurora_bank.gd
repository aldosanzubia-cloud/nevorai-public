extends Node3D
## Banco de Aurora: physically accessible futuristic civic bank pavilion and
## banker NPC (Mateo Vidal) with Spanish contextual dialogue and conserved
## wallet/account Vélix transfers. Reuses existing scan textures and keeps
## one original structure shadow caster, with no added textures or lights.
const CivicHumanoid = preload("res://scripts/aurora_civic_humanoid.gd")
const State = preload("res://scripts/synthetic_state.gd")

const BRANCH_POS := State.BANK_POINT
const COUNTER_POS := State.BANK_COUNTER_POINT
const BRANCH_RANGE := State.BANK_ACCESS_RADIUS
const BANKER_TALK_RANGE := 2.35
const BANKER_STATIONS: Array[Vector2] = [Vector2(7.85, 12.65), Vector2(7.85, 13.35)]

var store
var player: CharacterBody3D
var terrain: Node3D

var branch_host: Node3D
var branch_body: StaticBody3D
var structure_mesh: MeshInstance3D
var accent_mesh: MeshInstance3D
var branch_sign: Label3D
var floor_top_y := 0.0
var plinth_base_y := 0.0
var structure_triangles := 0
var accent_triangles := 0
var collider_count := 0

var banker: CharacterBody3D
var banker_visual: Node3D
var banker_art: Node3D
var banker_label: Label3D
var banker_legs: Array[Node3D] = []
var banker_gait := 0.0
var banker_station := 0
var banker_dwell := 0.0
var banker_duty := "Ventanilla abierta"
var banker_paused := false
var banker_travelled := 0.0
var banker_greetings := 0
var banker_triangles := 0
var banker_materials := 0
var citizen_name := "Mateo Vidal"
var occupation := "Banquero de Aurora"

func setup(state, actor: CharacterBody3D, expansion: Node3D) -> void:
 store = state
 player = actor
 terrain = expansion
 name = "AuroraBank"
 _build_branch()
 _build_banker()

## Only the enclosed visitor/service floor under the physical roof is an
## interior: the exterior ramp, overhang, solid walls and roof top are not.
## World positions refer to the feet of an actor (Explorer height 1.65m).
func inside_bank(feet: Vector3) -> bool:
 if not is_instance_valid(branch_host) or not branch_host.is_inside_tree() or not feet.is_finite():
  return false
 var p := branch_host.to_local(feet)
 if not p.is_finite():
  return false
 # West entry post front x=-1.48; rear wall inner x=1.24.
 # The side walls begin at |z|=1.35; floor extends beyond, but is not interior.
 # Allow small floor-contact tolerance; top of actor stays under the roof's
 # underside (floor + 2.64). No shelter while standing on the roof.
 if p.x < -1.48 or p.x >= 1.24 or absf(p.z) >= 1.35:
  return false
 # The two west entrance posts overlap the side-wall interior by 5cm.
 if p.x <= -1.20 and absf(p.z) >= 1.30:
  return false
 return p.y >= floor_top_y - 0.04 and p.y + 1.65 <= floor_top_y + 2.64 + 0.005

func _append_box(st: SurfaceTool, center: Vector3, size_: Vector3, tint: Color, textured := false) -> int:
 var h := size_ * 0.5
 var a := center + Vector3(-h.x, -h.y, -h.z)
 var b := center + Vector3(h.x, -h.y, -h.z)
 var c := center + Vector3(h.x, h.y, -h.z)
 var d := center + Vector3(-h.x, h.y, -h.z)
 var e := center + Vector3(-h.x, -h.y, h.z)
 var f := center + Vector3(h.x, -h.y, h.z)
 var g := center + Vector3(h.x, h.y, h.z)
 var j := center + Vector3(-h.x, h.y, h.z)
 var faces := [
  [a, b, c, d, Vector3.FORWARD, tint.darkened(0.06)],
  [f, e, j, g, Vector3.BACK, tint],
  [e, a, d, j, Vector3.LEFT, tint.darkened(0.05)],
  [b, f, g, c, Vector3.RIGHT, tint.darkened(0.07)],
  [d, c, g, j, Vector3.UP, tint.lightened(0.07)],
  [e, f, b, a, Vector3.DOWN, tint.darkened(0.14)],
 ]
 for face in faces:
  var n: Vector3 = face[4]
  var col: Color = face[5]
  for v in [face[0], face[1], face[2], face[0], face[2], face[3]]:
   if textured:
    var uv: Vector2 = Vector2(v.x, v.z) / 2.2 if absf(n.y) > 0.5 else Vector2(v.x if absf(n.z) > absf(n.x) else v.z, v.y) / 1.8
    st.set_uv(uv)
   st.set_normal(n)
   st.set_color(col)
   st.add_vertex(v)
 return 12

# Visible west entrance wedge shares the exact top corners of the existing
# collision ramp, so feet do not hover above a decorative flat step.
func _ramp_corners(west_y:float)->Array[Vector3]:
 return [Vector3(-2.12,west_y-0.02,-1.16),Vector3(-1.48,floor_top_y,-1.16),Vector3(-1.48,floor_top_y,1.16),Vector3(-2.12,west_y-0.02,1.16)]

func _append_ramp(st:SurfaceTool,top:Array[Vector3],tint:Color)->int:
 var bottom_y:=plinth_base_y
 for v in top:
  bottom_y=minf(bottom_y,terrain.ground_height(BRANCH_POS.x+v.x,BRANCH_POS.y+v.z)-0.03)
 var bottom:Array[Vector3]=[]
 for v in top:bottom.append(Vector3(v.x,bottom_y,v.z))
 var slope:=Vector3(top[0].y-top[1].y,top[1].x-top[0].x,0).normalized()
 var faces:=[ [top[0],top[1],top[2],top[3],slope,tint.lightened(0.07)],
  [bottom[3],bottom[2],bottom[1],bottom[0],Vector3.DOWN,tint.darkened(0.14)],
  [bottom[0],bottom[1],top[1],top[0],Vector3.FORWARD,tint.darkened(0.06)],
  [bottom[2],bottom[3],top[3],top[2],Vector3.BACK,tint],
  [bottom[3],bottom[0],top[0],top[3],Vector3.LEFT,tint.darkened(0.05)],
  [bottom[1],bottom[2],top[2],top[1],Vector3.RIGHT,tint.darkened(0.07)] ]
 for face in faces:
  var n:Vector3=face[4]
  var col:Color=face[5]
  for v:Vector3 in [face[0],face[1],face[2],face[0],face[2],face[3]]:
   var uv:=Vector2(v.x,v.z)/2.2 if absf(n.y)>0.5 else Vector2(v.x if absf(n.z)>absf(n.x) else v.z,v.y)/1.8
   st.set_uv(uv)
   st.set_normal(n)
   st.set_color(col)
   st.add_vertex(v)
 return 12

func _branch_shape(center: Vector3, size_: Vector3) -> void:
 var col := CollisionShape3D.new()
 var shape := BoxShape3D.new()
 shape.size = size_
 col.shape = shape
 col.position = center
 branch_body.add_child(col)
 collider_count += 1

func _build_branch() -> void:
 # Sample the exact terrain grid across the branch footprint so the foundation
 # plinth sits firmly into the ground on all sides with zero floating corners.
 var min_y := INF
 var max_y := -INF
 for ix in range(5):
  for iz in range(5):
   var wx := BRANCH_POS.x + lerpf(-1.60, 1.60, float(ix) / 4.0)
   var wz := BRANCH_POS.y + lerpf(-1.70, 1.70, float(iz) / 4.0)
   var h: float = terrain.ground_height(wx, wz)
   min_y = minf(min_y, h)
   max_y = maxf(max_y, h)
 var west_y: float = terrain.ground_height(BRANCH_POS.x - 2.05, BRANCH_POS.y)
 plinth_base_y = minf(min_y, west_y) - 0.04
 floor_top_y = maxf(max_y, west_y) + 0.07
 var plinth_h := floor_top_y - plinth_base_y

 branch_host = Node3D.new()
 branch_host.name = "BancoDeAuroraBranch"
 branch_host.position = Vector3(BRANCH_POS.x, 0.0, BRANCH_POS.y)
 add_child(branch_host)

 # Reuse existing compressed concrete scan maps (zero new texture files).
 var stone_mat := StandardMaterial3D.new()
 stone_mat.vertex_color_use_as_albedo = true
 stone_mat.vertex_color_is_srgb = true
 stone_mat.albedo_texture = load("res://assets/scans/concrete_wall_009-color.jpg")
 stone_mat.normal_enabled = true
 stone_mat.normal_texture = load("res://assets/scans/concrete_wall_009-normal.png")
 stone_mat.normal_scale = 0.42
 stone_mat.roughness = 0.82
 stone_mat.roughness_texture = load("res://assets/scans/concrete_wall_009-rough.jpg")
 stone_mat.roughness_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_RED
 stone_mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC

 var st := SurfaceTool.new()
 st.begin(Mesh.PRIMITIVE_TRIANGLES)
 st.set_material(stone_mat)
 var plinth_col := Color("#838e90")
 var wall_col := Color("#b8c2c0")
 var pillar_col := Color("#74868c")
 var roof_col := Color("#455862")
 var crest_col := Color("#5b717c")

 # 9 architectural boxes = 108 triangles in 1 surface.
 structure_triangles += _append_box(st, Vector3(0.0, plinth_base_y + plinth_h * 0.5, 0.0), Vector3(3.00, plinth_h, 3.20), plinth_col, true)
 structure_triangles += _append_box(st, Vector3(1.36, floor_top_y + 1.32, 0.0), Vector3(0.24, 2.64, 3.04), wall_col, true)
 structure_triangles += _append_box(st, Vector3(0.12, floor_top_y + 1.32, -1.46), Vector3(2.68, 2.64, 0.22), wall_col, true)
 structure_triangles += _append_box(st, Vector3(0.12, floor_top_y + 1.32, 1.46), Vector3(2.68, 2.64, 0.22), wall_col, true)
 structure_triangles += _append_box(st, Vector3(-1.34, floor_top_y + 1.32, -1.44), Vector3(0.28, 2.64, 0.28), pillar_col, true)
 structure_triangles += _append_box(st, Vector3(-1.34, floor_top_y + 1.32, 1.44), Vector3(0.28, 2.64, 0.28), pillar_col, true)
 structure_triangles += _append_box(st, Vector3(-0.08, floor_top_y + 2.74, 0.0), Vector3(3.44, 0.20, 3.44), roof_col, true)
 structure_triangles += _append_box(st, Vector3(0.02, floor_top_y + 2.91, 0.0), Vector3(2.44, 0.14, 2.52), crest_col, true)
 # Grounded visible ramp shares the collision plane exactly.
 var ramp_top:=_ramp_corners(west_y)
 structure_triangles += _append_ramp(st,ramp_top,plinth_col.lightened(0.04))
 st.generate_tangents()

 structure_mesh = MeshInstance3D.new()
 structure_mesh.name = "BankStructureMesh"
 structure_mesh.mesh = st.commit()
 # One existing 108-triangle solid structural batch casts the actual
 # roof/wall shadow in presets that enable sun shadows. Savings mode
 # still disables dynamic sun shadows; no extra light or decorative caster.
 structure_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
 branch_host.add_child(structure_mesh)

 # Futuristic accent batch: slate teller desk, brushed gold top, cyan fascia bar,
 # front portal light trim, counter terminal, and vault seal emblem (9 boxes = 108 tris, 1 surface).
 var accent_mat := StandardMaterial3D.new()
 accent_mat.albedo_color = Color.WHITE
 accent_mat.vertex_color_use_as_albedo = true
 accent_mat.roughness = 0.54
 accent_mat.metallic = 0.18
 var ast := SurfaceTool.new()
 ast.begin(Mesh.PRIMITIVE_TRIANGLES)
 ast.set_material(accent_mat)
 var slate := Color("#1e3642")
 var gold := Color("#d4ab5c")
 var cyan := Color("#45b7bb")
 var glass := Color("#5fa6b0")
 var panel_dark := Color("#162832")

 accent_triangles += _append_box(ast, Vector3(-0.12, floor_top_y + 0.45, 0.0), Vector3(0.62, 0.90, 1.84), slate)
 accent_triangles += _append_box(ast, Vector3(-0.14, floor_top_y + 0.94, 0.0), Vector3(0.76, 0.08, 1.96), gold)
 accent_triangles += _append_box(ast, Vector3(-0.14, floor_top_y + 1.15, -0.68), Vector3(0.06, 0.34, 0.54), glass)
 accent_triangles += _append_box(ast, Vector3(-0.22, floor_top_y + 1.05, 0.54), Vector3(0.24, 0.14, 0.24), panel_dark)
 accent_triangles += _append_box(ast, Vector3(-1.81, floor_top_y + 2.74, 0.0), Vector3(0.04, 0.08, 3.30), cyan)
 accent_triangles += _append_box(ast, Vector3(-1.49, floor_top_y + 1.32, -1.44), Vector3(0.04, 2.30, 0.08), cyan)
 accent_triangles += _append_box(ast, Vector3(-1.49, floor_top_y + 1.32, 1.44), Vector3(0.04, 2.30, 0.08), cyan)
 accent_triangles += _append_box(ast, Vector3(1.20, floor_top_y + 1.62, 0.0), Vector3(0.08, 0.96, 1.24), panel_dark)
 accent_triangles += _append_box(ast, Vector3(1.14, floor_top_y + 1.62, 0.0), Vector3(0.05, 0.44, 0.44), gold)

 accent_mesh = MeshInstance3D.new()
 accent_mesh.name = "BankAccentMesh"
 accent_mesh.mesh = ast.commit()
 accent_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
 branch_host.add_child(accent_mesh)

 # Exact per-volume colliders matching every exposed solid part, keeping the
 # west portal opening completely clear for walking up to the teller counter.
 branch_body = StaticBody3D.new()
 branch_body.name = "BankBranchCollider"
 branch_body.collision_layer = 1
 branch_body.collision_mask = 2
 _branch_shape(Vector3(0.0, plinth_base_y + plinth_h * 0.5, 0.0), Vector3(3.00, plinth_h, 3.20))
 _branch_shape(Vector3(1.36, floor_top_y + 1.32, 0.0), Vector3(0.24, 2.64, 3.04))
 _branch_shape(Vector3(0.12, floor_top_y + 1.32, -1.46), Vector3(2.68, 2.64, 0.22))
 _branch_shape(Vector3(0.12, floor_top_y + 1.32, 1.46), Vector3(2.68, 2.64, 0.22))
 _branch_shape(Vector3(-1.34, floor_top_y + 1.32, -1.44), Vector3(0.28, 2.64, 0.28))
 _branch_shape(Vector3(-1.34, floor_top_y + 1.32, 1.44), Vector3(0.28, 2.64, 0.28))
 _branch_shape(Vector3(-0.08, floor_top_y + 2.74, 0.0), Vector3(3.44, 0.20, 3.44))
 _branch_shape(Vector3(-0.12, floor_top_y + 0.45, 0.0), Vector3(0.62, 0.90, 1.84))
 _branch_shape(Vector3(-0.14, floor_top_y + 0.94, 0.0), Vector3(0.76, 0.08, 1.96))
 _branch_shape(Vector3(-0.14, floor_top_y + 1.15, -0.68), Vector3(0.06, 0.34, 0.54))
 branch_host.add_child(branch_body)

 # Smooth physical entry ramp from west sidewalk onto the bank terrace.
 var ramp := StaticBody3D.new()
 ramp.name = "BankEntryRamp"
 ramp.collision_layer = 1
 ramp.collision_mask = 2
 var ra:=ramp_top[0]
 var rb:=ramp_top[3]
 var rc:=ramp_top[2]
 var rd:=ramp_top[1]
 var rsh := ConcavePolygonShape3D.new()
 rsh.set_faces(PackedVector3Array([ra, rb, rc, ra, rc, rd]))
 rsh.backface_collision = true
 var rcol := CollisionShape3D.new()
 rcol.shape = rsh
 ramp.add_child(rcol)
 branch_host.add_child(ramp)

 # Non-billboard architectural sign adhered directly to the west roof fascia.
 branch_sign = Label3D.new()
 branch_sign.name = "BankFacadeSign"
 branch_sign.text = "BANCO DE AURORA"
 branch_sign.position = Vector3(-1.835, floor_top_y + 2.75, 0.0)
 branch_sign.rotation.y = -PI * 0.5
 branch_sign.font_size = 38
 branch_sign.pixel_size = 0.0026
 branch_sign.outline_size = 3
 branch_sign.modulate = Color(0.95, 0.97, 0.92)
 branch_sign.billboard = BaseMaterial3D.BILLBOARD_DISABLED
 branch_sign.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
 branch_host.add_child(branch_sign)
 var finish:=preload("res://scripts/aurora_bank_art.gd").new()
 branch_host.add_child(finish)
 finish.setup(floor_top_y)

func _build_banker() -> void:
 banker = CharacterBody3D.new()
 banker.name = "BankerMateoVidal"
 banker.collision_layer = 4
 banker.collision_mask = 3
 banker.floor_snap_length = 0.28
 banker.floor_max_angle = deg_to_rad(46)
 var start: Vector2 = BANKER_STATIONS[0]
 banker.position = Vector3(start.x, floor_top_y + 0.04, start.y)
 add_child(banker)

 var col := CollisionShape3D.new()
 var cap := CapsuleShape3D.new()
 cap.radius = 0.22
 cap.height = 1.60
 col.shape = cap
 col.position.y = 0.80
 banker.add_child(col)

 banker_visual = Node3D.new()
 banker.add_child(banker_visual)
 banker_art = CivicHumanoid.new()
 banker_visual.add_child(banker_art)
 if banker_art.setup("banker",player):
  banker_triangles=banker_art.selected_triangles
  banker_materials=banker_art.surfaces
 else:
  banker_visual.remove_child(banker_art)
  banker_art.free();banker_art=null
  _build_banker_fallback()

 # Face west toward incoming citizens by default.
 banker_visual.rotation.y = PI * 0.5

 banker_label = Label3D.new()
 banker_label.position.y = 1.94
 banker_label.pixel_size = 0.0033
 banker_label.font_size = 30
 banker_label.outline_size = 6
 banker_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
 banker_label.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
 banker_label.visible = false
 banker.add_child(banker_label)
 _update_banker_label()

func _build_banker_fallback()->void:
 # 3 batched meshes (upper body + 2 animated legs), 1 shared material (168 triangles).
 var shared_mat := StandardMaterial3D.new()
 shared_mat.albedo_color = Color.WHITE
 shared_mat.vertex_color_use_as_albedo = true
 shared_mat.roughness = 0.72
 shared_mat.metallic = 0.04
 banker_materials = 1

 var coat := Color("#173a46")
 var gold := Color("#d8b15f")
 var dark := Color("#1e2830")
 var skin := Color("#c49574")

 var body_st := SurfaceTool.new()
 body_st.begin(Mesh.PRIMITIVE_TRIANGLES)
 body_st.set_material(shared_mat)
 banker_triangles += _append_box(body_st, Vector3(0, 1.05, 0), Vector3(0.36, 0.46, 0.22), coat)
 banker_triangles += _append_box(body_st, Vector3(0, 0.75, 0), Vector3(0.32, 0.16, 0.20), dark)
 banker_triangles += _append_box(body_st, Vector3(0, 1.08, -0.12), Vector3(0.08, 0.28, 0.03), gold)
 banker_triangles += _append_box(body_st, Vector3(0, 1.40, 0), Vector3(0.22, 0.22, 0.21), skin)
 banker_triangles += _append_box(body_st, Vector3(0, 1.53, 0.01), Vector3(0.24, 0.09, 0.23), dark)
 # Compact teller terminal pad held at side.
 banker_triangles += _append_box(body_st, Vector3(-0.25, 0.90, -0.07), Vector3(0.04, 0.22, 0.17), gold)
 for side in [-1, 1]:
  banker_triangles += _append_box(body_st, Vector3(side * 0.23, 1.04, 0), Vector3(0.11, 0.38, 0.13), coat)
  banker_triangles += _append_box(body_st, Vector3(side * 0.23, 0.80, 0), Vector3(0.095, 0.10, 0.095), skin)
 var body_mesh := MeshInstance3D.new()
 body_mesh.name = "BankerUpperBody"
 body_mesh.mesh = body_st.commit()
 body_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
 banker_visual.add_child(body_mesh)

 for side in [-1, 1]:
  var leg := Node3D.new()
  leg.position = Vector3(side * 0.095, 0.69, 0)
  banker_visual.add_child(leg)
  banker_legs.append(leg)
  var leg_st := SurfaceTool.new()
  leg_st.begin(Mesh.PRIMITIVE_TRIANGLES)
  leg_st.set_material(shared_mat)
  banker_triangles += _append_box(leg_st, Vector3(0, -0.25, 0), Vector3(0.135, 0.54, 0.15), dark)
  banker_triangles += _append_box(leg_st, Vector3(0, -0.59, -0.04), Vector3(0.145, 0.12, 0.23), dark)
  var leg_mesh := MeshInstance3D.new()
  leg_mesh.name = "BankerLegL" if side < 0 else "BankerLegR"
  leg_mesh.mesh = leg_st.commit()
  leg_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
  leg.add_child(leg_mesh)


func banker_horizontal() -> Vector2:
 return Vector2(banker.position.x, banker.position.z) if is_instance_valid(banker) else BANKER_STATIONS[0]

func player_horizontal() -> Vector2:
 return Vector2(player.position.x, player.position.z) if is_instance_valid(player) else Vector2.ZERO

func counter_distance() -> float:
 if not is_instance_valid(player):
  return INF
 return player_horizontal().distance_to(COUNTER_POS)

func banker_distance() -> float:
 if not is_instance_valid(player) or not is_instance_valid(banker):
  return INF
 return player_horizontal().distance_to(banker_horizontal())

func _line_clear(target: Vector3) -> bool:
 if not is_instance_valid(player) or not player.is_inside_tree():
  return false
 var q := PhysicsRayQueryParameters3D.create(player.global_position + Vector3.UP * 1.15, target, 1)
 var exclude: Array[RID] = [player.get_rid()]
 if is_instance_valid(banker):
  exclude.append(banker.get_rid())
 q.exclude = exclude
 return player.get_world_3d().direct_space_state.intersect_ray(q).is_empty()

func branch_ready() -> bool:
 if not is_instance_valid(player) or not player.is_on_floor():
  return false
 if not State.bank_position_valid(player_horizontal()) or absf(player.position.y-floor_top_y)>0.65:
  return false
 return _line_clear(Vector3(COUNTER_POS.x, floor_top_y + 1.15, COUNTER_POS.y))

func talk_ready() -> bool:
 if not is_instance_valid(player) or not is_instance_valid(banker):
  return false
 if not player.is_on_floor() or not banker.is_on_floor():
  return false
 if not State.bank_position_valid(player_horizontal()) or banker_distance() > BANKER_TALK_RANGE or absf(player.position.y - banker.position.y) > 0.65:
  return false
 return _line_clear(banker.global_position + Vector3.UP * 1.4)

func snapshot() -> Dictionary:
 var b: Dictionary = store.bank_snapshot() if store != null else {"balance": 0, "deposits": 0, "withdrawals": 0, "seq": 0}
 var wallet: int = int(store.state.credits) if store != null else 0
 return {
  "wallet": wallet,
  "balance": int(b.balance),
  "total": wallet + int(b.balance),
  "deposits": int(b.deposits),
  "withdrawals": int(b.withdrawals),
  "seq": int(b.seq),
  "revision": int(store.state.revision) if store!=null else 0,
 }

func dialogue() -> String:
 if not talk_ready():
  return ""
 banker_greetings += 1
 var snap := snapshot()
 if snap.balance == 0:
  return "Mateo Vidal: Bienvenido al Banco de Aurora. Llevas %d Vélix en cartera. Abre la ventanilla para depositar o retirar sin intereses ni préstamos." % snap.wallet
 return "Mateo Vidal: Tu cuenta resguarda %d Vélix y llevas %d en cartera (total %d Vélix). Abre la ventanilla cuando gustes operar." % [snap.balance, snap.wallet, snap.total]

func request_transfer(kind: String, amount: int, expected_seq: int, expected_revision: int) -> Dictionary:
 if not branch_ready() and not talk_ready():
  return {"ok": false, "message": "Acércate a la ventanilla del Banco de Aurora para operar."}
 if kind not in ["deposit", "withdraw"]:
  return {"ok": false, "message": "Operación bancaria no válida."}
 if amount <= 0:
  return {"ok": false, "message": "Selecciona un monto mayor a 0 Vélix."}
 var snap := snapshot()
 if expected_seq != snap.seq or expected_revision != snap.revision:
  return {"ok": false, "message": "Operación ya procesada o desactualizada."}
 if kind == "deposit" and amount > snap.wallet:
  return {"ok": false, "message": "No tienes suficientes Vélix en cartera (%d disponibles)." % snap.wallet}
 if kind == "withdraw" and amount > snap.balance:
  return {"ok": false, "message": "Saldo insuficiente en cuenta (%d Vélix disponibles)." % snap.balance}
 var ok: bool = store.bank_transfer(kind, amount, expected_seq, player_horizontal(), banker_horizontal(), player.is_on_floor(), true, true, expected_revision)
 if not ok:
  return {"ok": false, "message": "No se pudo guardar la operación bancaria."}
 var updated := snapshot()
 _update_banker_label()
 if kind == "deposit":
  return {"ok": true, "message": "Depósito confirmado: +%d VÉL a tu cuenta (Cartera %d · Cuenta %d)." % [amount, updated.wallet, updated.balance]}
 return {"ok": true, "message": "Retiro confirmado: +%d VÉL a tu cartera (Cartera %d · Cuenta %d)." % [amount, updated.wallet, updated.balance]}

func _update_banker_label() -> void:
 if not is_instance_valid(banker_label):
  return
 banker_label.text = "%s · %s\n%s" % [citizen_name, occupation, banker_duty]

func _physics_process(dt: float) -> void:
 if not is_instance_valid(banker) or not is_instance_valid(player):
  return
 var before := banker_horizontal()
 var dist := banker_distance()
 var goal: Vector2 = BANKER_STATIONS[banker_station]
 var delta := goal - before
 var wish := Vector2.ZERO
 banker_paused = dist < 2.6
 var old_duty := banker_duty
 if banker_paused:
  banker_duty = "Atiende ventanilla"
 elif delta.length() > 0.08:
  banker_duty = "Revisa caja fuerte"
  wish = delta.normalized() * minf(0.85, delta.length() / maxf(dt, 0.001))
 elif banker.is_on_floor():
  banker_duty = "Ventanilla abierta"
  banker_dwell += dt
  if banker_dwell >= 3.2:
   banker_dwell = 0.0
   banker_station = (banker_station + 1) % BANKER_STATIONS.size()
 banker.velocity.x = move_toward(banker.velocity.x, wish.x, 7.0 * dt)
 banker.velocity.z = move_toward(banker.velocity.z, wish.y, 7.0 * dt)
 if not banker.is_on_floor():
  banker.velocity.y -= 9.8 * dt
 banker.move_and_slide()
 var moved := banker_horizontal() - before
 banker_travelled += moved.length()
 if moved.length() > 0.001:
  banker_visual.rotation.y = lerp_angle(banker_visual.rotation.y, atan2(-moved.x, -moved.y), minf(1.0, dt * 10.0))
  banker_gait += moved.length() * 7.5
 else:
  var look_vec := (player_horizontal() - banker_horizontal()) if banker_paused else Vector2(-1.0, 0.0)
  if look_vec.length() > 0.05:
   banker_visual.rotation.y = lerp_angle(banker_visual.rotation.y, atan2(-look_vec.x, -look_vec.y), minf(1.0, dt * 8.0))
 if is_instance_valid(banker_art):
  banker_art.update_motion(dt,moved.length()/maxf(dt,.001),dist)
  banker_triangles=banker_art.selected_triangles
 var amp := 0.30 if moved.length() > 0.002 else 0.0
 for i in range(banker_legs.size()):
  banker_legs[i].rotation.x = lerpf(banker_legs[i].rotation.x, sin(banker_gait + float(i) * PI) * amp, minf(1.0, dt * 12.0))
 if old_duty != banker_duty:
  _update_banker_label()
 banker_label.visible = dist < 8.5
