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
var previous_button: Button
var next_button: Button
var page_label: Label
var pages:Array[Dictionary]=[]
var page_index:=0
var _last_feedback := ""

func _ready() -> void:
 mouse_filter = Control.MOUSE_FILTER_IGNORE
 frame = Panel.new()
 frame.name = "CityHallFrame"
 frame.mouse_filter = Control.MOUSE_FILTER_STOP
 frame.add_theme_stylebox_override("panel", _style(Color(0.020, 0.044, 0.058, 0.97), Color(0.36, 0.78, 0.76, 0.92), 18))
 add_child(frame)
 heading = _make_label("AYUNTAMIENTO DE AURORA", true)
 subheading = _make_label("Elena Solís · Estado del distrito")
 report_label = _make_label("")
 report_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
 report_label.vertical_alignment = VERTICAL_ALIGNMENT_TOP
 report_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
 feedback_label = _make_label("")
 feedback_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
 feedback_label.add_theme_color_override("font_color", Color(0.84, 0.96, 0.74))
 previous_button = _make_button("‹ Ant.", false)
 previous_button.name = "CityHallPreviousPage"
 previous_button.pressed.connect(func():change_page(-1))
 next_button = _make_button("Sig. ›",false)
 next_button.name = "CityHallNextPage"
 next_button.pressed.connect(func():change_page(1))
 page_label = _make_label("Ciudad")
 page_label.name = "CityHallPage"
 request_button = _make_button("Solicitar reparación (0 Vélix)", true)
 request_button.name = "CityHallRequestWork"
 request_button.pressed.connect(func(): work_requested.emit())
 close_button = _make_button("Cerrar", false)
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
 _layout()

func _layout()->void:
 if not is_instance_valid(frame) or safe_rect.size.x<100.0 or safe_rect.size.y<100.0:return
 clear_actions()
 # Keep a stable, generous panel rather than scaling text and old label
 # minima down with the joystick. All report sections are paginated.
 var width:=minf(safe_rect.size.x-16.0,368.0 if portrait else 760.0)
 var height:=minf(safe_rect.size.y-16.0,540.0 if portrait else 580.0)
 panel_rect=Rect2(safe_rect.get_center()-Vector2(width,height)*.5,Vector2(width,height))
 _rect(frame,panel_rect)
 var small:=safe_rect.size.y<420.0 and not portrait
 var pad:=10.0 if small or portrait else 16.0
 var inner:=width-2.0*pad
 var head_font:=16 if portrait and width<330.0 else (18 if small or portrait else 22)
 var body_font:=14 if small or portrait else 18
 var sub_font:=13 if small or portrait else 16
 var btn_font:=14 if small or portrait else 18
 heading.add_theme_font_size_override("font_size",head_font)
 subheading.add_theme_font_size_override("font_size",sub_font)
 report_label.add_theme_font_size_override("font_size",body_font)
 feedback_label.add_theme_font_size_override("font_size",sub_font)
 page_label.add_theme_font_size_override("font_size",sub_font)
 for button in [request_button,close_button,previous_button,next_button]:
  button.add_theme_font_size_override("font_size",btn_font)
 # Reset size after theme/text changes; wrapped labels otherwise retain
 # the previous large minimum during a landscape/portrait transition.
 for c in [heading,subheading,report_label,feedback_label,page_label,request_button,close_button,previous_button,next_button]:
  c.reset_size()
 var head_h:=maxf(24.0,float(heading.get_combined_minimum_size().y))
 var sub_h:=maxf(20.0,float(subheading.get_combined_minimum_size().y))
 var nav_h:=40.0 if small else 44.0
 var btn_h:=44.0 if small or portrait else 54.0
 var fb_h:=60.0 if portrait else (40.0 if small else 48.0)
 var y:=pad
 _rect(heading,Rect2(pad,y,inner,head_h))
 y+=head_h+2.0
 _rect(subheading,Rect2(pad,y,inner,sub_h))
 y+=sub_h+8.0
 var btn_y:=height-pad-btn_h-(btn_h+6.0 if portrait else 0.0)
 var fb_y:=btn_y-fb_h-4.0
 var nav_y:=fb_y-nav_h-4.0
 var report_h:=nav_y-y-4.0
 _rect(report_label,Rect2(pad,y,inner,report_h))
 var nav_w:=64.0 if portrait or small else 96.0
 var nav_gap:=6.0
 _rect(previous_button,Rect2(pad,nav_y,nav_w,nav_h))
 _rect(next_button,Rect2(pad+inner-nav_w,nav_y,nav_w,nav_h))
 _rect(page_label,Rect2(pad+nav_w+nav_gap,nav_y,inner-2.0*(nav_w+nav_gap),nav_h))
 _rect(feedback_label,Rect2(pad,fb_y,inner,fb_h))
 if portrait:
  _rect(request_button,Rect2(pad,btn_y,inner,btn_h))
  _rect(close_button,Rect2(pad,btn_y+btn_h+6.0,inner,btn_h))
 else:
  var btn_gap:=10.0
  var req_w:float=(inner-btn_gap)*.70
  _rect(request_button,Rect2(pad,btn_y,req_w,btn_h))
  _rect(close_button,Rect2(pad+req_w+btn_gap,btn_y,inner-req_w-btn_gap,btn_h))

func _show_page()->void:
 if pages.is_empty():return
 page_index=clampi(page_index,0,pages.size()-1)
 var text:String=pages[page_index].text
 var page_text:String="%s · %d/%d"%[pages[page_index].title,page_index+1,pages.size()]
 if report_label.text!=text:report_label.text=text
 if page_label.text!=page_text:page_label.text=page_text
 previous_button.disabled=page_index<=0
 next_button.disabled=page_index>=pages.size()-1

func change_page(delta:int)->void:
 if not opened or pages.is_empty():return
 var previous:=page_index
 page_index=clampi(page_index+delta,0,pages.size()-1)
 if previous==page_index:return
 _show_page()
 _layout()

func sync_snapshot(snap: Dictionary, feedback := "") -> void:
 if not feedback.is_empty():_last_feedback=feedback
 var next_pages:=Institutions.report_pages(snap)
 var old_index:=page_index
 var previous_pages:=pages
 pages=next_pages
 _show_page()
 var changed:bool=previous_pages!=pages or old_index!=page_index
 if feedback_label.text!=_last_feedback:
  feedback_label.text=_last_feedback
  changed=true
 var civic:Dictionary=snap.civic
 var can_request:bool=civic.stage=="idle"
 var request_text:String="Solicitar reparación (0 Vélix)" if can_request else ("Taller restaurado (3/3)" if civic.stage=="complete" else "Obra en curso")
 if request_button.text!=request_text:
  request_button.text=request_text
  changed=true
 request_button.disabled=not can_request
 if changed:_layout()

func open(snap: Dictionary) -> void:
 if opened:
  sync_snapshot(snap)
  return
 clear_actions()
 _last_feedback = ""
 page_index=0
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
 for b in [request_button, close_button,previous_button,next_button]:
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
  if not held_actions.has(event.index):
   # Own the first press even over modal background. Duplicate press IDs
   # cannot change the target to a potentially consequential action.
   held_actions[event.index]=button_at(event.position)
  return true
 if not held_actions.has(event.index):
  return true
 var b: Button = held_actions[event.index]
 held_actions.erase(event.index)
 if not event.canceled and is_instance_valid(b) and b.is_visible_in_tree() and not b.disabled and b.get_global_rect().has_point(event.position):
  b.pressed.emit()
 return true

func handle_drag(event:InputEventScreenDrag)->bool:
 if not opened:return false
 if held_actions.has(event.index):
  var b:Button=held_actions[event.index]
  if is_instance_valid(b) and not b.get_global_rect().has_point(event.position):
   held_actions[event.index]=null
 return true

func clear_actions() -> void:
 held_actions.clear()

func _notification(what: int) -> void:
 if what in [NOTIFICATION_APPLICATION_FOCUS_OUT, NOTIFICATION_APPLICATION_PAUSED, NOTIFICATION_WM_WINDOW_FOCUS_OUT]:
  clear_actions()
  close()
