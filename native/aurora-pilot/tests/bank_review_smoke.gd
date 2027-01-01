extends SceneTree
## Adversarial fixture for bank access and stale quote. No real records.
var m
var assertions:=0
var failures:=0
func _initialize(): call_deferred("run")
func check(ok:bool,what:String):
 assertions+=1
 if not ok:
  failures+=1
  push_error(what)
func frames(n:int):
 for i in n:await physics_frame
func move_to(p:Vector2):
 m.avatar.position=Vector3(p.x,m.expansion.ground_height(p.x,p.y)+0.18,p.y)
 m.avatar.velocity=Vector3.ZERO
 await frames(45)
func input_touch(id:int,pt:Vector2,pressed:bool):
 var ev:=InputEventScreenTouch.new()
 ev.index=id;ev.position=pt;ev.pressed=pressed
 m.get_viewport().push_input(ev,true)
func tap(id:int,b:Button):
 var pt=b.get_global_rect().get_center()
 input_touch(id,pt,true);input_touch(id,pt,false)
func run():
 m=load("res://main.tscn").instantiate()
 m.local_save_test_path="user://bank_review_%s.save"%Time.get_ticks_usec()
 root.add_child(m)
 await frames(45)
 var st=m.pilot_state
 var initial=st.state.duplicate(true)
 var found_ramp=m.bank.branch_host.get_node("BankEntryRamp").get_child(0).shape
 var faces:PackedVector3Array=found_ramp.get_faces()
 var mesh_arrays:Array=m.bank.structure_mesh.mesh.surface_get_arrays(0)
 var vertices:PackedVector3Array=mesh_arrays[Mesh.ARRAY_VERTEX]
 var normals:PackedVector3Array=mesh_arrays[Mesh.ARRAY_NORMAL]
 check(faces.size()==6 and vertices.size()==324,"exact ramp collider/structure budget")
 var ramp_start:=vertices.size()-36
 # Compare triangle vertices as a set, allowing visually equivalent diagonal.
 for vertex in faces:
  var match_top:=false
  for index in range(ramp_start,ramp_start+6):
   if vertices[index].distance_to(vertex)<0.00001:match_top=true
  check(match_top,"visible ramp top shares collision corner "+str(vertex))
 var n:Vector3=(faces[2]-faces[0]).cross(faces[1]-faces[0]).normalized()
 if n.y<0:n=-n
 for index in range(ramp_start,ramp_start+6):
  check(normals[index].distance_to(n)<0.0001,"ramp upward sloped normal")
 for p:Vector2 in [Vector2(7.35,10.90),Vector2(7.35,15.10),Vector2(9.25,13.0)]:
  await move_to(p)
  check(m.avatar.is_on_floor(),"grounded test position "+str(p))
  check(not m.bank.branch_ready() and not m.bank.talk_ready(),"outside solid bank wall must not expose access "+str(p))
  check(not m.bank.request_transfer("deposit",10,0,st.state.revision).ok,"outside transfer rejected "+str(p))
  check(st.bank_snapshot().balance==0 and st.state.credits==180,"wallet untouched")
 await move_to(Vector2(6.2,13))
 check(m.bank.branch_ready() and m.bank.talk_ready(),"customer side legitimate service")
 tap(1,m.offer_btn)
 await frames(2)
 check(m.bank_ui.opened,"open from actual offer button")
 tap(2,m.bank_ui.amount_buttons[2])
 check(m.bank_ui.pending_amount==50,"selection only")
 var held=m.bank_ui.confirm_button.get_global_rect().get_center()
 input_touch(3,held,true)
 var prior_rev:int=st.state.revision
 check(st.buy_scanner(),"fixture external wallet change")
 check(not m.bank.request_transfer("deposit",50,0,prior_rev).ok,"old revision rejected before refresh")
 await frames(2)
 check(m.bank_ui.pending_amount==0 and m.bank_ui.confirm_button.disabled,"quote cleared on revision change")
 check(m.bank_ui.last_snapshot.wallet==65,"balance refreshed")
 input_touch(3,held,false)
 check(st.state.credits==65 and st.bank_snapshot().balance==0,"old held confirm ignored")
 tap(4,m.bank_ui.amount_buttons[1]);tap(5,m.bank_ui.confirm_button)
 check(st.state.credits==40 and st.bank_snapshot().balance==25,"fresh confirm exact")
 # Genuine generated receipts can validate; fabricated history cannot.
 check(st.validate_snapshot(st.state),"genuine schema12 valid")
 var forged:Dictionary=st.state.duplicate(true)
 forged.log[0].text="Depositaste 24 Vélix en el Banco de Aurora."
 check(not st.validate_snapshot(forged),"mismatched receipt amount rejected")
 forged=st.state.duplicate(true)
 forged.log[0].text="Retiraste 25 Vélix del Banco de Aurora."
 check(not st.validate_snapshot(forged),"withdraw-before-deposit rejected")
 forged=st.state.duplicate(true)
 forged.log[0].text="Depositaste 025 Vélix en el Banco de Aurora."
 check(not st.validate_snapshot(forged),"noncanonical amount rejected")
 forged=st.state.duplicate(true)
 forged.log[0].text="Depositaste 9223372036854775807 Vélix en el Banco de Aurora."
 check(not st.validate_snapshot(forged),"oversized amount rejected")
 # Closing on lost physical proximity discards pending.
 tap(6,m.bank_ui.amount_buttons[0])
 await move_to(Vector2(7.35,10.90))
 check(not m.bank_ui.opened and m.bank_ui.pending_amount==0,"lost access closes modal")
 check(st.state.credits==40 and st.bank_snapshot().balance==25,"no further transfer")
 print("BANK REVIEW ",assertions," checks; ",failures," failures")
 root.remove_child(m);m.free()
 quit(1 if failures else 0)
