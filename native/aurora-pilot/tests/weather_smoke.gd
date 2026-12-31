extends SceneTree
var m
func _initialize():call_deferred("run")
func expect(ok:bool,msg:String):
 if not ok:push_error(msg);quit(1);assert(ok,msg)
func wait_frames(n:int):
 for i in range(n):await physics_frame
func walk_until(action:String,condition:Callable):
 Input.action_press(action)
 var hit:=false
 for i in range(180):
  await physics_frame
  if condition.call():hit=true;break
 Input.action_release(action)
 await wait_frames(16)
 expect(hit,"physical route: "+action)
func run():
 m=load("res://main.tscn").instantiate()
 root.add_child(m)
 await wait_frames(25)
 m.quality.set_mode(2,false) # Alto restores exact V3 weather knobs.
 var w=m.weather
 expect(w.surface_count()>=2,"actual exterior paved mesh surfaces targeted")
 w.set_process(false)
 w.apply_phase(0)
 expect(w.weather_name=="Despejado" and w.rain_strength==0.0 and not w._rain.emitting,"clear dry exterior")
 var cnt:int=w.surface_count()
 for row in w._surfaces:
  expect(is_equal_approx(row.mat.roughness,row.dry_rough),"dry material unchanged")
 w.apply_phase(36)
 expect(w.rain_strength>.95 and w.wetness>.95 and w._rain.emitting and w._rain.visible,"storm exterior visible emitter")
 expect(w._rain.amount==380 and w._rain.fixed_fps==30,"bounded particles")
 expect(w._sun.light_energy<.5 and w._warm.light_energy>1.35,"weather-responsive sunlight and warm market light")
 for row in w._surfaces:
  expect(row.mat.roughness<.36 and row.mat.albedo_color.r<row.dry_color.r*.65,"darkened and slicker exterior")
 await walk_until("forward",func():return m.inside_market())
 w._process(0.0)
 expect(m.inside_market() and not w._rain.visible and not w._rain.emitting,"physical market entry suppresses local weather effects")
 expect(m.credits==180 and m.receipts==0,"weather never charges player")
 await walk_until("back",func():return m.avatar.position.x<4.9)
 w._process(0.0)
 expect(not m.inside_market() and w._rain.visible and w._rain.emitting,"weather exterior resumes")
 w.apply_phase(63)
 expect(w.rain_strength==0.0 and w.wetness>.35 and not w._rain.visible,"surface moisture persists after rain")
 w.apply_phase(78)
 expect(w.rain_strength==0.0 and w.wetness==0.0 and is_equal_approx(w._sun.light_energy,1.35),"loop restores clear lighting")
 for row in w._surfaces:
  expect(is_equal_approx(row.mat.roughness,row.dry_rough) and row.mat.albedo_color==row.dry_color,"restores original surfaces")
 expect(m.avatar.is_on_floor() and m.credits==180 and m.receipts==0,"floor and state remain intact")
 # Actual scene process ticks, not merely direct phase setters.
 w.elapsed=0.0
 w.set_process(true)
 for i in range(2400):await process_frame
 expect(w.elapsed>=39.5 and w.elapsed<=40.6 and w.rain_strength>.95 and w._rain.emitting,"automatic scene clock reaches storm")
 for i in range(2340):await process_frame
 expect(w.elapsed>=0.0 and w.elapsed<2.0 and w.rain_strength==0.0 and w.wetness==0.0,"actual scene clock wraps and restores clear")
 expect(m.credits==180 and m.receipts==0,"automatically cycled weather leaves player untouched")
 print("PASS 78s clear→rain→dry loop; ",cnt," exterior materials (roughness captured dry→.35→captured dry), 380 particles at 30Hz, warm interior contrast, real door shelter/exit, player state unchanged")
 quit(0)
