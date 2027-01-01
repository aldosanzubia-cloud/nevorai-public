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
var portrait:=false
var modal:=false
var held_actions:Dictionary={}
var tracked_buttons:Array[Button]=[]
var _status_style:StyleBoxFlat
var _trade_style:StyleBoxFlat
var dialogue_base:=Rect2()
var look_base:=Rect2()
var look_layout_clear:=true
var defense_status_mode:=false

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
 _status_style=panel_style(Color(.018,.035,.048,.78),Color(.48,.76,.80,.38),14)
 _trade_style=panel_style(Color(.018,.035,.048,.94),Color(.42,.85,.86,.72),18)
 get_viewport().size_changed.connect(update_layout)
 update_layout()
 set_modal(false)

func set_status(value:String,defense_mode:=false)->void:
 var changed:bool=defense_status_mode!=defense_mode
 if status.text==value and not changed:return
 defense_status_mode=defense_mode
 status.text=value
 if defense_status_mode or changed:_layout_defense_status()

func _layout_defense_status()->void:
 # A priority emergency may use two wrapped rows. Preserve the full urgent
 # line and pause/save notice; do not let Label's minimum size invade controls.
 var font_size:int=clampi(roundi(15.0*scale_ui),11,16) if portrait else maxi(8,roundi(22.0*scale_ui))
 var pad:=Vector2(10.0,6.0) if portrait else Vector2(14.0,8.0)*scale_ui
 if defense_status_mode:
  status.add_theme_constant_override("line_spacing",0)
  pad.y=3.0 if portrait else 3.0*scale_ui
 else:
  status.remove_theme_constant_override("line_spacing")
 var target:=Rect2(status_panel.position+pad,status_panel.size-pad*2.0)
 var floor_size:int=maxi(8,roundi(font_size*.86)) if defense_status_mode else font_size
 for n in range(font_size,floor_size-1,-1):
  status.add_theme_font_size_override("font_size",n)
  rect_set(status,target)
  if status.get_minimum_size().y<=target.size.y+.01:break
 rect_set(status,target)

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
 b.clip_text=true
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
 portrait=safe.size.y>safe.size.x
 if portrait:
  _apply_portrait_layout(safe)
 else:
  _apply_landscape_layout(safe)
 if defense_status_mode:_layout_defense_status()
 dialogue_base=dialogue.get_rect()
 look_base=look_hint.get_rect()
 for button in tracked_buttons:fit_action_text(button)
 reflow_for_quality(Rect2())
 if is_instance_valid(_status_style):
  _status_style.set_corner_radius_all(maxi(8,roundi(14.0*scale_ui)))
 if is_instance_valid(_trade_style):
  _trade_style.set_corner_radius_all(maxi(10,roundi(18.0*scale_ui)))
 queue_redraw()

func _apply_landscape_layout(safe:Rect2)->void:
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
 var status_w:float=min(safe.size.x*.58,740.0*s)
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

func _apply_portrait_layout(safe:Rect2)->void:
 var s:float=clampf(minf(safe.size.x/430.0,safe.size.y/844.0),.55,1.0)
 scale_ui=s
 var m:float=clampf(12.0*s,8.0,14.0)
 var gap:float=clampf(8.0*s,6.0,10.0)
 var left:=safe.position.x+m
 var top:=safe.position.y+m
 var right:=safe.end.x-m
 var bottom:=safe.end.y-m
 var usable_w:float=maxf(120.0,right-left)
 var status_h:float=clampf(78.0*s,64.0,78.0)
 status_panel=Rect2(Vector2(left,top),Vector2(usable_w,status_h))
 status.add_theme_font_size_override("font_size",clampi(roundi(15.0*s),11,16))
 rect_set(status,Rect2(status_panel.position+Vector2(10.0,6.0),status_panel.size-Vector2(20.0,12.0)))
 # Leave row 2 directly under status_panel clear for Phone (left) and Settings toggle (right).
 var utility_h:float=clampf(50.0*s,46.0,52.0)
 var dialogue_y:float=status_panel.end.y+gap+utility_h+gap
 dialogue.add_theme_font_size_override("font_size",clampi(roundi(15.0*s),11,16))
 rect_set(dialogue,Rect2(Vector2(left+4.0,dialogue_y),Vector2(usable_w-8.0,clampf(66.0*s,52.0,68.0))))
 var action_h:float=clampf(52.0*s,45.0,52.0)
 var right_zone_x:float=safe.position.x+safe.size.x*.45+4.0
 var max_action_w:float=maxf(96.0,right-right_zone_x)
 var jump_w:float=clampf(112.0*s,88.0,minf(124.0,max_action_w))
 var action_w:float=minf(max_action_w,clampf(184.0*s,144.0,188.0))
 for button in tracked_buttons:
  button.add_theme_font_size_override("font_size",clampi(roundi(16.0*s),12,17))
 rect_set(jump_btn,Rect2(Vector2(right-jump_w,bottom-action_h),Vector2(jump_w,action_h)))
 rect_set(offer_btn,Rect2(Vector2(right-action_w,bottom-action_h*2.0-gap),Vector2(action_w,action_h)))
 rect_set(talk_btn,Rect2(Vector2(right-action_w,bottom-action_h*3.0-gap*2.0),Vector2(action_w,action_h)))
 var dialog_w:float=usable_w-12.0
 var dialog_x:float=left+6.0
 var modal_h:float=action_h+44.0+gap
 trade_panel=Rect2(Vector2(left,bottom-modal_h),Vector2(usable_w,modal_h))
 rect_set(trade_title,Rect2(Vector2(dialog_x,trade_panel.position.y+6.0),Vector2(dialog_w,32.0)))
 trade_title.add_theme_font_size_override("font_size",clampi(roundi(16.0*s),12,17))
 var dialog_btn_w:float=(dialog_w-gap)*.5
 rect_set(confirm_btn,Rect2(Vector2(dialog_x,bottom-action_h-4.0),Vector2(dialog_btn_w,action_h)))
 rect_set(cancel_btn,Rect2(Vector2(dialog_x+dialog_btn_w+gap,bottom-action_h-4.0),Vector2(dialog_btn_w,action_h)))
 var max_joy_r:float=maxf(34.0,(safe.size.x*.45-m-10.0)*.5)
 joystick_radius=minf(clampf(60.0*s,44.0,56.0),max_joy_r)
 knob_radius=joystick_radius*.36
 idle_center=Vector2(left+joystick_radius+6.0,bottom-joystick_radius-24.0)
 joystick_center=clamp_center(joystick_center if joystick_active else idle_center)
 rect_set(move_hint,Rect2(Vector2(left,bottom-20.0),Vector2(minf(usable_w*.44,164.0),20.0)))
 move_hint.add_theme_font_size_override("font_size",clampi(roundi(12.0*s),10,13))
 var look_w:float=minf(usable_w*.52,180.0)
 rect_set(look_hint,Rect2(Vector2(right-look_w,dialogue_y+dialogue.size.y+8.0),Vector2(look_w,24.0)))
 look_hint.add_theme_font_size_override("font_size",clampi(roundi(13.0*s),10,14))

# Reflow the dialogue below a visible portrait readout/drawer, retaining the whole
# message and preserving a clear corridor above the gameplay action buttons.
# Returns false if the requested geometry cannot fit, so caller can collapse the drawer.
func reflow_for_quality(quality_rect:Rect2)->bool:
 var target:=dialogue_base
 var hint:=look_base
 if portrait and quality_rect.has_area() and quality_rect.intersects(target):
  var gap:float=clampf(8.0*scale_ui,6.0,10.0)
  target.position.y=quality_rect.end.y+gap
  target.size.y=maxf(target.size.y,dialogue.get_combined_minimum_size().y)
  var action_top:float=talk_btn.position.y
  if target.end.y+gap>action_top:return false
  hint.position.y=target.end.y+8.0
 if dialogue.position!=target.position or dialogue.size!=target.size:rect_set(dialogue,target)
 if look_hint.position!=hint.position or look_hint.size!=hint.size:rect_set(look_hint,hint)
 look_layout_clear=not hint.intersects(talk_btn.get_rect()) and not hint.intersects(offer_btn.get_rect()) and not hint.intersects(jump_btn.get_rect())
 return true

# The right action zone is deliberately bounded. Fit complete real phase labels
# rather than clipping their meaning, retaining the largest available readable font.
func fit_action_text(button:Button)->void:
 if not is_instance_valid(button):return
 var preferred:int=clampi(roundi(16.0*scale_ui),12,17) if portrait else maxi(8,roundi(26.0*scale_ui))
 var smallest:int=mini(preferred,11)
 var font:Font=button.get_theme_font("font")
 var style:StyleBox=button.get_theme_stylebox("normal")
 var usable:float=maxf(1.0,button.size.x-style.get_content_margin(SIDE_LEFT)-style.get_content_margin(SIDE_RIGHT)-4.0)
 var chosen:int=preferred
 while chosen>smallest and font.get_string_size(button.text,HORIZONTAL_ALIGNMENT_LEFT,-1,chosen).x>usable:chosen-=1
 if button.get_theme_font_size("font_size")!=chosen:button.add_theme_font_size_override("font_size",chosen)

func clamp_center(c:Vector2)->Vector2:
 var r:=joystick_radius+5.0*scale_ui
 var min_x:=safe_rect.position.x+r
 var max_x:=maxf(min_x,safe_rect.position.x+safe_rect.size.x*.45-r)
 var min_y:=safe_rect.position.y+r
 var max_y:=maxf(min_y,safe_rect.end.y-r)
 return Vector2(clampf(c.x,min_x,max_x),clampf(c.y,min_y,max_y))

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
  clear_actions()
  modal=v
  look_hint.visible=not modal
  queue_redraw()
 confirm_btn.visible=modal
 cancel_btn.visible=modal
 trade_title.visible=modal
 jump_btn.visible=not modal
 move_hint.visible=not modal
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
 if status_panel.has_point(p) or (modal and trade_panel.has_point(p)):return true
 if dialogue.visible and not dialogue.text.is_empty() and dialogue.get_global_rect().has_point(p):return true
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
 if is_instance_valid(_status_style):
  draw_style_box(_status_style,status_panel)
 if modal:
  if is_instance_valid(_trade_style):
   draw_style_box(_trade_style,trade_panel)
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
