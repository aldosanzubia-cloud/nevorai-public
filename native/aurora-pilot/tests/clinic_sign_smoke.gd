extends SceneTree
func _initialize():call_deferred("run")
func check(ok:bool,msg:String):
 if not ok:push_error(msg);quit(1);assert(ok,msg)
func run():
 var m=load("res://main.tscn").instantiate();root.add_child(m)
 for i in range(30):await physics_frame
 var shell=m.world.get_node("AuroraClinic")
 var sign:Label3D=shell.get_node("ClinicFacadeSign")
 check(sign.text=="CLÍNICA DE LÚMINA" and sign.billboard==BaseMaterial3D.BILLBOARD_DISABLED and sign.global_basis.z.dot(Vector3.LEFT)>.9999 and not sign.no_depth_test,"attached readable west-facing real lettering")
 check(sign.global_position.distance_to(Vector3(5.067,2.8658549304,33.3))<.00001 and is_equal_approx(sign.pixel_size,.0021),"front of actual fascia, reduced physical text scale")
 var count:=0
 for n in m.world.find_children("*","Label3D",true,false):
  if n.text=="CLÍNICA DE LÚMINA":count+=1
 check(count==1,"old floating billboard removed")
 m.district_lod.update(Vector3(-24,1,0),Vector3(-24,1,0),0)
 check(sign.get_parent()==shell and sign.is_visible_in_tree(),"remains attached when LOD changes")
 print("PASS clinic facade lettering westward, attached to authored shell, scale .0021 vs .0045; no floating duplicate")
 quit()
