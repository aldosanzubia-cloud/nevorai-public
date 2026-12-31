extends SceneTree
func _initialize():call_deferred("run")
func check(ok:bool,msg:String):
 if not ok:push_error(msg);quit(1);assert(ok,msg)
func run():
 var m=load("res://main.tscn").instantiate()
 root.add_child(m)
 for i in range(10):await physics_frame
 var event=m.meteorite
 var audio=m.audio
 check(event.supported and event.audio_policy==audio,"existing local sound policy")
 audio.set_mode(0,false)
 event.play_event_audio(event.rumble)
 check(event.sound_count==0 and not event.rumble.playing,"muted warning does not emit")
 event.shock_pending=true
 event.update_audio_gate()
 check(not event.shock_pending,"muting cancels delayed impact")
 audio.set_mode(1,false)
 event.play_event_audio(event.rumble)
 check(event.sound_count==1 and absf(event.rumble.volume_db+20)<.001 and not event.rumble.playing,"quiet mode logical emission, headless silent")
 event.shock_pending=true
 audio._notification(Node.NOTIFICATION_APPLICATION_FOCUS_OUT)
 event._notification(Node.NOTIFICATION_APPLICATION_FOCUS_OUT)
 check(not event.shock_pending and not event.rumble.playing and not event.shock.playing,"focus immediately cancels both and pending")
 event.play_event_audio(event.shock)
 check(event.sound_count==1,"suspended voice suppressed")
 audio._notification(Node.NOTIFICATION_APPLICATION_FOCUS_IN)
 event._notification(Node.NOTIFICATION_APPLICATION_FOCUS_IN)
 event.update_audio_gate()
 check(event.sound_count==1 and not event.shock_pending,"resume never replays")
 audio.set_mode(2,false)
 event.play_event_audio(event.shock)
 check(event.sound_count==2 and absf(event.shock.volume_db+13)<.001,"normal volume and logical sound event")
 audio.set_mode(0,false)
 event.update_audio_gate()
 check(not event.rumble.playing and not event.shock.playing,"mute cancels sources")
 print("PASS meteorite audio mode 0, quiet -20dB, normal -13dB, focus/suspend and no delayed replay; headless no physical audio output")
 quit(0)
