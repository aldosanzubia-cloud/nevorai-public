extends Node3D
## Presentation only: weather changes light, sky, exterior surface roughness and a
## small bounded rain emitter. It never touches simulation state or collision.
const CYCLE_SECONDS := 78.0
const ATMO_UPDATE_INTERVAL := 0.205
const EXTERIOR_PREFIXES := ["Context_asphalt_", "Context_plain_asphalt_", "Context_marketpaving_"]
const SIDEWALK_PREFIX := "Context_paving_"
var elapsed:=0.0
var wetness:=0.0
var rain_strength:=0.0
var BASE_RAIN_DIR:=Vector3(.24,-1,.17).normalized()
var tornado_local_wind:=Vector2.ZERO
var weather_name:="Despejado"
var _environment:Environment
var _sky:ProceduralSkyMaterial
var _sun:DirectionalLight3D
var _rain:CPUParticles3D
var _warm:OmniLight3D
var _surfaces:Array[Dictionary]=[]
var _sidewalk_surfaces:Array[Dictionary]=[]
var _avatar:Node3D
var _inside_market:=false
var civic_shelter:=Callable()
var _shade_update:=0.0
var _rain_material:StandardMaterial3D
var _last_gloom:=-1.0
var _last_break:=-1.0
var _last_phase:=0.0
var _last_applied_mode:=-1
var _quality_mode:=1
var street_lamps:Node3D
const CLEAR_SUN_ENERGY:=1.35
const OVERCAST_SUN_ENERGY:=.39
var _last_wet:=-1.0
var _soil_surface:Dictionary={}
var _puddles:MeshInstance3D
var _puddle_material:StandardMaterial3D
var puddle_count:=0
var ripples:MultiMeshInstance3D
var ripples_suspended:=false
var cloud_canopy:Node3D
var _focus_suspended:=false
var _menu_suspended:=false
var _sim_clock:=0.0
var _scheduled_timestamps:Array[float]=[]
var scheduled_atmo_updates:=0
var profile_refresh_updates:=0
var max_scheduled_updates_in_1s:=0

func setup(env:Environment,sun:DirectionalLight3D,context:Node,avatar:Node3D)->void:
 _environment=env
 _sky=env.sky.sky_material as ProceduralSkyMaterial
 _sun=sun
 _avatar=avatar
 if context:
  for child in context.get_children():
   if not child is MeshInstance3D:continue
   var child_name:=String(child.name)
   var target:=false
   for prefix in EXTERIOR_PREFIXES:
    if child_name.begins_with(prefix):target=true;break
   var soil_target:=child_name.begins_with("Context_earth_")
   var sidewalk_target:=child_name.begins_with(SIDEWALK_PREFIX)
   if not target and not soil_target and not sidewalk_target:continue
   var base=child.mesh.surface_get_material(0)
   if not base is StandardMaterial3D:continue
   if sidewalk_target:
    # Lazy override: never duplicate or override sidewalk materials in Ahorro or when dry.
    _sidewalk_surfaces.append({"node":child,"base":base,"mat":null,"dry_color":base.albedo_color,"dry_rough":base.roughness,"dry_spec":base.metallic_specular})
    continue
   # Copy here: no wetness mutation of shared resource or other instances.
   var own:StandardMaterial3D=base.duplicate()
   child.set_surface_override_material(0,own)
   var row:Dictionary={"mat":own,"dry_color":base.albedo_color,"dry_rough":base.roughness,"dry_spec":base.metallic_specular}
   if soil_target:_soil_surface=row
   else:_surfaces.append(row)
  create_puddles()
 cloud_canopy=preload("res://scripts/aurora_cloud_canopy.gd").new()
 cloud_canopy.setup(_sky.sky_cover if is_instance_valid(_sky) else null)
 add_child(cloud_canopy)
 _warm=OmniLight3D.new()
 _warm.name="Market_Warm_Light"
 _warm.position=Vector3(8.7,2.65,25.2)
 _warm.light_color=Color(1.0,.72,.36)
 _warm.omni_range=5.5
 _warm.omni_attenuation=2.0
 _warm.shadow_enabled=false
 add_child(_warm)
 _rain=CPUParticles3D.new()
 _rain.name="Bounded_Rain"
 _rain.amount=380
 _rain.lifetime=.85
 _rain.fixed_fps=30
 _rain.local_coords=false
 _rain.emitting=false
 _rain.visible=false
 _rain.emission_shape=CPUParticles3D.EMISSION_SHAPE_BOX
 _rain.emission_box_extents=Vector3(8,.1,8)
 _rain.direction=BASE_RAIN_DIR
 _rain.particle_flag_align_y=true
 _rain.scale_amount_min=.68
 _rain.scale_amount_max=1.32
 _rain.spread=4
 _rain.gravity=Vector3(.2,-9.8,.1)
 _rain.initial_velocity_min=6.0
 _rain.initial_velocity_max=9.0
 var drop:=make_rain_ribbon()
 var dropmat:=StandardMaterial3D.new()
 dropmat.albedo_color=Color(.68,.79,.87,.30)
 dropmat.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
 dropmat.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA
 dropmat.cull_mode=BaseMaterial3D.CULL_DISABLED
 _rain_material=dropmat
 drop.surface_set_material(0,dropmat)
 _rain.mesh=drop
 add_child(_rain)
 _apply_phase_internal(0.0,false,false)


# Two tapered crossing planes, exactly four triangles. CPUParticles aligns the
# long axis to the actual velocity; no trails, subemitters or extra textures.
func make_rain_ribbon()->ArrayMesh:
 var st:=SurfaceTool.new();st.begin(Mesh.PRIMITIVE_TRIANGLES)
 for side in range(2):
  var dir:=Vector3.RIGHT if side==0 else Vector3.FORWARD
  var a:=Vector3.DOWN*.145
  var b:=dir*.005+Vector3.UP*.015
  var c:=Vector3.UP*.145
  var d:=-dir*.005+Vector3.UP*.015
  for v in [a,b,c,a,c,d]:st.add_vertex(v)
 return st.commit()

# Six bounded, feathered planes: use the exact rendered road quads from the
# authored context, not the collision plane (which is flatter near the market).
# No rain/road physics or simulation state.
func create_puddles()->void:
 if FileAccess.get_sha256("res://assets/context.json")!="720b23febc401154d3ca0ddb84f4ff2148f4af953e7e4645f2dd367b3dd39e43":return
 var faces=JSON.parse_string(FileAccess.get_file_as_string("res://assets/context.json"))
 if not faces is Array:return
 var st:=SurfaceTool.new();st.begin(Mesh.PRIMITIVE_TRIANGLES)
 _puddle_material=StandardMaterial3D.new()
 _puddle_material.vertex_color_use_as_albedo=true
 _puddle_material.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA
 _puddle_material.cull_mode=BaseMaterial3D.CULL_DISABLED
 _puddle_material.roughness=.25
 _puddle_material.metallic=0.0
 _puddle_material.metallic_specular=.50
 st.set_material(_puddle_material)
 var ripple_sites:Array[Dictionary]=[]
 var sites:=[[-1.2,14.1,.83,.60,178],[2.7,18.2,.92,.72,183],[-1.2,22.0,.83,.78,188],[2.7,26.3,.80,.65,193],[-1.2,30.0,.75,.67,198],[2.6,34.0,.85,.70,203]]
 for site in sites:
  var face:Array=faces[int(site[4])].p
  var center:=Vector2(float(site[0]),float(site[1]))
  var corner_a:Vector3=Vector3(face[0][0],face[0][1],face[0][2])
  var corner_b:Vector3=Vector3(face[3][0],face[3][1],face[3][2])
  var slope:float=(corner_b.y-corner_a.y)/(corner_b.z-corner_a.z)
  ripple_sites.append({"center":center,"rx":float(site[2]),"rz":float(site[3]),"y":corner_a.y+slope*(center.y-corner_a.z),"slope":slope})
  for i in range(12):
   var a:=TAU*i/12.0
   var b:=TAU*(i+1)/12.0
   var va:=Vector2(cos(a)*float(site[2]),sin(a)*float(site[3]))*(.90+.10*sin(a*3.0+float(site[4])))
   var vb:=Vector2(cos(b)*float(site[2]),sin(b)*float(site[3]))*(.90+.10*sin(b*3.0+float(site[4])))
   puddle_triangle(st,face,[[center,1.0],[center+va*.73,1.0],[center+vb*.73,1.0]])
   puddle_triangle(st,face,[[center+va*.73,1.0],[center+va,0.0],[center+vb,0.0]])
   puddle_triangle(st,face,[[center+va*.73,1.0],[center+vb,0.0],[center+vb*.73,1.0]])
  puddle_count+=1
 _puddles=MeshInstance3D.new();_puddles.name="AuroraRoadPuddles";_puddles.mesh=st.commit();_puddles.visible=false
 _puddles.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
 add_child(_puddles)
 ripples=preload("res://scripts/aurora_rain_ripples.gd").new()
 ripples.setup(ripple_sites)
 add_child(ripples)

func puddle_triangle(st:SurfaceTool,face:Array,rows:Array)->void:
 var a:Vector3=Vector3(face[0][0],face[0][1],face[0][2])
 var b:Vector3=Vector3(face[3][0],face[3][1],face[3][2])
 var slope:float=(b.y-a.y)/(b.z-a.z)
 var normal:=Vector3(0,1,-slope).normalized()
 for row in rows:
  var p:Vector2=row[0]
  st.set_normal(normal);st.set_color(Color(1,1,1,row[1]));st.add_vertex(Vector3(p.x,a.y+slope*(p.y-a.z)+.008,p.y))

func is_presentation_suspended()->bool:
 var menu_open:bool=_menu_suspended or (is_instance_valid(_thunder_quality) and bool(_thunder_quality.menu_open))
 return _focus_suspended or menu_open

func _record_scheduled_window(now_t:float)->void:
 _scheduled_timestamps.append(now_t)
 while not _scheduled_timestamps.is_empty() and now_t-_scheduled_timestamps[0]>1.0:
  _scheduled_timestamps.pop_front()
 if _scheduled_timestamps.size()>max_scheduled_updates_in_1s:
  max_scheduled_updates_in_1s=_scheduled_timestamps.size()

func reset_update_counters()->void:
 scheduled_atmo_updates=0
 profile_refresh_updates=0
 max_scheduled_updates_in_1s=0
 _scheduled_timestamps.clear()
 if is_instance_valid(cloud_canopy):
  cloud_canopy.scheduled_update_count=0
  cloud_canopy.profile_refresh_count=0

func set_quality_mode(mode:int)->void:
 var clamped:int=clampi(mode,0,2)
 var changed:bool=(clamped!=_quality_mode)
 _quality_mode=clamped
 if is_instance_valid(cloud_canopy):
  cloud_canopy.set_quality_mode(_quality_mode)
 if changed or _last_applied_mode!=_quality_mode:
  profile_refresh_updates+=1
  _apply_phase_internal(_last_phase,false,true)

func _sync_suspension_state()->void:
 var suspended:bool=is_presentation_suspended()
 if suspended:
  ripples_suspended=true
  if is_instance_valid(ripples):ripples.clear()
  if is_instance_valid(_bolt):_cancel_thunder()
  _last_storm_time=-1.0
  if is_instance_valid(cloud_canopy):cloud_canopy.set_suspended(true)
 else:
  ripples_suspended=false
  _last_storm_time=-1.0
  if is_instance_valid(cloud_canopy):
   cloud_canopy.set_suspended(false)
   profile_refresh_updates+=1
   var target_phase:float=elapsed if is_processing() else _last_phase
   _apply_phase_internal(target_phase,false,true)

func _on_quality_menu_changed()->void:
 _menu_suspended=is_instance_valid(_thunder_quality) and bool(_thunder_quality.menu_open)
 _sync_suspension_state()

func _sun_direction()->Vector3:
 if is_instance_valid(_sun):
  return (_sun.global_transform.basis.z).normalized()
 return Vector3(0.45,0.72,-0.52).normalized()

func _process(delta:float)->void:
 if not is_instance_valid(_avatar):return
 _sim_clock+=delta
 elapsed=fposmod(elapsed+delta,CYCLE_SECONDS)
 var p:=_avatar.global_position
 _rain.global_position=Vector3(p.x,7.2,p.z)
 _inside_market=inside_shelter_at(p)
 var suspended:bool=is_presentation_suspended()
 if suspended:
  if is_instance_valid(cloud_canopy):cloud_canopy.set_suspended(true)
  if is_instance_valid(_bolt):_cancel_thunder()
  _last_storm_time=-1.0
  update_emitter()
  return
 # Material/sky time changes are slow; strictly bound scheduled updates to <= 5Hz per 1s window.
 _shade_update+=delta
 if _shade_update>=ATMO_UPDATE_INTERVAL:
  _shade_update=0.0
  scheduled_atmo_updates+=1
  _record_scheduled_window(_sim_clock)
  _apply_phase_internal(elapsed,true,false)
 if is_instance_valid(cloud_canopy):
  cloud_canopy.follow_anchor(p)
 update_emitter()
 if is_instance_valid(ripples) and not ripples_suspended:
  ripples.update_ripples(delta,rain_strength,wetness,p,_inside_market,_thunder_quality.current_mode if is_instance_valid(_thunder_quality) else 1,Callable(self,"inside_shelter_at"))
 _update_thunder(delta)

func inside_shelter_at(p:Vector3)->bool:
 return (p.x>=5.64 and p.x<=11.76 and p.z>=22.54 and p.z<=27.86) or (p.x>=6.08 and p.x<=12.72 and p.z>=30.63 and p.z<=35.97) or (civic_shelter.is_valid() and bool(civic_shelter.call(p)))

func smooth_range(t:float,lo:float,hi:float)->float:
 return smoothstep(lo,hi,t)

func apply_phase(t:float)->void:
 _apply_phase_internal(t,false,false)

func _apply_phase_internal(t:float,is_scheduled:bool,is_profile_refresh:bool)->void:
 # A full loop: clear 0–10, clouds 10–22, rain 22–49; rain eases by 57
 # and pavement dries more slowly, tapering to clear by 78.
 var phase:=fposmod(t,CYCLE_SECONDS)
 _last_phase=phase
 var gloom:=smooth_range(phase,10,22)*(1.0-smooth_range(phase,49,66))
 rain_strength=smooth_range(phase,18,26)*(1.0-smooth_range(phase,48,57))
 wetness=smooth_range(phase,20,37)*(1.0-smooth_range(phase,57,78))
 var post_storm_break:=clampf(wetness*(1.0-gloom)*(1.0-rain_strength),0.0,1.0)
 weather_name="Tormenta eléctrica" if phase>=28.0 and phase<48.0 and rain_strength>.8 else ("Lluvia" if rain_strength>.25 else ("Nublado" if gloom>.35 else ("Secándose" if wetness>.1 else "Despejado")))
 if not _environment:return
 var mode_changed:bool=(_quality_mode!=_last_applied_mode)
 var atmo_dirty:bool=mode_changed or not is_equal_approx(gloom,_last_gloom) or not is_equal_approx(post_storm_break,_last_break)
 var wet_dirty:bool=mode_changed or not is_equal_approx(wetness,_last_wet) or not is_equal_approx(post_storm_break,_last_break)
 _last_applied_mode=_quality_mode
 if atmo_dirty:
  _last_gloom=gloom
  _last_break=post_storm_break
  if is_instance_valid(street_lamps):street_lamps.set_gloom(gloom)
  if _quality_mode==0:
   # Ahorro (0): exact V78 baseline sky, lighting, and fog parameters.
   _sky.sky_top_color=Color(.19,.36,.55).lerp(Color(.22,.28,.34),gloom)
   _sky.sky_horizon_color=Color(.72,.83,.82).lerp(Color(.48,.55,.61),gloom)
   _sky.ground_horizon_color=Color(.67,.72,.64).lerp(Color(.34,.39,.43),gloom)
   _sky.ground_bottom_color=Color(.17,.20,.17).lerp(Color(.13,.17,.20),gloom)
   _sky.sky_curve=.15
   _sun.light_color=Color(1,.92,.79).lerp(Color(.83,.86,.89),gloom)
  else:
   var high_w:float=1.0 if _quality_mode==2 else .72
   var storm_top:=Color(.15,.20,.27) if _quality_mode==2 else Color(.17,.23,.30)
   var storm_hor:=Color(.39,.46,.54) if _quality_mode==2 else Color(.42,.49,.57)
   var base_top:=Color(.19,.36,.55).lerp(storm_top,gloom)
   var base_hor:=Color(.72,.83,.82).lerp(storm_hor,gloom)
   _sky.sky_top_color=base_top.lerp(Color(.16,.33,.54),post_storm_break*.34*high_w)
   _sky.sky_horizon_color=base_hor.lerp(Color(.86,.79,.70),post_storm_break*.42*high_w)
   _sky.ground_horizon_color=Color(.67,.72,.64).lerp(Color(.30,.36,.41),gloom).lerp(Color(.74,.70,.63),post_storm_break*.24*high_w)
   _sky.ground_bottom_color=Color(.17,.20,.17).lerp(Color(.11,.15,.19),gloom)
   _sky.sky_curve=lerpf(.15,.23 if _quality_mode==2 else .20,gloom)
   _sun.light_color=Color(1,.92,.79).lerp(Color(.83,.86,.89),gloom).lerp(Color(1.0,.89,.73),post_storm_break*.35*high_w)
  # Reuses the existing <=5Hz weather update; no additional frame loop.
  _sky.sky_cover_modulate=Color(.70,.75,.82,.42).lerp(Color(.31,.35,.41,.66),gloom)
  _sun.light_energy=lerpf(CLEAR_SUN_ENERGY,OVERCAST_SUN_ENERGY,gloom)
  _sun.shadow_opacity=lerpf(1.0,.68,gloom)
  # Match sky hue using the already-computed horizon, with an inexpensive
  # uniform fill. Do not enable dynamic sky-radiance/IBL updates on mobile.
  var ambient_base:=Color(.73,.81,.92).lerp(Color(.68,.70,.73),gloom)
  _environment.ambient_light_color=ambient_base.lerp(_sky.sky_horizon_color.lightened(.18),.24)
  _environment.ambient_light_energy=lerpf(.73,.90,gloom)
  _environment.fog_light_color=_sky.sky_horizon_color
  _environment.fog_density=lerpf(.26,.38,gloom)
  _warm.light_energy=lerpf(.30,1.4,gloom)
 if wet_dirty:
  _last_wet=wetness
  var road_mul:Vector3=Vector3(.53,.58,.65) if _quality_mode==0 else (Vector3(.49,.55,.64) if _quality_mode==2 else Vector3(.51,.565,.645))
  for item in _surfaces:
   var m:StandardMaterial3D=item.mat
   var dry:Color=item.dry_color
   m.albedo_color=dry.lerp(Color(dry.r*road_mul.x,dry.g*road_mul.y,dry.b*road_mul.z,dry.a),wetness)
   m.roughness=lerpf(item.dry_rough,.35,wetness)
   m.metallic_specular=lerpf(item.dry_spec,.50,wetness)
  for sw in _sidewalk_surfaces:
   var sw_node:MeshInstance3D=sw.node
   if _quality_mode==0 or wetness<=.0005:
    if sw_node.get_surface_override_material(0)!=null:
     sw_node.set_surface_override_material(0,null)
   else:
    if sw.mat==null:
     sw.mat=(sw.base as StandardMaterial3D).duplicate()
    var sw_mat:StandardMaterial3D=sw.mat
    if sw_node.get_surface_override_material(0)!=sw_mat:
     sw_node.set_surface_override_material(0,sw_mat)
    var sw_dry:Color=sw.dry_color
    var sw_w:float=wetness*(.92 if _quality_mode==2 else .76)
    sw_mat.albedo_color=sw_dry.lerp(Color(sw_dry.r*.64,sw_dry.g*.68,sw_dry.b*.74,sw_dry.a),sw_w)
    sw_mat.roughness=lerpf(sw.dry_rough,.36 if _quality_mode==2 else .44,wetness)
    sw_mat.metallic_specular=lerpf(sw.dry_spec,.62 if _quality_mode==2 else .54,wetness)
  if not _soil_surface.is_empty():
   var soil:StandardMaterial3D=_soil_surface.mat
   var dry:Color=_soil_surface.dry_color
   soil.albedo_color=dry.lerp(Color(dry.r*.69,dry.g*.73,dry.b*.79,dry.a),wetness)
   soil.roughness=lerpf(_soil_surface.dry_rough,.76,wetness)
   soil.metallic_specular=lerpf(_soil_surface.dry_spec,.42,wetness)
  if is_instance_valid(_puddles):
   var sky_tint:Color=_sky.sky_horizon_color
   if _quality_mode==0:
    # Ahorro (0): exact V78 baseline puddle material & alpha.
    var puddle_alpha:=smoothstep(.22,.92,wetness)*.36
    _puddles.visible=puddle_alpha>.008
    _puddle_material.roughness=.25
    _puddle_material.metallic_specular=.50
    _puddle_material.albedo_color=Color(sky_tint.r*.66,sky_tint.g*.72,sky_tint.b*.78,puddle_alpha)
   else:
    var high_w:float=1.0 if _quality_mode==2 else .72
    var puddle_alpha:=smoothstep(.18,.90,wetness)*(.44 if _quality_mode==2 else .40)
    _puddles.visible=puddle_alpha>.008
    _puddle_material.roughness=lerpf(.25,.10 if _quality_mode==2 else .14,wetness)
    _puddle_material.metallic_specular=lerpf(.50,.84 if _quality_mode==2 else .70,wetness)
    var p_tint:Color=sky_tint.lerp(Color(.92,.80,.68),post_storm_break*.40*high_w)
    _puddle_material.albedo_color=Color(p_tint.r*.70,p_tint.g*.76,p_tint.b*.82,puddle_alpha)
 if is_instance_valid(cloud_canopy):
  cloud_canopy.apply_state(phase,gloom,wetness,post_storm_break,_sun_direction(),is_scheduled,is_profile_refresh)
 if is_instance_valid(ripples) and (rain_strength<=ripples.RAIN_THRESHOLD or wetness<=ripples.WET_THRESHOLD):ripples.clear()
 update_emitter()

# One existing material instance is shared by the earth and persistent crater.
# Savings does not use the extra built-in detail shader sampling.
func set_terrain_detail_enabled(enabled:bool)->void:
 if _soil_surface.is_empty():return
 var m:StandardMaterial3D=_soil_surface.mat
 if m.detail_albedo!=null and m.detail_enabled!=enabled:m.detail_enabled=enabled

func update_emitter()->void:
 if not _rain:return
 var active:=rain_strength>.12 and not _inside_market
 if _rain.emitting!=active:_rain.emitting=active
 if _rain.visible!=active:_rain.visible=active
 if _rain_material:
  var col:=_rain_material.albedo_color
  var opacity:=.06+rain_strength*.24
  if not is_equal_approx(col.a,opacity):
   col.a=opacity
   _rain_material.albedo_color=col

# V54: the grass reads the actual horizontal rain direction. The bounded
# clear breeze and storm gust envelope are presentation only; no new climate
# state, event, random stream or save fields.
func set_tornado_wind(w:Vector2)->void:
 if not w.is_finite():w=Vector2.ZERO
 w=w.limit_length(1.)
 if w==Vector2.ZERO:
  tornado_local_wind=Vector2.ZERO
  if is_instance_valid(_rain) and _rain.direction!=BASE_RAIN_DIR:_rain.direction=BASE_RAIN_DIR
  return
 if tornado_local_wind.distance_to(w)<.012:return
 tornado_local_wind=w
 if is_instance_valid(_rain):_rain.direction=(BASE_RAIN_DIR+Vector3(w.x*.45,0,w.y*.45)).normalized()

func foliage_wind()->Vector2:
 if not is_instance_valid(_rain):return Vector2.ZERO
 var direction:=Vector2(_rain.direction.x,_rain.direction.z)
 if direction.length_squared()<.00001:return Vector2.ZERO
 return direction.normalized()*(lerpf(.040,.54,clampf(rain_strength,0.0,1.0))+.24*tornado_local_wind.length())

func surface_count()->int:return _surfaces.size()

## Two sparse fictional sky discharges per existing 78 s weather cycle.
## No damage, input/camera motion or new simulation time. No flashes on screen.
const THUNDER_TIMES := [30.0, 43.0]
const THUNDER_BOLT_SECONDS := .52
const THUNDER_MAX_PULSE := .11
var _thunder_audio:Node
var _thunder_quality:Node
var _bolt:MeshInstance3D
var _bolt_material:StandardMaterial3D
var _thunder_voice:AudioStreamPlayer3D
var _last_storm_time:=-1.0
var _bolt_age:=THUNDER_BOLT_SECONDS
var _thunder_pending:=-1.0
var _thunder_gain:=0.0
var _bolt_point:=Vector3.ZERO
var _light_pulse:=0.0
var _last_light_pulse:=0.0
var _thunder_event_count:=0
var _thunder_sound_count:=0
var _thunder_triangles:=0

func configure_thunder(foley:Node,quality:Node)->void:
 _thunder_audio=foley
 _thunder_quality=quality
 if is_instance_valid(_thunder_quality):
  if _thunder_quality.has_signal("menu_visibility_changed") and not _thunder_quality.menu_visibility_changed.is_connected(_on_quality_menu_changed):
   _thunder_quality.menu_visibility_changed.connect(_on_quality_menu_changed)
  _menu_suspended=bool(_thunder_quality.menu_open)
  set_quality_mode(int(_thunder_quality.current_mode))
  _sync_suspension_state()
 _bolt=MeshInstance3D.new()
 _bolt.name="AuroraSkyDischarge"
 _bolt.visible=false
 _bolt.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
 _bolt_material=StandardMaterial3D.new()
 _bolt_material.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
 _bolt_material.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA
 _bolt_material.cull_mode=BaseMaterial3D.CULL_DISABLED
 _bolt.material_override=_bolt_material
 add_child(_bolt)
 _thunder_voice=AudioStreamPlayer3D.new()
 _thunder_voice.name="AuroraDistantThunder"
 _thunder_voice.unit_size=25.0
 _thunder_voice.max_distance=78.0
 _thunder_voice.max_polyphony=1
 _thunder_voice.max_db=0.0
 _thunder_voice.volume_db=-80.0
 _thunder_voice.stream=make_thunder_stream()
 add_child(_thunder_voice)

# Original deterministic nonmusical filtered-noise sound: no sample, melody or external asset.
# Mono PCM16, about 1.8 s. Soft attack, multiple overlapping low rumble envelopes.
static func make_thunder_stream()->AudioStreamWAV:
 const RATE:=22050
 const LENGTH:=1.8
 var rng:=RandomNumberGenerator.new()
 rng.seed=170321
 var n:=roundi(RATE*LENGTH)
 var bytes:=PackedByteArray()
 bytes.resize(n*2)
 var low:=0.0
 var middle:=0.0
 for i in range(n):
  var t:=float(i)/RATE
  var noise:=rng.randf_range(-1.0,1.0)
  low=lerpf(low,noise,.045)
  middle=lerpf(middle,noise,.12)
  var attack:=smoothstep(0.0,.045,t)
  var tail:=1.0-smoothstep(1.35,LENGTH,t)
  var roll:=exp(-2.8*t)+.54*exp(-3.7*absf(t-.31))+.21*exp(-4.1*absf(t-.83))
  var value:=clampf((low*2.4+(middle-low)*.34)*attack*tail*roll,-.66,.66)
  bytes.encode_s16(i*2,roundi(value*32767.0))
 var stream:=AudioStreamWAV.new()
 stream.format=AudioStreamWAV.FORMAT_16_BITS
 stream.mix_rate=RATE
 stream.stereo=false
 stream.loop_mode=AudioStreamWAV.LOOP_DISABLED
 stream.data=bytes
 return stream

func _start_discharge(index:int)->void:
 if not is_instance_valid(_bolt):return
 var camera:=get_viewport().get_camera_3d()
 var direction:=Vector3(0,0,-1)
 if is_instance_valid(camera):
  direction=-camera.global_transform.basis.z
  direction.y=0
  direction=direction.normalized() if direction.length_squared()>.00001 else Vector3(0,0,-1)
 var right:=direction.cross(Vector3.UP).normalized()
 var p:=_avatar.global_position
 # Always beyond the nearby sidewalks; position visible in the sky at present heading.
 _bolt_point=p+direction*38.0+right*(7.0 if index==0 else -9.0)
 _bolt_point.y=10.5
 var points:Array[Vector3]=[Vector3(-2.4,12,0),Vector3(-1.4,9.9,0),Vector3(-2.0,8.2,0),Vector3(.2,6.9,0),Vector3(-.7,5.1,0),Vector3(1.5,3.7,0),Vector3(.8,1.6,0),Vector3(2.0,0,0)]
 if index==1:
  for i in range(points.size()):points[i].x=-points[i].x
 var mesh_builder:=SurfaceTool.new()
 mesh_builder.begin(Mesh.PRIMITIVE_TRIANGLES)
 _thunder_triangles=0
 for i in range(points.size()-1):
  _add_bolt_segment(mesh_builder,points[i],points[i+1],right,.070 if i<4 else .045)
 var sign_x:=1.0 if index==0 else -1.0
 var b0:=points[2]
 var b1:=b0+Vector3(-2.0*sign_x,-1.2,0)
 var b2:=b1+Vector3(-.8*sign_x,-2.0,0)
 var c0:=points[4]
 var c1:=c0+Vector3(2.6*sign_x,-1.6,0)
 var c2:=c1+Vector3(.3*sign_x,-1.8,0)
 for path in [[b0,b1,b2],[c0,c1,c2]]:
  _add_bolt_segment(mesh_builder,path[0],path[1],right,.038)
  _add_bolt_segment(mesh_builder,path[1],path[2],right,.023)
 _bolt.mesh=mesh_builder.commit()
 _bolt.global_position=_bolt_point
 _bolt_age=0.0
 # Audible delay loosely follows the fictional spatial separation, bounded.
 _thunder_pending=clampf(p.distance_to(_bolt_point)/343.0,.12,.25)
 _thunder_event_count+=1

func _add_bolt_segment(st:SurfaceTool,a:Vector3,b:Vector3,right:Vector3,w:float)->void:
 var p:=Vector3.UP*a.y+right*a.x
 var q:=Vector3.UP*b.y+right*b.x
 var normal:=Vector3.UP*(a.x-b.x)+right*(b.y-a.y)
 if normal.length_squared()<.00001:return
 normal=normal.normalized()*w
 for v in [p-normal,p+normal,q+normal,p-normal,q+normal,q-normal]:st.add_vertex(v)
 _thunder_triangles+=2

func _cancel_thunder()->void:
 _bolt_age=THUNDER_BOLT_SECONDS
 _thunder_pending=-1.0
 if is_instance_valid(_bolt):_bolt.visible=false
 if is_instance_valid(_thunder_voice):_thunder_voice.stop()
 _light_pulse=0.0
 if _last_light_pulse>0.0 and _last_gloom>=0.0:
  _sun.light_energy=lerpf(CLEAR_SUN_ENERGY,OVERCAST_SUN_ENERGY,_last_gloom)
 _last_light_pulse=0.0

func _update_thunder(dt:float)->void:
 if not is_instance_valid(_bolt):return
 var phase:=elapsed
 var audio_mode:int=_thunder_audio.mode if is_instance_valid(_thunder_audio) else 0
 var suspended:bool=_thunder_audio.suspended if is_instance_valid(_thunder_audio) else true
 var quality_mode:int=_thunder_quality.current_mode if is_instance_valid(_thunder_quality) else 0
 # No replay on resume, wrap, discontinuous phase jump or backgrounding.
 if suspended or _last_storm_time<0 or phase<_last_storm_time or phase-_last_storm_time>maxf(dt+.015,.30):
  _last_storm_time=phase
  _cancel_thunder()
  return
 for i in range(THUNDER_TIMES.size()):
  if _last_storm_time<THUNDER_TIMES[i] and phase>=THUNDER_TIMES[i] and rain_strength>.85:
   _start_discharge(i)
 _last_storm_time=phase
 _bolt_age+=dt
 var envelope:=smoothstep(0.0,.12,_bolt_age)*(1.0-smoothstep(.18,THUNDER_BOLT_SECONDS,_bolt_age))
 var outside:=not _inside_market
 var show:=envelope>.001 and outside
 _bolt.visible=show
 if show:
  var color:=Color(.60,.76,.93) if quality_mode==0 else Color(.80,.89,1.0)
  color.a=envelope*(.55 if quality_mode==0 else .82)
  _bolt_material.albedo_color=color
 # Saving mode, indoors and background have no light pulse. No global white overlay.
 _light_pulse=THUNDER_MAX_PULSE*envelope if show and quality_mode>0 else 0.0
 if _light_pulse>0.0 or _last_light_pulse>0.0:
  _sun.light_energy=lerpf(CLEAR_SUN_ENERGY,OVERCAST_SUN_ENERGY,_last_gloom)+_light_pulse
 _last_light_pulse=_light_pulse
 if _thunder_pending>=0.0:
  _thunder_pending-=dt
  if _thunder_pending<=0.0:
   _thunder_pending=-1.0
   if audio_mode>0:
    _thunder_voice.global_position=_bolt_point
    _thunder_sound_count+=1
    if _thunder_audio.audible_output:_thunder_voice.play()
 _thunder_gain=(-26.0 if _inside_market else -16.0)+(-7.0 if audio_mode==1 else 0.0)
 _thunder_voice.volume_db=_thunder_gain if audio_mode>0 else -80.0
 if audio_mode==0 and _thunder_voice.playing:_thunder_voice.stop()

func _notification(what:int)->void:
 if what in [NOTIFICATION_APPLICATION_FOCUS_OUT,NOTIFICATION_APPLICATION_PAUSED,NOTIFICATION_WM_WINDOW_FOCUS_OUT]:
  # Stop the voice immediately, even if the render loop is suspended.
  _focus_suspended=true
  _sync_suspension_state()
 elif what in [NOTIFICATION_APPLICATION_FOCUS_IN,NOTIFICATION_APPLICATION_RESUMED,NOTIFICATION_WM_WINDOW_FOCUS_IN]:
  _focus_suspended=false
  _sync_suspension_state()
