extends Control
## Interactive modal panel for Ayuntamiento de Aurora.
## Opened only via physical proximity at the municipal desk/officer.
## Displays strictly real live simulation data and dispatches confirmed municipal work requests.
signal opened_changed(value: bool)
signal work_requested()

const Institutions = preload("res://scripts/aurora_institutions.gd")

var opened := false
var safe_rect := Rect2()
var scale_ui := 1.0
var portrait := false
var panel_rect := Rect2()
var held_actions: Dictionary = {}

var frame: Panel
var heading: Label
var subheading: Label
var report_label: Label
var feedback_label: Label
var request_button: Button
var close_button: Button
var _last_feedback := ""

func _ready() -> void:
 mouse_filter = Control.MOUSE_FILTER_IGNORE
 frame = Panel.new()
 frame.name = "CityHallFrame"
 frame.mouse_filter = Control.MOUSE_FILTER_STOP
 frame.add_theme_stylebox_override("panel", _style(Color(0.020, 0.044, 0.058, 0.97), Color(0.36, 0.78, 0.76, 0.92), 18))
 add_child(frame)
 heading = _make_label("AYUNTAMIENTO DE AURORA", true)
 subheading = _make_label("Delegada Elena Solís · Censo real del distrito")
 report_label = _make_label("")
 report_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
 report_label.vertical_alignment = VERTICAL_ALIGNMENT_TOP
 report_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
 feedback_label = _make_label("")
 feedback_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
 feedback_label.add_theme_color_override("font_color", Color(0.84, 0.96, 0.74))
 request_button = _make_button("✦  Solicitar reparación del taller (0 Vélix)", true)
 request_button.name = "CityHallRequestWork"
 request_button.pressed.connect(func(): work_requested.emit())
 close_button = _make_button("‹  Cerrar Ayuntamiento", false)
 close_button.name = "CityHallClose"
 close_button.pressed.connect(close)
 frame.visible = false

func _style(bg: Color, edge: Color, radius: int) -> StyleBoxFlat:
 var sb := StyleBoxFlat.new()
 sb.bg_color = bg
 sb.border_color = edge
 sb.set_border_width_all(2)
 sb.set_corner_radius_all(radius)
 return sb

func _make_label(content: String, is_title := false) -> Label:
 var l := Label.new()
 l.text = content
 l.mouse_filter = Control.MOUSE_FILTER_IGNORE
 l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
 l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
 l.add_theme_color_override("font_color", Color(0.82, 0.96, 0.92) if is_title else Color(0.92, 0.97, 0.98))
 frame.add_child(l)
 return l

func _make_button(content: String, primary: bool) -> Button:
 var b := Button.new()
 b.text = content
 b.focus_mode = Control.FOCUS_NONE
 b.mouse_filter = Control.MOUSE_FILTER_STOP
 b.clip_text = true
 b.add_theme_color_override("font_color", Color(0.95, 1.0, 1.0))
 b.add_theme_color_override("font_hover_color", Color.WHITE)
 b.add_theme_color_override("font_pressed_color", Color.WHITE)
 b.add_theme_color_override("font_disabled_color", Color(0.62, 0.70, 0.72))
 var base := Color(0.06, 0.24, 0.26, 0.98) if primary else Color(0.07, 0.11, 0.14, 0.98)
 var edge := Color(0.36, 0.84, 0.82, 0.90) if primary else Color(0.48, 0.65, 0.70, 0.78)
 b.add_theme_stylebox_override("normal", _style(base, edge, 12))
 b.add_theme_stylebox_override("hover", _style(base.lightened(0.15), edge, 12))
 b.add_theme_stylebox_override("pressed", _style(base.lightened(0.24), Color.WHITE, 12))
 b.add_theme_stylebox_override("disabled", _style(Color(0.035, 0.06, 0.075, 0.90), Color(0.28, 0.40, 0.42, 0.70), 12))
 frame.add_child(b)
 return b

func _rect(c: Control, r: Rect2) -> void:
 c.position = r.position
 c.size = r.size

func apply_layout(v: Vector2, safe: Rect2, ui_scale: float, is_portrait := false) -> void:
 size = v
 safe_rect = safe
 scale_ui = clampf(ui_scale, 0.2, 1.0)
 portrait = is_portrait or safe.size.y > safe.size.x
 var s := scale_ui
 var compact := portrait or safe.size.y < 420.0
 var width := minf(safe.size.x - 20.0, 368.0) if portrait else minf(safe.size.x - 28.0 * s, 760.0 * s)
 var height := minf(safe.size.y - 28.0, 520.0) if portrait else minf(safe.size.y - 24.0 * s, 580.0 * s)
 panel_rect = Rect2(safe.get_center() - Vector2(width, height) * 0.5, Vector2(width, height))
 _rect(frame, panel_rect)
 var pad := clampf(14.0 * s, 10.0, 18.0)
 var inner := maxf(120.0, width - pad * 2.0)
 var head_h := clampf(32.0 * s, 22.0, 36.0)
 var sub_h := clampf(24.0 * s, 18.0, 28.0)
 var btn_h := clampf(50.0 * s, 44.0, 54.0) if portrait else clampf(62.0 * s, 38.0, 62.0)
 var fb_h := clampf(34.0 * s, 22.0, 38.0)
 heading.add_theme_font_size_override("font_size", clampi(roundi(22.0 * s), 13, 24))
 subheading.add_theme_font_size_override("font_size", clampi(roundi(15.0 * s), 10, 17))
 report_label.add_theme_font_size_override("font_size", clampi(roundi((15.0 if compact else 18.0) * s), 10, 19))
 feedback_label.add_theme_font_size_override("font_size", clampi(roundi(15.0 * s), 10, 17))
 var btn_font := clampi(roundi((16.0 if portrait else 20.0) * s), 11, 21)
 request_button.add_theme_font_size_override("font_size", btn_font)
 close_button.add_theme_font_size_override("font_size", btn_font)
 var y := pad * 0.7
 _rect(heading, Rect2(pad, y, inner, head_h))
 y += head_h
 _rect(subheading, Rect2(pad, y, inner, sub_h))
 y += sub_h + 6.0
 var footer_h := btn_h * 2.0 + fb_h + 22.0 if portrait else btn_h + fb_h + 18.0
 var report_h := maxf(64.0, height - y - footer_h - pad * 0.6)
 _rect(report_label, Rect2(pad, y, inner, report_h))
 var fb_y := height - footer_h - pad * 0.3
 _rect(feedback_label, Rect2(pad, fb_y, inner, fb_h))
 if portrait:
  var req_y := fb_y + fb_h + 6.0
  _rect(request_button, Rect2(pad, req_y, inner, btn_h))
  _rect(close_button, Rect2(pad, req_y + btn_h + 8.0, inner, btn_h))
 else:
  var btn_y := height - btn_h - pad * 0.7
  var gap := clampf(12.0 * s, 8.0, 14.0)
  var req_w := (inner - gap) * 0.64
  var close_w := inner - gap - req_w
  _rect(request_button, Rect2(pad, btn_y, req_w, btn_h))
  _rect(close_button, Rect2(pad + req_w + gap, btn_y, close_w, btn_h))

func sync_snapshot(snap: Dictionary, feedback := "") -> void:
 if not feedback.is_empty():
  _last_feedback = feedback
 var compact := portrait or safe_rect.size.y < 420.0
 report_label.text = Institutions.format_report(snap, compact)
 feedback_label.text = _last_feedback
 var civic: Dictionary = snap.civic
 var can_request: bool = civic.stage == "idle"
 request_button.disabled = not can_request
 if can_request:
  request_button.text = "✦ Solicitar reparación del taller"
 elif civic.stage == "complete":
  request_button.text = "✓ Taller municipal restaurado (3/3)"
 else:
  request_button.text = "Obra en curso · %s" % Institutions.CIVIC_STAGE_LABELS.get(civic.stage, civic.stage)

func open(snap: Dictionary) -> void:
 if opened:
  sync_snapshot(snap)
  return
 clear_actions()
 _last_feedback = ""
 opened = true
 frame.visible = true
 sync_snapshot(snap)
 opened_changed.emit(true)

func close() -> void:
 if not opened:
  return
 clear_actions()
 opened = false
 frame.visible = false
 opened_changed.emit(false)

func button_at(p: Vector2) -> Button:
 if not opened:
  return null
 for b in [request_button, close_button]:
  if is_instance_valid(b) and b.is_visible_in_tree() and b.get_global_rect().has_point(p):
   return b
 return null

func handle_touch(event: InputEventScreenTouch) -> bool:
 if not opened:
  return false
 if event.canceled:
  clear_actions()
  return true
 if event.pressed:
  var b := button_at(event.position)
  if b != null:
   held_actions[event.index] = b
  return true
 if not held_actions.has(event.index):
  return true
 var b: Button = held_actions[event.index]
 held_actions.erase(event.index)
 if not event.canceled and is_instance_valid(b) and b.is_visible_in_tree() and not b.disabled and b.get_global_rect().has_point(event.position):
  b.pressed.emit()
 return true

func clear_actions() -> void:
 held_actions.clear()

func _notification(what: int) -> void:
 if what in [NOTIFICATION_APPLICATION_FOCUS_OUT, NOTIFICATION_APPLICATION_PAUSED, NOTIFICATION_WM_WINDOW_FOCUS_OUT]:
  clear_actions()
  close()
