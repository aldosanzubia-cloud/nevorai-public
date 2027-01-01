extends Node3D
## Spatial presentation only. Native pilot state and economy never enter this node.
## Two rain streams, one for each actor, one device-action stream (5 voices).
## Optional rover presentation owns two additional spatial voices only.
const PREFS_PATH:="user://aurora_audio_preferences.cfg"
const LABELS:=["Silencio","Suave","Normal"]
const GAINS:=[0.0,.44,.78]
const BASE_DB:=-9.0
const ROOT:="res://assets/audio/"
const DRY:=[preload(ROOT+"step_dry_0.wav"),preload(ROOT+"step_dry_1.wav"),preload(ROOT+"step_dry_2.wav")]
const WET:=[preload(ROOT+"step_wet_0.wav"),preload(ROOT+"step_wet_1.wav"),preload(ROOT+"step_wet_2.wav")]
const INTERIOR:=[preload(ROOT+"step_interior_0.wav"),preload(ROOT+"step_interior_1.wav"),preload(ROOT+"step_interior_2.wav")]
const RAIN_OPEN=preload(ROOT+"rain_open.wav")
const RAIN_SHELTER=preload(ROOT+"rain_shelter.wav")
const PURCHASE=preload(ROOT+"scanner_confirm.wav")
const SCAN=preload(ROOT+"scanner_sweep.wav")
var mode:=2
var _path:=""
var _avatar:CharacterBody3D
var _resident:CharacterBody3D
var _weather:Node
var civic_shelter:=Callable()
var _rain_open:AudioStreamPlayer3D
var _rain_shelter:AudioStreamPlayer3D
var _actor_step:AudioStreamPlayer3D
var _resident_step:AudioStreamPlayer3D
var _device:AudioStreamPlayer3D
var _foot:Dictionary={}
var _open_gain:=0.0
var _shelter_gain:=0.0
var suspended:=false
var audible_output:bool=DisplayServer.get_name()!="headless"
# Read-only instrumentation for physical headless regression, no telemetry.
var player_steps:=0
var resident_steps:=0
var purchase_events:=0
var scan_events:=0
var player_driving:=false
var _rover:CharacterBody3D
var rover_audio:Node3D
var surface_steps:={"dry":0,"wet":0,"interior":0}

func setup(avatar:CharacterBody3D,resident:CharacterBody3D,weather:Node,path:=PREFS_PATH)->void:
 _avatar=avatar
 _resident=resident
 _weather=weather
 _path="" if DisplayServer.get_name()=="headless" and path==PREFS_PATH else path
 _rain_open=_voice("OpenRain",6.0)
 _rain_shelter=_voice("ShelteredRain",6.0)
 _actor_step=_voice("ExplorerSteps",4.0)
 _resident_step=_voice("SairSteps",2.5)
 _device=_voice("ScannerFoley",4.0)
 _rain_open.stream=loop_copy(RAIN_OPEN)
 _rain_shelter.stream=loop_copy(RAIN_SHELTER)
 _reset_motion()
 set_mode(read_preference(),false)

func attach_rover(vehicle:CharacterBody3D)->void:
 if not is_instance_valid(vehicle) or is_instance_valid(rover_audio):return
 _rover=vehicle
 rover_audio=preload("res://scripts/aurora_rover_audio.gd").new()
 _rover.add_child(rover_audio)

func _voice(label:String,unit:float)->AudioStreamPlayer3D:
 var p:=AudioStreamPlayer3D.new()
 p.name=label
 p.unit_size=unit
 p.max_distance=28.0
 p.max_polyphony=1
 p.volume_db=-80.0
 p.max_db=0.0
 add_child(p)
 return p

static func loop_copy(stream:AudioStreamWAV)->AudioStreamWAV:
 var s:AudioStreamWAV=stream.duplicate()
 s.loop_mode=AudioStreamWAV.LOOP_FORWARD
 s.loop_begin=0
 s.loop_end=roundi(s.get_length()*s.mix_rate)
 return s

func read_preference()->int:
 if _path.is_empty():return 2
 var config:=ConfigFile.new()
 if config.load(_path)!=OK:return 2
 var value:Variant=config.get_value("sound","mode",2)
 return int(value) if typeof(value)==TYPE_INT and value>=0 and value<=2 else 2

func set_mode(value:int,save:=true)->bool:
 if value<0 or value>2:return false
 mode=value
 if save and not _path.is_empty():
  var cfg:=ConfigFile.new()
  cfg.set_value("sound","mode",mode)
  if cfg.save(_path)!=OK:push_warning("No se pudo guardar el nivel de sonido local.")
 if mode==0:_stop_all()
 return true

func cycle_mode()->void:
 set_mode((mode+1)%LABELS.size())

func level_label()->String:
 return "Sonido · "+LABELS[mode]

func _reset_motion()->void:
 _foot.clear()
 for actor in [_avatar,_resident]:
  if is_instance_valid(actor):
   _foot[actor.get_instance_id()]={"last":actor.global_position,"distance":0.0,"cooldown":0.0,"variant":0}

func _stop_all()->void:
 for source in [_rain_open,_rain_shelter,_actor_step,_resident_step,_device]:
  if is_instance_valid(source):
   source.stop()
   source.volume_db=-80.0
 if is_instance_valid(rover_audio):rover_audio.stop_now()
 _open_gain=0.0
 _shelter_gain=0.0
 _reset_motion()

func _notification(what:int)->void:
 if what in [NOTIFICATION_APPLICATION_FOCUS_OUT,NOTIFICATION_APPLICATION_PAUSED,NOTIFICATION_WM_WINDOW_FOCUS_OUT,NOTIFICATION_PAUSED]:
  suspended=true
  _stop_all()
 elif what in [NOTIFICATION_APPLICATION_FOCUS_IN,NOTIFICATION_APPLICATION_RESUMED,NOTIFICATION_WM_WINDOW_FOCUS_IN,NOTIFICATION_UNPAUSED]:
  suspended=false
  _reset_motion()

func _physics_process(dt:float)->void:
 if not is_instance_valid(_avatar) or not is_instance_valid(_weather) or suspended or mode==0:return
 var location:=_avatar.global_position
 var shelter:=inside_any_shelter(location)
 var strength:float=clampf(_weather.rain_strength,0.0,1.0)
 var next_open:=0.0 if shelter else strength
 var next_shelter:=strength*.34 if shelter else 0.0
 _open_gain=move_toward(_open_gain,next_open,dt*2.5)
 _shelter_gain=move_toward(_shelter_gain,next_shelter,dt*2.5)
 var center:=location+Vector3(0,2.0,0)
 _rain_open.global_position=center
 _rain_shelter.global_position=center
 _apply_rain(_rain_open,_open_gain)
 _apply_rain(_rain_shelter,_shelter_gain)
 if is_instance_valid(_rover) and is_instance_valid(rover_audio):
  rover_audio.step_sources(dt,_rover.speed,_rover.observed_signed_speed,_rover.riding and player_driving,mode,audible_output)
 if not player_driving:_footstep(_avatar,_actor_step,dt,false)
 if is_instance_valid(_resident):_footstep(_resident,_resident_step,dt,true)

func set_player_driving(value:bool)->void:
 player_driving=value
 if is_instance_valid(_avatar):_foot.erase(_avatar.get_instance_id())
 if value and is_instance_valid(_actor_step):_actor_step.stop()
 if not value and is_instance_valid(rover_audio):rover_audio.stop_now()

func _apply_rain(source:AudioStreamPlayer3D,gain:float)->void:
 if gain<=.003:
  if source.playing:source.stop()
  source.volume_db=-80.0
  return
 source.volume_db=BASE_DB+linear_to_db(maxf(.0001,gain*GAINS[mode]))
 if audible_output and not source.playing:source.play()

static func inside_market(p:Vector3)->bool:
 return p.x>=5.64 and p.x<=11.76 and p.z>=22.54 and p.z<=27.86

static func inside_shelter(p:Vector3)->bool:
 return inside_market(p) or (p.x>=6.08 and p.x<=12.72 and p.z>=30.63 and p.z<=35.97)

func inside_any_shelter(p:Vector3)->bool:
 return inside_shelter(p) or (civic_shelter.is_valid() and bool(civic_shelter.call(p)))

func classify_surface(p:Vector3)->String:
 if inside_any_shelter(p):return "interior"
 return "wet" if _weather.wetness>.42 else "dry"

func _footstep(actor:CharacterBody3D,source:AudioStreamPlayer3D,dt:float,other:bool)->void:
 var id:=actor.get_instance_id()
 if not _foot.has(id):
  _foot[id]={"last":actor.global_position,"distance":0.0,"cooldown":0.0,"variant":0}
 var data:Dictionary=_foot[id]
 var p:=actor.global_position
 var last:Vector3=data.last
 var d:=Vector2(p.x-last.x,p.z-last.z).length()
 data.last=p
 data.cooldown=maxf(0.0,float(data.cooldown)-dt)
 # Use position displacement rather than intent/velocity. Blocked walls do not click.
 # Discontinuities, airborne frames, stationary frame reset, no 'catch-up' sound.
 if not actor.is_on_floor() or d>.35 or d<dt*.16 or (other and p.distance_to(_avatar.global_position)>14.0):
  data.distance=0.0
  return
 var threshold:=.84 if d/dt>2.8 else .62
 data.distance=minf(float(data.distance)+d,threshold)
 if data.distance<threshold or data.cooldown>0.0:return
 data.distance=0.0
 data.cooldown=.235
 var surf:=classify_surface(p)
 var collection=DRY
 if surf=="wet":collection=WET
 elif surf=="interior":collection=INTERIOR
 var v:int=data.variant
 data.variant=(v+1)%collection.size()
 source.global_position=p+Vector3(0,.08,0)
 source.stream=collection[v]
 source.pitch_scale=[.95,1.04,1.0][v]
 source.volume_db=BASE_DB+linear_to_db(GAINS[mode])+(-4.0 if other else -1.0)
 if audible_output:source.play()
 if other:resident_steps+=1
 else:
  player_steps+=1
  surface_steps[surf]+=1

func _device_effect(stream:AudioStreamWAV)->void:
 if mode==0 or suspended or not is_instance_valid(_avatar):return
 _device.global_position=_avatar.global_position+Vector3(0,1.0,0)
 _device.volume_db=BASE_DB+linear_to_db(GAINS[mode])
 _device.stream=stream
 if audible_output:_device.play()

func play_purchase()->void:
 purchase_events+=1
 _device_effect(PURCHASE)

func play_scan()->void:
 scan_events+=1
 _device_effect(SCAN)

func _exit_tree()->void:
 _stop_all()
