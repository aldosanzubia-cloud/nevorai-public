extends Control
## Simulated in-world phone only. No OS calls, network, real contact numbers,
## economy, permission requests or saved real-world data.
signal aid_requested(service: String)
signal aid_cancel_requested()
signal opened_changed(value: bool)
var opened:=false
var available:=true
var busy:=false
var cancel_available:=false
var safe_rect:=Rect2()
var scale_ui:=1.0
var panel_rect:=Rect2()
var held_actions:Dictionary={}
var open_button:Button
var close_button:Button
var medical_button:Button
var security_button:Button
var frame:Panel
var heading:Label
var caption:Label
var status:Label
var event_alert:=""
var weather_alert:=""
var status_text:="Acércate a la explanada de la clínica o Paseo Sur y permanece en suelo a menos de 2 m del punto de ayuda."

func _ready()->void:
 mouse_filter=Control.MOUSE_FILTER_IGNORE
 open_button=make_button("▣  Teléfono",true)
 open_button.name="OpenPhone"
 open_button.pressed.connect(open)
 frame=Panel.new()
 frame.name="PhoneFrame"
 frame.mouse_filter=Control.MOUSE_FILTER_STOP
 frame.add_theme_stylebox_override("panel",style(Color(.022,.045,.060,.97),Color(.29,.68,.73,.95),22))
 add_child(frame)
 heading=make_label("A U R O R A   /   RED LOCAL",true)
 caption=make_label("SERVICIOS  ·  solo simulación del juego")
 medical_button=make_button("+  Solicitar asistencia médica",true)
 security_button=make_button("◇  Seguridad · Próximamente",true)
 medical_button.name="RequestMedical"
 security_button.name="RequestSecurity"
 medical_button.pressed.connect(func():request_aid("medical"))
 security_button.pressed.connect(cancel_aid)
 status=make_label(status_text)
 status.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
 close_button=make_button("‹  Cerrar teléfono",false)
 close_button.name="ClosePhone"
 close_button.pressed.connect(close)
 set_response_status(status_text,false)
 _refresh()

func style(bg:Color,edge:Color,r:int)->StyleBoxFlat:
 var sb:=StyleBoxFlat.new()
 sb.bg_color=bg
 sb.border_color=edge
 sb.set_border_width_all(2)
 sb.set_corner_radius_all(r)
 return sb

func make_label(text:String,_title:=false)->Label:
 var l:=Label.new()
 l.text=text
 l.mouse_filter=Control.MOUSE_FILTER_IGNORE
 l.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
 l.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
 l.add_theme_color_override("font_color",Color(.77,.96,.94) if _title else Color(.92,.97,.98))
 frame.add_child(l)
 return l

func make_button(text:String,primary:bool)->Button:
 var b:=Button.new()
 b.text=text
 b.focus_mode=Control.FOCUS_NONE
 b.mouse_filter=Control.MOUSE_FILTER_STOP
 b.clip_text=true
 b.add_theme_color_override("font_color",Color(.92,1.0,1.0))
 b.add_theme_color_override("font_hover_color",Color.WHITE)
 b.add_theme_color_override("font_pressed_color",Color.WHITE)
 b.add_theme_color_override("font_disabled_color",Color(.56,.68,.69))
 var base:=Color(.07,.23,.25,.98) if primary else Color(.08,.11,.15,.98)
 var edge:=Color(.30,.78,.82,.86) if primary else Color(.47,.64,.70,.75)
 b.add_theme_stylebox_override("normal",style(base,edge,13))
 b.add_theme_stylebox_override("hover",style(base.lightened(.15),edge,13))
 b.add_theme_stylebox_override("pressed",style(base.lightened(.27),Color.WHITE,13))
 b.add_theme_stylebox_override("disabled",style(Color(.035,.06,.075,.9),Color(.26,.39,.42,.70),13))
 if frame==null:add_child(b)
 else:frame.add_child(b)
 return b

func _rect(c:Control,r:Rect2)->void:
 c.position=r.position
 c.size=r.size

func apply_layout(v:Vector2,safe:Rect2,scale:float,portrait:=false,anchor_y:=-1.0)->void:
 size=v
 safe_rect=safe
 scale_ui=clampf(scale,.2,1.0)
 var is_portrait:bool=portrait or safe.size.y>safe.size.x
 var s:=scale_ui
 if is_portrait:
  var m:float=clampf(12.0*s,8.0,14.0)
  var btn_w:float=clampf(114.0*s,92.0,124.0)
  var btn_h:float=clampf(48.0*s,45.0,50.0)
  var top_y:float=anchor_y if anchor_y>=safe.position.y else safe.position.y+m+84.0
  open_button.text="▣  Tel." if btn_w<112.0 else "▣  Teléfono"
  open_button.add_theme_font_size_override("font_size",clampi(roundi(16.0*s),12,17))
  _rect(open_button,Rect2(Vector2(safe.position.x+m,top_y),Vector2(btn_w,btn_h)))
  var width:=minf(safe.size.x-20.0,360.0)
  var height:=minf(safe.size.y-32.0,470.0)
  panel_rect=Rect2(safe.get_center()-Vector2(width,height)*.5,Vector2(width,height))
  _rect(frame,panel_rect)
  var margin:=clampf(16.0*s,12.0,18.0)
  var inner:=width-2.0*margin
  var modal_btn_h:=clampf(52.0*s,46.0,56.0)
  var btn_font:=clampi(roundi(17.0*s),13,18)
  for b in [medical_button,security_button,close_button]:
   b.add_theme_font_size_override("font_size",btn_font)
  heading.add_theme_font_size_override("font_size",clampi(roundi(19.0*s),14,20))
  caption.add_theme_font_size_override("font_size",clampi(roundi(14.0*s),11,15))
  status.add_theme_font_size_override("font_size",clampi(roundi(16.0*s),12,17))
  _rect(heading,Rect2(margin,14.0,inner,30.0))
  _rect(caption,Rect2(margin,44.0,inner,24.0))
  _rect(medical_button,Rect2(margin,78.0,inner,modal_btn_h))
  _rect(security_button,Rect2(margin,78.0+modal_btn_h+10.0,inner,modal_btn_h))
  var status_top:float=78.0+modal_btn_h*2.0+20.0
  var close_top:float=height-modal_btn_h-14.0
  _rect(status,Rect2(margin,status_top,inner,maxf(60.0,close_top-status_top-10.0)))
  _rect(close_button,Rect2(margin,close_top,inner,modal_btn_h))
  return
 # Below the status/dialogue, above the idle joystick. The opener is the only
 # phone control shown during ordinary gameplay.
 open_button.text="▣  Teléfono"
 open_button.add_theme_font_size_override("font_size",maxi(8,roundi(25*s)))
 _rect(open_button,Rect2(safe.position+Vector2(18,232)*s,Vector2(188,94)*s))
 var width:=minf(safe.size.x-32*s,590*s)
 var height:=minf(safe.size.y-32*s,650*s)
 panel_rect=Rect2(safe.get_center()-Vector2(width,height)*.5,Vector2(width,height))
 _rect(frame,panel_rect)
 var margin:=24*s
 var inner:=width-2*margin
 for b in [medical_button,security_button,close_button]:
  b.add_theme_font_size_override("font_size",maxi(8,roundi(25*s)))
 heading.add_theme_font_size_override("font_size",maxi(8,roundi(27*s)))
 caption.add_theme_font_size_override("font_size",maxi(8,roundi(19*s)))
 status.add_theme_font_size_override("font_size",maxi(8,roundi(23*s)))
 _rect(heading,Rect2(margin,17*s,inner,42*s))
 _rect(caption,Rect2(margin,61*s,inner,38*s))
 _rect(medical_button,Rect2(margin,112*s,inner,94*s))
 _rect(security_button,Rect2(margin,222*s,inner,94*s))
 _rect(status,Rect2(margin,331*s,inner,174*s))
 _rect(close_button,Rect2(margin,height-112*s,inner,94*s))

func _refresh()->void:
 if not is_instance_valid(frame):return
 open_button.visible=available and not opened
 frame.visible=opened
 medical_button.disabled=busy
 security_button.disabled=not cancel_available
 security_button.text="×  Cancelar solicitud" if cancel_available else "◇  Seguridad · Próximamente"
 status.text=event_alert if not event_alert.is_empty() else (weather_alert if not busy and not weather_alert.is_empty() else status_text)

func set_available(value:bool)->void:
 if available==value:return
 available=value
 if not available and opened:close()
 _refresh()

func open()->void:
 if not available or opened:return
 clear_actions()
 opened=true
 _refresh()
 opened_changed.emit(true)

func close()->void:
 if not opened:return
 clear_actions()
 opened=false
 _refresh()
 opened_changed.emit(false)

func set_response_status(text:String,is_busy:bool,can_cancel:=false)->void:
 var next_text:=text.substr(0,160)
 var next_cancel:=is_busy and can_cancel
 if status_text==next_text and busy==is_busy and cancel_available==next_cancel:return
 status_text=next_text
 busy=is_busy
 cancel_available=next_cancel
 _refresh()

func cancel_aid()->void:
 if not opened or not cancel_available:return
 set_response_status("Cancelando la solicitud…",true,false)
 if not aid_cancel_requested.has_connections():
  set_response_status("No se pudo cancelar. Revisa el estado.",true,false)
  return
 aid_cancel_requested.emit()

func request_aid(service:String)->void:
 if not opened or busy or service!="medical":return
 # Set pending synchronously before signal dispatch; prevents a second finger
 # requesting another service while the receiver is accepting this request.
 set_response_status("Solicitud al centro de ayuda…",true)
 if not aid_requested.has_connections():
  set_response_status("Servicio local no disponible.",false)
  return
 aid_requested.emit(service)

func button_at(p:Vector2)->Button:
 for b in [open_button,medical_button,security_button,close_button]:
  if is_instance_valid(b) and b.is_visible_in_tree() and b.get_global_rect().has_point(p):return b
 return null

func handle_touch(event:InputEventScreenTouch)->bool:
 if event.canceled:
  clear_actions()
  return opened
 if event.pressed:
  var b:=button_at(event.position)
  if b!=null:held_actions[event.index]=b
  return opened or b!=null
 if not held_actions.has(event.index):return opened
 var b:Button=held_actions[event.index]
 held_actions.erase(event.index)
 if not event.canceled and is_instance_valid(b) and b.is_visible_in_tree() and not b.disabled and b.get_global_rect().has_point(event.position):b.pressed.emit()
 return true

func clear_actions()->void:
 held_actions.clear()

func _notification(what:int)->void:
 if what in [NOTIFICATION_APPLICATION_FOCUS_OUT,NOTIFICATION_APPLICATION_PAUSED,NOTIFICATION_WM_WINDOW_FOCUS_OUT]:
  clear_actions()
  close()


func set_event_alert(message:String)->void:
 if event_alert==message:return
 event_alert=message.substr(0,125)
 _refresh()

func set_weather_alert(message:String)->void:
 if weather_alert==message:return
 weather_alert=message.substr(0,125)
 _refresh()
