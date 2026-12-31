extends SceneTree
var m
func _initialize():call_deferred("run")
func frames(n:int):
 for i in range(n):await physics_frame
func check(ok:bool,msg:String):
 if not ok:push_error(msg);quit(1);assert(ok,msg)
func run():
 m=load("res://main.tscn").instantiate();root.add_child(m)
 await frames(30)
 check(m.hero_loaded and m.locomotion_clip=="Idle" and m.body_speed<.12,"authored rig initially idle")
 # Side motion avoids door; next forward motion hits actual wall.
 Input.action_press("right")
 for i in range(120):
  await physics_frame
  if m.avatar.position.z>27.4:break
 Input.action_release("right");await frames(15)
 check(m.avatar.position.z>27.2,"wall-test alignment")
 Input.action_press("forward")
 await frames(30)
 var seen_motion:bool=m.avatar.position.x>3.8
 await frames(55)
 check(seen_motion and m.avatar.position.x<5.3 and m.body_speed<.12 and m.locomotion_clip=="Idle","wall blocks motion and cadence returns to idle")
 Input.action_release("forward");await frames(15)
 # Move in reverse; at first moving step body does not snap a half turn.
 var old_heading:float=m.body_visual.rotation.y
 Input.action_press("back")
 await frames(2)
 var turn:=absf(wrapf(m.body_visual.rotation.y-old_heading,-PI,PI))
 check(turn<1.5,"first reverse turn bounded, no half-turn snap")
 await frames(25)
 check(m.body_speed>2.9 and m.locomotion_clip=="Jog_Fwd" and m.animation_player.speed_scale>=.55 and m.animation_player.speed_scale<=1.25,"actual gait and bounded playback rate")
 Input.action_release("back");await frames(30)
 check(m.body_speed<.12 and m.locomotion_clip=="Idle","stop physically settles")
 print("PASS authored locomotion: actual displacement/collision idle, smoothed reverse heading, bounded playback speed, stable stop")
 quit(0)
