extends Control
## North-up, metric schematic of the live district. The card deliberately
## ignores mouse/touch: only the optional opener participates in the existing
## HUD action ownership. No second viewport, simulation or persistence.
const District=preload("res://scripts/aurora_district_expansion.gd")
const DESIGN_SIZE:=Vector2(330,210)
const UPDATE_PERIOD:=.10
const CODE_COLORS:Dictionary={
 "M":Color("#E7BA78"),"C":Color("#91E0D6"),"A":Color("#D4C5A2"),"B":Color("#E8CA91"),
 "O":Color("#87C8E9"),"P":Color("#ABBBFC"),"D":Color("#C9D5AE"),"T":Color("#D7A78F")
}
var toggle:Button
var host:Control
var avatar:Node3D
var facing_node:Node3D
var routes:Array[PackedVector2Array]=[]
var road_polygons:Array[PackedVector2Array]=[]
var landmarks:Array[Dictionary]=[]
var main_bounds:=Rect2()
var east_bounds:=Rect2()
var world_bounds:=Rect2()
var plot_rect:=Rect2()
var panel_rect:=Rect2()
var desired_open:=true
var available:=false
var suspended:=false
var _app_unfocused:=false
var _window_unfocused:=false
var _app_paused:=false
var _tree_paused:=false
var player_point:=Vector2.INF
var player_direction:=Vector2(0,-1)
var sample_count:=0
var redraw_count:=0
var poll:=0.0
var ui_scale:=1.0
var frame_style:StyleBoxFlat
var _last_safe:=Rect2()
var _last_quality:=Rect2()
var _last_phone:=Rect2()
var _last_status:=Rect2()
var _last_dialogue:=Rect2()
var _last_look:=Rect2()
var _last_scale:=-1.0
var _last_portrait:=false
var _last_blocked:=false
var _last_action_rects:Array[Rect2]=[]

func setup(hud:Control,actor:Node3D,facing:Node3D,terrain:Node3D,landscape:Node3D,places:Array,context:Node3D=null)->void:
 host=hud;avatar=actor;facing_node=facing
 mouse_filter=Control.MOUSE_FILTER_IGNORE
 clip_contents=true
 name="AuroraMinimap"
 main_bounds=Rect2(District.WEST,District.NORTH,District.EAST-District.WEST,District.SOUTH-District.NORTH)
 world_bounds=main_bounds
 if terrain.east_pocket_enabled:
  east_bounds=Rect2(District.EAST,District.EXTRA_NORTH,District.EXTRA_EAST-District.EAST,District.SOUTH-District.EXTRA_NORTH)
  world_bounds=main_bounds.merge(east_bounds)
 if is_instance_valid(landscape):
  for source in landscape.route_points:
   routes.append(PackedVector2Array(source))
 # Use the *rendered* avenue mesh, including the real municipal parcel cuts.
 # No road geometry is guessed from unverified/fallback context.
 if terrain.matched_context and is_instance_valid(context):_collect_roads(context)
 for place in places:
  var p:Vector2=place.point
  if inside_map(p):landmarks.append(place.duplicate())
 frame_style=host.panel_style(Color(.025,.054,.063,.92),Color(.48,.75,.74,.78),11)
 toggle=host.make_button("Mapa · −",false)
 toggle.name="MinimapToggle"
 toggle.tooltip_text="Mostrar u ocultar el mapa del distrito"
 toggle.pressed.connect(_toggle)
 host.tracked_buttons.append(toggle)
 toggle.visible=false
 visible=false

func _collect_roads(context:Node3D)->void:
 for child in context.get_children():
  if not child is MeshInstance3D or child.mesh==null:continue
  if not String(child.name).begins_with("Context_asphalt_") and not String(child.name).begins_with("Context_plain_asphalt_"):continue
  for surface in range(child.mesh.get_surface_count()):
   var arrays:Array=child.mesh.surface_get_arrays(surface)
   var verts:PackedVector3Array=arrays[Mesh.ARRAY_VERTEX]
   var indices:PackedInt32Array=arrays[Mesh.ARRAY_INDEX] if arrays[Mesh.ARRAY_INDEX]!=null else PackedInt32Array()
   var count:=indices.size() if not indices.is_empty() else verts.size()
   for i in range(0,count-2,3):
    var poly:=PackedVector2Array()
    for j in range(3):
     var p:Vector3=child.to_global(verts[indices[i+j] if not indices.is_empty() else i+j])
     poly.append(Vector2(p.x,p.z))
    if not inside_map(poly[0]) or not inside_map(poly[1]) or not inside_map(poly[2]):continue
    if absf((poly[1]-poly[0]).cross(poly[2]-poly[0]))>.000001:road_polygons.append(poly)

func _toggle()->void:
 if not available or suspended:return
 desired_open=not desired_open
 _apply_visibility()
 if visible:sample_now()
 toggle.text="Mapa · −" if desired_open else "Mapa · +"
 toggle.add_theme_font_size_override("font_size",maxi(12,roundi(18*ui_scale)))

func _apply_visibility()->void:
 var next_visible:=available and desired_open
 if visible!=next_visible:visible=next_visible
 if toggle.visible!=available:toggle.visible=available
 if not available:
  # Prevent held toggles from firing on a later reopened layout.
  for index in host.held_actions.keys():
   if host.held_actions[index]==toggle:host.held_actions.erase(index)

func sync_layout(quality_rect:Rect2,phone_rect:Rect2,blocked:bool)->void:
 if not is_instance_valid(toggle):return
 var s:float=host.scale_ui
 var safe:Rect2=host.safe_rect
 var status:Rect2=host.status_panel
 var dialogue_rect:Rect2=host.dialogue.get_rect()
 var look_rect:Rect2=host.look_hint.get_rect()
 var action_rects:Array[Rect2]=[]
 for b in host.tracked_buttons:
  if b!=toggle:action_rects.append(b.get_rect())
 # Equality-only path in the steady state. The joystick is restricted to
 # the left 45%, whereas our custom controls are always right of that.
 if safe==_last_safe and quality_rect==_last_quality and phone_rect==_last_phone and status==_last_status and dialogue_rect==_last_dialogue and look_rect==_last_look and s==_last_scale and host.portrait==_last_portrait and blocked==_last_blocked and action_rects==_last_action_rects:return
 _last_safe=safe;_last_quality=quality_rect;_last_phone=phone_rect;_last_status=status;_last_dialogue=dialogue_rect;_last_look=look_rect
 _last_scale=s;_last_portrait=host.portrait;_last_blocked=blocked;_last_action_rects=action_rects
 var gap:=10.0*s
 var top:float=status.position.y
 var left:=maxf(status.end.x+gap,safe.position.x+safe.size.x*.45+gap)
 var proposed_toggle:=Rect2(Vector2(left,top),Vector2(126.0,44.0)*s)
 var proposed_panel:=Rect2(Vector2(left,proposed_toggle.end.y+gap),DESIGN_SIZE*s)
 var valid:bool=not blocked and not host.portrait and s>=.65 and safe.encloses(proposed_toggle) and safe.encloses(proposed_panel)
 if valid:
  var occupied:Array[Rect2]=[status,dialogue_rect,look_rect,host.move_hint.get_rect(),quality_rect,phone_rect]
  var r:float=host.joystick_radius
  occupied.append(Rect2(host.joystick_center-Vector2.ONE*r,Vector2.ONE*r*2.0))
  occupied.append_array(action_rects)
  for rect in occupied:
   if rect.has_area() and (rect.intersects(proposed_toggle) or rect.intersects(proposed_panel)):
    valid=false
    break
 var changed:=available!=valid
 available=valid
 if available and (panel_rect!=proposed_panel or toggle.get_rect()!=proposed_toggle or ui_scale!=s):
  ui_scale=s
  panel_rect=proposed_panel
  position=panel_rect.position;size=panel_rect.size
  toggle.position=proposed_toggle.position;toggle.add_theme_font_size_override("font_size",maxi(12,roundi(18*s)));toggle.size=proposed_toggle.size
  frame_style.set_corner_radius_all(maxi(6,roundi(11*s)))
  var frame:=Rect2(Vector2(12,29)*s,Vector2(162,170)*s)
  var factor:=minf(frame.size.x/world_bounds.size.x,frame.size.y/world_bounds.size.y)
  var projected:=world_bounds.size*factor
  plot_rect=Rect2(frame.get_center()-projected*.5,projected)
  queue_redraw()
 _apply_visibility()
 if available and changed and desired_open:sample_now()

func world_to_plot(p:Vector2)->Vector2:
 return plot_rect.position+(p-world_bounds.position)/world_bounds.size*plot_rect.size

func plot_to_world(p:Vector2)->Vector2:
 if plot_rect.size.x<=0 or plot_rect.size.y<=0:return Vector2.INF
 return world_bounds.position+(p-plot_rect.position)/plot_rect.size*world_bounds.size

func inside_map(p:Vector2)->bool:
 return p.is_finite() and (main_bounds.grow(.0001).has_point(p) or (east_bounds.has_area() and east_bounds.grow(.0001).has_point(p)))

func sample_now()->void:
 if not is_visible_in_tree() or suspended or get_tree().paused or not is_instance_valid(avatar) or not is_instance_valid(facing_node):return
 sample_count+=1
 var p:=Vector2(avatar.global_position.x,avatar.global_position.z)
 var forward:Vector3=-facing_node.global_transform.basis.z
 var d:=Vector2(forward.x,forward.z).normalized()
 if not p.is_finite() or not d.is_finite() or d.length_squared()<.5:return
 if not player_point.is_finite() or p.distance_to(player_point)>.025 or d.distance_to(player_direction)>.015:
  player_point=p;player_direction=d
  redraw_count+=1
  queue_redraw()

func _process(dt:float)->void:
 if not is_visible_in_tree() or suspended or get_tree().paused:
  poll=0.0
  return
 poll+=minf(dt,.2)
 if poll>=UPDATE_PERIOD-.000001:
  poll=fmod(maxf(poll,UPDATE_PERIOD),UPDATE_PERIOD)
  sample_now()

func _notification(what:int)->void:
 match what:
  NOTIFICATION_APPLICATION_FOCUS_OUT:_app_unfocused=true
  NOTIFICATION_APPLICATION_FOCUS_IN:_app_unfocused=false
  NOTIFICATION_WM_WINDOW_FOCUS_OUT:_window_unfocused=true
  NOTIFICATION_WM_WINDOW_FOCUS_IN:_window_unfocused=false
  NOTIFICATION_APPLICATION_PAUSED:_app_paused=true
  NOTIFICATION_APPLICATION_RESUMED:_app_paused=false
  NOTIFICATION_PAUSED:_tree_paused=true
  NOTIFICATION_UNPAUSED:_tree_paused=false
  _:return
 suspended=_app_unfocused or _window_unfocused or _app_paused or _tree_paused
 poll=0.0
 if suspended and is_instance_valid(host):
  for index in host.held_actions.keys():
   if host.held_actions[index]==toggle:host.held_actions.erase(index)

func _map_rect(rect:Rect2)->Rect2:
 return Rect2(world_to_plot(rect.position),rect.size/world_bounds.size*plot_rect.size)

func _label(at:Vector2,value:String,fontsize:int,tint:Color)->void:
 draw_string(ThemeDB.fallback_font,at,value,HORIZONTAL_ALIGNMENT_LEFT,-1,fontsize,tint)

func _symbol(at:Vector2,code:String,rad:float,fontsize:int)->void:
 var color:Color=CODE_COLORS.get(code,Color.WHITE)
 # Letter and shape make the symbols distinct without color alone.
 draw_circle(at,rad+1.2*ui_scale,Color(.015,.031,.035,1))
 if code in ["A","O","P"]:
  draw_colored_polygon(PackedVector2Array([at+Vector2(0,-rad),at+Vector2(rad,0),at+Vector2(0,rad),at+Vector2(-rad,0)]),color)
 else:draw_circle(at,rad,color)
 var font:Font=ThemeDB.fallback_font
 var w:=font.get_string_size(code,HORIZONTAL_ALIGNMENT_LEFT,-1,fontsize).x
 _label(at+Vector2(-w*.5,float(fontsize)*.34),code,fontsize,Color(.035,.067,.07))

func _draw()->void:
 if not is_instance_valid(toggle) or plot_rect.size.x<=0:return
 var s:=ui_scale
 draw_style_box(frame_style,Rect2(Vector2.ZERO,size))
 _label(Vector2(13,21)*s,"AURORA  ·  N ↑",maxi(12,roundi(16*s)),Color("#E2EBD8"))
 var base:=_map_rect(main_bounds)
 draw_rect(base,Color(.20,.29,.29))
 draw_rect(base,Color(.49,.68,.65),false,maxf(1,s))
 if east_bounds.has_area():
  var east:=_map_rect(east_bounds)
  draw_rect(east,Color(.22,.32,.31))
  draw_rect(east,Color(.49,.68,.65),false,maxf(1,s))
 for road in road_polygons:
  var points:=PackedVector2Array()
  for p in road:points.append(world_to_plot(p))
  draw_colored_polygon(points,Color("#637676"))
 for route in routes:
  var points:=PackedVector2Array()
  for p in route:points.append(world_to_plot(p))
  if points.size()>1:draw_polyline(points,Color("#AEB9A1"),maxf(1.0,1.7*s),true)
 var font_size:=maxi(10,roundi(13*s))
 var y:=41.0*s
 for place in landmarks:
  var code:String=place.id
  _symbol(world_to_plot(place.point),code,7.0*s,maxi(9,roundi(11*s)))
  _symbol(Vector2(185*s,y-4*s),code,7.5*s,maxi(9,roundi(11*s)))
  _label(Vector2(198*s,y),place.label,font_size,Color("#D8E5E1"))
  y+=20.0*s
 if player_point.is_finite() and inside_map(player_point):
  var p:=world_to_plot(player_point)
  var d:=player_direction
  var side:=Vector2(-d.y,d.x)
  var arrow:=PackedVector2Array([p+d*8*s,p-d*4*s+side*4*s,p-d*1.2*s,p-d*4*s-side*4*s])
  draw_colored_polygon(arrow,Color("#FAFEEC"))
  arrow.append(arrow[0])
  draw_polyline(arrow,Color("#152527"),maxf(1,.9*s),true)
