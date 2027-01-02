extends SceneTree
var n:=0
func _initialize():call_deferred("run")
func check(ok:bool,msg:String):
 n+=1
 if not ok:push_error(msg);quit(1);assert(ok,msg)
func run():
 var m=load("res://main.tscn").instantiate()
 root.add_child(m)
 await physics_frame
 var w=m.weather
 w.set_process(false)
 var s:ProceduralSkyMaterial=m.district_environment.sky.sky_material
 check(s.sky_cover!=null,"actual sky cover attached")
 check(s.sky_cover.get_width()==512 and s.sky_cover.get_height()==256,"bounded texture")
 for quality in range(3):
  m.quality.set_mode(quality,false)
  for frame in range(781):
   var t:float=frame*.1
   w.apply_phase(t)
   var g:=smoothstep(10.,22.,fposmod(t,78.))*(1.-smoothstep(49.,66.,fposmod(t,78.)))
   check(s.sky_cover_modulate.is_equal_approx(Color(.70,.75,.82,.42).lerp(Color(.31,.35,.41,.66),g)),"cover hue and opacity")
   check(is_equal_approx(w._sun.light_energy,lerpf(1.35,.39,g)),"same sun")
   check(is_equal_approx(m.district_environment.ambient_light_energy,lerpf(.73,.90,g)),"same ambient")
   check(is_equal_approx(m.district_environment.fog_density,lerpf(.26,.38,g)),"same horizon fog")
   check(w._rain.amount<=380,"unchanged rain bound")
  check(s.sky_cover_modulate.is_equal_approx(Color(.70,.75,.82,.42)),"clear restoration")
 check(m.credits==180 and m.receipts==0,"economy unchanged")
 print("PASS cloud_gate ",n," weather/profile property assertions; no GPU raster")
 quit()
