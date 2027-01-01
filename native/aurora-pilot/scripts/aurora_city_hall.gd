extends Node3D
## Ayuntamiento de Aurora: physical municipal office desk and government officer NPC
## (Elena Solís) with her own physical routine and live city-state dialogue.
## Lightweight Compatibility geometry (single batched desk mesh, shared officer palette,
## no new lights, textures, or shadow casters).
const CivicHumanoid = preload("res://scripts/aurora_civic_humanoid.gd")
const State = preload("res://scripts/synthetic_state.gd")
const Institutions = preload("res://scripts/aurora_institutions.gd")

const DESK_POS := State.CITY_HALL_POINT
const OFFICER_STATIONS: Array[Vector2] = [Vector2(-3.10, 11.85), Vector2(-3.10, 13.55)]
const DESK_RANGE := State.CITY_HALL_RADIUS
const OFFICER_TALK_RANGE := 2.0

var store
var player: CharacterBody3D
var terrain: Node3D
var weather: Node
var world_refs: Dictionary = {}

var municipal_hall: Node3D
var desk_body: StaticBody3D
var desk_mesh: MeshInstance3D
var desk_sign: Label3D
var desk_triangles := 0

var officer: CharacterBody3D
var officer_visual: Node3D
var officer_art: Node3D
var officer_label: Label3D
var officer_legs: Array[Node3D] = []
var officer_gait := 0.0
var officer_station := 0
var officer_dwell := 0.0
var officer_duty := "Atención ciudadana"
var officer_rain_active := false
var officer_paused := false
var officer_travelled := 0.0
var officer_reached := 0
var officer_greetings := 0
var officer_triangles := 0
var officer_materials := 0
var citizen_name := "Elena Solís"
var occupation := "Delegada municipal"

func setup(state, actor: CharacterBody3D, expansion: Node3D, climate: Node, refs: Dictionary) -> void:
 store = state
 player = actor
 terrain = expansion
 weather = climate
 world_refs = refs
 name = "AuroraCityHall"
 # The authored parcel and context cuts are pinned to the same source.
 # Unknown context keeps the original outdoor desk instead of inserting
 # a structure into terrain whose collision was never audited.
 if terrain.matched_context:
  municipal_hall=preload("res://scripts/aurora_municipal_hall.gd").new()
  add_child(municipal_hall)
  municipal_hall.setup(terrain,player)
 _build_desk()
 _build_officer()

func _desk_box(st: SurfaceTool, center: Vector3, size_: Vector3, tint: Color) -> void:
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
  [e, a, d, j, Vector3.LEFT, tint.darkened(0.08)],
  [b, f, g, c, Vector3.RIGHT, tint.darkened(0.04)],
  [d, c, g, j, Vector3.UP, tint.lightened(0.08)],
  [e, f, b, a, Vector3.DOWN, tint.darkened(0.14)],
 ]
 for face in faces:
  var n: Vector3 = face[4]
  var col: Color = face[5]
  for v in [face[0], face[1], face[2], face[0], face[2], face[3]]:
   st.set_normal(n)
   st.set_color(col)
   st.add_vertex(v)
  desk_triangles += 2

func _build_desk() -> void:
 var gy: float = terrain.ground_height(DESK_POS.x, DESK_POS.y)
 var host := Node3D.new()
 host.name = "CityHallOfficeDesk"
 host.position = Vector3(DESK_POS.x, gy, DESK_POS.y)
 add_child(host)

 var mat := StandardMaterial3D.new()
 mat.albedo_color = Color.WHITE
 mat.vertex_color_use_as_albedo = true
 mat.roughness = 0.78
 mat.metallic = 0.0
 var st := SurfaceTool.new()
 st.begin(Mesh.PRIMITIVE_TRIANGLES)
 st.set_material(mat)
 # Grounded stone plinth, civic counter facing east toward the plaza, bronze ledger trim, and notice lectern.
 _desk_box(st, Vector3(-0.12, 0.0475, 0.0), Vector3(0.80, 0.145, 1.50), Color("#6a7372"))
 _desk_box(st, Vector3(-0.14, 0.54, 0.0), Vector3(0.64, 0.84, 1.38), Color("#2d4752"))
 _desk_box(st, Vector3(-0.10, 0.99, 0.0), Vector3(0.76, 0.08, 1.48), Color("#c6a46c"))
 _desk_box(st, Vector3(-0.38, 1.46, 0.0), Vector3(0.10, 0.88, 1.34), Color("#243942"))
 _desk_box(st, Vector3(-0.32, 1.56, 0.0), Vector3(0.04, 0.52, 1.18), Color("#3c747a"))
 _desk_box(st, Vector3(0.04, 1.07, -0.34), Vector3(0.28, 0.06, 0.34), Color("#d7dfd8"))

 desk_mesh = MeshInstance3D.new()
 desk_mesh.name = "CityHallDeskMesh"
 desk_mesh.mesh = st.commit()
 desk_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
 host.add_child(desk_mesh)

 desk_body = StaticBody3D.new()
 desk_body.name = "CityHallDeskCollider"
 desk_body.collision_layer = 1
 desk_body.collision_mask = 2
 # Match the actual exposed solid desk components instead of an
 # invisible full-height wall over the accessible counter.
 _desk_shape(Vector3(-0.12, 0.0475, 0.0), Vector3(0.80, 0.145, 1.50))
 _desk_shape(Vector3(-0.14, 0.54, 0.0), Vector3(0.64, 0.84, 1.38))
 _desk_shape(Vector3(-0.10, 0.99, 0.0), Vector3(0.76, 0.08, 1.48))
 _desk_shape(Vector3(-0.38, 1.46, 0.0), Vector3(0.10, 0.88, 1.34))
 _desk_shape(Vector3(-0.32, 1.56, 0.0), Vector3(0.04, 0.52, 1.18))
 host.add_child(desk_body)

 desk_sign = Label3D.new()
 desk_sign.name = "CityHallSign"
 desk_sign.text = "AYUNTAMIENTO\nDE AURORA"
 desk_sign.position = Vector3(-0.294, 1.56, 0.0)
 desk_sign.rotation.y = PI * 0.5
 desk_sign.font_size = 32
 desk_sign.pixel_size = 0.003
 desk_sign.outline_size = 3
 desk_sign.modulate = Color(0.92, 0.97, 0.94)
 desk_sign.billboard = BaseMaterial3D.BILLBOARD_DISABLED
 desk_sign.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
 host.add_child(desk_sign)

func _desk_shape(center:Vector3, size_:Vector3)->void:
 var col:=CollisionShape3D.new()
 var shape:=BoxShape3D.new()
 shape.size=size_
 col.shape=shape
 col.position=center
 desk_body.add_child(col)

func _append_box(st: SurfaceTool, center: Vector3, size_: Vector3, tint: Color) -> int:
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
  [e, a, d, j, Vector3.LEFT, tint.darkened(0.08)],
  [b, f, g, c, Vector3.RIGHT, tint.darkened(0.04)],
  [d, c, g, j, Vector3.UP, tint.lightened(0.08)],
  [e, f, b, a, Vector3.DOWN, tint.darkened(0.14)],
 ]
 for face in faces:
  var n: Vector3 = face[4]
  var col: Color = face[5]
  for v in [face[0], face[1], face[2], face[0], face[2], face[3]]:
   st.set_normal(n)
   st.set_color(col)
   st.add_vertex(v)
 return 12

func _build_officer() -> void:
 officer = CharacterBody3D.new()
 officer.name = "OfficerElenaSolis"
 officer.collision_layer = 4
 officer.collision_mask = 3
 officer.floor_snap_length = 0.28
 officer.floor_max_angle = deg_to_rad(46)
 var start: Vector2 = OFFICER_STATIONS[0]
 officer.position = Vector3(start.x, terrain.ground_height(start.x, start.y) + 0.06, start.y)
 add_child(officer)

 var col := CollisionShape3D.new()
 var cap := CapsuleShape3D.new()
 cap.radius = 0.22
 cap.height = 1.60
 col.shape = cap
 col.position.y = 0.80
 officer.add_child(col)

 officer_visual = Node3D.new()
 officer.add_child(officer_visual)
 officer_art = CivicHumanoid.new()
 officer_visual.add_child(officer_art)
 if officer_art.setup("officer",player):
  officer_triangles=officer_art.selected_triangles
  officer_materials=officer_art.surfaces
 else:
  officer_visual.remove_child(officer_art)
  officer_art.free();officer_art=null
  _build_officer_fallback()


 officer_label = Label3D.new()
 officer_label.position.y = 1.94
 officer_label.pixel_size = 0.0033
 officer_label.font_size = 30
 officer_label.outline_size = 6
 officer_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
 officer_label.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
 officer_label.visible = false
 officer.add_child(officer_label)
 _update_officer_label()

func _build_officer_fallback()->void:
 # Single shared vertex-colored material across 3 batched meshes (upper body + 2 legs)
 # keeps GLES3 draw calls minimal on mid-range Android (168 triangles, 3 surfaces).
 var shared_mat := StandardMaterial3D.new()
 shared_mat.albedo_color = Color.WHITE
 shared_mat.vertex_color_use_as_albedo = true
 shared_mat.roughness = 0.76
 shared_mat.metallic = 0.0
 officer_materials = 1

 var coat := Color("#1f4554")
 var trim := Color("#d4a85a")
 var dark := Color("#253038")
 var skin := Color("#b68666")

 var body_st := SurfaceTool.new()
 body_st.begin(Mesh.PRIMITIVE_TRIANGLES)
 body_st.set_material(shared_mat)
 officer_triangles += _append_box(body_st, Vector3(0, 1.05, 0), Vector3(0.35, 0.45, 0.22), coat)
 officer_triangles += _append_box(body_st, Vector3(0, 0.75, 0), Vector3(0.31, 0.16, 0.20), dark)
 officer_triangles += _append_box(body_st, Vector3(0, 1.08, -0.12), Vector3(0.09, 0.26, 0.03), trim)
 officer_triangles += _append_box(body_st, Vector3(0, 1.40, 0), Vector3(0.22, 0.22, 0.21), skin)
 officer_triangles += _append_box(body_st, Vector3(0, 1.53, 0.01), Vector3(0.24, 0.10, 0.23), dark)
 # Civic ledger tablet held at side.
 officer_triangles += _append_box(body_st, Vector3(0.25, 0.90, -0.07), Vector3(0.04, 0.24, 0.18), trim)
 for side in [-1, 1]:
  officer_triangles += _append_box(body_st, Vector3(side * 0.23, 1.04, 0), Vector3(0.11, 0.38, 0.13), coat)
  officer_triangles += _append_box(body_st, Vector3(side * 0.23, 0.80, 0), Vector3(0.095, 0.10, 0.095), skin)
 var body_mesh := MeshInstance3D.new()
 body_mesh.name = "OfficerUpperBody"
 body_mesh.mesh = body_st.commit()
 body_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
 officer_visual.add_child(body_mesh)

 for side in [-1, 1]:
  var leg := Node3D.new()
  leg.position = Vector3(side * 0.095, 0.69, 0)
  officer_visual.add_child(leg)
  officer_legs.append(leg)
  var leg_st := SurfaceTool.new()
  leg_st.begin(Mesh.PRIMITIVE_TRIANGLES)
  leg_st.set_material(shared_mat)
  officer_triangles += _append_box(leg_st, Vector3(0, -0.25, 0), Vector3(0.135, 0.54, 0.15), dark)
  officer_triangles += _append_box(leg_st, Vector3(0, -0.59, -0.04), Vector3(0.145, 0.12, 0.23), dark)
  var leg_mesh := MeshInstance3D.new()
  leg_mesh.name = "OfficerLegL" if side < 0 else "OfficerLegR"
  leg_mesh.mesh = leg_st.commit()
  leg_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
  leg.add_child(leg_mesh)

func officer_horizontal() -> Vector2:
 return Vector2(officer.position.x, officer.position.z) if is_instance_valid(officer) else DESK_POS

func player_horizontal() -> Vector2:
 return Vector2(player.position.x, player.position.z) if is_instance_valid(player) else Vector2.ZERO

func desk_distance() -> float:
 if not is_instance_valid(player):
  return INF
 return player_horizontal().distance_to(DESK_POS)

func officer_distance() -> float:
 if not is_instance_valid(player) or not is_instance_valid(officer):
  return INF
 return player_horizontal().distance_to(officer_horizontal())

func _line_clear(target: Vector3) -> bool:
 if not is_instance_valid(player) or not player.is_inside_tree():
  return false
 var q := PhysicsRayQueryParameters3D.create(player.global_position + Vector3.UP * 1.15, target, 1)
 var exclude: Array[RID] = [player.get_rid()]
 if is_instance_valid(desk_body):
  exclude.append(desk_body.get_rid())
 if is_instance_valid(officer):
  exclude.append(officer.get_rid())
 q.exclude = exclude
 return player.get_world_3d().direct_space_state.intersect_ray(q).is_empty()

func desk_ready() -> bool:
 if not is_instance_valid(player) or not player.is_on_floor():
  return false
 if desk_distance() > DESK_RANGE:
  return false
 var gy: float = terrain.ground_height(DESK_POS.x, DESK_POS.y)
 if absf(player.position.y-gy)>0.55:
  return false
 return _line_clear(Vector3(DESK_POS.x, gy + 1.15, DESK_POS.y))

func talk_ready() -> bool:
 if not is_instance_valid(player) or not is_instance_valid(officer):
  return false
 if not player.is_on_floor() or not officer.is_on_floor():
  return false
 if officer_distance() > OFFICER_TALK_RANGE or absf(player.position.y - officer.position.y) > 0.55:
  return false
 return _line_clear(officer.global_position + Vector3.UP * 1.1)

func snapshot() -> Dictionary:
 return Institutions.city_snapshot(store, world_refs)

func dialogue() -> String:
 if not talk_ready():
  return ""
 officer_greetings += 1
 var civic: Dictionary = store.civic_snapshot()
 if officer_rain_active:
  var location: String = "el vestíbulo municipal" if is_instance_valid(municipal_hall) else "el puesto exterior"
  return "Elena Solís: Superviso reportes en %s durante la lluvia. Puedes consultar el tablero." % location
 match civic.stage:
  "idle":
   return "Elena Solís: Soy delegada del Ayuntamiento. Abre el tablero municipal para revisar Aurora o solicitar la reparación del taller."
  "complete":
   var comm: Dictionary = store.commission_snapshot()
   if comm.stage == "idle":
    return "Elena Solís: El taller municipal ya quedó restaurado (3/3). Maia atiende el encargo del Pabellón del Mirador."
   return "Elena Solís: El taller está operativo y el Pabellón del Mirador sigue registrado en el censo municipal."
  _:
   return "Elena Solís: Obra municipal activa (%s · %d/3 instalados). Oren y Maia ejecutan el traslado." % [Institutions.CIVIC_STAGE_LABELS.get(civic.stage, civic.stage), civic.installed]

func request_municipal_workshop_repair() -> Dictionary:
 if not desk_ready() and not talk_ready():
  return {"ok": false, "message": "Acércate al escritorio del Ayuntamiento para registrar la solicitud."}
 var civic: Dictionary = store.civic_snapshot()
 if civic.stage != "idle":
  return {"ok": false, "message": "La reparación del taller ya está registrada (%s)." % Institutions.CIVIC_STAGE_LABELS.get(civic.stage, civic.stage)}
 var ok: bool = store.city_hall_request_civic_work(player_horizontal(), officer_horizontal(), player.is_on_floor(), true, true)
 if not ok:
  return {"ok": false, "message": "No se pudo guardar la solicitud municipal."}
 var workers = world_refs.get("civic_workers")
 if is_instance_valid(workers):
  workers.sync()
 _update_officer_label()
 return {"ok": true, "message": "Solicitud guardada (0 Vélix). Oren y Maia repararán el taller."}

func _update_officer_label() -> void:
 if not is_instance_valid(officer_label):
  return
 officer_label.text = "%s · %s\n%s" % [citizen_name, occupation, officer_duty]

func _physics_process(dt: float) -> void:
 if not is_instance_valid(officer) or not is_instance_valid(player):
  return
 var raining: bool = weather.rain_strength > 0.30 if is_instance_valid(weather) else false
 if raining != officer_rain_active:
  officer_rain_active = raining
  if raining:
   officer_station = 0
   officer_dwell = 0.0
 var before := officer_horizontal()
 var dist := officer_distance()
 var goal: Vector2 = OFFICER_STATIONS[0 if officer_rain_active else officer_station]
 var delta := goal - before
 var wish := Vector2.ZERO
 officer_paused = dist < 2.1
 var civic_stage: String = store.civic_snapshot().stage if store != null else "idle"
 var old_duty := officer_duty
 if officer_paused:
  officer_duty = "Atiende al visitante"
 elif delta.length() > 0.16:
  officer_duty = "Supervisión por lluvia" if officer_rain_active else ("Coordina obra municipal" if civic_stage not in ["idle", "complete"] else "Inspección del paseo")
  var step := before + delta.normalized() * 0.55
  if step.distance_to(player_horizontal()) > 0.62:
   wish = delta.normalized() * minf(1.10, delta.length() / maxf(dt, 0.001))
 elif officer.is_on_floor():
  officer_duty = "Supervisión por lluvia" if officer_rain_active else ("Atención ciudadana" if officer_station == 0 else "Revisa el corredor")
  if not officer_rain_active:
   officer_dwell += dt
   if officer_dwell >= 2.6:
    officer_reached += 1
    officer_dwell = 0.0
    officer_station = (officer_station + 1) % OFFICER_STATIONS.size()
 officer.velocity.x = move_toward(officer.velocity.x, wish.x, 7.5 * dt)
 officer.velocity.z = move_toward(officer.velocity.z, wish.y, 7.5 * dt)
 if not officer.is_on_floor():
  officer.velocity.y -= 9.8 * dt
 officer.move_and_slide()
 var moved := officer_horizontal() - before
 officer_travelled += moved.length()
 if moved.length() > 0.001:
  officer_visual.rotation.y = lerp_angle(officer_visual.rotation.y, atan2(-moved.x, -moved.y), minf(1.0, dt * 10.0))
  officer_gait += moved.length() * 7.5
 elif officer_paused:
  var to_player := player_horizontal() - officer_horizontal()
  if to_player.length() > 0.05:
   officer_visual.rotation.y = lerp_angle(officer_visual.rotation.y, atan2(-to_player.x, -to_player.y), minf(1.0, dt * 8.0))
 if is_instance_valid(officer_art):
  officer_art.update_motion(dt,moved.length()/maxf(dt,.001),dist)
  officer_triangles=officer_art.selected_triangles
 var amp := 0.34 if moved.length() > 0.002 else 0.0
 for i in range(officer_legs.size()):
  officer_legs[i].rotation.x = lerpf(officer_legs[i].rotation.x, sin(officer_gait + float(i) * PI) * amp, minf(1.0, dt * 12.0))
 if old_duty != officer_duty:
  _update_officer_label()
 officer_label.visible = dist < 8.5
 if is_instance_valid(desk_sign):
  desk_sign.visible = desk_distance() < 16.0
