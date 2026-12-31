extends SceneTree
var m
func _initialize():call_deferred("run")
func require(ok:bool,msg:String)->void:
 if not ok:push_error(msg);quit(1);assert(ok,msg)
func ticks(n:int)->void:
 for i in range(n):await process_frame
func walk_until(action:String,condition:Callable)->void:
 Input.action_press(action)
 var hit:=false
 for i in range(220):
  await physics_frame
  if condition.call():hit=true;break
 Input.action_release(action)
 for i in range(15):await physics_frame
 require(hit,"physical route "+action)
func phase_reset(w:Node,t:float)->void:
 w.elapsed=t
 w._last_storm_time=-1.0
 w.apply_phase(t)
 await ticks(2)
func run()->void:
 m=load("res://main.tscn").instantiate()
 root.add_child(m)
 await ticks(25)
 var w:Node=m.weather
 var a:Node=m.audio
 require(is_instance_valid(w._bolt) and is_instance_valid(w._thunder_voice),"actual scene configures lightning and thunder")
 require(a.get_child_count()==5 and w._thunder_voice.max_polyphony==1,"five original foley voices plus one bounded thunder voice")
 require(not w._bolt.visible and not w._thunder_voice.playing,"clear scene silent")
 var stream:AudioStreamWAV=w._thunder_voice.stream
 var other:AudioStreamWAV=w.make_thunder_stream()
 require(stream.data==other.data and stream.mix_rate==22050 and stream.get_length()>1.79 and stream.get_length()<1.81 and not stream.stereo,"deterministic original mono thunder")
 var peak:=0
 var energy:=0.0
 for i in range(0,stream.data.size(),2):
  var v:=stream.data.decode_s16(i)
  peak=maxi(peak,absi(v))
  energy+=float(v)*float(v)
 require(peak>1000 and peak<22000 and energy>10000.0 and stream.data.decode_s16(0)==0 and stream.data.decode_s16(stream.data.size()-2)==0,"bounded nonzero waveform, zero endpoints")
 for mode in [0,1,2]:
  m.quality.set_mode(mode,false)
  a.set_mode(2,false)
  await phase_reset(w,29.7)
  require(w.weather_name=="Tormenta eléctrica" and w.rain_strength>.95,"weather phase electricity without changed rain")
  var events:int=w._thunder_event_count
  var sounds:int=w._thunder_sound_count
  var changed:=0
  var pulse:=0.0
  var peak_alpha:=0.0
  for i in range(100):
   await process_frame
   if w._bolt.visible:
    changed+=1
    require(w._thunder_triangles==22 and w._bolt.mesh.get_surface_count()==1 and w._bolt.cast_shadow==GeometryInstance3D.SHADOW_CASTING_SETTING_OFF,"one low cost branching sky mesh")
    require(w._bolt.global_position.distance_to(m.avatar.global_position)>35.0,"bolt out beyond sidewalks, not on player")
    peak_alpha=maxf(peak_alpha,w._bolt_material.albedo_color.a)
   pulse=maxf(pulse,w._light_pulse)
  require(w._thunder_event_count==events+1 and w._thunder_sound_count==sounds+1,"one delayed event per actual crossing")
  require(changed>15 and changed<35 and peak_alpha<=.821 and not w._bolt.visible and w._light_pulse==0,"single smooth bounded reveal and fade")
  require(pulse<=.11001 and (pulse==0.0 if mode==0 else pulse>.08),"quality-sensitive limited scene light pulse")
  print("Mode ",mode," visible samples ",changed," peak light addition ",pulse)
 # enter from real scene spawn, same original physical door
 await walk_until("forward",func():return m.inside_market())
 await phase_reset(w,42.7)
 var prior:int=w._thunder_event_count
 var old_sounds:int=w._thunder_sound_count
 for i in range(90):
  await process_frame
  require(not w._bolt.visible and w._light_pulse==0.0 and not w._rain.visible,"indoor shelter suppresses local strike visuals")
 require(w._thunder_event_count==prior+1 and w._thunder_sound_count==old_sounds+1 and w._thunder_gain<=-26.0,"muted-distance indoor rumble")
 await walk_until("back",func():return m.avatar.position.x<4.9)
 # Mute audio, do not kill visual lightning.
 a.set_mode(0,false)
 await phase_reset(w,29.7)
 prior=w._thunder_event_count
 old_sounds=w._thunder_sound_count
 await ticks(50)
 require(w._thunder_event_count==prior+1 and w._thunder_sound_count==old_sounds and w._thunder_voice.volume_db==-80.0,"mute respected")
 a.set_mode(2,false)
 # Background cancels live effect; resume skips stale event.
 await phase_reset(w,42.9)
 for i in range(11):await process_frame
 a._notification(Node.NOTIFICATION_APPLICATION_FOCUS_OUT)
 w._notification(Node.NOTIFICATION_APPLICATION_FOCUS_OUT)
 require(not w._bolt.visible and w._thunder_pending<0.0 and not w._thunder_voice.playing,"notification immediately cancels voice before render callbacks")
 await ticks(3)
 require(not w._bolt.visible and w._light_pulse==0 and w._thunder_pending<0.0,"focus cancels and restores light")
 a._notification(Node.NOTIFICATION_APPLICATION_FOCUS_IN)
 w._notification(Node.NOTIFICATION_APPLICATION_FOCUS_IN)
 prior=w._thunder_event_count
 await ticks(60)
 require(w._thunder_event_count==prior,"no replay on resume")
 await phase_reset(w,77.9)
 await ticks(20)
 require(w.elapsed<1.0 and w.weather_name=="Despejado" and not w._bolt.visible and w.rain_strength==0.0 and is_equal_approx(w._sun.light_energy,1.35),"loop restores original clear scene")
 require(m.credits==180 and m.receipts==0 and m.recovery_count==0,"no charge/camera movement/recovery")
 print("PASS bounded two electrical-storm discharges, deterministic original PCM, mode/indoor/mute/focus/wrap gates; no hardware measurements")
 quit(0)
