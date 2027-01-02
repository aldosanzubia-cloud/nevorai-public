extends Node3D
signal arena_requested
const ARENA_ENTRY:=Vector2(-2.0,26.0)
const ARENA_ENTRY_RANGE:=1.9
const ARENA_ACTION:="Entrar a arena"
var arena_host_enabled:=false
var arena_transitioning:=false
var arena_input_locked:=false
var arena_marker:Label3D
const FLOOR_Y := 0.1747753592
const STREET_Y := 0.13
const DOOR_Z := 25.96
const CASHIER := Vector2(9.45,24.65)
const SCANNER_COST := 115
const State=preload("res://scripts/synthetic_state.gd")
const Context=preload("res://scripts/aurora_context.gd")
const NorthCanopy=preload("res://scripts/aurora_north_canopy.gd")
var north_canopy:Node3D
const CANOPY_ANCHOR:=Vector2(-6.5,7.0)
const District=preload("res://scripts/aurora_district_expansion.gd")
const DistrictLOD=preload("res://scripts/aurora_district_lod.gd")
var district_lod=DistrictLOD.new()
const CameraRig=preload("res://scripts/aurora_camera_rig.gd")
var camera_rig=CameraRig.new()
const CLINIC_FLOOR_Y:=.1858549304
const CLINIC_DOOR_Z:=33.3
var expansion:Node3D
const Meteorite=preload("res://scripts/aurora_meteorite.gd")
var meteorite:Node3D
var tornado:Node3D
const ImpactQuest=preload("res://scripts/aurora_impact_quest.gd")
var impact_quest:Node3D
const CivicBuildings=preload("res://scripts/aurora_civic_buildings.gd")
var civic_buildings:Node3D
var clinic_loaded:=false
var clinic_door:Node3D
# V44: site and station exist only on validated V43 east terrain.
const PoliceFoundation=preload("res://scripts/aurora_police_foundation.gd")
var police_foundation:Node3D
var police_station:Node3D
var police_officer:Node3D
var nursery:Node3D
var travel_hall:Node3D
var travel_staff:Array[Node3D]=[]
var relevo:Node
var harvest_house:Node3D
var harvest_staff:Array[Node3D]=[]
var fauna:Node3D
var luxids:Array[Node3D]=[]
var velarias:Array[Node3D]=[]
var observatory:Node3D
var weather_observer:Node3D
var minimap:Control
var rover:CharacterBody3D
var shuttle:CharacterBody3D
var rover_input_suspended:=false
const Resident=preload("res://scripts/market_resident.gd")
const Weather=preload("res://scripts/aurora_weather.gd")
const Echo=preload("res://scripts/aurora_echo.gd")
var echo:Node3D
const Health=preload("res://scripts/aurora_health.gd")
var health:Node
const Emergency=preload("res://scripts/aurora_emergency.gd")
var emergency:CharacterBody3D
var emergency_phase:="idle"
var emergency_status:=""
var emergency_vehicle_status:=""
const Works=preload("res://scripts/aurora_works.gd")
var works:Node3D
const Fabrication=preload("res://scripts/aurora_fabrication.gd")
var fabrication:Node3D
const Garden=preload("res://scripts/aurora_garden.gd")
var garden:Node3D
var garden_elapsed:=0.0
var garden_rain_seconds:=0.0
const MobileQuality=preload("res://scripts/aurora_mobile_quality.gd")
const SpatialAudio=preload("res://scripts/aurora_spatial_audio.gd")
var audio:Node3D
const TouchHUD=preload("res://scripts/aurora_touch_hud.gd")
var touch_hud:Control
const Phone=preload("res://scripts/aurora_phone.gd")
var phone:Control
var quality:Node
var weather:Node3D
var district_environment:Environment
var district_sun:DirectionalLight3D
var pilot_state=State.new()
@export var local_save_test_path:=""
var resident
const Inhabitants=preload("res://scripts/aurora_inhabitants.gd")
var inhabitants:Node3D
const GuardianEscort=preload("res://scripts/aurora_escort.gd")
var escort:Node3D
const CivicWorkers=preload("res://scripts/aurora_civic_workers.gd")
var civic_workers:Node3D
var plaza_life:Node3D
var plaza_shelter:Node3D
var incursion:Node3D
var resonance:Node3D
const CityHall=preload("res://scripts/aurora_city_hall.gd")
var city_hall:Node3D
const CityHallUI=preload("res://scripts/aurora_city_hall_ui.gd")
var city_hall_ui:Control
var city_hall_sync_timer:=0.0
const Bank=preload("res://scripts/aurora_bank.gd")
var bank:Node3D
const BankUI=preload("res://scripts/aurora_bank_ui.gd")
var bank_ui:Control
var talk_btn:Button
var dialogue_label:Label
var talk_timer:=0.0
var credits:int:
 get:return pilot_state.state.credits
var gear:Array:
 get:return pilot_state.state.gear
var receipts:int:
 get:return pilot_state.state.revision
var avatar: CharacterBody3D
var world: Node3D
var pivot: Node3D
var arm: SpringArm3D
var camera: Camera3D
var body_visual: Node3D
var animation_player:AnimationPlayer
var body_speed:=0.0
var locomotion_clip:="Idle"
var hero_loaded:=false
var hero_close_art
var hero_close_loaded:=false
var hero_close_active:=false
var context_loaded:=false
var street_lamps:Node3D
var horizon_vegetation:Node3D
var market_art_loaded:=false
var yaw := -PI/2.0
var pitch := -0.19
var offer_open := false
var recovery_count:=0
var hud: Label
var offer_btn: Button
var confirm_btn: Button
var cancel_btn: Button
var jump_btn: Button
var touch_move := Vector2.ZERO
var move_id := -1
var look_id := -1
var look_previous := Vector2.ZERO
var touch_origin := Vector2.ZERO
var jump_requested := false
var jump_key_blocked := false
var coyote_timer := 0.0
var jump_buffer := 0.0
var shell_loaded := false
var market_walls: Array[StaticBody3D] = []
var walked_inside := false
var walked_exit := false

func _ready() -> void:
 setup_actions()
 if not local_save_test_path.is_empty():pilot_state.enable_local_save(local_save_test_path)
 elif OS.has_feature("android"):pilot_state.enable_local_save("user://aurora_pilot_v1.save")
 world = Node3D.new()
 world.name = "LuminaSlice"
 add_child(world)
 make_lighting()
 make_market()
 if expansion.east_pocket_enabled:
  var candidate:=PoliceFoundation.new()
  if candidate.setup(expansion):
   police_foundation=candidate
   world.add_child(police_foundation)
   police_station=police_foundation.station
  else:candidate.free()
 var observation_candidate:=preload("res://scripts/aurora_observatory.gd").new()
 if observation_candidate.setup(expansion):
  observatory=observation_candidate
  world.add_child(observatory)
 else:observation_candidate.free()
 var nursery_candidate:=preload("res://scripts/aurora_seed_nursery.gd").new()
 if nursery_candidate.setup(expansion):
  nursery=nursery_candidate
  world.add_child(nursery)
 else:nursery_candidate.free()
 var hall_candidate:=preload("res://scripts/aurora_travel_hall.gd").new()
 if hall_candidate.setup(expansion):
  travel_hall=hall_candidate;world.add_child(travel_hall)
 else:hall_candidate.free()
 civic_buildings=CivicBuildings.new()
 world.add_child(civic_buildings)
 civic_buildings.setup(expansion)
 make_avatar()
 clinic_door=preload("res://scripts/aurora_municipal_door.gd").new()
 world.add_child(clinic_door)
 clinic_door.setup(avatar,true)
 echo=Echo.new()
 world.add_child(echo)
 echo.set_recorded(pilot_state.state.discovery_receipt!=null)
 garden=Garden.new()
 world.add_child(garden)
 garden.update_state(pilot_state.state.garden,pilot_state.garden_stage())
 works=Works.new()
 world.add_child(works)
 works.setup(pilot_state,avatar,expansion)
 fabrication=Fabrication.new()
 world.add_child(fabrication)
 fabrication.setup(pilot_state,avatar,expansion,civic_buildings,FLOOR_Y)
 resident=Resident.new()
 resident.configure(pilot_state,avatar)
 world.add_child(resident)
 weather=Weather.new()
 weather.name="DistrictWeather"
 add_child(weather)
 weather.street_lamps=street_lamps
 weather.setup(district_environment,district_sun,world.get_node_or_null("OriginalWorldContext"),avatar)
 var crosswalks=preload("res://scripts/aurora_crosswalks.gd").new()
 world.add_child(crosswalks)
 crosswalks.setup(weather,world.get_node_or_null("OriginalWorldContext"))
 weather.civic_shelter=Callable(civic_buildings,"inside_building")
 health=Health.new()
 health.name="DistrictHealth"
 add_child(health)
 health.setup(pilot_state,avatar,resident,weather)
 emergency=Emergency.new()
 emergency.setup(avatar,expansion,Callable(health,"aid_ready"),Callable(health,"accept_aid"))
 world.add_child(emergency)
 var ambulance=preload("res://scripts/aurora_ambulance.gd").new()
 ambulance.setup(emergency,expansion)
 world.add_child(ambulance)
 emergency.ambulance=ambulance
 inhabitants=Inhabitants.new()
 inhabitants.name="DistrictInhabitants"
 world.add_child(inhabitants)
 inhabitants.setup(avatar,weather,expansion)
 escort=GuardianEscort.new()
 world.add_child(escort)
 escort.setup(avatar,inhabitants.members[1],expansion)
 civic_workers=CivicWorkers.new()
 civic_workers.name="CivicWorkers"
 world.add_child(civic_workers)
 civic_workers.setup(pilot_state,avatar,expansion,civic_buildings)
 city_hall=CityHall.new()
 world.add_child(city_hall)
 city_hall.setup(pilot_state,avatar,expansion,weather,{"weather":weather,"emergency":emergency,"civic_workers":civic_workers})
 bank=Bank.new()
 world.add_child(bank)
 bank.setup(pilot_state,avatar,expansion)
 weather.civic_shelter=Callable(self,"covered_civic_space")
 audio=SpatialAudio.new()
 audio.name="SpatialFoley"
 add_child(audio)
 audio.setup(avatar,resident,weather)
 ambulance.art.configure_audio(audio)
 audio.civic_shelter=Callable(self,"covered_civic_space")
 quality=MobileQuality.new()
 quality.name="MobileQuality"
 add_child(quality)
 quality.setup(district_sun,weather)
 # Close civic masonry/casing is separately mounted on verified procedural
 # shells, never changes the buildings' actual structure or entrances.
 var civic_detail:=preload("res://scripts/aurora_civic_facade_detail.gd").new()
 civic_detail.name="AuroraCivicFacadeDetail"
 if civic_detail.setup(bank,city_hall.municipal_hall,avatar,quality):world.add_child(civic_detail)
 else:civic_detail.free()
 if is_instance_valid(police_station):
  police_station.set_observer(avatar,camera)
  police_station.set_quality_mode(quality.current_mode)
 resident.animation_quality=quality
 emergency.animation_quality=quality
 if is_instance_valid(bank.banker_art):bank.banker_art.quality=quality
 if is_instance_valid(city_hall.officer_art):city_hall.officer_art.quality=quality
 quality.configure_audio(audio)
 weather.configure_thunder(audio, quality)
 var contact=preload("res://scripts/aurora_contact_shadows.gd").new()
 contact.name="ContactShadows"
 world.add_child(contact)
 contact.setup(avatar,quality,expansion,resident,inhabitants.members+[emergency],works.stone)
 var shelter:=preload("res://scripts/aurora_plaza_rain_shelter.gd").new()
 world.add_child(shelter)
 if shelter.setup(expansion):plaza_shelter=shelter
 else:
  world.remove_child(shelter)
  shelter.free()
 var plaza:=preload("res://scripts/aurora_plaza_life.gd").new()
 plaza.name="PlazaLife"
 world.add_child(plaza)
 if plaza.setup(avatar,weather,quality,expansion,Callable(self,"covered_civic_space")):
  plaza_life=plaza
  # Reuse the exact existing grounding mesh without changing old discs.
  var plaza_shadows=preload("res://scripts/aurora_contact_shadows.gd").new()
  plaza_shadows.name="PlazaContactShadows"
  plaza_shadows.avatar=avatar
  plaza_shadows.quality=quality
  plaza_shadows.terrain=expansion
  plaza_shadows.shared_mesh=contact.shared_mesh
  world.add_child(plaza_shadows)
  for npc in plaza.members:plaza_shadows.character(npc,.37)
 else:
  world.remove_child(plaza)
  plaza.free()
 # A small, physical meadow habitat; no new save/economy or blocking layer.
 fauna=Node3D.new()
 fauna.name="LuxidMeadow"
 world.add_child(fauna)
 for wild in [false,true]:
  var animal:=preload("res://scripts/aurora_luxid.gd").new()
  fauna.add_child(animal)
  if animal.setup(avatar,expansion,wild):luxids.append(animal)
  else:animal.free()
 if not luxids.is_empty():
  var shadows:=preload("res://scripts/aurora_contact_shadows.gd").new()
  shadows.name="FaunaContact"
  shadows.avatar=avatar;shadows.quality=quality;shadows.terrain=expansion
  shadows.shared_mesh=contact.shared_mesh
  fauna.add_child(shadows)
  for animal in luxids:shadows.character(animal.person,.43)
 var grasses=preload("res://scripts/aurora_grass_tufts.gd").new()
 grasses.name="AuroraGrassTufts"
 world.add_child(grasses)
 grasses.setup(expansion,quality,world.get_node_or_null("AuroraLandscape"),avatar,weather)
 make_hud()
 meteorite=Meteorite.new()
 meteorite.name="AuroraMeteorite"
 world.add_child(meteorite)
 meteorite.setup(pilot_state,avatar,expansion,world.get_node_or_null("OriginalWorldContext"),phone,audio,quality)
 if is_instance_valid(observatory):
  observatory.configure_readout(avatar,weather,meteorite,quality)
  var watcher:=preload("res://scripts/aurora_weather_observer.gd").new()
  world.add_child(watcher)
  if watcher.setup(observatory,avatar,weather,quality,meteorite):weather_observer=watcher
  else:
   world.remove_child(watcher)
   watcher.free()
 if is_instance_valid(police_station):
  var guard:=preload("res://scripts/aurora_police_officer.gd").new()
  world.add_child(guard)
  if guard.setup(police_station,avatar,weather,quality,meteorite):police_officer=guard
  else:
   world.remove_child(guard)
   guard.free()
 if is_instance_valid(travel_hall):
  for index in range(2):
   var worker:=preload("res://scripts/aurora_travel_staff.gd").new()
   travel_hall.add_child(worker)
   if worker.setup(travel_hall,avatar,weather,quality,index):travel_staff.append(worker)
   else:worker.free()
 if expansion.east_pocket_enabled and is_instance_valid(police_station):
  var civil_rover:=preload("res://scripts/aurora_rover.gd").new()
  if civil_rover.setup(expansion):
   world.add_child(civil_rover)
   rover=civil_rover
   audio.attach_rover(rover)
  else:civil_rover.free()
 impact_quest=ImpactQuest.new()
 world.add_child(impact_quest)
 impact_quest.setup(pilot_state,avatar,inhabitants.members[0],expansion,meteorite)
 incursion=preload("res://scripts/aurora_incursion.gd").new()
 world.add_child(incursion)
 incursion.setup(avatar,expansion,quality,Callable(self,"cooperation_blocked_now"))
 var circuit:=preload("res://scripts/aurora_astral_resonance.gd").new()
 if circuit.setup(avatar,expansion,Callable(self,"cooperation_blocked_now")):
  resonance=circuit
  world.add_child(resonance)
 else:circuit.free()
 var transit:=preload("res://scripts/aurora_civil_shuttle.gd").new()
 if transit.setup(expansion,travel_hall,nursery):
  shuttle=transit;world.add_child(shuttle)
 else:transit.free()
 make_minimap()
 if arena_host_enabled:
  arena_marker=Label3D.new()
  arena_marker.name="ArenaRehearsalMarker"
  arena_marker.text="ARENA VELO GRIS\nPráctica opcional"
  arena_marker.font_size=32
  arena_marker.pixel_size=.006
  arena_marker.outline_size=5
  arena_marker.modulate=Color("#beeee6")
  arena_marker.billboard=BaseMaterial3D.BILLBOARD_ENABLED
  arena_marker.position=Vector3(ARENA_ENTRY.x,expansion.ground_height(ARENA_ENTRY.x,ARENA_ENTRY.y)+1.85,ARENA_ENTRY.y)
  world.add_child(arena_marker)
 # Append new life after all established V74 scene nodes, preserving their node paths.
 var harvest_candidate:=preload("res://scripts/aurora_harvest_house.gd").new()
 if harvest_candidate.setup(expansion):
  harvest_house=harvest_candidate;world.add_child(harvest_house)
 else:harvest_candidate.free()
 if is_instance_valid(harvest_house):
  var harvest_shadows:=preload("res://scripts/aurora_contact_shadows.gd").new()
  harvest_shadows.name="HarvestStaffContact"
  harvest_shadows.avatar=avatar;harvest_shadows.quality=quality;harvest_shadows.terrain=expansion
  harvest_shadows.shared_mesh=contact.shared_mesh
  harvest_house.add_child(harvest_shadows)
  for index in range(2):
   var worker:=preload("res://scripts/aurora_harvest_staff.gd").new()
   harvest_house.add_child(worker)
   if worker.setup(harvest_house,avatar,weather,quality,index):
    harvest_staff.append(worker);harvest_shadows.character(worker.person,.37)
   else:worker.free()
 # Distinct native birds; no collision layer, prompts or save data.
 var sky_wildlife:=Node3D.new()
 sky_wildlife.name="VelariaMeadow"
 world.add_child(sky_wildlife)
 for n in range(2):
  var bird:=preload("res://scripts/aurora_velaria.gd").new()
  sky_wildlife.add_child(bird)
  if bird.setup(avatar,expansion,n):velarias.append(bird)
  else:bird.free()
 # Append after all baseline nodes so existing autogenerated paths are stable.
 var wind_candidate:=preload("res://scripts/aurora_tornado_event.gd").new()
 if wind_candidate.setup(expansion,travel_hall):
  tornado=wind_candidate;world.add_child(tornado)
 else:wind_candidate.free()
 # Optional scene-session courier; all V77 nodes remain in their original order.
 if travel_staff.size()==2 and is_instance_valid(city_hall) and is_instance_valid(weather_observer) and is_instance_valid(city_hall.municipal_hall):
  var relay:=preload("res://scripts/aurora_relevo.gd").new()
  if relay.setup(travel_staff[0],city_hall,weather_observer,avatar,weather,Callable(self,"relevo_blocked"),Callable(self,"relevo_guide_ready"),Callable(self,"relevo_receiver_ready")):
   relevo=relay;world.add_child(relay)
  else:relay.free()
 refresh_hud()

func setup_actions() -> void:
 for pair in [["left",KEY_A],["right",KEY_D],["forward",KEY_W],["back",KEY_S],["jump",KEY_SPACE],["interact",KEY_E],["confirm_trade",KEY_ENTER],["cancel_trade",KEY_ESCAPE],["talk_resident",KEY_F]]:
  var action: String = pair[0]
  if not InputMap.has_action(action):
   InputMap.add_action(action)
   var k := InputEventKey.new()
   k.physical_keycode = pair[1]
   InputMap.action_add_event(action,k)

func mat(c: Color, rough:=0.88) -> StandardMaterial3D:
 var m := StandardMaterial3D.new()
 m.albedo_color = c
 m.roughness = rough
 return m

func box(name_:String, center:Vector3, size_:Vector3, color:Color, solid:=true, visible_:=true) -> Node3D:
 var obj: Node3D
 if solid:
  var b := StaticBody3D.new()
  b.collision_layer=1
  b.collision_mask=2
  var col := CollisionShape3D.new()
  var sh := BoxShape3D.new()
  sh.size=size_
  col.shape=sh
  b.add_child(col)
  obj=b
 else:
  obj=Node3D.new()
 obj.name=name_
 obj.position=center
 world.add_child(obj)
 if visible_:
  var vis := MeshInstance3D.new()
  var mesh := BoxMesh.new()
  mesh.size=size_
  vis.mesh=mesh
  vis.material_override=mat(color)
  obj.add_child(vis)
 return obj

func make_lighting() -> void:
 var env := WorldEnvironment.new()
 var e := Environment.new()
 var sky := Sky.new()
 var sk := ProceduralSkyMaterial.new()
 sk.sky_top_color=Color(0.19,0.36,0.55)
 sk.sky_horizon_color=Color(0.72,0.83,0.82)
 sk.ground_horizon_color=Color(0.67,0.72,0.64)
 sk.ground_bottom_color=Color(0.17,0.20,0.17)
 # Original static cloud cover: one texture sample in the existing sky.
 sk.sky_cover=load("res://assets/terrain/aurora-cloud-cover-v72.png")
 sk.sky_cover_modulate=Color(.70,.75,.82,.42)
 sky.sky_material=sk
 e.background_mode=Environment.BG_SKY
 e.sky=sky
 # ACES highlight roll-off in Compatibility LDR; keep engine-managed color flow.
 e.tonemap_mode=Environment.TONE_MAPPER_ACES
 e.tonemap_exposure=.90
 e.tonemap_white=2.0
 e.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR
 e.ambient_light_color=Color(0.73,0.81,0.92)
 e.ambient_light_energy=0.65
 # Bounded distance fog in Compatibility, not volumetric. Near/indoor
 # surfaces remain untouched; the camera ends at 90m. Weather sets hue/strength.
 e.fog_enabled=true
 e.fog_mode=Environment.FOG_MODE_DEPTH
 e.fog_depth_begin=31.0
 e.fog_depth_end=90.0
 e.fog_depth_curve=1.0
 e.fog_density=.26
 e.fog_sky_affect=0.0
 e.fog_aerial_perspective=0.0
 e.fog_sun_scatter=0.0
 e.fog_height_density=0.0
 env.environment=e
 district_environment=e
 add_child(env)
 var sun := DirectionalLight3D.new()
 sun.rotation_degrees=Vector3(-49,-38,0)
 sun.light_energy=1.35
 sun.light_color=Color(1.0,0.92,0.79)
 sun.shadow_enabled=true
 district_sun=sun
 sun.directional_shadow_max_distance=40.0
 add_child(sun)

func asset_placement(imported:Node,source_name:String,position_:Vector3,instance_name:String)->bool:
 var source=imported.find_child(source_name,true,false)
 if not source is Node3D:return false
 var shell=source.duplicate()
 world.add_child(shell)
 shell.name=instance_name
 shell.position=position_
 if shell is MeshInstance3D and source is MeshInstance3D:
  var mid_source=imported.find_child(source_name.trim_suffix("_near")+"_mid",true,false)
  if mid_source is MeshInstance3D:
   district_lod.register_asset(shell,source,mid_source,"planter" if source_name.begins_with("planter") else "building")
 return true

func make_market_interior()->bool:
 # All visual coordinates are authored in the exact V4 world-space layout.
 # Never suppress the original furniture without a valid matching asset and context.
 if FileAccess.get_sha256("res://assets/context.json")!=Context.MARKET_CONTEXT_SHA:return false
 var packed=load("res://assets/aurora-market-interior.glb")
 if not packed is PackedScene:return false
 var scene=packed.instantiate()
 for part in ["Aurora_Counter","Aurora_Rack_North","Aurora_Rack_South","Aurora_Overhead"]:
  var child=scene.find_child(part,true,false)
  if not child is MeshInstance3D or child.mesh==null:
   scene.free()
   return false
 scene.name="AuthoredMarketInterior"
 world.add_child(scene)
 return true

func _north_canopy_usable(candidate:Node3D)->bool:
 if not is_instance_valid(candidate.twigs) or not is_instance_valid(candidate.foliage):return false
 if not candidate.near_mesh is ArrayMesh or not candidate.far_mesh is ArrayMesh or not candidate.twigs.mesh is ArrayMesh:return false
 var counts:Array[int]=[]
 for mesh in [candidate.twigs.mesh,candidate.near_mesh,candidate.far_mesh]:
  if mesh.get_surface_count()!=1:return false
  var arrays:Array=mesh.surface_get_arrays(0)
  var vertices:Variant=arrays[Mesh.ARRAY_VERTEX]
  if typeof(vertices)!=TYPE_PACKED_VECTOR3_ARRAY or vertices.is_empty():return false
  var indices:Variant=arrays[Mesh.ARRAY_INDEX]
  var count:int=indices.size() if typeof(indices)==TYPE_PACKED_INT32_ARRAY and not indices.is_empty() else vertices.size()
  if count%3!=0:return false
  counts.append(count/3)
 if counts!=[int(candidate.twig_triangles),int(candidate.near_triangles),int(candidate.far_triangles)]:return false
 var near_mat=candidate.near_mesh.surface_get_material(0)
 var far_mat=candidate.far_mesh.surface_get_material(0)
 var twig_mat=candidate.twigs.mesh.surface_get_material(0)
 if not near_mat is StandardMaterial3D or not twig_mat is StandardMaterial3D or far_mat!=near_mat:return false
 if near_mat.albedo_texture==null or near_mat.albedo_texture.resource_path!="res://assets/scans/branch-v28.png":return false
 if near_mat.transparency!=BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR or not is_equal_approx(near_mat.alpha_scissor_threshold,.35):return false
 if twig_mat.transparency!=BaseMaterial3D.TRANSPARENCY_DISABLED:return false
 if candidate.twigs.cast_shadow!=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF or candidate.foliage.cast_shadow!=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF:return false
 return candidate.near_triangles>candidate.far_triangles and candidate.far_triangles>0 and candidate.near_triangles+candidate.twig_triangles<=300 and candidate.near_card_area<=22.90 and candidate.far_card_area<candidate.near_card_area

# View-only LOD, using horizontal distance to the nearer of the player
# and the camera. Hysteresis avoids toggling while close to a threshold.
func update_north_canopy(player:Vector3,view:Vector3,mode:int)->void:
 if not is_instance_valid(north_canopy):return
 var distance_squared:=minf(Vector2(player.x,player.z).distance_squared_to(CANOPY_ANCHOR),Vector2(view.x,view.z).distance_squared_to(CANOPY_ANCHOR))
 var limits:Vector2=[Vector2(10,8),Vector2(14,11),Vector2(20,16)][clampi(mode,0,2)]
 var near:bool=north_canopy.foliage.mesh==north_canopy.near_mesh
 if near and distance_squared>=limits.x*limits.x:north_canopy.set_near(false)
 elif not near and distance_squared<=limits.y*limits.y:north_canopy.set_near(true)

func make_market() -> void:
 var packed=load("res://assets/aurora-district.glb")
 if packed is PackedScene:
  var imported=packed.instantiate()
  shell_loaded=asset_placement(imported,"lumina-market_near",Vector3(8.7,FLOOR_Y,25.2),"AuroraMarket")
  clinic_loaded=asset_placement(imported,"lumina-clinic_near",Vector3(9.4,CLINIC_FLOOR_Y,CLINIC_DOOR_Z),"AuroraClinic")
  asset_placement(imported,"planter_near",Vector3(-6.5,.1276409589,23),"AuroraPlanter0")
  asset_placement(imported,"planter_near",Vector3(6.8,.1107740429,17),"AuroraPlanter1")
  imported.free()
 if shell_loaded:
  market_art_loaded=make_market_interior()
  var ctx=Context.new()
  ctx.name="OriginalWorldContext"
  ctx.replace_market_interior=market_art_loaded
  ctx.replace_tower_facade=true
  ctx.replace_planter_beds=true
  # Build and verify the replacement off-tree first. A failed/missing
  # mesh or nonmatching context retains the six old visible leaf cards.
  if FileAccess.get_sha256("res://assets/context.json")==Context.MARKET_CONTEXT_SHA:
   var candidate:=NorthCanopy.new()
   candidate.setup()
   if _north_canopy_usable(candidate):
    north_canopy=candidate
    ctx.replace_north_canopy=true
   else:candidate.free()
  if FileAccess.get_sha256("res://assets/context.json")==Context.MARKET_CONTEXT_SHA:
   var lamps:=preload("res://scripts/aurora_street_lamps.gd").new()
   if lamps.setup():
    street_lamps=lamps
    ctx.replace_street_lamps=true
   else:lamps.free()
  world.add_child(ctx)
  context_loaded=ctx.get_child_count()>0
  if is_instance_valid(street_lamps):
   if ctx.removed_street_lamp_faces==84:world.add_child(street_lamps)
   else:
    street_lamps.free()
    street_lamps=null
 # Connected district terrain uses the existing authored street and landscape.
 expansion=District.new()
 expansion.name="LuminaDistrictExpansion"
 world.add_child(expansion)
 expansion.setup(context_loaded)
 box("MarketFloor",Vector3(8.7,FLOOR_Y-0.09,25.2),Vector3(6.6,0.18,5.8),Color(.49,.40,.30),true,not context_loaded)
 # Preserve the V10 perimeter; open only the validated 500 m² east pocket.
 var rail=Color(.26,.34,.37)
 var span_x:float=District.EAST-District.WEST
 var span_z:float=District.SOUTH-District.NORTH
 var cx:float=(District.WEST+District.EAST)*.5
 var cz:float=(District.NORTH+District.SOUTH)*.5
 box("DistrictBoundaryWest",Vector3(District.WEST,1.0,cz),Vector3(.14,4.0,span_z+.14),rail,true,false)
 if expansion.east_pocket_enabled:
  box("DistrictBoundaryEast",Vector3(District.EAST,1.0,(District.NORTH+District.EXTRA_NORTH)*.5),Vector3(.14,4.0,District.EXTRA_NORTH-District.NORTH+.14),rail,true,false)
  var new_span:float=District.EXTRA_EAST-District.EAST
  var new_cx:float=(District.EXTRA_EAST+District.EAST)*.5
  box("DistrictBoundaryPocketNorth",Vector3(new_cx,1.0,District.EXTRA_NORTH),Vector3(new_span+.14,4.0,.14),rail,true,false)
  box("DistrictBoundaryPocketEast",Vector3(District.EXTRA_EAST,1.0,(District.EXTRA_NORTH+District.SOUTH)*.5),Vector3(.14,4.0,District.SOUTH-District.EXTRA_NORTH+.14),rail,true,false)
  box("DistrictBoundaryPocketSouth",Vector3(new_cx,1.0,District.SOUTH),Vector3(new_span+.14,4.0,.14),rail,true,false)
 else:
  box("DistrictBoundaryEast",Vector3(District.EAST,1.0,cz),Vector3(.14,4.0,span_z+.14),rail,true,false)
 box("DistrictBoundarySouth",Vector3(cx,1.0,District.SOUTH),Vector3(span_x+.14,4.0,.14),rail,true,false)
 box("DistrictBoundaryNorth",Vector3(cx,1.0,District.NORTH),Vector3(span_x+.14,4.0,.14),rail,true,false)
 var horizon=preload("res://scripts/aurora_boundary_landscape.gd").new()
 horizon.name="AuroraBoundaryLandscape"
 world.add_child(horizon)
 horizon.setup(expansion)
 var veg=preload("res://scripts/aurora_horizon_vegetation.gd").new()
 veg.name="AuroraHorizonVegetation"
 if veg.setup(horizon,expansion):
  world.add_child(veg)
  horizon_vegetation=veg
 else:
  veg.free()
 box("MarketRoofOccluder",Vector3(8.7,FLOOR_Y+3.20,25.2),Vector3(6.88,.20,6.08),Color(.35,.39,.38),true,false)
 box("MarketHeaderOccluder",Vector3(5.52,FLOOR_Y+2.775,DOOR_Z),Vector3(.24,.65,2.24),Color(.43,.37,.29),true,false)
 var walls = [["north",5.4,12.0,22.3,22.54,3.10],["south",5.4,12.0,27.86,28.1,3.10],["back",11.76,12.0,22.54,27.86,3.10],["facade_left",5.4,5.64,22.54,24.84,3.10],["facade_right",5.4,5.64,27.08,27.86,3.10],["counter",8.75,10.85,22.7,23.45,1.06],["rack_north",11.15,11.66,23.02,24.68,1.72],["rack_south",11.15,11.66,26.0,27.42,1.72]]
 for p in walls:
  var n:String=p[0]
  var vis:bool=not shell_loaded or (not context_loaded and not market_art_loaded and n in ["counter","rack_north","rack_south"])
  var b=box(n,Vector3((p[1]+p[2])*0.5,FLOOR_Y+p[5]*0.5,(p[3]+p[4])*0.5),Vector3(p[2]-p[1],p[5],p[4]-p[3]),Color(.38,.31,.23) if n=="counter" else Color(.59,.57,.48),true,vis)
  market_walls.append(b as StaticBody3D)
 make_clinic()
 var clinic_art=preload("res://scripts/aurora_clinic_art.gd").new()
 clinic_art.name="AuroraClinicArt"
 world.add_child(clinic_art)
 clinic_art.setup()
 var civic_art=preload("res://scripts/aurora_civic_art.gd").new()
 civic_art.name="AuroraCivicArt"
 world.add_child(civic_art)
 civic_art.setup(world.get_node_or_null("AuroraMarket"),world.get_node_or_null("AuroraClinic"))
 # Visible original street furniture and lamp poles get matching solid bodies.
 for p in [Vector2(-6.5,23),Vector2(6.8,17)]:
  box("PlanterCollider",Vector3(p.x,.45,p.y),Vector3(1.5,.75,1.4),Color(.3,.4,.2),true,false)
 for x in [-5.82,5.82]:
  box("BenchCollider",Vector3(x,.55,17),Vector3(.60,.9,1.76),Color(.3,.36,.36),true,not context_loaded)
 for x in [-4.7,4.7]:
  for z in [15.0,25.0]:
   box("LampCollider",Vector3(x,1.76,z),Vector3(.14,3.3,.14),Color(.32,.40,.38),true,not context_loaded)
 district_label("PASEO NORTE · Jardines",Vector3(.7,2.65,15.2),.0055)
 district_label("PASEO SUR · Clínica",Vector3(.7,2.65,37.0),.0055)
 clinic_facade_sign()
 var entry_identity=preload("res://scripts/aurora_entry_identity.gd").new()
 entry_identity.name="AuroraEntryIdentity"
 world.add_child(entry_identity)
 entry_identity.setup(world.get_node_or_null("AuroraMarket"),world.get_node_or_null("AuroraClinic"))
 var relief_candidate:=preload("res://scripts/aurora_facade_relief_v71.gd").new()
 relief_candidate.name="AuroraFacadeReliefV71"
 if relief_candidate.setup(world.get_node_or_null("AuroraMarket"),world.get_node_or_null("AuroraClinic"),district_lod.assets):world.add_child(relief_candidate)
 else:relief_candidate.free()
 var roof_candidate:=preload("res://scripts/aurora_roof_identity_v71.gd").new()
 roof_candidate.name="AuroraRoofIdentityV71"
 if roof_candidate.setup(world.get_node_or_null("AuroraMarket"),world.get_node_or_null("AuroraClinic"),district_lod.assets):world.add_child(roof_candidate)
 else:roof_candidate.free()
 make_outer_district()
 var original_context=world.get_node_or_null("OriginalWorldContext")
 var grounded_beds:bool=original_context!=null and original_context.removed_planter_faces==20
 if grounded_beds:
  var beds=preload("res://scripts/aurora_planter_beds.gd").new()
  beds.name="AuroraPlanterBeds"
  world.add_child(beds)
  beds.setup(expansion)
 if original_context!=null and original_context.removed_tower_faces==22:
  var tower=preload("res://scripts/aurora_tower_art.gd").new()
  tower.name="AuroraTowerArt"
  world.add_child(tower)
  tower.setup(district_environment,expansion)
  var tree=preload("res://scripts/aurora_north_tree.gd").new()
  tree.name="AuroraNorthernTree"
  world.add_child(tree)
  tree.setup(expansion,grounded_beds)
  if is_instance_valid(north_canopy) and original_context.removed_north_canopy_faces==6:
   north_canopy.name="AuroraNorthCanopy"
   world.add_child(north_canopy)
 if is_instance_valid(north_canopy) and not north_canopy.is_inside_tree():
  north_canopy.free()
  north_canopy=null
 var landscape=preload("res://scripts/aurora_landscape.gd").new()
 landscape.name="AuroraLandscape"
 world.add_child(landscape)
 landscape.setup(expansion)
 if not shell_loaded:
  box("RoofFallback",Vector3(8.7,FLOOR_Y+3.20,25.2),Vector3(6.88,.20,6.08),Color(.35,.39,.38),false)
  box("HeaderFallback",Vector3(5.52,FLOOR_Y+2.775,DOOR_Z),Vector3(.24,.65,2.24),Color(.43,.37,.29),false)
 var a=Vector3(4.35,STREET_Y,DOOR_Z-1.12)
 var b=Vector3(4.35,STREET_Y,DOOR_Z+1.12)
 var c=Vector3(5.4,FLOOR_Y,DOOR_Z+1.12)
 var d=Vector3(5.4,FLOOR_Y,DOOR_Z-1.12)
 var ramp:=StaticBody3D.new()
 ramp.name="DoorRamp"
 ramp.collision_layer=1
 ramp.collision_mask=2
 var sh:=ConcavePolygonShape3D.new()
 sh.set_faces(PackedVector3Array([a,b,c,a,c,d]))
 sh.backface_collision=true
 var cs:=CollisionShape3D.new()
 cs.shape=sh
 ramp.add_child(cs)
 world.add_child(ramp)
 if not context_loaded:
  var st:=SurfaceTool.new()
  st.begin(Mesh.PRIMITIVE_TRIANGLES)
  for p in [a,c,b,a,d,c]:
   st.add_vertex(p)
  st.generate_normals()
  var mesh:=MeshInstance3D.new()
  mesh.mesh=st.commit()
  mesh.material_override=mat(Color(.42,.43,.40))
  ramp.add_child(mesh)
  for z in [23.85,26.71]:
   for y in [.48,.96,1.44]:
    box("Shelf",Vector3(11.39,FLOOR_Y+y,z),Vector3(.59,.075,1.47),Color(.24,.29,.29),false)
    for k in range(3):
     box("Goods",Vector3(11.27,FLOOR_Y+y+.13,z+(k-1)*.39),Vector3(.33,.22,.24),Color(.57,.38+.1*k,.17),false)

func make_outer_district()->void:
 # Existing authored northern glass monument is a sculpture, not a building;
 # matching solid wall and pedestal prevent passage through visible stone.
 box("NorthernMonumentBase",Vector3(10.35,.20,9.01),Vector3(7.66,.40,.18),Color(.42,.45,.45),true,not context_loaded)
 box("NorthernGlassMonument",Vector3(10.35,3.33,8.13),Vector3(3.3,5.86,.64),Color(.4,.58,.6),true,not context_loaded)
 # Raised planters and tree trunks in the newly open landscape.
 for p in [Vector2(-6.5,7),Vector2(6.7,-1),Vector2(-6.8,-10),Vector2(6.8,-19)]:
  var h:float=expansion.ground_height(p.x,p.y)
  box("OuterPlanterCollider",Vector3(p.x,h+.14,p.y),Vector3(1.56,.28,1.4),Color(.34,.44,.3),true,not context_loaded)
 box("SouthTreeTrunk",Vector3(8.43,1.0,41.4),Vector3(.47,2.0,.47),Color(.32,.23,.17),true,not context_loaded)
 # New modest benches on both northern and southern walking circuits.
 # Each uses two visible boxes and one matching solid seat (no new lights).
 for p in [Vector2(-5.6,-5),Vector2(5.6,46),Vector2(-18,25),Vector2(18,25)]:
  var h:float=expansion.ground_height(p.x,p.y)
  box("OuterBenchSeat",Vector3(p.x,h+.48,p.y),Vector3(1.65,.18,.52),Color(.46,.33,.22),true)
  box("OuterBenchBack",Vector3(p.x,h+.78,p.y+.23),Vector3(1.65,.42,.10),Color(.38,.31,.24),true)
  for x in [-.62,.62]:
   box("OuterBenchLeg",Vector3(p.x+x,h+.21,p.y),Vector3(.12,.42,.43),Color(.28,.34,.36),true)
 district_label("PASEO DEL CRISTAL",Vector3(.7,2.6,5.0),.0055)
 district_label("SENDERO DE LOS JARDINES",Vector3(.7,2.6,-15),.0055)
 district_label("MIRADOR DEL BOSQUE",Vector3(.7,2.6,49),.0055)
 district_label("PRADERA OESTE",Vector3(-18,2.8,25),.005)
 district_label("PRADERA ESTE",Vector3(18,2.8,25),.005)

func clinic_facade_sign()->void:
 # Lettering on the actual authored west-facing canopy fascia (context
 # face 693: x=5.075, y=2.796..2.936, z=31.875..34.725).
 # No billboard and no depth bypass; the sign belongs to this building.
 var sign:=Label3D.new()
 sign.name="ClinicFacadeSign"
 sign.text="CLÍNICA DE LÚMINA"
 sign.font_size=44
 sign.pixel_size=.0021
 sign.outline_size=1
 sign.modulate=Color(.94,.95,.92)
 sign.billboard=BaseMaterial3D.BILLBOARD_DISABLED
 sign.rotation.y=-PI*.5
 var shell:Node3D=world.get_node_or_null("AuroraClinic")
 if is_instance_valid(shell):
  shell.add_child(sign)
  sign.global_position=Vector3(5.067,2.8658549304,CLINIC_DOOR_Z)
 else:
  world.add_child(sign)
  sign.position=Vector3(5.067,2.8658549304,CLINIC_DOOR_Z)

func district_label(title:String,position_:Vector3,pixel_size_:float)->void:
 var label:=Label3D.new()
 label.text=title
 label.position=position_
 label.billboard=BaseMaterial3D.BILLBOARD_ENABLED
 label.pixel_size=pixel_size_
 label.font_size=44
 label.outline_size=8
 label.modulate=Color(.88,.98,.90)
 world.add_child(label)

func make_clinic()->void:
 box("ClinicFloor",Vector3(9.4,CLINIC_FLOOR_Y-.09,CLINIC_DOOR_Z),Vector3(7.1,.18,5.8),Color(.46,.56,.56),true,not context_loaded)
 for p in [["clinic_north",5.85,12.95,30.4,30.63],["clinic_south",5.85,12.95,35.97,36.2],["clinic_back",12.72,12.95,30.63,35.97],["clinic_facade_left",5.85,6.08,30.63,32.08],["clinic_facade_right",5.85,6.08,34.52,35.97]]:
  box(p[0],Vector3((p[1]+p[2])*.5,CLINIC_FLOOR_Y+1.59,(p[3]+p[4])*.5),Vector3(p[2]-p[1],3.18,p[4]-p[3]),Color(.64,.65,.63),true,not clinic_loaded)
 box("ClinicRoofOccluder",Vector3(9.4,CLINIC_FLOOR_Y+3.28,CLINIC_DOOR_Z),Vector3(7.3,.18,6.0),Color(.36,.53,.52),true,not clinic_loaded)
 box("ClinicHeaderOccluder",Vector3(5.965,CLINIC_FLOOR_Y+2.87,CLINIC_DOOR_Z),Vector3(.23,.62,2.44),Color(.49,.63,.60),true,not clinic_loaded)
 # Four matching furniture solids: examination bed, reception, cabinets, waiting bench.
 for p in [["ClinicReception",9.25,9.95,32.25,34.35,1.08],["ClinicExamBed",10.60,12.20,30.95,32.05,.77],["ClinicCabinet",10.90,12.15,34.75,35.65,1.10],["ClinicWaitingBench",6.60,8.45,30.87,31.38,.54]]:
  box(p[0],Vector3((p[1]+p[2])*.5,CLINIC_FLOOR_Y+p[5]*.5,(p[3]+p[4])*.5),Vector3(p[2]-p[1],p[5],p[4]-p[3]),Color(.35,.64,.57),true,not context_loaded)
 # Real continuous ramp to the authored clinic threshold.
 var a:=Vector3(4.4,.105,32.08)
 var b:=Vector3(4.4,.105,34.52)
 var c:=Vector3(5.85,CLINIC_FLOOR_Y,34.52)
 var d:=Vector3(5.85,CLINIC_FLOOR_Y,32.08)
 var ramp:=StaticBody3D.new()
 ramp.name="ClinicDoorRamp"
 ramp.collision_layer=1
 ramp.collision_mask=2
 var shape:=ConcavePolygonShape3D.new()
 shape.set_faces(PackedVector3Array([a,b,c,a,c,d]))
 shape.backface_collision=true
 var collider:=CollisionShape3D.new()
 collider.shape=shape
 ramp.add_child(collider)
 world.add_child(ramp)
 if not context_loaded:
  var surf:=SurfaceTool.new()
  surf.begin(Mesh.PRIMITIVE_TRIANGLES)
  for p in [a,c,b,a,d,c]:surf.add_vertex(p)
  surf.generate_normals()
  var mesh:=MeshInstance3D.new()
  mesh.mesh=surf.commit()
  mesh.material_override=mat(Color(.48,.60,.57))
  ramp.add_child(mesh)

func inside_clinic()->bool:
 var p=avatar.position
 return p.x>=6.08 and p.x<=12.72 and p.z>=30.63 and p.z<=35.97

func inside_bank()->bool:
 return is_instance_valid(bank) and is_instance_valid(avatar) and bank.inside_bank(avatar.global_position)

func inside_city_hall()->bool:
 return is_instance_valid(city_hall) and is_instance_valid(city_hall.municipal_hall) and is_instance_valid(avatar) and city_hall.municipal_hall.covered(avatar.global_position)

func inside_police_station()->bool:
 return is_instance_valid(police_station) and is_instance_valid(avatar) and police_station.inside_building(avatar.global_position)

func police_compact_room()->bool:
 return is_instance_valid(police_station) and is_instance_valid(avatar) and police_station.inside_compact_room(avatar.global_position)

# Weather, audio and health use the same position-based physical shelter predicates.
# Preserve all existing shelters; entering the hall is not treatment.
func shuttle_riding()->bool:
 return is_instance_valid(shuttle) and shuttle.riding

func vehicle_riding()->bool:
 return (is_instance_valid(rover) and rover.riding) or shuttle_riding()

func covered_civic_space(feet:Vector3)->bool:
 # Only the actual seated passenger is beneath the shuttle roof.
 if shuttle_riding() and shuttle.transition.is_empty() and feet.distance_to(shuttle.seat())<.10:return true
 return (is_instance_valid(civic_workers) and civic_workers.covered(feet)) or (is_instance_valid(bank) and bank.inside_bank(feet)) or (is_instance_valid(city_hall) and is_instance_valid(city_hall.municipal_hall) and city_hall.municipal_hall.covered(feet)) or (is_instance_valid(police_station) and police_station.covered(feet)) or (is_instance_valid(observatory) and observatory.covered(feet)) or (is_instance_valid(plaza_shelter) and plaza_shelter.covered(feet)) or (is_instance_valid(nursery) and nursery.covered(feet)) or (is_instance_valid(travel_hall) and travel_hall.covered(feet)) or (is_instance_valid(harvest_house) and harvest_house.covered(feet))

func inside_interior()->bool:
 return inside_market() or inside_clinic() or inside_bank() or inside_city_hall() or inside_police_station() or (is_instance_valid(observatory) and observatory.inside(avatar.position)) or (is_instance_valid(civic_buildings) and civic_buildings.inside_building(avatar.position)) or (is_instance_valid(nursery) and nursery.covered(avatar.position)) or (is_instance_valid(travel_hall) and travel_hall.covered(avatar.position)) or (is_instance_valid(harvest_house) and harvest_house.covered(avatar.position))

func region_name()->String:
 if shuttle_riding():return "Aurora · Lanzadera Alba"
 if is_instance_valid(rover) and rover.riding:return "Aurora · Rover civil"
 if is_instance_valid(observatory) and observatory.inside(avatar.position):return "Interior · Observatorio"
 if is_instance_valid(nursery) and nursery.covered(avatar.position):return "Interior · Vivero del Alba"
 if is_instance_valid(travel_hall) and travel_hall.covered(avatar.position):return "Interior · Estación de viajeros"
 if is_instance_valid(harvest_house) and harvest_house.covered(avatar.position):return "Interior · Casa de cosecha"
 if inside_market():return "Interior · Mercado"
 if inside_clinic():return "Interior · Clínica"
 if inside_bank():return "Interior · Banco"
 if inside_city_hall():return "Interior · Ayuntamiento"
 if inside_police_station():return "Comisaría · "+police_station.zone_name(avatar.global_position)
 if is_instance_valid(police_station) and police_station.covered(avatar.global_position):return "Comisaría · Pórtico"
 if is_instance_valid(civic_buildings):
  var civic_id:String=civic_buildings.inside_id(avatar.position)
  if civic_id=="depot":return "Interior · Depósito"
  if civic_id=="workshop":return "Interior · Taller"
 if is_instance_valid(expansion) and expansion.east_pocket_enabled and avatar.position.x>District.EAST and avatar.position.z>=District.EXTRA_NORTH:return "Lúmina · Nueva zona urbana"
 if avatar.position.x<District.CORE_WEST:return "Lúmina · Pradera oeste"
 if avatar.position.x>District.CORE_EAST:return "Lúmina · Pradera este"
 if avatar.position.z<0:return "Lúmina · Sendero de los jardines"
 if avatar.position.z<District.CORE_NORTH:return "Lúmina · Paseo del cristal"
 if avatar.position.z>District.CORE_SOUTH:return "Lúmina · Mirador del bosque"
 if avatar.position.z<19.9:return "Lúmina · Paseo norte"
 if avatar.position.z>30.1:return "Lúmina · Paseo sur"
 return "Lúmina · exterior"

func find_animation(n:Node)->AnimationPlayer:
 if n is AnimationPlayer:return n
 for child in n.get_children():
  var found=find_animation(child)
  if found:return found
 return null

func make_avatar() -> void:
 avatar=CharacterBody3D.new()
 avatar.name="Explorer"
 avatar.collision_layer=2
 avatar.collision_mask=5
 avatar.floor_snap_length=.18
 avatar.floor_max_angle=deg_to_rad(45)
 avatar.position=Vector3(3.8,STREET_Y+.03,DOOR_Z)
 add_child(avatar)
 var c:=CollisionShape3D.new()
 var capsule:=CapsuleShape3D.new()
 capsule.radius=.23
 capsule.height=1.65
 c.shape=capsule
 c.position.y=.825
 avatar.add_child(c)
 body_visual=Node3D.new()
 body_visual.name="ExplorerVisual"
 avatar.add_child(body_visual)
 var p=load("res://assets/explorer-lod.glb")
 if p is PackedScene:
  var hero=p.instantiate()
  body_visual.add_child(hero)
  hero.scale=Vector3.ONE*.95
  animation_player=find_animation(hero)
  hero_loaded=animation_player!=null and animation_player.has_animation("Idle") and animation_player.has_animation("Walk") and animation_player.has_animation("Jog_Fwd")
  if hero_loaded:
   preload("res://scripts/aurora_hero_fieldwear.gd").apply(hero)
   hero_close_art=preload("res://scripts/aurora_hero_close_head.gd").new()
   hero_close_loaded=hero_close_art.setup(hero)
   for n in ["Idle","Walk","Jog_Fwd"]:
    animation_player.get_animation(n).loop_mode=Animation.LOOP_LINEAR
   animation_player.play("Idle")
  else:
   body_visual.remove_child(hero);hero.free();animation_player=null
 if not hero_loaded:
  var torso:=MeshInstance3D.new()
  var tm:=CapsuleMesh.new()
  tm.radius=.235;tm.height=.85;torso.mesh=tm;torso.position.y=.98
  torso.material_override=mat(Color(.54,.36,.19));body_visual.add_child(torso)
  var head:=MeshInstance3D.new();var hm:=SphereMesh.new()
  hm.radius=.16;hm.height=.32;head.mesh=hm;head.position.y=1.49
  head.material_override=mat(Color(.66,.46,.34));body_visual.add_child(head)
  for side in [-1,1]:
   var leg:=MeshInstance3D.new();var lm:=CapsuleMesh.new()
   lm.radius=.09;lm.height=.69;leg.mesh=lm;leg.position=Vector3(side*.12,.37,0)
   leg.material_override=mat(Color(.15,.19,.19));body_visual.add_child(leg)
 pivot=Node3D.new()
 pivot.position.y=1.26
 avatar.add_child(pivot)
 arm=SpringArm3D.new()
 arm.spring_length=4.0
 arm.collision_mask=1
 var cam_shape:=SphereShape3D.new()
 cam_shape.radius=.14
 arm.shape=cam_shape
 pivot.add_child(arm)
 camera=Camera3D.new()
 camera.current=true
 camera.fov=65
 camera.near=.08
 camera.far=90
 arm.add_child(camera)
 camera_rig.reset(pivot,arm,camera,yaw,pitch,avatar.position.y,false,body_visual)

func update_look() -> void:
 camera_rig.snap_orientation(pivot,yaw,pitch)

func make_hud() -> void:
 var layer:=CanvasLayer.new()
 add_child(layer)
 touch_hud=TouchHUD.new()
 touch_hud.name="AndroidPilotHUD"
 layer.add_child(touch_hud)
 hud=touch_hud.status
 offer_btn=touch_hud.offer_btn
 confirm_btn=touch_hud.confirm_btn
 cancel_btn=touch_hud.cancel_btn
 jump_btn=touch_hud.jump_btn
 talk_btn=touch_hud.talk_btn
 dialogue_label=touch_hud.dialogue
 offer_btn.pressed.connect(interact_primary)
 confirm_btn.pressed.connect(confirm_trade)
 cancel_btn.pressed.connect(cancel_trade)
 jump_btn.pressed.connect(func(): jump_requested=true)
 talk_btn.pressed.connect(talk_to_resident)
 quality.build_ui(layer)
 quality.menu_visibility_changed.connect(_on_quality_menu_changed)
 quality.panel.add_to_group("aurora_touch_ui")
 phone=Phone.new()
 phone.name="AuroraInGamePhone"
 layer.add_child(phone)
 phone.opened_changed.connect(_on_phone_opened)
 phone.aid_requested.connect(_request_emergency)
 phone.aid_cancel_requested.connect(_cancel_emergency)
 city_hall_ui=CityHallUI.new()
 city_hall_ui.name="AuroraCityHallUI"
 layer.add_child(city_hall_ui)
 city_hall_ui.opened_changed.connect(_on_city_hall_opened)
 city_hall_ui.work_requested.connect(_on_city_hall_work_requested)
 bank_ui=BankUI.new()
 bank_ui.name="AuroraBankUI"
 layer.add_child(bank_ui)
 bank_ui.opened_changed.connect(_on_bank_opened)
 bank_ui.transfer_requested.connect(_on_bank_transfer_requested)
 sync_quality_layout()
 get_viewport().size_changed.connect(clear_touch)
 get_viewport().size_changed.connect(sync_quality_layout)

func make_minimap()->void:
 var places:Array=[]
 for item in [["M","Mercado",world.get_node_or_null("MarketFloor")],["C","Clínica",world.get_node_or_null("ClinicFloor")],["B","Banco",bank.branch_host if is_instance_valid(bank) else null],["P","Comisaría",police_station]]:
  if is_instance_valid(item[2]):
   var p:Vector3=item[2].global_position
   places.append({"id":item[0],"label":item[1],"point":Vector2(p.x,p.z)})
 if is_instance_valid(city_hall) and is_instance_valid(city_hall.desk_body):
  places.append({"id":"A","label":"Ayuntamiento","point":State.CITY_HALL_POINT})
 if is_instance_valid(observatory):
  var center:Vector2=observatory.PLOT.get_center()
  var p:Vector3=observatory.to_global(Vector3(center.x,observatory.FLOOR,center.y))
  places.append({"id":"O","label":"Observatorio","point":Vector2(p.x,p.z)})
 if is_instance_valid(civic_buildings):
  for pair in [["D","Depósito","depot"],["T","Taller","workshop"]]:
   if civic_buildings.heights.has(pair[2]):
    places.append({"id":pair[0],"label":pair[1],"point":civic_buildings.STATIONS[pair[2]]})
 minimap=preload("res://scripts/aurora_minimap.gd").new()
 touch_hud.add_child(minimap)
 minimap.setup(touch_hud,avatar,body_visual,expansion,world.get_node_or_null("AuroraLandscape"),places,world.get_node_or_null("OriginalWorldContext"))

func _on_quality_menu_changed()->void:
 # Old gameplay button presses must not survive a utility layout transition.
 if is_instance_valid(touch_hud):touch_hud.clear_actions()
 if is_instance_valid(phone):phone.clear_actions()
 if is_instance_valid(city_hall_ui):city_hall_ui.clear_actions()
 if is_instance_valid(bank_ui):bank_ui.clear_actions()

func sync_quality_layout()->void:
 if not is_instance_valid(touch_hud):return
 var is_portrait:bool=touch_hud.portrait
 var gap:float=clampf(8.0*touch_hud.scale_ui,6.0,10.0)
 var top_anchor:float=touch_hud.status_panel.end.y+gap if is_portrait else -1.0
 if is_instance_valid(quality):
  var inset:float=clampf(12.0*touch_hud.scale_ui,8.0,14.0) if is_portrait else 16.0*touch_hud.scale_ui
  quality.set_layout(touch_hud.safe_rect.grow(-inset),touch_hud.scale_ui,is_portrait,top_anchor)
 if is_instance_valid(phone):
  phone.apply_layout(touch_hud.size,touch_hud.safe_rect,touch_hud.scale_ui,is_portrait,top_anchor)
 if is_instance_valid(city_hall_ui):
  city_hall_ui.apply_layout(touch_hud.size,touch_hud.safe_rect,touch_hud.scale_ui,is_portrait)
 if is_instance_valid(bank_ui):
  bank_ui.apply_layout(touch_hud.size,touch_hud.safe_rect,touch_hud.scale_ui,is_portrait)

func _update_phone_response(message:String)->void:
 if not is_instance_valid(phone) or not is_instance_valid(emergency):return
 emergency_phase=emergency.phase
 emergency_status=emergency.status_text()
 emergency_vehicle_status=emergency.ambulance.status_text() if is_instance_valid(emergency.ambulance) else ""
 phone.set_response_status(message,emergency.phase!="idle",emergency.phase in ["responding","waiting"])

func _request_emergency(service:String)->void:
 if service=="medical" and is_instance_valid(emergency):
  _update_phone_response(emergency.dispatch())

func _cancel_emergency()->void:
 if is_instance_valid(emergency):_update_phone_response(emergency.cancel())

func _sync_emergency_status()->void:
 if not is_instance_valid(emergency) or not is_instance_valid(phone):return
 # Keep explicit rejected/cancelled messages rather than overriding idle
 # responses each frame. Once dispatched track the actual responder.
 var vehicle_status:String=emergency.ambulance.status_text() if is_instance_valid(emergency.ambulance) else ""
 if emergency.phase!=emergency_phase or (emergency.phase!="idle" and emergency.status_text()!=emergency_status) or vehicle_status!=emergency_vehicle_status:
  _update_phone_response(emergency.status_text())

func _on_phone_opened(value:bool)->void:
 clear_touch()
 if value and is_instance_valid(quality):quality.set_menu_open(false)
 touch_hud.visible=not value
 quality.panel.visible=not value
 refresh_hud()

func _on_city_hall_opened(value:bool)->void:
 clear_touch()
 if value and is_instance_valid(quality):quality.set_menu_open(false)
 touch_hud.visible=not value
 if is_instance_valid(quality) and is_instance_valid(quality.panel):quality.panel.visible=not value
 if is_instance_valid(phone):phone.set_available(not value and not offer_open)
 refresh_hud()

func _on_city_hall_work_requested()->void:
 if not is_instance_valid(city_hall) or not is_instance_valid(city_hall_ui) or not city_hall_ui.opened:return
 if offer_open or (is_instance_valid(phone) and phone.opened) or (is_instance_valid(bank_ui) and bank_ui.opened):return
 var res:Dictionary=city_hall.request_municipal_workshop_repair()
 city_hall_ui.sync_snapshot(city_hall.snapshot(),String(res.get("message","")))
 dialogue_label.text=String(res.get("message",""))
 talk_timer=5.0
 refresh_hud()

func _on_bank_opened(value:bool)->void:
 clear_touch()
 if value and is_instance_valid(quality):quality.set_menu_open(false)
 touch_hud.visible=not value
 if is_instance_valid(quality) and is_instance_valid(quality.panel):quality.panel.visible=not value
 if is_instance_valid(phone):phone.set_available(not value and not offer_open and not (is_instance_valid(city_hall_ui) and city_hall_ui.opened))
 refresh_hud()

func _on_bank_transfer_requested(kind:String,amount:int,expected_seq:int,expected_revision:int)->void:
 if not is_instance_valid(bank) or not is_instance_valid(bank_ui) or not bank_ui.opened:return
 if offer_open or (is_instance_valid(phone) and phone.opened) or (is_instance_valid(city_hall_ui) and city_hall_ui.opened):return
 var res:Dictionary=bank.request_transfer(kind,amount,expected_seq,expected_revision)
 bank_ui.sync_state(bank.snapshot(),String(res.get("message","")))
 dialogue_label.text=String(res.get("message",""))
 talk_timer=5.0
 refresh_hud()

func plaza_talk_allowed()->bool:
 return is_instance_valid(plaza_life) and not rover_input_suspended and not (is_instance_valid(quality) and quality.menu_open)

func nearby_travel_staff()->Node3D:
 if rover_input_suspended or (is_instance_valid(quality) and quality.menu_open):return null
 var closest:Node3D
 for worker in travel_staff:
  if worker.talk_ready() and (closest==null or worker.distance()<closest.distance()):closest=worker
 return closest

func nearby_harvest_staff()->Node3D:
 if rover_input_suspended or shuttle_riding() or (is_instance_valid(quality) and quality.menu_open):return null
 var closest:Node3D
 for worker in harvest_staff:
  if worker.talk_ready() and (closest==null or worker.distance()<closest.distance()):closest=worker
 return closest

func relevo_blocked()->bool:
 if cooperation_blocked_now() or (is_instance_valid(resonance) and resonance.phase=="active"):return true
 # Read-only, one-direction hazard priority: tornado never consults Relevo.
 if is_instance_valid(tornado) and tornado.active():return true
 if is_instance_valid(weather) and weather.weather_name=="Tormenta eléctrica":return true
 if is_instance_valid(incursion) and (incursion.recovery.stage=="carrying" or incursion.recovery_coop.phase in ["en_route","ready"]):return true
 return is_instance_valid(impact_quest) and impact_quest.scan_ready()

func relevo_guide_ready()->bool:
 return travel_staff.size()==2 and nearby_travel_staff()==travel_staff[0] and travel_staff[0].talk_ready()

func relevo_receiver_ready(target:Node3D)->bool:
 if target==city_hall:return inside_city_hall() and city_hall.talk_ready()
 if target==weather_observer:return is_instance_valid(observatory) and observatory.inside(avatar.global_position) and weather_observer.talk_ready()
 return false

func talk_to_resident()->bool:
 if vehicle_riding():return false
 if is_instance_valid(fabrication):fabrication.reset_quote()
 if offer_open or (is_instance_valid(phone) and phone.opened) or (is_instance_valid(city_hall_ui) and city_hall_ui.opened) or (is_instance_valid(bank_ui) and bank_ui.opened) or not is_instance_valid(resident):return false
 var target=inhabitants.nearby() if is_instance_valid(inhabitants) and not resident.talk_ready() else resident
 if target==null and is_instance_valid(civic_workers):target=civic_workers.nearby()
 if target==null and is_instance_valid(city_hall) and city_hall.talk_ready():target=city_hall
 if target==null and is_instance_valid(bank) and bank.talk_ready():target=bank
 if target==null and is_instance_valid(police_officer) and police_officer.talk_ready():target=police_officer
 if target==null and is_instance_valid(weather_observer) and weather_observer.talk_ready():target=weather_observer
 if target==null and plaza_talk_allowed():target=plaza_life.nearby()
 if target==null:target=nearby_travel_staff()
 if target==null:target=nearby_harvest_staff()
 if is_instance_valid(civic_workers) and target!=civic_workers.maia:civic_workers.reset_quote()
 if is_instance_valid(impact_quest) and target!=impact_quest.robot:impact_quest.reset_offer()
 if is_instance_valid(relevo) and is_instance_valid(talk_btn) and relevo.is_delivery_label(talk_btn.text):
  var label:String=talk_btn.text
  if target==null or not talk_btn.visible or talk_btn.disabled or relevo.talk_action(target)!=label:
   relevo.clear_arms();refresh_hud();return false
  var delivery:String=relevo.deliver(target,relevo.report_serial)
  if delivery.is_empty():refresh_hud();return false
  dialogue_label.text=delivery;talk_timer=8.0;refresh_hud();return true
 if target==null:return false
 var text:String=impact_quest.accept_offer() if is_instance_valid(impact_quest) and target==impact_quest.robot and impact_quest.can_dialogue() else target.dialogue()
 if text.is_empty():return false
 var relay_note:String=relevo.conversation(target) if is_instance_valid(relevo) else ""
 dialogue_label.text=text if relay_note.is_empty() else text+"\n"+relay_note
 talk_timer=8.0 if not relay_note.is_empty() or (is_instance_valid(civic_workers) and civic_workers.quote_active()) else 4.5
 refresh_hud()
 return true

func inside_market() -> bool:
 var p=avatar.position
 return p.x>=5.64 and p.x<=11.76 and p.z>=22.54 and p.z<=27.86

func trade_range() -> bool:
 return inside_market() and Vector2(avatar.position.x,avatar.position.z).distance_to(CASHIER)<=1.6

func echo_distance()->float:
 if not is_instance_valid(avatar):return INF
 return Vector2(avatar.position.x,avatar.position.z).distance_to(State.ECHO_POINT)

func echo_line_clear()->bool:
 if not is_instance_valid(avatar) or not avatar.is_inside_tree():return false
 var ray:=PhysicsRayQueryParameters3D.create(avatar.global_position+Vector3(0,1.25,0),Vector3(State.ECHO_POINT.x,1.02,State.ECHO_POINT.y),1)
 ray.exclude=[avatar.get_rid()]
 return avatar.get_world_3d().direct_space_state.intersect_ray(ray).is_empty()

func scan_ready()->bool:
 if offer_open or not is_instance_valid(avatar) or not gear.has("scanner") or pilot_state.state.discovery_receipt!=null or not avatar.is_on_floor() or inside_market():return false
 return pilot_state.echo_position_valid(Vector2(avatar.position.x,avatar.position.z)) and echo_line_clear()

func garden_distance()->float:
 if not is_instance_valid(avatar):return INF
 return Vector2(avatar.position.x,avatar.position.z).distance_to(State.GARDEN_POINT)

func garden_line_clear()->bool:
 if not is_instance_valid(avatar) or not avatar.is_inside_tree():return false
 var ray:=PhysicsRayQueryParameters3D.create(avatar.global_position+Vector3(0,1.25,0),Vector3(State.GARDEN_POINT.x,.88,State.GARDEN_POINT.y),1)
 ray.exclude=[avatar.get_rid()]
 return avatar.get_world_3d().direct_space_state.intersect_ray(ray).is_empty()

func garden_ready()->bool:
 if offer_open or not is_instance_valid(avatar) or not avatar.is_on_floor() or inside_market():return false
 var stage:String=pilot_state.garden_stage()
 if not ((stage=="empty" and pilot_state.state.resources.lumina_seed==1) or stage=="mature"):return false
 return pilot_state.garden_position_valid(Vector2(avatar.position.x,avatar.position.z)) and garden_line_clear()

func interact_garden()->bool:
 if not garden_ready():return false
 var pos:=Vector2(avatar.position.x,avatar.position.z)
 if pilot_state.garden_stage()=="empty":
  if not pilot_state.plant_garden(State.GARDEN_ID,pos,avatar.is_on_floor(),garden_line_clear()):return false
  garden_elapsed=0.0;garden_rain_seconds=0.0
  dialogue_label.text="Semilla sembrada · La lluvia nutre la planta."
 else:
  if not pilot_state.harvest_garden(State.GARDEN_ID,pos,avatar.is_on_floor(),garden_line_clear()):return false
  dialogue_label.text="Cosecha regenerativa · +2 fibras lumínicas"
 talk_timer=5.0
 garden.update_state(pilot_state.state.garden,pilot_state.garden_stage())
 refresh_hud()
 return true

func advance_garden(dt:float)->void:
 var stage:String=pilot_state.garden_stage()
 if stage in ["empty","mature","harvested"] or not is_instance_valid(weather):return
 # Tick only during active physics; sample actual recent district rainfall.
 # Commit every 4 simulation seconds, not every frame. Freeze on pause/exit.
 garden_elapsed+=dt
 garden_rain_seconds+=weather.rain_strength*dt
 if garden_elapsed+0.00001>=State.GARDEN_TICK_SECONDS:
  var rain:=clampf(garden_rain_seconds/maxf(garden_elapsed,.001),0.0,1.0)
  garden_elapsed=0.0;garden_rain_seconds=0.0
  if pilot_state.advance_garden(rain):garden.update_state(pilot_state.state.garden,pilot_state.garden_stage())

func arena_entry_ready()->bool:
 if not arena_host_enabled or arena_transitioning or arena_input_locked or rover_input_suspended or not is_instance_valid(avatar) or not avatar.is_on_floor() or offer_open:return false
 if (is_instance_valid(phone) and phone.opened) or (is_instance_valid(city_hall_ui) and city_hall_ui.opened) or (is_instance_valid(bank_ui) and bank_ui.opened) or (is_instance_valid(quality) and quality.menu_open):return false
 if vehicle_riding() or (is_instance_valid(incursion) and incursion.phase=="active") or (is_instance_valid(escort) and escort.phase=="active"):return false
 if is_instance_valid(emergency) and emergency.phase!="idle":return false
 if is_instance_valid(meteorite) and meteorite.phase in ["warning","falling","waiting_clear","impact"]:return false
 return Vector2(avatar.position.x,avatar.position.z).distance_to(ARENA_ENTRY)<=ARENA_ENTRY_RANGE

func interact_primary()->bool:
 if arena_transitioning or arena_input_locked:return false
 if rover_input_suspended and vehicle_riding():return false
 if is_instance_valid(impact_quest):impact_quest.reset_offer()
 if (is_instance_valid(phone) and phone.opened) or (is_instance_valid(city_hall_ui) and city_hall_ui.opened) or (is_instance_valid(bank_ui) and bank_ui.opened):return false
 # An old courier press must not trigger a replacement legacy action.
 if is_instance_valid(relevo) and is_instance_valid(offer_btn) and relevo.is_primary_label(offer_btn.text):
  var requested:String=offer_btn.text
  if not offer_btn.visible or offer_btn.disabled:return false
  refresh_hud()
  if offer_btn.text!=requested or not offer_btn.visible or offer_btn.disabled:return false
  var relay_text:String=relevo.interact_primary(requested)
  if relay_text.is_empty():return false
  dialogue_label.text=relay_text;talk_timer=6.0;refresh_hud();return true
 # Existing gameplay remains authoritative. An actual passenger can only
 # leave at a safe stop, and a stale contextual boarding press is rejected.
 if shuttle_riding():
  if offer_open or rover_input_suspended or (is_instance_valid(quality) and quality.menu_open):return false
  if shuttle.exit_vehicle(avatar):
   clear_touch();dialogue_label.text="Lanzadera · Bajada local segura.";talk_timer=3.0;refresh_hud();return true
  return false
 if is_instance_valid(shuttle) and is_instance_valid(offer_btn) and offer_btn.text==shuttle.BOARD_ACTION:
  if not offer_btn.visible or offer_btn.disabled:return false
  refresh_hud()
  if offer_btn.text!=shuttle.BOARD_ACTION or not offer_btn.visible or offer_btn.disabled:return false
  if shuttle.board(avatar,body_visual,cooperation_blocked_now() or civil_transit_priority()):
   clear_touch();dialogue_label.text="Línea Alba · Viaje local gratuito. Baja en la próxima parada.";talk_timer=5.0;refresh_hud();return true
  return false
 if not offer_open and is_instance_valid(rover) and not rover_input_suspended:
  if rover.riding:
   if not rover.exit_vehicle(avatar,body_visual):
    dialogue_label.text="Detén el rover y busca espacio libre para bajar.";talk_timer=4.0
    return false
   if is_instance_valid(audio):audio.set_player_driving(false)
   clear_touch();jump_buffer=0.0;jump_requested=false;coyote_timer=0.0
   dialogue_label.text="Rover estacionado.";talk_timer=3.0
   refresh_hud();return true
  if rover.can_board(avatar) and rover.board(avatar,body_visual):
   if is_instance_valid(audio):audio.set_player_driving(true)
   clear_touch();jump_buffer=0.0;jump_requested=false;coyote_timer=0.0
   dialogue_label.text="Circuito civil de Aurora · joystick para conducir.";talk_timer=5.0
   refresh_hud();return true
 if not offer_open and is_instance_valid(observatory) and observatory.interaction_ready(avatar):
  var report:String=observatory.read_status(weather,meteorite)
  if not report.is_empty():
   dialogue_label.text=report;talk_timer=6.0;refresh_hud();return true
 if not offer_open and is_instance_valid(meteorite) and meteorite.start():
  refresh_hud()
  return true
 if not offer_open and is_instance_valid(emergency) and emergency.aid_ready():
  var medical_result:String=emergency.accept_aid()
  dialogue_label.text=medical_result
  talk_timer=5.0
  _update_phone_response(medical_result)
  refresh_hud()
  return true
 if not offer_open and is_instance_valid(health):
  var result:String=health.interact()
  if not result.is_empty():
   dialogue_label.text=result
   talk_timer=5.0
   refresh_hud()
   return true
 if not offer_open and is_instance_valid(works):
  var result:String=works.interact()
  if not result.is_empty():
   dialogue_label.text=result
   talk_timer=5.0
   refresh_hud()
   return true
 if not offer_open and is_instance_valid(fabrication):
  var a:String=fabrication.ready_action()
  if not a.is_empty():
   dialogue_label.text=fabrication.interact(a)
   talk_timer=8.0 if fabrication.quote_seconds>0.0 else 5.0
   refresh_hud()
   return true
 if not offer_open and is_instance_valid(impact_quest) and impact_quest.scan_ready():
  dialogue_label.text=impact_quest.scan()
  if pilot_state.impact_quest_snapshot().stage=="recorded" and is_instance_valid(audio):audio.play_scan()
  talk_timer=6.0
  refresh_hud()
  return true
 if not offer_open and is_instance_valid(city_hall) and is_instance_valid(city_hall_ui) and (city_hall.desk_ready() or city_hall.talk_ready()):
  city_hall_ui.open(city_hall.snapshot())
  return true
 if not offer_open and is_instance_valid(bank) and is_instance_valid(bank_ui) and (bank.branch_ready() or bank.talk_ready()):
  bank_ui.open(bank.snapshot())
  return true
 if not offer_open and not (is_instance_valid(quality) and quality.menu_open) and is_instance_valid(escort) and not (not gear.has("scanner") and trade_range()) and not scan_ready() and not garden_ready():
  var escort_text:String=escort.interact()
  if not escort_text.is_empty():
   dialogue_label.text=escort_text;talk_timer=5.0;refresh_hud();return true
 if not offer_open and not rover_input_suspended and not (is_instance_valid(quality) and quality.menu_open) and is_instance_valid(incursion) and not (not gear.has("scanner") and trade_range()) and not scan_ready() and not garden_ready():
  var incursion_text:String=incursion.interact()
  if not incursion_text.is_empty():
   dialogue_label.text=incursion_text;talk_timer=5.0;refresh_hud();return true
 if arena_entry_ready() and is_instance_valid(offer_btn) and offer_btn.visible and not offer_btn.disabled and offer_btn.text==ARENA_ACTION:
  arena_transitioning=true
  pause_tornado_presentation()
  clear_touch()
  arena_requested.emit()
  return true
 if is_instance_valid(nursery) and is_instance_valid(offer_btn) and offer_btn.visible and not offer_btn.disabled and offer_btn.text=="Regar vivero" and not cooperation_blocked_now() and nursery.irrigate(avatar):
  dialogue_label.text="Vivero del Alba · Riego activado. Brotes recuperados.";talk_timer=6.0;refresh_hud();return true
 if is_instance_valid(resonance) and is_instance_valid(offer_btn) and offer_btn.visible and not offer_btn.disabled and offer_btn.text in ["Iniciar resonancia","Cancelar resonancia"]:
  if offer_btn.text==resonance.ready_action():
   var astral_text:String=resonance.interact()
   if not astral_text.is_empty():
    dialogue_label.text=astral_text;talk_timer=5.0;refresh_hud();return true
 # The same contextual button is revalidated here: stale, hidden or
 # higher-priority controls cannot invite/release an animal.
 var pet_action:=luxid_action()
 if not pet_action.is_empty() and is_instance_valid(offer_btn) and offer_btn.visible and not offer_btn.disabled and offer_btn.text==pet_action:
  var pet_text:String=luxids[0].interact(pet_action,cooperation_blocked_now())
  if not pet_text.is_empty():
   dialogue_label.text=pet_text;talk_timer=5.0;refresh_hud();return true
 if is_instance_valid(tornado) and is_instance_valid(offer_btn) and offer_btn.text in tornado.ACTIONS:
  var action:String=offer_btn.text
  refresh_hud()
  if offer_btn.text!=action or not offer_btn.visible or offer_btn.disabled:return false
  var response:String=tornado.interact(action,avatar.global_position,avatar.is_on_floor(),tornado_blocked_now())
  if response.is_empty():return false
  clear_touch();dialogue_label.text=response;talk_timer=5.;refresh_hud();return true
 if not gear.has("scanner"):return open_trade()
 if garden_ready():return interact_garden()
 if not scan_ready():return false
 if not pilot_state.scan_echo(State.ECHO_ID,Vector2(avatar.position.x,avatar.position.z),avatar.is_on_floor(),echo_line_clear()):return false
 echo.set_recorded(true)
 if is_instance_valid(audio):audio.play_scan()
 dialogue_label.text="Eco de Lúmina registrado · +12 Vélix · +15 XP · 1 semilla lumínica"
 talk_timer=5.0
 refresh_hud()
 return true

func open_trade() -> bool:
 if (is_instance_valid(phone) and phone.opened) or (is_instance_valid(city_hall_ui) and city_hall_ui.opened) or (is_instance_valid(bank_ui) and bank_ui.opened) or not trade_range() or credits<SCANNER_COST or gear.has("scanner"):
  return false
 offer_open=true
 if is_instance_valid(quality):quality.set_menu_open(false)
 clear_touch()
 refresh_hud()
 return true

func confirm_trade() -> bool:
 if not offer_open or not trade_range():
  return false
 if not pilot_state.buy_scanner():
  return false
 if is_instance_valid(audio):audio.play_purchase()
 offer_open=false
 refresh_hud()
 return true

func cancel_trade() -> void:
 if is_instance_valid(impact_quest):impact_quest.reset_offer()
 if is_instance_valid(fabrication):fabrication.reset_quote()
 offer_open=false
 refresh_hud()

func clear_touch() -> void:
 if is_instance_valid(impact_quest):impact_quest.reset_offer()
 if is_instance_valid(fabrication):fabrication.reset_quote()
 if is_instance_valid(civic_workers):civic_workers.reset_quote()
 move_id=-1
 look_id=-1
 look_previous=Vector2.ZERO
 touch_move=Vector2.ZERO
 jump_requested=false
 jump_key_blocked=Input.is_action_pressed("jump")
 jump_buffer=0.0
 coyote_timer=0.0
 if is_instance_valid(touch_hud):
  touch_hud.clear_actions()
  touch_hud.set_joystick(false)
 if is_instance_valid(quality):quality.clear_actions()
 if is_instance_valid(phone):phone.clear_actions()
 if is_instance_valid(city_hall_ui):city_hall_ui.clear_actions()
 if is_instance_valid(bank_ui):bank_ui.clear_actions()

func _notification(what:int) -> void:
 if what==NOTIFICATION_APPLICATION_FOCUS_OUT or what==NOTIFICATION_APPLICATION_PAUSED or what==NOTIFICATION_WM_WINDOW_FOCUS_OUT:
  clear_touch()
  if is_instance_valid(quality):quality.set_menu_open(false)
  if is_instance_valid(phone):phone.close()
  if is_instance_valid(city_hall_ui):city_hall_ui.close()
  if is_instance_valid(bank_ui):bank_ui.close()
  rover_input_suspended=true
  pause_tornado_presentation()
 elif what in [NOTIFICATION_APPLICATION_FOCUS_IN,NOTIFICATION_APPLICATION_RESUMED,NOTIFICATION_WM_WINDOW_FOCUS_IN]:
  rover_input_suspended=false

# This shared priority predicate drives both the HUD and the optional clock.
# No hidden elapsed time while an emergency, meteorite, or health task takes precedence.
func incursion_priority_hidden()->bool:
 return (is_instance_valid(escort) and not escort.hint().is_empty()) or (is_instance_valid(health) and not health.hint().is_empty()) or (is_instance_valid(emergency) and emergency.phase!="idle") or (is_instance_valid(meteorite) and meteorite.phase in ["warning","falling","waiting_clear","impact"])

# Unlike a cached physics flag, this also denies a stale calibration action
# during the same input tick that opened a modal or changed task priority.
func cooperation_blocked_now()->bool:
 return not is_inside_tree() or arena_transitioning or arena_input_locked or rover_input_suspended or offer_open or (is_instance_valid(incursion) and incursion.phase=="active") or vehicle_riding() or (is_instance_valid(phone) and phone.opened) or (is_instance_valid(quality) and quality.menu_open) or (is_instance_valid(city_hall_ui) and city_hall_ui.opened) or (is_instance_valid(bank_ui) and bank_ui.opened) or incursion_priority_hidden()

# Cooperation blocks boarding, but must not trap an existing passenger:
# health/alerts let the shuttle make a safe local stop and allow a voluntary exit.
func civil_transit_priority()->bool:
 return incursion_priority_hidden() or (is_instance_valid(incursion) and incursion.phase=="active") or (is_instance_valid(resonance) and resonance.phase=="active")

# Existing urgent gameplay remains authoritative; ordinary electrical storm
# is not duplicated by a new visual disaster.
func pause_tornado_presentation()->void:
 if is_instance_valid(relevo):relevo.clear_arms()
 if is_instance_valid(tornado):tornado.pause_presentation()
 if is_instance_valid(weather):weather.set_tornado_wind(Vector2.ZERO)
 if is_instance_valid(phone):phone.set_weather_alert("")

func tornado_blocked_now()->bool:
 return cooperation_blocked_now() or civil_transit_priority() or (is_instance_valid(weather) and weather.weather_name=="Tormenta eléctrica")

func luxid_action()->String:
 if luxids.is_empty():return ""
 return luxids[0].ready_action(cooperation_blocked_now())

func refresh_hud() -> void:
 if not is_instance_valid(hud): return
 if is_instance_valid(relevo) and relevo_blocked():relevo.clear_arms()
 var loc=region_name()
 var scan_available=scan_ready()
 var done:bool=pilot_state.state.discovery_receipt!=null
 var task: String
 var garden_available:=garden_ready()
 var stage:String=pilot_state.garden_stage()
 if done:
  if stage=="empty":task="Semilla · Huerto %.0f m" % garden_distance() if not garden_available else "Pulsa Sembrar semilla."
  elif stage=="harvested":task="Huerto cosechado · 2 fibras lumínicas"
  elif stage=="mature":task="Fibra lista · Huerto %.0f m" % garden_distance() if not garden_available else "Pulsa Cosechar fibra."
  else:task="Huerto · Crece %d%% · Humedad %d%%" % [roundi(pilot_state.state.garden.growth/10.0),roundi(pilot_state.state.garden.moisture/10.0)]
 elif gear.has("scanner"):
  task="Sal del mercado · busca el eco." if inside_market() else ("Pulsa Escanear eco." if scan_available else "Busca el eco azul · %.0f m" % echo_distance())
 else:task="Pulsa Ver escáner." if trade_range() else ("Acércate al mostrador." if inside_market() else "Mercado · %.0f m" % Vector2(avatar.position.x,avatar.position.z).distance_to(Vector2(5.0,DOOR_Z)))
 if is_instance_valid(echo):echo.update_proximity(echo_distance(),gear.has("scanner"))
 if is_instance_valid(garden):garden.update_proximity(garden_distance(),done)
 var work_action:String=works.ready_action() if is_instance_valid(works) and not offer_open else ""
 if is_instance_valid(works) and not inside_market() and not inside_clinic() and (avatar.position.x<District.CORE_WEST or avatar.position.x>District.CORE_EAST or avatar.position.z<District.CORE_NORTH or avatar.position.z>District.CORE_SOUTH):
  task=works.hint()
 var fab_action:String=fabrication.ready_action() if is_instance_valid(fabrication) and not offer_open else ""
 if not fab_action.is_empty() or (is_instance_valid(fabrication) and (pilot_state.state.has("fabrication") or pilot_state.work_snapshot().built) and not pilot_state.fabrication_snapshot().sold):task=fabrication.hint()
 if is_instance_valid(impact_quest) and not impact_quest.hint().is_empty():task=impact_quest.hint()
 var transit_hint:String=shuttle.status_text() if shuttle_riding() else ""
 if not transit_hint.is_empty():task=transit_hint
 var clinic_available:bool=is_instance_valid(health) and not offer_open and health.clinic_ready()
 var emergency_available:bool=is_instance_valid(emergency) and not offer_open and emergency.aid_ready()
 if is_instance_valid(health):
  var health_hint:String=health.hint()
  if not health_hint.is_empty():task=health_hint
 if is_instance_valid(emergency) and emergency.phase!="idle":task=emergency.status_text()
 if is_instance_valid(meteorite) and not meteorite.hint().is_empty() and (meteorite.phase!="complete" or not is_instance_valid(impact_quest) or pilot_state.impact_quest_snapshot().stage=="idle"):task=meteorite.hint()
 if is_instance_valid(rover) and rover.riding:task="Circuito este · %.0f km/h%s" % [rover.speed*3.6," · Límite / obstáculo" if rover.blocked else ""]
 if is_instance_valid(escort) and not escort.hint().is_empty() and not vehicle_riding() and not (is_instance_valid(emergency) and emergency.phase!="idle") and not (is_instance_valid(health) and not health.hint().is_empty()) and not (is_instance_valid(meteorite) and meteorite.phase in ["warning","falling","waiting_clear","impact"]):task=escort.hint()
 var defense_hidden:bool=incursion_priority_hidden()
 var restoration_visible:=false
 var incursion_visible:=false
 if is_instance_valid(incursion) and not defense_hidden and not vehicle_riding():
  var incursion_hint:String=incursion.hint()
  if not incursion_hint.is_empty():
   incursion_visible=true
   task=incursion_hint
   restoration_visible=incursion.phase!="active" and incursion_hint in [incursion.recovery.hint(),incursion.recovery_coop.hint()]
 var footer:String=pilot_state.save_status
 var defending:bool=is_instance_valid(incursion) and incursion.phase=="active"
 var resonance_hint:String=resonance.hint() if is_instance_valid(resonance) else ""
 if not resonance_hint.is_empty():task=resonance_hint
 var wind_hint:String=tornado.hint(avatar.global_position,avatar.is_on_floor()) if is_instance_valid(tornado) and not tornado_blocked_now() else ""
 if not wind_hint.is_empty() and (tornado.active() or tornado.phase=="complete"):task=wind_hint
 var relay_hint:String=relevo.hint() if is_instance_valid(relevo) and not defending and not restoration_visible and not incursion_visible and resonance_hint.is_empty() and transit_hint.is_empty() and wind_hint.is_empty() else ""
 if not relay_hint.is_empty():task=relay_hint
 var fit_context:bool=defending or restoration_visible or not resonance_hint.is_empty() or (not transit_hint.is_empty() and task==transit_hint) or not wind_hint.is_empty() or not relay_hint.is_empty()
 var status_text:String
 if defending and defense_hidden:
  # The original priority message stays intact. Temporary pause notice takes
  # the former location/credit row instead of adding a fourth row or hiding urgent information.
  footer={"Partida local recuperada":"Partida recuperada","Copia local recuperada":"Copia recuperada","Guardado local · copia pendiente":"Guardado · copia pendiente","Guardado dañado · conservado":"Guardado dañado, conservado"}.get(footer,footer)
  status_text=task+"\nDefensa en pausa · "+footer
 else:
  var shown_weather:String="Viento local" if not wind_hint.is_empty() and is_instance_valid(tornado) and tornado.active() else (weather.weather_name if is_instance_valid(weather) else "Despejado")
  status_text="%d Vélix · %s · %s\n%s\n%s" % [credits,loc.trim_prefix("Lúmina · ") if fit_context else loc,shown_weather,task,footer]
 touch_hud.set_status(status_text,fit_context)
 var hall_modal:bool=is_instance_valid(city_hall_ui) and city_hall_ui.opened
 var bank_modal:bool=is_instance_valid(bank_ui) and bank_ui.opened
 var civic_modal:bool=hall_modal or bank_modal
 touch_hud.set_modal(offer_open)
 if is_instance_valid(phone):phone.set_available(not offer_open and not civic_modal and not vehicle_riding())
 if is_instance_valid(quality) and is_instance_valid(quality.panel):
  var show_quality:bool=not offer_open and not (is_instance_valid(phone) and phone.opened) and not civic_modal
  if quality.panel.visible!=show_quality:
   quality.clear_actions()
   quality.panel.visible=show_quality
  # Settings and game trade are mutually exclusive; a held toggle cannot reopen settings.
  if not show_quality and quality.menu_open:quality.set_menu_open(false)
  var quality_rect:Rect2=quality.panel.get_global_rect() if show_quality else Rect2()
  if not touch_hud.reflow_for_quality(quality_rect) and quality.menu_open:
   quality.set_menu_open(false)
   quality_rect=quality.panel.get_global_rect() if show_quality else Rect2()
   touch_hud.reflow_for_quality(quality_rect)
  var next_look_hint:bool=not offer_open and not civic_modal and touch_hud.look_layout_clear and not quality_rect.intersects(touch_hud.look_hint.get_global_rect())
  if touch_hud.look_hint.visible!=next_look_hint:touch_hud.look_hint.visible=next_look_hint
 var next_offer_text:String=("Sembrar semilla" if stage=="empty" else "Cosechar fibra") if garden_available else ("Escanear eco" if gear.has("scanner") else "Ver escáner")
 var next_offer_visible:bool=((scan_available or garden_available) if gear.has("scanner") else trade_range()) and not offer_open
 var next_offer_disabled:bool=not next_offer_visible or (not gear.has("scanner") and credits<SCANNER_COST)
 if not offer_open and not civic_modal and is_instance_valid(bank) and (bank.branch_ready() or bank.talk_ready()):
  next_offer_text="Abrir Banco"
  next_offer_visible=true
  next_offer_disabled=false
 if not offer_open and not civic_modal and is_instance_valid(city_hall) and (city_hall.desk_ready() or city_hall.talk_ready()):
  next_offer_text="Abrir Ayuntamiento"
  next_offer_visible=true
  next_offer_disabled=false
 if not work_action.is_empty():
  next_offer_text={"wood":"Recoger madera","stone":"Recoger piedra","build":"Restaurar refugio"}[work_action]
  next_offer_visible=true
  next_offer_disabled=false
 if not fab_action.is_empty():
  next_offer_text=fabrication.action_title(fab_action)
  next_offer_visible=true
  next_offer_disabled=false
 if not offer_open and is_instance_valid(impact_quest) and impact_quest.scan_ready():
  next_offer_text="Escanear impacto"
  next_offer_visible=true
  next_offer_disabled=false
 if clinic_available:
  next_offer_text="Recibir atención"
  next_offer_visible=true
  next_offer_disabled=false
 if emergency_available:
  next_offer_text="Recibir auxilio"
  next_offer_visible=true
  next_offer_disabled=false
 if not offer_open and is_instance_valid(meteorite) and meteorite.observation_ready():
  next_offer_text="Observar meteorito"
  next_offer_visible=true
  next_offer_disabled=false
 if not offer_open and not civic_modal and is_instance_valid(observatory) and observatory.interaction_ready(avatar):
  next_offer_text="Consultar clima";next_offer_visible=true;next_offer_disabled=false
 if not offer_open and not civic_modal and is_instance_valid(rover):
  if rover.riding:
   next_offer_text="Bajar del rover" if rover.speed<=rover.EXIT_SPEED else "Detén el rover"
   next_offer_visible=true
   next_offer_disabled=rover.speed>rover.EXIT_SPEED
   jump_btn.visible=false
  elif rover.can_board(avatar):
   next_offer_text="Subir al rover";next_offer_visible=true;next_offer_disabled=false
 if not next_offer_visible and not offer_open and not civic_modal and not (is_instance_valid(phone) and phone.opened) and not (is_instance_valid(quality) and quality.menu_open) and is_instance_valid(escort):
  var escort_action:String=escort.ready_action()
  if not escort_action.is_empty():
   next_offer_text="Escoltar a Aylin" if escort_action=="start" else "Cancelar escolta"
   next_offer_visible=true;next_offer_disabled=false
 if not next_offer_visible and not offer_open and not civic_modal and not rover_input_suspended and not (is_instance_valid(phone) and phone.opened) and not (is_instance_valid(quality) and quality.menu_open) and is_instance_valid(incursion):
  var defense_action:String=incursion.ready_action()
  if not defense_action.is_empty():
   next_offer_text=incursion.action_title(defense_action);next_offer_visible=true;next_offer_disabled=false
 if not next_offer_visible and is_instance_valid(nursery) and not cooperation_blocked_now() and nursery.interaction_ready(avatar):
  next_offer_text="Regar vivero";next_offer_visible=true;next_offer_disabled=false
 if not next_offer_visible and is_instance_valid(resonance):
  var astral_action:String=resonance.ready_action()
  if not astral_action.is_empty():next_offer_text=astral_action;next_offer_visible=true;next_offer_disabled=false
 if not next_offer_visible and arena_entry_ready():
  next_offer_text=ARENA_ACTION;next_offer_visible=true;next_offer_disabled=false
 if not next_offer_visible:
  var pet_action:=luxid_action()
  if not pet_action.is_empty():
   next_offer_text=pet_action;next_offer_visible=true;next_offer_disabled=false
 if is_instance_valid(shuttle):
  if shuttle_riding():
   var safe_exit:bool=shuttle.can_exit(avatar) and not (is_instance_valid(quality) and quality.menu_open)
   next_offer_text=shuttle.EXIT_ACTION if safe_exit else shuttle.WAIT_ACTION
   next_offer_visible=not civic_modal and not offer_open
   next_offer_disabled=not safe_exit
   jump_btn.visible=false
  elif not next_offer_visible and shuttle.can_board(avatar,cooperation_blocked_now() or civil_transit_priority()):
   next_offer_text=shuttle.BOARD_ACTION;next_offer_visible=true;next_offer_disabled=false
 if not next_offer_visible:
  var wind_action:String=tornado.ready_action(avatar.global_position,avatar.is_on_floor(),tornado_blocked_now()) if is_instance_valid(tornado) else ""
  var relay_action:String=relevo.primary_action() if is_instance_valid(relevo) else ""
  # At the station a fresh spoken offer may overlap an idle tornado marker.
  # Active hazards win; a courier can deliberately start an idle event later.
  var relay_accept:bool=is_instance_valid(relevo) and relay_action==relevo.ACCEPT and not (is_instance_valid(tornado) and tornado.active())
  var optional_action:String=relay_action if relay_accept else (wind_action if not wind_action.is_empty() else relay_action)
  if not optional_action.is_empty():next_offer_text=optional_action;next_offer_visible=true;next_offer_disabled=false
 if offer_btn.text!=next_offer_text:
  # A held press must not become a different action or start/cancel a mission.
  if offer_btn.text in ["Escoltar a Aylin","Cancelar escolta","Unirse a la defensa","Sellar eco 1","Sellar eco 2","Abandonar defensa","Convocar a Lior","Recoger repuestos","Devolver repuestos","Restaurar baliza","Regar vivero","Iniciar resonancia","Cancelar resonancia","Invitar a Nilo","Despedir a Nilo","Subir a lanzadera","Bajar de lanzadera","Bajar en parada","Observar tornado","Iniciar en refugio","Cancelar tornado","Aceptar relevo","Cancelar relevo",ARENA_ACTION] or next_offer_text in ["Escoltar a Aylin","Cancelar escolta","Unirse a la defensa","Sellar eco 1","Sellar eco 2","Abandonar defensa","Convocar a Lior","Recoger repuestos","Devolver repuestos","Restaurar baliza","Regar vivero","Iniciar resonancia","Cancelar resonancia","Invitar a Nilo","Despedir a Nilo","Subir a lanzadera","Bajar de lanzadera","Bajar en parada","Observar tornado","Iniciar en refugio","Cancelar tornado","Aceptar relevo","Cancelar relevo",ARENA_ACTION]:
   for index in touch_hud.held_actions.keys():
    if touch_hud.held_actions[index]==offer_btn:touch_hud.held_actions.erase(index)
  offer_btn.text=next_offer_text
  touch_hud.fit_action_text(offer_btn)
 if offer_btn.visible!=next_offer_visible:offer_btn.visible=next_offer_visible
 if offer_btn.disabled!=next_offer_disabled:offer_btn.disabled=next_offer_disabled
 var next_confirm_disabled:bool=not trade_range() or credits<SCANNER_COST or gear.has("scanner")
 if confirm_btn.disabled!=next_confirm_disabled:confirm_btn.disabled=next_confirm_disabled
 if is_instance_valid(talk_btn):
  var other=inhabitants.nearby() if is_instance_valid(inhabitants) else null
  if other==null and is_instance_valid(civic_workers):other=civic_workers.nearby()
  if other==null and is_instance_valid(city_hall) and city_hall.talk_ready():other=city_hall
  if other==null and is_instance_valid(bank) and bank.talk_ready():other=bank
  if other==null and is_instance_valid(police_officer) and police_officer.talk_ready():other=police_officer
  if other==null and is_instance_valid(weather_observer) and weather_observer.talk_ready():other=weather_observer
  if other==null and plaza_talk_allowed():other=plaza_life.nearby()
  if other==null:other=nearby_travel_staff()
  if other==null:other=nearby_harvest_staff()
  var near_sair:bool=is_instance_valid(resident) and resident.talk_ready()
  var next_talk_text:String="Hablar con Sair" if near_sair or other==null else ("Hablar con "+other.citizen_name)
  if not near_sair and is_instance_valid(civic_workers) and other==civic_workers.maia and civic_workers.quote_active():next_talk_text="Confirmar 20 Vélix"
  if not near_sair and is_instance_valid(impact_quest) and other==impact_quest.robot and impact_quest.offer_armed and impact_quest.can_dialogue():next_talk_text="Aceptar misión"
  var next_talk_visible:bool=(near_sair or other!=null) and not offer_open and not civic_modal and not vehicle_riding()
  if next_talk_visible and not near_sair and is_instance_valid(relevo):
   var relay_talk:String=relevo.talk_action(other)
   if not relay_talk.is_empty():next_talk_text=relay_talk
  if talk_btn.text!=next_talk_text:
   if is_instance_valid(relevo) and (relevo.is_delivery_label(talk_btn.text) or relevo.is_delivery_label(next_talk_text)):
    for index in touch_hud.held_actions.keys():
     if touch_hud.held_actions[index]==talk_btn:touch_hud.held_actions.erase(index)
   talk_btn.text=next_talk_text
   touch_hud.fit_action_text(talk_btn)
  if talk_btn.visible!=next_talk_visible:talk_btn.visible=next_talk_visible
 if is_instance_valid(minimap):
  var q_rect:Rect2=quality.panel.get_global_rect() if is_instance_valid(quality) and quality.panel.visible else Rect2()
  var phone_rect:Rect2=phone.open_button.get_global_rect() if is_instance_valid(phone) and phone.open_button.is_visible_in_tree() else Rect2()
  minimap.facing_node=shuttle if shuttle_riding() else (rover if is_instance_valid(rover) and rover.riding else body_visual)
  minimap.sync_layout(q_rect,phone_rect,offer_open or civic_modal or (is_instance_valid(phone) and phone.opened) or (is_instance_valid(quality) and quality.menu_open))

func _physics_process(dt:float) -> void:
 if arena_transitioning or arena_input_locked:return
 if not is_instance_valid(avatar): return
 var phone_modal:bool=is_instance_valid(phone) and phone.opened
 var hall_modal:bool=is_instance_valid(city_hall_ui) and city_hall_ui.opened
 var bank_modal:bool=is_instance_valid(bank_ui) and bank_ui.opened
 var ui_modal:bool=phone_modal or hall_modal or bank_modal
 var offer_modal_start:bool=offer_open
 if is_instance_valid(fabrication):fabrication.update_quote(dt,ui_modal or offer_open or Input.get_vector("left","right","forward","back").length()>.1 or touch_move.length()>.1)
 if is_instance_valid(impact_quest):impact_quest.update_offer(ui_modal or offer_open or Input.get_vector("left","right","forward","back").length()>.1 or touch_move.length()>.1)
 if not ui_modal and Input.is_action_just_pressed("talk_resident"):talk_to_resident()
 if talk_timer>0:
  talk_timer-=dt
  if talk_timer<=0:dialogue_label.text=""
 if not ui_modal:
  if Input.is_action_just_pressed("interact"): interact_primary()
  if Input.is_action_just_pressed("confirm_trade") and not vehicle_riding(): confirm_trade()
  if Input.is_action_just_pressed("cancel_trade"): cancel_trade()
 elif Input.is_action_just_pressed("cancel_trade"):
  if phone_modal:phone.close()
  if hall_modal:city_hall_ui.close()
  if bank_modal:bank_ui.close()
 if offer_open and not trade_range():cancel_trade()
 if hall_modal and is_instance_valid(city_hall) and not city_hall.desk_ready() and not city_hall.talk_ready():city_hall_ui.close()
 if bank_modal and is_instance_valid(bank):
  if not bank.branch_ready() and not bank.talk_ready():bank_ui.close()
  elif bank_ui.opened:bank_ui.sync_state(bank.snapshot())
 var intent=Input.get_vector("left","right","forward","back")+touch_move
 if intent.length()>1: intent=intent.normalized()
 # Closing a modal and pressing jump in the same tick must not replay input.
 var modal_blocked:bool=offer_modal_start or offer_open or ui_modal or (is_instance_valid(city_hall_ui) and city_hall_ui.opened) or (is_instance_valid(bank_ui) and bank_ui.opened)
 var keyboard_jump_held:bool=Input.is_action_pressed("jump")
 if not keyboard_jump_held:jump_key_blocked=false
 if modal_blocked or vehicle_riding():
  if keyboard_jump_held:jump_key_blocked=true
  if modal_blocked:intent=Vector2.ZERO
  jump_requested=false
  jump_buffer=0.0
  coyote_timer=0.0
 else:
  if (not jump_key_blocked and Input.is_action_just_pressed("jump")) or jump_requested:
   jump_buffer=CameraRig.JUMP_BUFFER_TIME
   jump_requested=false
  elif jump_buffer>0.0:
   jump_buffer=maxf(0.0,jump_buffer-dt)
  if avatar.is_on_floor():
   coyote_timer=CameraRig.COYOTE_TIME
  elif coyote_timer>0.0:
   coyote_timer=maxf(0.0,coyote_timer-dt)
 camera_rig.step_orientation(dt,pivot,yaw,pitch)
 var driving:bool=vehicle_riding()
 if is_instance_valid(shuttle):
  shuttle.step_service(dt,avatar,body_visual,modal_blocked or rover_input_suspended or (is_instance_valid(quality) and quality.menu_open),civil_transit_priority(),weather)
 if is_instance_valid(rover):
  var rover_intent:=Vector3.ZERO if rover_input_suspended else Vector3(intent.x,0,intent.y).rotated(Vector3.UP,camera_rig.smoothed_yaw)
  rover.step_drive(dt,rover_intent,avatar,camera.global_position,quality.current_mode)
 if driving:
  body_speed=0.0
  if hero_loaded and animation_player.current_animation!="Idle":animation_player.play("Idle")
  camera_rig.update(dt,pivot,arm,camera,yaw,pitch,avatar.position.y,0.0,false,false,true)
 else:
  var target=Vector3(intent.x,0,intent.y).rotated(Vector3.UP,camera_rig.smoothed_yaw)*3.9*(health.speed_multiplier() if is_instance_valid(health) else 1.0)
  var accel:float=18.0 if avatar.is_on_floor() else 11.0
  avatar.velocity.x=move_toward(avatar.velocity.x,target.x,accel*dt)
  avatar.velocity.z=move_toward(avatar.velocity.z,target.z,accel*dt)
  if jump_buffer>0.0 and coyote_timer>0.0:
   avatar.velocity.y=3.6
   jump_buffer=0.0
   coyote_timer=0.0
  elif not avatar.is_on_floor():
   avatar.velocity.y-=9.8*dt
  var previous_position:=avatar.position
  avatar.move_and_slide()
  if avatar.position.y < -3.0:
   avatar.position=Vector3(3.8,STREET_Y+.03,DOOR_Z)
   avatar.velocity=Vector3.ZERO
   recovery_count+=1
   clear_touch()
   camera_rig.reset(pivot,arm,camera,yaw,pitch,avatar.position.y,inside_interior(),body_visual,inside_bank() or inside_city_hall() or police_compact_room())
  # Render locomotion from actual travelled distance, not an unfulfilled input
  # against a wall. Recovery jumps never become movement/animation speed.
  var travelled:=Vector2(avatar.position.x-previous_position.x,avatar.position.z-previous_position.z)
  body_speed=0.0 if travelled.length()>.5 else travelled.length()/maxf(dt,.001)
  var turn_delta:=0.0
  if body_speed>.12:
   var heading:=atan2(-travelled.x,-travelled.y)
   turn_delta=wrapf(heading-body_visual.rotation.y,-PI,PI)
   body_visual.rotation.y=lerp_angle(body_visual.rotation.y,heading,1.0-exp(-14.0*dt))
  var grounded:=avatar.is_on_floor()
  if hero_loaded:
   # Hysteresis avoids idle/walk/jog pop near small analog adjustments.
   if body_speed<.12:locomotion_clip="Idle"
   elif locomotion_clip=="Idle" and body_speed>.20:locomotion_clip="Walk"
   if body_speed>2.9:locomotion_clip="Jog_Fwd"
   elif locomotion_clip=="Jog_Fwd" and body_speed<2.65:locomotion_clip="Walk"
   if animation_player.current_animation!=locomotion_clip:
    animation_player.play(locomotion_clip,CameraRig.transition_blend(animation_player.current_animation,locomotion_clip))
   animation_player.speed_scale=CameraRig.clip_speed_scale(locomotion_clip,body_speed,grounded)
  camera_rig.update_body_feel(dt,body_visual,body_speed,turn_delta,avatar.velocity.y,grounded)
  camera_rig.update(dt,pivot,arm,camera,yaw,pitch,avatar.position.y,body_speed,inside_interior(),inside_bank() or inside_city_hall() or police_compact_room())
 if hero_close_loaded:
  var close_view_valid:=is_instance_valid(camera) and is_instance_valid(quality) and body_visual.is_visible_in_tree()
  var head_distance:=camera.global_position.distance_to(avatar.global_position+Vector3.UP*1.5) if close_view_valid else INF
  hero_close_active=hero_close_art.update(quality.current_mode if is_instance_valid(quality) else 0,close_view_valid,head_distance)
 if inside_market(): walked_inside=true
 elif walked_inside and avatar.position.x<5.1: walked_exit=true
 if is_instance_valid(escort):
  escort.step(dt,modal_blocked or (is_instance_valid(quality) and quality.menu_open) or rover_input_suspended,driving)
 advance_garden(dt)
 if is_instance_valid(health):health.sample(dt,body_speed,inside_market() or inside_clinic() or covered_civic_space(avatar.global_position))
 _sync_emergency_status()
 if is_instance_valid(incursion):
  incursion.step(dt,modal_blocked or (is_instance_valid(quality) and quality.menu_open) or rover_input_suspended,driving,is_instance_valid(escort) and escort.phase=="active",incursion_priority_hidden())
 if is_instance_valid(resonance):resonance.step(dt,modal_blocked,driving)
 if is_instance_valid(relevo):relevo.step(dt,vehicle_riding(),weather.rain_strength>=.65)
 for animal in luxids:
  animal.art.update_lod(camera.global_position,avatar.global_position,quality.current_mode)
  animal.step(dt,modal_blocked or cooperation_blocked_now(),weather.rain_strength>.30)
 for bird in velarias:
  bird.step(dt,modal_blocked or cooperation_blocked_now(),weather.rain_strength>.30)
 if is_instance_valid(tornado):
  var wind_priority:bool=modal_blocked or tornado_blocked_now()
  tornado.step(dt,avatar.global_position,avatar.is_on_floor(),wind_priority,quality.current_mode,quality.current_mode==0)
  weather.set_tornado_wind(tornado.local_wind(avatar.global_position,weather.inside_shelter_at(avatar.global_position)))
  if is_instance_valid(phone):
   var alert_allowed:bool=tornado.active() and not civil_transit_priority() and not vehicle_riding()
   phone.set_weather_alert(tornado.hint(avatar.global_position,avatar.is_on_floor()) if alert_allowed else "")

 if is_instance_valid(city_hall_ui) and city_hall_ui.opened and is_instance_valid(city_hall):
  city_hall_sync_timer+=dt
  if city_hall_sync_timer>=0.25:
   city_hall_sync_timer=0.0
   city_hall_ui.sync_snapshot(city_hall.snapshot())
 else:
  city_hall_sync_timer=0.0
 if is_instance_valid(camera) and is_instance_valid(quality):
  district_lod.update(avatar.global_position,camera.global_position,quality.current_mode)
  if is_instance_valid(police_station) and police_station.quality_mode!=quality.current_mode:
   police_station.set_quality_mode(quality.current_mode)
  update_north_canopy(avatar.global_position,camera.global_position,quality.current_mode)
  if is_instance_valid(horizon_vegetation):
   horizon_vegetation.update_lod(avatar.global_position,camera.global_position,quality.current_mode)
  if is_instance_valid(emergency.ambulance) and is_instance_valid(emergency.ambulance.art):
   emergency.ambulance.art.update_lod(avatar.global_position,camera.global_position,quality.current_mode)
 if is_instance_valid(arena_marker):arena_marker.visible=Vector2(avatar.position.x,avatar.position.z).distance_to(ARENA_ENTRY)<10.0
 refresh_hud()

func _input(event:InputEvent) -> void:
 if arena_transitioning or arena_input_locked:
  get_viewport().set_input_as_handled();return
 if not is_instance_valid(touch_hud):return
 var rect:Rect2=touch_hud.safe_rect
 # Prevent mouse emulation from firing a direct multi-touch action twice.
 if event is InputEventMouseButton and event.device==InputEvent.DEVICE_ID_EMULATION and ((is_instance_valid(bank_ui) and (bank_ui.opened or bank_ui.button_at(event.position)!=null)) or (is_instance_valid(city_hall_ui) and (city_hall_ui.opened or city_hall_ui.button_at(event.position)!=null)) or (is_instance_valid(phone) and (phone.opened or phone.button_at(event.position)!=null)) or touch_hud.button_at(event.position)!=null or (is_instance_valid(quality) and quality.button_at(event.position)!=null)):
  get_viewport().set_input_as_handled()
  return
 if event is InputEventScreenTouch:
  if event.canceled:
   clear_touch()
   return
  if is_instance_valid(bank_ui) and bank_ui.handle_touch(event):
   get_viewport().set_input_as_handled()
   return
  if is_instance_valid(city_hall_ui) and city_hall_ui.handle_touch(event):
   get_viewport().set_input_as_handled()
   return
  if is_instance_valid(phone) and phone.handle_touch(event):
   get_viewport().set_input_as_handled()
   return
  if (is_instance_valid(quality) and quality.handle_touch_button(event)) or touch_hud.handle_touch_button(event):
   get_viewport().set_input_as_handled()
   return
  if event.pressed:
   if offer_open or touch_hud.is_ui_hit(event.position) or not rect.has_point(event.position):return
   if not shuttle_riding() and event.position.x<rect.position.x+rect.size.x*.45 and event.position.y>rect.position.y+rect.size.y*.35 and move_id<0:
    if is_instance_valid(impact_quest):impact_quest.reset_offer()
    if is_instance_valid(fabrication):fabrication.reset_quote()
    move_id=event.index
    touch_origin=event.position
    touch_hud.set_joystick(true,touch_origin)
   elif event.position.x>=rect.position.x+rect.size.x*.45 and look_id<0:
    look_id=event.index
    look_previous=event.position
  elif event.index==move_id:
   move_id=-1
   touch_move=Vector2.ZERO
   touch_hud.set_joystick(false)
  elif event.index==look_id:
   look_id=-1
   look_previous=Vector2.ZERO
 elif event is InputEventScreenDrag:
  if is_instance_valid(bank_ui) and bank_ui.handle_drag(event):
   get_viewport().set_input_as_handled()
   return
  if is_instance_valid(city_hall_ui) and city_hall_ui.handle_drag(event):
   get_viewport().set_input_as_handled()
   return
  if is_instance_valid(phone) and (phone.opened or phone.held_actions.has(event.index)):
   get_viewport().set_input_as_handled()
   return
  if touch_hud.held_actions.has(event.index) or (is_instance_valid(quality) and quality.held_actions.has(event.index)):
   get_viewport().set_input_as_handled()
   return
  if offer_open:return
  if event.index==move_id:
   touch_move=CameraRig.shape_touch_move((event.position-touch_origin)/(65.0*touch_hud.scale_ui))
   touch_hud.set_joystick(true,touch_origin,touch_move)
  elif event.index==look_id:
   if not event.position.is_finite() or not event.relative.is_finite():return
   var scale:float=maxf(.2,touch_hud.scale_ui)
   var gain:float=.005/scale
   var rel:Vector2=event.position-look_previous
   # A genuine coalesced drag must retain its angle regardless of how many
   # input events the device delivered. Cap only suspect/outside samples.
   var valid_sample:bool=rect.has_point(look_previous) and rect.has_point(event.position) and rel.distance_to(event.relative)<=2.0*scale
   look_previous=event.position
   if not rel.is_finite():return
   if not valid_sample:rel=rel.limit_length(140.0*scale)
   yaw-=rel.x*gain
   pitch=clamp(pitch-rel.y*gain,-.65,.16)
 elif event is InputEventMouseMotion and (event.button_mask&MOUSE_BUTTON_MASK_RIGHT)!=0 and not offer_open and not (is_instance_valid(phone) and phone.opened) and not (is_instance_valid(city_hall_ui) and city_hall_ui.opened) and not (is_instance_valid(bank_ui) and bank_ui.opened) and not touch_hud.is_ui_hit(event.position):
  yaw-=event.relative.x*.005
  pitch=clamp(pitch-event.relative.y*.005,-.65,.16)
