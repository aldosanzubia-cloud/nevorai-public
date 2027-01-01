extends SceneTree
## Tests the local warning voice's control contract using the real scene.
var checks:=0
var failures:=0
func _initialize():call_deferred("run")
func check(ok:bool,label:String)->void:
 checks+=1
 if not ok:failures+=1;push_error(label)
func run()->void:
 var m=load("res://main.tscn").instantiate()
 m.local_save_test_path="user://v34-ambulance-audio-"+str(Time.get_ticks_usec())+".save"
 root.add_child(m)
 for i in range(20):await physics_frame
 var van:Node=m.emergency.ambulance
 var model:Node=van.art
 var foley:Node=m.audio
 check(is_instance_valid(model.siren) and model.foley==foley,"one support voice wired to existing local sound")
 check(model.find_children("*","AudioStreamPlayer3D",true,false).size()==1 and model.siren.max_polyphony==1 and model.siren.max_distance==19.0,"bounded one local spatial warning voice")
 check(model.siren.stream.format==AudioStreamWAV.FORMAT_16_BITS and model.siren.stream.mix_rate==22050 and model.siren.stream.data.size()==52920 and model.siren.stream.loop_mode==AudioStreamWAV.LOOP_FORWARD,"original deterministic short nonmusical sound")
 check(not model.siren_active and not model.siren.playing and model.siren.volume_db==-80.0,"idle silent")
 var p:Vector2=m.emergency.CLINIC
 m.avatar.position=Vector3(p.x,m.expansion.ground_height(p.x,p.y)+.05,p.y)
 for i in range(15):await physics_frame
 check(m.emergency.dispatch().contains("recibida"),"accepted medical dispatch")
 var active:=false
 for i in range(100):
  await physics_frame
  if model.siren_active:active=true;break
 check(active and model.active and van.phase=="responding" and not model.siren.playing,"active motion warning intent in headless; no playback claim")
 var normal:float=model.siren.volume_db
 foley.set_mode(1,false)
 for i in range(3):await physics_frame
 check(model.siren_active and model.siren.volume_db<normal and model.siren.volume_db>-80.0,"soft local volume")
 foley.set_mode(0,false)
 for i in range(3):await physics_frame
 check(not model.siren_active and not model.siren.playing and model.siren.volume_db==-80.0,"silence mode")
 foley.set_mode(2,false)
 for i in range(3):await physics_frame
 check(model.siren_active,"resuming local sound during motion")
 model._notification(Node.NOTIFICATION_APPLICATION_FOCUS_OUT)
 check(model.audio_paused and not model.siren_active and model.siren.volume_db==-80.0,"immediate focus-out silence")
 for i in range(3):await physics_frame
 check(not model.siren_active,"cannot restart while unfocused")
 model._notification(Node.NOTIFICATION_APPLICATION_FOCUS_IN)
 for i in range(3):await physics_frame
 check(model.siren_active,"focused motion intent restores")
 var reached:=false
 for i in range(500):
  await physics_frame
  if van.phase=="waiting":reached=true;break
 check(reached,"arrived at intended road stop")
 for i in range(3):await physics_frame
 check(not model.siren_active and model.active and model.siren.volume_db==-80.0,"stationary beacon without siren")
 check(m.emergency.cancel().contains("cancelado"),"actual cancellation")
 var reversed:=false
 for i in range(500):
  await physics_frame
  if van.phase=="returning" and model.siren_active:reversed=true
  if van.phase=="idle":break
 check(reversed,"short reversing maneuver uses same warning")
 for i in range(3):await physics_frame
 check(van.phase=="idle" and not model.active and not model.siren_active and model.siren.volume_db==-80.0,"return to base silences warning and beacon")
 if failures==0:print("PASS ambulance audio: ",checks," local control checks; headless intent only, no playback/FPS claim")
 quit(1 if failures else 0)
