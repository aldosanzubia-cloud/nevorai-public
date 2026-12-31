extends Control
## Responsive pilot controls in viewport coordinates. No game state or economy here.
## Android safe-area is mapped through the project's keep-aspect 1280x720 canvas.
var status:Label
var dialogue:Label
var move_hint:Label
var look_hint:Label
var trade_title:Label
var offer_btn:Button
var jump_btn:Button
var confirm_btn:Button
var cancel_btn:Button
var talk_btn:Button
var safe_rect:=Rect2()
var status_panel:=Rect2()
var trade_panel:=Rect2()
var idle_center:=Vector2.ZERO
var joystick_center:=Vector2.ZERO
var joystick_vector:=Vector2.ZERO
var joystick_active:=false
var joystick_radius:=70.0
var knob_radius:=25.0
var scale_ui:=1.0
var modal:=false
var held_actions:Dictionary={}
var tracked_buttons:Array[Button]=[]

static func safe_area_for_canvas(canvas:Vector2,window:Vector2,area:Rect2)->Rect2:
 # Accept only a valid safe rect in window pixels. Project stretch=canvas_items, aspect=keep.
 if canvas.x<=0 or canvas.y<=0 or window.x<=0 or window.y<=0:return Rect2(Vector2.ZERO,canvas)
 if area.size.x<=0 or area.size.y<=0:return Rect2(Vector2.ZERO,canvas)
 var s:float=min(window.x/canvas.x,window.y/canvas.y)
 var origin:Vector2=(window-canvas*s)*.5
 var cut:Rect2=Rect2((area.position-origin)/s,area.size/s).intersection(Rect2(Vector2.ZERO,canvas))
 if cut.size.x<canvas.x*.5 or cut.size.y<canvas.y*.5:return Rect2(Vector2.ZERO,canvas)
 return cut

func get_android_safe_area(canvas:Vector2)->Rect2:
 if OS.get_name()!="Android":return Rect2(Vector2.ZERO,canvas)
 var a:Rect2i=DisplayServer.get_display_safe_area()
 var w:Vector2i=DisplayServer.window_get_size()
 var p:Vector2i=DisplayServer.window_get_position()
 return safe_area_for_canvas(canvas,Vector2(w),Rect2(Vector2(a.position-p),Vector2(a.size)))

func _ready()->void:
 mouse_filter=Control.MOUSE_FILTER_IGNORE
 status=make_label("Estado")
 status.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
 dialogue=make_label("")
 dialogue.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
 move_hint=make_label("Arrastra · caminar / correr")
 move_hint.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
 look_hint=make_label("Desliza para mirar")
 look_hint.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
 trade_title=make_label("Escáner de pulso · 115 Vélix")
 offer_btn=make_button("Ver escáner",true)
 jump_btn=make_button("↑  Saltar",false)
 confirm_btn=make_button("Confirmar",true)
 cancel_btn=make_button("Cancelar",false)
 talk_btn=make_button("Hablar con Sair",true)
 tracked_buttons=[offer_btn,jump_btn,confirm_btn,cancel_btn,talk_btn]
 get_viewport().size_changed.connect(update_layout)
 update_layout()
 set_modal(false)

func make_label(content:String)->Label:
 var label:=Label.new()
 label.text=content
 label.mouse_filter=Control.MOUSE_FILTER_IGNORE
 label.add_theme_color_override("font_color",Color(.93,.98,1.0))
 label.add_theme_color_override("font_shadow_color",Color(0,0,0,.92))
 label.add_theme_constant_override("shadow_offset_x",1)
 label.add_theme_constant_override("shadow_offset_y",2)
 add_child(label)
 return label

func panel_style(c:Color,b:Color,radius:int)->StyleBoxFlat:
 var sb:=StyleBoxFlat.new()
 sb.bg_color=c
 sb.border_color=b
 sb.set_border_width_all(1)
 sb.set_corner_radius_all(radius)
 return sb

func make_button(content:String,primary:bool)->Button:
 var b:=Button.new()
 b.text=content
 b.focus_mode=Control.FOCUS_NONE
 b.mouse_filter=Control.MOUSE_FILTER_STOP
 b.add_theme_color_override("font_color",Color(.96,1.0,1.0))
 b.add_theme_color_override("font_hover_color",Color.WHITE)
 b.add_theme_color_override("font_pressed_color",Color.WHITE)
 b.add_theme_color_override("font_disabled_color",Color(.65,.70,.72))
 var base:=Color(.055,.20,.24,.90) if primary else Color(.045,.075,.095,.91)
 var edge:=Color(.36,.83,.85,.86) if primary else Color(.50,.65,.72,.75)
 b.add_theme_stylebox_override("normal",panel_style(base,edge,16))
 b.add_theme_stylebox_override("hover",panel_style(base.lightened(.17),edge,16))
 b.add_theme_stylebox_override("pressed",panel_style(base.lightened(.25),Color.WHITE,16))
 b.add_theme_stylebox_override("disabled",panel_style(Color(.04,.05,.06,.70),Color(.35,.40,.43,.5),16))
 add_child(b)
 return b

func rect_set(c:Control,r:Rect2)->void:
 c.position=r.position
 c.size=r.size

func update_layout()->void:
 var v:=get_viewport().get_visible_rect().size
 apply_layout(v,get_android_safe_area(v))

func apply_layout(v:Vector2,safe:Rect2)->void:
 size=v
 safe_rect=safe
 var s:float=max(.2,min(safe.size.x/1280.0,safe.size.y/720.0))
 scale_ui=s
 var m:=18.0*s
 var gap:=12.0*s
 var left:=safe.position.x+m
 var top:=safe.position.y+m
 var right:=safe.end.x-m
 var bottom:=safe.end.y-m
 var action_h:=90.0*s
 var jump_w:=126.0*s
 var action_w:=260.0*s
 for button in tracked_buttons:
  button.add_theme_font_size_override("font_size",maxi(8,roundi(26*s)))
 var status_w:float=min(safe.size.x*.60,770.0*s)
 status_panel=Rect2(Vector2(left,top),Vector2(status_w,106*s))
 status.add_theme_font_size_override("font_size",maxi(8,roundi(22*s)))
 rect_set(status,Rect2(status_panel.position+Vector2(14,8)*s,status_panel.size-Vector2(28,16)*s))
 dialogue.add_theme_font_size_override("font_size",maxi(8,roundi(21*s)))
 rect_set(dialogue,Rect2(Vector2(left+10*s,top+120*s),Vector2(status_w-20*s,88*s)))
 var action_x:=right-jump_w-gap-action_w
 var action_y:=bottom-action_h
 rect_set(jump_btn,Rect2(Vector2(right-jump_w,action_y),Vector2(jump_w,action_h)))
 rect_set(offer_btn,Rect2(Vector2(action_x,action_y),Vector2(action_w,action_h)))
 rect_set(talk_btn,Rect2(Vector2(action_x,action_y-action_h-gap),Vector2(action_w,action_h)))
 var dialog_w:=470.0*s
 var dialog_x:=right-dialog_w
 trade_panel=Rect2(Vector2(dialog_x-14*s,bottom-action_h-66*s),Vector2(dialog_w+14*s,action_h+72*s))
 rect_set(trade_title,Rect2(Vector2(dialog_x,trade_panel.position.y+9*s),Vector2(dialog_w,48*s)))
 trade_title.add_theme_font_size_override("font_size",maxi(8,roundi(22*s)))
 var dialog_btn_w:float=(dialog_w-gap)*.5
 rect_set(confirm_btn,Rect2(Vector2(dialog_x,bottom-action_h),Vector2(dialog_btn_w,action_h)))
 rect_set(cancel_btn,Rect2(Vector2(dialog_x+dialog_btn_w+gap,bottom-action_h),Vector2(dialog_btn_w,action_h)))
 joystick_radius=82.0*s
 knob_radius=27.0*s
 idle_center=Vector2(left+140*s,bottom-140*s)
 joystick_center=clamp_center(joystick_center if joystick_active else idle_center)
 rect_set(move_hint,Rect2(Vector2(left,bottom-32*s),Vector2(280*s,26*s)))
 move_hint.add_theme_font_size_override("font_size",maxi(8,roundi(16*s)))
 rect_set(look_hint,Rect2(Vector2(right-300*s,top+270*s),Vector2(300*s,36*s)))
 look_hint.add_theme_font_size_override("font_size",maxi(8,roundi(18*s)))
 queue_redraw()

func clamp_center(c:Vector2)->Vector2:
 var r:=joystick_radius+5*scale_ui
 return Vector2(clampf(c.x,safe_rect.position.x+r,safe_rect.position.x+safe_rect.size.x*.45-r),clampf(c.y,safe_rect.position.y+r,safe_rect.end.y-r))

func set_joystick(active:bool,c:=Vector2.ZERO,amount:=Vector2.ZERO)->void:
 var next_vector:=amount if active else Vector2.ZERO
 var next_center:=clamp_center(c) if active else idle_center
 if joystick_active==active and joystick_vector==next_vector and joystick_center==next_center:return
 joystick_active=active
 joystick_vector=next_vector
 joystick_center=next_center
 queue_redraw()

func set_modal(v:bool)->void:
 if modal!=v:
  modal=v
  queue_redraw()
 confirm_btn.visible=modal
 cancel_btn.visible=modal
 trade_title.visible=modal
 jump_btn.visible=not modal
 move_hint.visible=not modal
 look_hint.visible=not modal
 if modal:
  offer_btn.visible=false
  talk_btn.visible=false
  set_joystick(false)

func button_at(p:Vector2)->Button:
 for b in tracked_buttons:
  if b.is_visible_in_tree() and b.get_global_rect().has_point(p):return b
 return null

func is_ui_hit(p:Vector2)->bool:
 if button_at(p)!=null:return true
 # Other modules can register their actual controls using this group.
 for item in get_tree().get_nodes_in_group("aurora_touch_ui"):
  if item is Control and item.is_visible_in_tree() and item.get_global_rect().has_point(p):return true
 return false

func handle_touch_button(event:InputEventScreenTouch)->bool:
 if event.pressed:
  if held_actions.has(event.index):return true
  var b:=button_at(event.position)
  if b==null:return false
  held_actions[event.index]=b
  return true
 if held_actions.has(event.index):
  var b:Button=held_actions[event.index]
  held_actions.erase(event.index)
  if not event.canceled and is_instance_valid(b) and b.is_visible_in_tree() and not b.disabled and b.get_global_rect().has_point(event.position):
   b.pressed.emit()
  return true
 return false

func clear_actions()->void:
 held_actions.clear()

func _draw()->void:
 if safe_rect.size.x<=0:return
 var s:=scale_ui
 draw_style_box(panel_style(Color(.018,.035,.048,.76),Color(.48,.72,.76,.33),roundi(14*s)),status_panel)
 if modal:
  draw_style_box(panel_style(Color(.018,.035,.048,.94),Color(.42,.85,.86,.70),roundi(18*s)),trade_panel)
  return
 var c:=joystick_center
 var alpha:=.85 if joystick_active else .54
 draw_circle(c,joystick_radius,Color(.025,.06,.075,.52 if joystick_active else .31))
 draw_arc(c,joystick_radius,0,TAU,48,Color(.54,.83,.88,alpha),max(1.0,2.2*s),true)
 for a in [0.0,PI/2.0,PI,PI*1.5]:
  var d:=Vector2(cos(a),sin(a))
  draw_line(c+d*(joystick_radius-11*s),c+d*(joystick_radius-3*s),Color(.66,.9,.93,alpha),max(1.0,2*s),true)
 var k:=c+joystick_vector*(joystick_radius-knob_radius)
 draw_circle(k,knob_radius,Color(.04,.17,.20,.90))
 draw_arc(k,knob_radius,0,TAU,30,Color(.72,1,.98,alpha),max(1.0,2.4*s),true)
 if joystick_active and joystick_vector.length()>.72:
  draw_arc(c,joystick_radius+5*s,-PI/2,PI/2,24,Color(.76,.97,.63,.85),max(1.0,2.5*s),true)
