extends SceneTree
# Independent source-only smoke. No real device measurements.
var m
var host
var hz:=60
var n:=0
var failures:=0
var metres:=0.
var pth:="user://v69_independent_"+str(Time.get_ticks_usec())+".save"
var terrain_samples:=0
var max_mesh_delta:=0.
var tris:Array=[]
func _initialize():
 var a:=OS.get_cmdline_user_args()
 if not a.is_empty():hz=int(a[0])
 Engine.physics_ticks_per_second=hz
 call_deferred("run")
func ok(v:bool,msg:String):
 n+=1
 if not v:failures+=1;push_error(msg)
func tick(count:int=1):
 for i in range(count):await physics_frame
func flat(p:Vector3)->Vector2:return Vector2(p.x,p.z)
func touch(p:Vector2,pressed:bool,index:=31):
 var e:=InputEventScreenTouch.new();e.index=index;e.position=p;e.pressed=pressed;root.push_input(e,true)
func walk(target:Vector2):
 var h=m.touch_hud
 var anchor:Vector2=h.safe_rect.position+Vector2(.18,.84)*h.safe_rect.size
 var d0:=Vector2.ZERO
 touch(anchor,true)
 for j in range(30*hz):
  var delta:=target-flat(m.avatar.position)
  if delta.length()<.12:break
  var direction:=Vector3(delta.x,0,delta.y).rotated(Vector3.UP,-m.camera_rig.smoothed_yaw)
  var d:Vector2=flat(direction).normalized()*68.*h.scale_ui*clampf(delta.length()*1.55,.42,1.)
  var e:=InputEventScreenDrag.new();e.index=31;e.position=anchor+d;e.relative=d-d0;root.push_input(e,true);d0=d
  var prior:=flat(m.avatar.position)
  await tick()
  var moved:=prior.distance_to(flat(m.avatar.position))
  metres+=moved
  ok(m.move_id==31 and moved<.23 and m.recovery_count==0 and m.avatar.position.is_finite(),"actual screen joystick and no recovery")
 touch(anchor+d0,false);await tick(hz/2)
 ok(flat(m.avatar.position).distance_to(target)<.30 and m.avatar.is_on_floor() and m.move_id==-1,"destination "+str(target)+" at "+str(m.avatar.position))
func tap(b:Button):
 ok(b.visible and not b.disabled,"actual visible enabled button "+b.text)
 var centre:=b.get_global_rect().get_center()
 touch(centre,true,32);await tick();touch(centre,false,32);await tick(3)
func ray(a:Vector3,b:Vector3)->Dictionary:
 return m.world.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(a,b,1))
func geometry(h:Node3D):
 var data:Vector2i=Vector2i.ZERO
 for piece in h.get_children():
  if not piece is MeshInstance3D:continue
  for surf in range(piece.mesh.get_surface_count()):
   var arr=piece.mesh.surface_get_arrays(surf)
   var vv:PackedVector3Array=arr[Mesh.ARRAY_VERTEX]
   var ix:PackedInt32Array=arr[Mesh.ARRAY_INDEX] if arr[Mesh.ARRAY_INDEX]!=null else PackedInt32Array()
   if ix.is_empty():
    for i in vv.size():ix.append(i)
   data+=Vector2i(ix.size()/3,1)
   for i in range(0,ix.size(),3):
    var row:PackedVector3Array=PackedVector3Array([piece.to_global(vv[ix[i]]),piece.to_global(vv[ix[i+1]]),piece.to_global(vv[ix[i+2]])])
    tris.append(row)
    ok((row[1]-row[0]).cross(row[2]-row[0]).length()>.000001,"non-degenerate render triangle")
 ok(data==Vector2i(584,2),"actual building triangles/surfaces")
 ok(h.solid.get_child_count()==17,"actual shape count")
 for i in range(1,36):
  for j in range(1,24):
   var x=-16.+i/10.
   var z=4.1+j/10.
   compare(h,h.to_global(Vector3(x,1.4,z)))
 # Sample roof with separate mesh intersections and exact solid ray.
 for i in range(1,12):
  for j in range(1,12):
   var x=-22.+i*.5
   var z=2.3+j*.5
   # avoid non-solid decorative copper ridges above roof by starting below them.
   if absf(z-5.3)>.21:compare(h,h.to_global(Vector3(x,3.675,z)))
 print("Physical versus render ray samples ",terrain_samples," max height delta ",max_mesh_delta)
func compare(h:Node3D,start:Vector3):
 var hit:=ray(start,start-Vector3.UP*2.0)
 ok(not hit.is_empty() and hit.collider==h.solid,"solid hall/ramp "+str(start))
 var mesh_y:float=-INF
 for tri in tris:
  var r=Geometry3D.ray_intersects_triangle(start,Vector3.DOWN,tri[0],tri[1],tri[2])
  if r!=null:mesh_y=maxf(mesh_y,r.y)
 var delta:=absf(mesh_y-hit.position.y)
 max_mesh_delta=maxf(max_mesh_delta,delta);terrain_samples+=1
 ok(delta<.002,"physical/render matching "+str(start)+" hit "+str(hit.position.y)+" mesh "+str(mesh_y))
func budget(node:Node)->Vector2i:
 var d:=Vector2i.ZERO
 if node is MeshInstance3D and node.mesh!=null and node.is_visible_in_tree():
  for s in range(node.mesh.get_surface_count()):
   var a=node.mesh.surface_get_arrays(s)
   var ind=a[Mesh.ARRAY_INDEX]
   d+=Vector2i((ind.size() if ind!=null and not ind.is_empty() else a[Mesh.ARRAY_VERTEX].size())/3,1)
 for child in node.get_children():d+=budget(child)
 return d
func hall_target(local:Vector2)->Vector2:
 return flat(m.travel_hall.to_global(Vector3(local.x,0,local.y)))
func run():
 var fixture=load("res://scripts/synthetic_state.gd").new()
 fixture.enable_local_save(pth)
 ok(fixture.buy_scanner() and fixture.scan_echo(fixture.ECHO_ID,fixture.ECHO_POINT,true,true),"preexisting valid save")
 var startup:String=ProjectSettings.get_setting("application/run/main_scene")
 host=load(startup).instantiate();host.local_save_test_path=pth;root.add_child(host)
 await tick(hz)
 m=host.aurora;var h=m.travel_hall
 ok(host.mode=="aurora" and is_instance_valid(h) and m.travel_staff.size()==2,"actual application startup")
 var save:=FileAccess.get_file_as_bytes(pth);var bak:=FileAccess.get_file_as_bytes(pth+".bak");var ledger:Dictionary=m.pilot_state.state.duplicate(true)
 geometry(h)
 var hall_budget:=budget(h)
 var full_budget:=budget(m)
 var velaria_budget:=budget(m.world.get_node("VelariaMeadow"))
 var harvest_budget:=budget(m.harvest_house)
 ok(velaria_budget==Vector2i(2936,8),"exact velaria additive budget")
 var harvest_contacts:=0
 for disc in m.harvest_house.get_node("HarvestStaffContact").get_children():
  if disc.is_visible_in_tree():harvest_contacts+=1
 ok(harvest_budget==Vector2i(882+2720+36*harvest_contacts,7+harvest_contacts) and harvest_contacts<=2,"exact separately measured harvest house and far workers")
 var fauna_budget:=budget(m.fauna)
 var facade_budget:=budget(m.world.get_node("AuroraFacadeReliefV71"))
 var roof_budget:=budget(m.world.get_node("AuroraRoofIdentityV71"))
 var close_detail_budget:=budget(m.world.get_node("AuroraCivicFacadeDetail"))
 ok(close_detail_budget==Vector2i(1510,4),"exact separately measured central civic facade detail at default distance")
 var shuttle_budget:=budget(m.shuttle)
 var veg_budget:=budget(m.world.get_node("AuroraHorizonVegetation"))
 var transit_furniture_budget:=budget(m.world.get_node("AuroraTransitFurniture"))
 ok(veg_budget.x<=1500 and veg_budget.y<=3,"horizon vegetation separately bounded")
 ok(transit_furniture_budget.x<=1200 and transit_furniture_budget.y<=3,"transit furniture separately bounded")
 ok(shuttle_budget==Vector2i(m.shuttle.art.triangles,m.shuttle.art.surfaces) and shuttle_budget.x<1600 and shuttle_budget.y==6,"V73 exact separately measured shuttle geometry")
 print("Visible hall ",hall_budget," full ",full_budget," separately added fauna ",fauna_budget," facade ",facade_budget," roof ",roof_budget," vegetation ",veg_budget," civic close ",close_detail_budget," transit furniture ",transit_furniture_budget)
 ok(facade_budget==Vector2i(730,5) and roof_budget==Vector2i(822,4),"V71 new visual geometry exactly separate")
 ok(hall_budget==Vector2i(3304,6),"two far NPC geometry included")
 ok(full_budget-hall_budget-fauna_budget-facade_budget-roof_budget-shuttle_budget-veg_budget-close_detail_budget-velaria_budget-harvest_budget-transit_furniture_budget==Vector2i(69486,288),"exact previous geometry minus recorded echo (36 tris, one surface)")
 var people:Array=m.travel_staff.duplicate()
 ok(people[0].citizen_name=="Talia" and people[1].citizen_name=="Daren" and people[0].occupation!=people[1].occupation,"distinct roles")
 m.weather.set_process(false);m.weather.apply_phase(0.)
 # Existing autonomous Sair economy remains active throughout the route.
 # Real input from startup to hall with a separate northbound route.
 await walk(Vector2(0,flat(m.avatar.position).y));await walk(Vector2(0,9));await walk(Vector2(-9,9));await walk(Vector2(-12,2.8));await walk(hall_target(Vector2(-11.5,5.3)))
 ok(not h.covered(m.avatar.position) and not m.weather.inside_shelter_at(m.avatar.position) and m.nearby_travel_staff()==null,"outside ramp")
 await walk(hall_target(Vector2(-17.3,5.3)))
 ok(m.region_name()=="Interior · Estación de viajeros" and m.weather.inside_shelter_at(m.avatar.position),"real physical entry")
 for w in people:
  ok(w.travelled>1. and w.reached>=2 and w.person.is_on_floor(),"actual prior scheduled walking "+w.citizen_name)
  var z:float=4.72 if w.role_id==0 else 5.88
  await walk(hall_target(Vector2(w.person.position.x,z)))
  if not w.talk_ready():await walk(hall_target(Vector2(w.person.position.x,z)))
  ok(w.talk_ready() and w.duty=="Atiende visitante" and m.nearby_travel_staff()==w,"visitor reaction")
  if w.role_id==1:
   m.weather.apply_phase(34.);await tick(hz/3)
  var old:int=w.greetings
  var state_before:Dictionary=m.pilot_state.state.duplicate(true)
  var bytes_before:=FileAccess.get_file_as_bytes(pth)
  await tap(m.talk_btn)
  ok(w.greetings==old+1 and w.citizen_name in m.dialogue_label.text,"touch conversation")
  if w.role_id==1:ok("Tormenta eléctrica" in m.dialogue_label.text,"dialogue reflects storm")
  ok(state_before==m.pilot_state.state and bytes_before==FileAccess.get_file_as_bytes(pth),"no talk economy/save mutation")
  await walk(hall_target(Vector2(-17.3,5.3)))
 m.weather.apply_phase(34.);await tick(hz*2)
 ok(m.weather.inside_shelter_at(m.avatar.position),"storm actual physical shelter")
 for w in people:ok(w.duty in ["Atiende visitante","Atención bajo techo"],"staff storm reaction "+w.citizen_name)
 m.weather.apply_phase(0.)
 await walk(hall_target(Vector2(-11.5,5.3)));await walk(Vector2(-12,2.8));await walk(Vector2(-9,9));await walk(Vector2(0,9));await walk(Vector2(0,26));await walk(Vector2(-2,26))
 print("Arena readiness ",m.arena_entry_ready()," offer ",m.offer_btn.text," visible ",m.offer_btn.visible," incursion ",m.incursion.phase)
 ok(m.arena_entry_ready() and m.offer_btn.visible and m.offer_btn.text=="Entrar a arena","existing arena entry remains accessible")
 if m.arena_entry_ready() and m.offer_btn.visible and m.offer_btn.text=="Entrar a arena":
  var original:int=host.aurora.get_instance_id()
  var arena_state:Dictionary=m.pilot_state.state.duplicate(true)
  var arena_save:=FileAccess.get_file_as_bytes(pth)
  var arena_bak:=FileAccess.get_file_as_bytes(pth+".bak")
  await tap(m.offer_btn)
  for _j in range(hz*4):
   if host.mode=="arena":break
   await process_frame
  ok(host.mode=="arena","actual old arena enters")
  if host.mode=="arena":
   await tick(5)
   await tap(host.arena.hud.btn_return_aurora)
   for _j in range(hz*4):
    if host.mode=="aurora":break
    await process_frame
   ok(host.mode=="aurora" and host.aurora.get_instance_id()==original and h.is_inside_tree(),"old actual arena returns exact city and hall")
   ok(arena_state==m.pilot_state.state and arena_save==FileAccess.get_file_as_bytes(pth) and arena_bak==FileAccess.get_file_as_bytes(pth+".bak"),"arena saves and ledger byte-identical")
 var after:Dictionary=m.pilot_state.state
 for key in ledger:
  if key not in ["residents","local_market_stock"]:ok(ledger[key]==after.get(key),"unchanged non-Sair state key "+str(key))
 var old_sair:Dictionary=ledger.residents[fixture.SAIR_ID]
 var new_sair:Dictionary=after.residents[fixture.SAIR_ID]
 ok(old_sair.goal=="market" and new_sair.goal=="rest" and new_sair.market_receipt.paid==13 and new_sair.funds==27 and new_sair.supply==52 and absf(after.local_market_stock-(80.-.01625))<.000001,"existing Sair autonomous transaction preserved, no hall debit")
 ok(not save.is_empty() and not bak.is_empty(),"original preexisting fixture save+backup present")
 print("PASS V69 independent " if failures==0 else "FAIL V69 independent ",hz,"Hz ",n," checks ",metres,"m actual touch; Talia ",people[0].travelled,"m Daren ",people[1].travelled,"m")
 root.remove_child(host);host.free()
 for suffix in ["",".bak"]:DirAccess.remove_absolute(pth+suffix)
 quit(0 if failures==0 else 1)
