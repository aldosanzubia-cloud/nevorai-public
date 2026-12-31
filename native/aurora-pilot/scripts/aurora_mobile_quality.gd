extends Node
## Local presentation preferences. No resolution changes, gameplay effects,
## telemetry, or claims of measured performance without a graphical device.
enum Preset { SAVING, BALANCED, HIGH }
const NAMES := ["Ahorro", "Equilibrado", "Alto"]
const PREFS_PATH := "user://aurora_display_preferences.cfg"
const PREF_SECTION := "display"
const PREF_KEY := "quality"
var current_mode:int=Preset.BALANCED
var diagnostics_enabled:=false
var _sun:DirectionalLight3D
var _rain:CPUParticles3D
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
var panel:PanelContainer
var quality_button:Button
var diagnostics_button:Button
var diagnostics_label:Label
var _panel_stack:VBoxContainer
var audio_button:Button
var _audio:Node
var held_actions:Dictionary={}

func setup(sun:DirectionalLight3D,weather:Node,storage_path:=PREFS_PATH)->void:
 assert(is_instance_valid(sun) and is_instance_valid(weather))
 _sun=sun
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

func build_ui(layer:CanvasLayer)->void:
 panel=PanelContainer.new()
 panel.name="MobileQualityPanel"
 panel.custom_minimum_size=Vector2(287,0)
 layer.add_child(panel)
 panel.resized.connect(_position_panel)
 var margin:=MarginContainer.new()
 for side in ["left","right","top","bottom"]:margin.add_theme_constant_override("margin_"+side,6)
 panel.add_child(margin)
 var stack:=VBoxContainer.new()
 _panel_stack=stack
 stack.add_theme_constant_override("separation",6)
 margin.add_child(stack)
 quality_button=Button.new()
 quality_button.custom_minimum_size=Vector2(273,46)
 quality_button.add_theme_font_size_override("font_size",20)
 quality_button.pressed.connect(cycle_mode)
 stack.add_child(quality_button)
 diagnostics_button=Button.new()
 diagnostics_button.custom_minimum_size=Vector2(273,46)
 diagnostics_button.add_theme_font_size_override("font_size",18)
 diagnostics_button.text="Medición local · No"
 diagnostics_button.tooltip_text="Para comparar el meteorito: activa antes del aviso y mantén el mismo sitio, vista y perfil hasta 2 s después."
 diagnostics_button.toggle_mode=true
 diagnostics_button.toggled.connect(set_diagnostics)
 stack.add_child(diagnostics_button)
 if is_instance_valid(_audio):
  audio_button=Button.new()
  audio_button.custom_minimum_size=Vector2(273,46)
  audio_button.add_theme_font_size_override("font_size",18)
  audio_button.text=_audio.level_label()
  audio_button.tooltip_text="Volumen local: silencio, suave, normal"
  audio_button.pressed.connect(_cycle_audio)
  stack.add_child(audio_button)
 diagnostics_label=Label.new()
 diagnostics_label.custom_minimum_size=Vector2(273,0)
 diagnostics_label.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
 diagnostics_label.add_theme_font_size_override("font_size",16)
 diagnostics_label.text=""
 diagnostics_label.visible=false
 diagnostics_label.mouse_filter=Control.MOUSE_FILTER_IGNORE
 stack.add_child(diagnostics_label)
 _position_panel()
 _refresh_ui()

func set_safe_rect(rect:Rect2)->void:
 # The caller supplies viewport-logical safe bounds, already inset for device cutouts.
 if rect.size.x<=0.0 or rect.size.y<=0.0:return
 _safe_rect=rect
 _position_panel()

func _position_panel()->void:
 if not is_instance_valid(panel):return
 var width:=maxf(panel.size.x,panel.get_combined_minimum_size().x)
 panel.position=Vector2(maxf(_safe_rect.position.x,_safe_rect.end.x-width),_safe_rect.position.y)

func blocks_touch(pos:Vector2)->bool:
 return is_instance_valid(panel) and panel.visible and panel.get_global_rect().has_point(pos)

func button_at(pos:Vector2)->Button:
 for b in [quality_button,diagnostics_button,audio_button]:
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
  if button==diagnostics_button:set_diagnostics(not diagnostics_enabled)
  elif button==audio_button:_cycle_audio()
  else:cycle_mode()
 return true

func clear_actions()->void:
 held_actions.clear()

func _refresh_ui()->void:
 if not is_instance_valid(quality_button):return
 quality_button.text="Gráficos · "+NAMES[current_mode]
 quality_button.tooltip_text="Cambia entre Ahorro, Equilibrado y Alto"
 if is_instance_valid(diagnostics_label) and diagnostics_enabled:
  diagnostics_label.text=diagnostic_text()

func set_diagnostics(enabled:bool)->void:
 diagnostics_enabled=enabled
 _reset_measurement()
 if not is_instance_valid(diagnostics_label):return
 diagnostics_button.set_pressed_no_signal(enabled)
 diagnostics_button.text="Medición local · "+("Sí" if enabled else "No")
 diagnostics_label.visible=enabled
 diagnostics_label.text=diagnostic_text() if enabled else ""
 # The collapsed panel must not leave an invisible enlarged touch shield.
 _fit_diagnostic_panel()
 _fit_diagnostic_panel.call_deferred()

func _fit_diagnostic_panel()->void:
 if not is_instance_valid(panel):return
 if is_instance_valid(_panel_stack):_panel_stack.add_theme_constant_override("separation",3 if diagnostics_enabled else 6)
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

