extends Node
signal menu_visibility_changed()
## Local presentation preferences. No resolution changes, gameplay effects,
## telemetry, or claims of measured performance without a graphical device.
enum Preset { SAVING, BALANCED, HIGH }
const NAMES := ["Ahorro", "Equilibrado", "Alto"]
const PREFS_PATH := "user://aurora_display_preferences.cfg"
const PREF_SECTION := "display"
const PREF_KEY := "quality"
var current_mode:int=Preset.BALANCED
var diagnostics_enabled:=false
var menu_open:=false
var _sun:DirectionalLight3D
var _rain:CPUParticles3D
var _weather:Node
var _original_shadow_mode:int
var _original_shadow_enabled:bool
var _original_shadow_distance:float
var _original_rain_amount:int
var _original_rain_fps:int
var _path:=""
const FRAME_WINDOW_MAX:=240
const REPORT_INTERVAL_USEC:=1000000
const MIN_P95_SAMPLES:=20
# Separate time-based event windows. No save, no telemetry. Each interval is
# measured from actual foreground process callbacks, never simulation dt.
const IMPACT_WINDOW_USEC:=2000000
const IMPACT_MIN_BASELINE_USEC:=1750000
const IMPACT_MAX_INTERVALS:=1024
var _impact_recent:Array[PackedInt64Array]=[]
var _impact_after:Array[float]=[]
var _impact_before:Array[float]=[]
var _impact_marker_usec:=-1
var _impact_committed:=false
var _impact_armed:=false
var _impact_result:Dictionary={}
var _impact_notice:=""
var _frame_samples:Array[float]=[]
var _previous_frame_usec:=-1
var _last_report_usec:=-1
var _last_p95_ms:=0.0
var _last_mean_fps:=0.0
var _last_sample_count:=0
var _diag_focused:=true
var _diag_paused:=false
var _safe_rect:=Rect2(16,16,1248,688)
var _ui_scale:=1.0
var _portrait:=false
var _anchor_top_y:=-1.0
var panel:PanelContainer
var menu_button:Button
var quality_button:Button
var diagnostics_button:Button
var diagnostics_label:Label
var _panel_margin:MarginContainer
var _panel_stack:VBoxContainer
var _drawer_box:VBoxContainer
var audio_button:Button
var _audio:Node
var held_actions:Dictionary={}

func setup(sun:DirectionalLight3D,weather:Node,storage_path:=PREFS_PATH)->void:
 assert(is_instance_valid(sun) and is_instance_valid(weather))
 _sun=sun
 _weather=weather
 _rain=weather.get_node_or_null("Bounded_Rain") as CPUParticles3D
 assert(is_instance_valid(_rain),"Weather rain emitter must exist")
 _original_shadow_mode=_sun.directional_shadow_mode
 _original_shadow_enabled=_sun.shadow_enabled
 _original_shadow_distance=_sun.directional_shadow_max_distance
 _original_rain_amount=_rain.amount
 _original_rain_fps=_rain.fixed_fps
 # Ordinary headless regression tests do not create/consume the real app preference.
 _path="" if DisplayServer.get_name()=="headless" and storage_path==PREFS_PATH else storage_path
 _apply_mode(read_preference())

func read_preference()->int:
 if _path.is_empty():return Preset.BALANCED
 var cfg:=ConfigFile.new()
 if cfg.load(_path)!=OK:return Preset.BALANCED
 var entry:Variant=cfg.get_value(PREF_SECTION,PREF_KEY,Preset.BALANCED)
 if typeof(entry)!=TYPE_INT or entry<Preset.SAVING or entry>Preset.HIGH:
  return Preset.BALANCED
 return int(entry)

func save_preference()->void:
 if _path.is_empty():return
 var cfg:=ConfigFile.new()
 cfg.set_value(PREF_SECTION,PREF_KEY,current_mode)
 # Config file contains one graphics preference, no profile, stats, or history.
 if cfg.save(_path)!=OK:push_warning("No se pudo guardar el ajuste gráfico local; se conserva en esta sesión.")

func set_mode(mode:int,save:=true)->bool:
 if mode<Preset.SAVING or mode>Preset.HIGH:return false
 if current_mode!=mode:
  _reset_measurement()
  _apply_mode(mode)
 if save:save_preference()
 return true

func cycle_mode()->void:
 set_mode((current_mode+1)%NAMES.size())

func _apply_mode(mode:int)->void:
 current_mode=mode
 if is_instance_valid(_weather) and _weather.has_method("set_terrain_detail_enabled"):
  _weather.set_terrain_detail_enabled(mode!=Preset.SAVING)
 if is_instance_valid(_weather) and _weather.has_method("set_quality_mode"):
  _weather.set_quality_mode(mode)
 match mode:
  Preset.SAVING:
   # Reduce dynamic shadow and particle cost; keep textures, wetness, sky,
   # lighting, scene geometry, animation, camera, and resolution.
   _sun.shadow_enabled=false
   _sun.directional_shadow_mode=DirectionalLight3D.SHADOW_ORTHOGONAL
   _sun.directional_shadow_max_distance=18.0
   _rain.amount=110
   _rain.fixed_fps=15
  Preset.BALANCED:
   _sun.shadow_enabled=_original_shadow_enabled
   _sun.directional_shadow_mode=DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
   _sun.directional_shadow_max_distance=minf(_original_shadow_distance,28.0)
   _rain.amount=240
   _rain.fixed_fps=24
  Preset.HIGH:
   # Restore exact V3 renderer knobs, not an approximate preset.
   _sun.shadow_enabled=_original_shadow_enabled
   _sun.directional_shadow_mode=_original_shadow_mode
   _sun.directional_shadow_max_distance=_original_shadow_distance
   _rain.amount=_original_rain_amount
   _rain.fixed_fps=_original_rain_fps
 _refresh_ui()

func configure_audio(foley:Node)->void:
 _audio=foley

func _cycle_audio()->void:
 if not is_instance_valid(_audio):return
 _audio.cycle_mode()
 if is_instance_valid(audio_button):audio_button.text=_audio.level_label()

func _make_style(bg:Color,edge:Color,radius:int,border:=1)->StyleBoxFlat:
 var sb:=StyleBoxFlat.new()
 sb.bg_color=bg
 sb.border_color=edge
 sb.set_border_width_all(border)
 sb.set_corner_radius_all(radius)
 return sb

func _style_button(button:Button,accent:bool,radius:int)->void:
 button.focus_mode=Control.FOCUS_NONE
 button.mouse_filter=Control.MOUSE_FILTER_STOP
 button.clip_text=true
 button.add_theme_color_override("font_color",Color(.95,1.0,1.0))
 button.add_theme_color_override("font_hover_color",Color.WHITE)
 button.add_theme_color_override("font_pressed_color",Color.WHITE)
 button.add_theme_color_override("font_disabled_color",Color(.60,.68,.70))
 var base:=Color(.055,.20,.24,.92) if accent else Color(.035,.075,.095,.92)
 var edge:=Color(.36,.83,.85,.86) if accent else Color(.46,.68,.74,.74)
 button.add_theme_stylebox_override("normal",_make_style(base,edge,radius))
 button.add_theme_stylebox_override("hover",_make_style(base.lightened(.16),edge,radius))
 button.add_theme_stylebox_override("pressed",_make_style(base.lightened(.24),Color.WHITE,radius))
 button.add_theme_stylebox_override("disabled",_make_style(Color(.03,.05,.06,.72),Color(.32,.40,.43,.5),radius))

func build_ui(layer:CanvasLayer)->void:
 panel=PanelContainer.new()
 panel.name="MobileQualityPanel"
 panel.mouse_filter=Control.MOUSE_FILTER_STOP
 panel.add_theme_stylebox_override("panel",_make_style(Color(.018,.038,.052,.84),Color(.42,.78,.82,.52),14))
 layer.add_child(panel)
 panel.resized.connect(_position_panel)
 _panel_margin=MarginContainer.new()
 for side in ["left","right","top","bottom"]:_panel_margin.add_theme_constant_override("margin_"+side,4)
 panel.add_child(_panel_margin)
 var stack:=VBoxContainer.new()
 _panel_stack=stack
 stack.add_theme_constant_override("separation",4)
 _panel_margin.add_child(stack)
 menu_button=Button.new()
 menu_button.name="QualityMenuToggle"
 menu_button.text="⚙"
 menu_button.tooltip_text="Mostrar u ocultar ajustes de gráficos, sonido y medición"
 _style_button(menu_button,true,12)
 menu_button.pressed.connect(toggle_menu)
 stack.add_child(menu_button)
 _drawer_box=VBoxContainer.new()
 _drawer_box.name="QualityDrawer"
 _drawer_box.add_theme_constant_override("separation",4)
 _drawer_box.visible=false
 stack.add_child(_drawer_box)
 quality_button=Button.new()
 quality_button.name="QualityModeButton"
 _style_button(quality_button,false,10)
 quality_button.pressed.connect(cycle_mode)
 _drawer_box.add_child(quality_button)
 diagnostics_button=Button.new()
 diagnostics_button.name="DiagnosticsToggleButton"
 diagnostics_button.text="Medición local · No"
 diagnostics_button.tooltip_text="Para comparar el meteorito: activa antes del aviso y mantén el mismo sitio, vista y perfil hasta 2 s después."
 diagnostics_button.toggle_mode=true
 _style_button(diagnostics_button,false,10)
 diagnostics_button.toggled.connect(set_diagnostics)
 _drawer_box.add_child(diagnostics_button)
 if is_instance_valid(_audio):
  audio_button=Button.new()
  audio_button.name="AudioModeButton"
  audio_button.text=_audio.level_label()
  audio_button.tooltip_text="Volumen local: silencio, suave, normal"
  _style_button(audio_button,false,10)
  audio_button.pressed.connect(_cycle_audio)
  _drawer_box.add_child(audio_button)
 diagnostics_label=Label.new()
 diagnostics_label.name="DiagnosticsReadout"
 diagnostics_label.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
 diagnostics_label.add_theme_color_override("font_color",Color(.91,.98,.99))
 diagnostics_label.text=""
 diagnostics_label.visible=false
 diagnostics_label.mouse_filter=Control.MOUSE_FILTER_IGNORE
 stack.add_child(diagnostics_label)
 _apply_responsive_metrics()
 _refresh_ui()

func set_menu_open(open:bool)->void:
 if menu_open==open:return
 # A held action belongs to the drawer that was visible at press time.
 clear_actions()
 menu_open=open
 if is_instance_valid(_drawer_box):_drawer_box.visible=menu_open
 _refresh_ui()
 _fit_diagnostic_panel()
 _fit_diagnostic_panel.call_deferred()
 menu_visibility_changed.emit()

func toggle_menu()->void:
 set_menu_open(not menu_open)

func set_safe_rect(rect:Rect2)->void:
 # The caller supplies viewport-logical safe bounds, already inset for device cutouts.
 if rect.size.x<=0.0 or rect.size.y<=0.0:return
 _safe_rect=rect
 _portrait=rect.size.y>rect.size.x
 _ui_scale=clampf(minf(rect.size.x/430.0,rect.size.y/844.0),.55,1.0) if _portrait else clampf(minf(rect.size.x/1280.0,rect.size.y/720.0),.2,1.0)
 _anchor_top_y=-1.0
 _apply_responsive_metrics()
 _fit_diagnostic_panel()

func set_layout(rect:Rect2,ui_scale:float,portrait:=false,anchor_top_y:=-1.0)->void:
 if rect.size.x<=0.0 or rect.size.y<=0.0:return
 _safe_rect=rect
 _ui_scale=clampf(ui_scale,.2,1.0)
 _portrait=portrait
 _anchor_top_y=anchor_top_y
 _apply_responsive_metrics()
 _fit_diagnostic_panel()

func _drawer_width()->float:
 var max_w:float=maxf(150.0,_safe_rect.size.x*(.66 if _portrait else .34))
 if not _portrait and _safe_rect.size.x<=740.0:
  max_w=minf(max_w,206.0)
 return clampf(256.0*_ui_scale,168.0,minf(256.0,max_w))

func _apply_responsive_metrics()->void:
 if not is_instance_valid(panel):return
 var pad:int=3 if _safe_rect.size.y<400.0 or _portrait else 5
 if is_instance_valid(_panel_margin):
  for side in ["left","right","top","bottom"]:_panel_margin.add_theme_constant_override("margin_"+side,pad)
 var compact_side:float=clampf(50.0*_ui_scale,38.0,48.0) if not _portrait else clampf(48.0*_ui_scale,42.0,46.0)
 var compact_h:float=clampf(42.0*_ui_scale,32.0,44.0) if not _portrait else clampf(46.0*_ui_scale,42.0,46.0)
 var drawer_w:float=_drawer_width()
 var btn_h:float=clampf(42.0*_ui_scale,28.0,42.0) if not _portrait else clampf(44.0*_ui_scale,40.0,44.0)
 var toggle_font:int=clampi(roundi(22.0*_ui_scale),16,22)
 var btn_font:int=clampi(roundi(17.0*_ui_scale),11,18)
 var diag_font:int=clampi(roundi(15.0*_ui_scale),10,15)
 if is_instance_valid(menu_button):
  menu_button.add_theme_font_size_override("font_size",toggle_font if not menu_open else clampi(btn_font+1,12,17))
  menu_button.custom_minimum_size=Vector2(drawer_w,compact_h) if menu_open else Vector2(compact_side,compact_h)
 for b in [quality_button,diagnostics_button,audio_button]:
  if is_instance_valid(b):
   b.custom_minimum_size=Vector2(drawer_w,btn_h)
   b.add_theme_font_size_override("font_size",btn_font)
 if is_instance_valid(diagnostics_label):
  diagnostics_label.custom_minimum_size=Vector2(drawer_w if menu_open else minf(drawer_w,200.0),0)
  diagnostics_label.add_theme_font_size_override("font_size",diag_font)
 var target_w:float=drawer_w+float(pad*2) if (menu_open or diagnostics_enabled) else compact_side+float(pad*2)
 panel.custom_minimum_size=Vector2(target_w,0)

func _position_panel()->void:
 if not is_instance_valid(panel):return
 var width:=maxf(panel.size.x,panel.get_combined_minimum_size().x)
 var height:=maxf(panel.size.y,panel.get_combined_minimum_size().y)
 var top_y:float=_anchor_top_y if _anchor_top_y>=_safe_rect.position.y else _safe_rect.position.y
 var x:float=clampf(_safe_rect.end.x-width,_safe_rect.position.x,maxf(_safe_rect.position.x,_safe_rect.end.x-width))
 var y:float=clampf(top_y,_safe_rect.position.y,maxf(_safe_rect.position.y,_safe_rect.end.y-height))
 panel.position=Vector2(x,y)

func blocks_touch(pos:Vector2)->bool:
 return is_instance_valid(panel) and panel.visible and panel.get_global_rect().has_point(pos)

func button_at(pos:Vector2)->Button:
 for b in [menu_button,quality_button,diagnostics_button,audio_button]:
  if is_instance_valid(b) and b.is_visible_in_tree() and b.get_global_rect().has_point(pos):return b
 return null

func handle_touch_button(event:InputEventScreenTouch)->bool:
 if event.pressed:
  if held_actions.has(event.index):return true
  var button:=button_at(event.position)
  if button==null:return false
  held_actions[event.index]=button
  return true
 if not held_actions.has(event.index):return false
 var button:Button=held_actions[event.index]
 held_actions.erase(event.index)
 if not event.canceled and is_instance_valid(button) and not button.disabled and button.is_visible_in_tree() and button.get_global_rect().has_point(event.position):
  if button==menu_button:toggle_menu()
  elif button==diagnostics_button:set_diagnostics(not diagnostics_enabled)
  elif button==audio_button:_cycle_audio()
  else:cycle_mode()
 return true

func clear_actions()->void:
 held_actions.clear()

func _refresh_ui()->void:
 if is_instance_valid(menu_button):
  menu_button.text="✕  Ajustes" if menu_open else "⚙"
 if is_instance_valid(_drawer_box):
  _drawer_box.visible=menu_open
 if not is_instance_valid(quality_button):return
 quality_button.text="◈ Gráficos · "+NAMES[current_mode]
 quality_button.tooltip_text="Cambia entre Ahorro, Equilibrado y Alto"
 if is_instance_valid(diagnostics_label) and diagnostics_enabled:
  diagnostics_label.text=diagnostic_text()

func set_diagnostics(enabled:bool)->void:
 # Toggling the readout changes button geometry; revoke earlier held actions.
 clear_actions()
 diagnostics_enabled=enabled
 _reset_measurement()
 if not is_instance_valid(diagnostics_label):return
 diagnostics_button.set_pressed_no_signal(enabled)
 diagnostics_button.text="◎ Medición · "+("Sí" if enabled else "No")
 diagnostics_label.visible=enabled
 diagnostics_label.text=diagnostic_text() if enabled else ""
 # The collapsed panel must not leave an invisible enlarged touch shield.
 _fit_diagnostic_panel()
 _fit_diagnostic_panel.call_deferred()

func _fit_diagnostic_panel()->void:
 if not is_instance_valid(panel):return
 _apply_responsive_metrics()
 var sep:int=2 if (diagnostics_enabled or _safe_rect.size.y<400.0) else 4
 if is_instance_valid(_panel_stack):_panel_stack.add_theme_constant_override("separation",sep)
 if is_instance_valid(_drawer_box):_drawer_box.add_theme_constant_override("separation",sep)
 panel.reset_size()
 _position_panel()

func diagnostic_text()->String:
 if DisplayServer.get_name()=="headless":
  return "Sin medición gráfica (modo headless)"
 var renderer:=String(RenderingServer.get_current_rendering_method())
 var driver:=String(RenderingServer.get_current_rendering_driver_name())
 if not _impact_result.is_empty():return format_impact()
 if not _impact_notice.is_empty():return _impact_notice+"\n"+format_diagnostic(renderer,driver).split("\n")[0]
 if _impact_armed:return "Impacto · mantén sitio y cámara\nMismo perfil, hasta 2 s después"
 return format_diagnostic(renderer,driver)

func format_diagnostic(renderer:String,driver:String)->String:
 # The two measures describe the same observed interval window, not theoretical FPS.
 var rate:="%.1f FPS" % _last_mean_fps if _last_sample_count>0 else "FPS: esperando muestra"
 var p95:="p95 %.1f ms" % _last_p95_ms if _last_sample_count>=MIN_P95_SAMPLES else "p95 —"
 return "%s · %s\nMedia local · n=%d\n%s / %s" % [rate,p95,_last_sample_count,renderer,driver]

static func percentile95(samples:Array[float])->float:
 if samples.is_empty():return 0.0
 var sorted:=samples.duplicate()
 sorted.sort()
 return sorted[clampi(ceili(.95*sorted.size())-1,0,sorted.size()-1)]

func _reset_measurement()->void:
 _impact_recent.clear()
 _impact_after.clear()
 _impact_before.clear()
 _impact_marker_usec=-1
 _impact_committed=false
 _impact_armed=false
 _impact_result={}
 _impact_notice=""
 _frame_samples.clear()
 _previous_frame_usec=-1
 _last_report_usec=-1
 _last_p95_ms=0.0
 _last_mean_fps=0.0
 _last_sample_count=0

func _observe_frame(now_usec:int)->bool:
 # Wall-clock process callback intervals; not scaled/clamped simulation delta.
 # A long *foreground* frame remains in the window so stalls are represented.
 if _previous_frame_usec<0 or now_usec<_previous_frame_usec:
  if _previous_frame_usec>=0:_reset_measurement()
  _previous_frame_usec=now_usec
  _last_report_usec=now_usec
  return false
 if now_usec==_previous_frame_usec:return false
 var interval_start:=_previous_frame_usec
 var interval_ms:=float(now_usec-interval_start)/1000.0
 _previous_frame_usec=now_usec
 _observe_impact_interval(interval_start,now_usec)
 _frame_samples.append(interval_ms)
 if _frame_samples.size()>FRAME_WINDOW_MAX:_frame_samples.pop_front()
 if now_usec-_last_report_usec<REPORT_INTERVAL_USEC:return false
 _last_report_usec=now_usec
 _last_sample_count=_frame_samples.size()
 var total_ms:=0.0
 for ms in _frame_samples:total_ms+=ms
 _last_mean_fps=1000.0*float(_last_sample_count)/total_ms if total_ms>0.0 else 0.0
 _last_p95_ms=percentile95(_frame_samples) if _last_sample_count>=MIN_P95_SAMPLES else 0.0
 return true

func _notification(what:int)->void:
 match what:
  NOTIFICATION_APPLICATION_FOCUS_OUT,NOTIFICATION_WM_WINDOW_FOCUS_OUT:_diag_focused=false
  NOTIFICATION_APPLICATION_FOCUS_IN,NOTIFICATION_WM_WINDOW_FOCUS_IN:_diag_focused=true
  NOTIFICATION_APPLICATION_PAUSED:_diag_paused=true
  NOTIFICATION_APPLICATION_RESUMED:_diag_paused=false
  _:return
 _reset_measurement()
 if diagnostics_enabled and is_instance_valid(diagnostics_label):
  diagnostics_label.text=diagnostic_text()

func _process(_delta:float)->void:
 if not diagnostics_enabled or not _diag_focused or _diag_paused:return
 if DisplayServer.get_name()=="headless":return
 var was_ready:=not _impact_result.is_empty()
 var reported:=_observe_frame(Time.get_ticks_usec())
 var now_ready:=not _impact_result.is_empty()
 if (reported or was_ready!=now_ready) and is_instance_valid(diagnostics_label):
  diagnostics_label.text=diagnostic_text()

func impact_diagnostics_live()->bool:
 return diagnostics_enabled and _diag_focused and not _diag_paused and DisplayServer.get_name()!="headless"

func arm_impact_diagnostics()->void:
 if not impact_diagnostics_live():return
 _impact_armed=true
 _impact_notice=""
 if is_instance_valid(diagnostics_label):diagnostics_label.text=diagnostic_text()

func begin_impact_diagnostics()->void:
 if not impact_diagnostics_live() or not _impact_armed:return
 _mark_impact(Time.get_ticks_usec())

func commit_impact_diagnostics()->void:
 if not impact_diagnostics_live():return
 if _impact_marker_usec>=0:_impact_committed=true

func abort_impact_diagnostics()->void:
 if not impact_diagnostics_live():return
 _clear_impact("Impacto sin medición")

func _clear_impact(message:String="")->void:
 _impact_after.clear()
 _impact_before.clear()
 _impact_marker_usec=-1
 _impact_committed=false
 _impact_armed=false
 _impact_notice=message
 _impact_result={}

# Internal deterministic helper tested with synthetic timestamps. Only the
# graphical guard above invokes it from game code.
func _mark_impact(now_usec:int)->void:
 _clear_impact()
 for interval in _impact_recent:
  # Include full intervals ending before the marker and overlapping the
  # prior 2s window; never clamp a long foreground frame.
  if interval[1]<=now_usec and interval[1]>now_usec-IMPACT_WINDOW_USEC:
   _impact_before.append(float(interval[1]-interval[0])/1000.0)
 var total_before:=0.0
 for ms in _impact_before:total_before+=ms
 if total_before*1000.0<IMPACT_MIN_BASELINE_USEC:
  _clear_impact("Impacto: faltó muestra previa")
  return
 _impact_marker_usec=now_usec
 _impact_armed=true

func _observe_impact_interval(start_usec:int,end_usec:int)->void:
 if end_usec<=start_usec:return
 if _impact_marker_usec>=0 and end_usec>_impact_marker_usec:
  # Preserve the whole interval crossing the marker: GPU/CPU hitch is
  # precisely the interval we must not trim or lose to a rolling window.
  _impact_after.append(float(end_usec-start_usec)/1000.0)
  if _impact_after.size()>IMPACT_MAX_INTERVALS:
   _clear_impact("Impacto: límite de muestras")
  elif end_usec-_impact_marker_usec>=IMPACT_WINDOW_USEC:
   if _impact_committed:
    _impact_result={"mode":current_mode,"before":impact_statistics(_impact_before),"after":impact_statistics(_impact_after)}
    _impact_before.clear()
    _impact_after.clear()
    _impact_marker_usec=-1
    _impact_committed=false
    _impact_armed=false
   else:_clear_impact("Impacto sin confirmación")
 _impact_recent.append(PackedInt64Array([start_usec,end_usec]))
 while not _impact_recent.is_empty() and (_impact_recent[0][1]<=end_usec-IMPACT_WINDOW_USEC or _impact_recent.size()>IMPACT_MAX_INTERVALS):
  _impact_recent.pop_front()

static func impact_statistics(samples:Array[float])->Dictionary:
 if samples.is_empty():return {}
 var total:=0.0
 var worst:=0.0
 var misses:=0
 for interval in samples:
  total+=interval
  worst=maxf(worst,interval)
  if interval>33.3:misses+=1
 return {"fps":1000.0*float(samples.size())/total,"p95":percentile95(samples) if samples.size()>=MIN_P95_SAMPLES else -1.0,"worst":worst,"over":misses,"n":samples.size()}

func format_impact()->String:
 if _impact_result.is_empty():return ""
 var a:Dictionary=_impact_result.before
 var b:Dictionary=_impact_result.after
 return "FPS · p95/máx ms · >33.3/n\nAntes %s\nImpacto %s" % [_impact_row(a),_impact_row(b)]

func _impact_row(row:Dictionary)->String:
 return "%.1f/ %s/ %.1f/ %d/ %d" % [row.fps,"%.1f" % row.p95 if row.p95>=0 else "—",row.worst,row.over,row.n]
