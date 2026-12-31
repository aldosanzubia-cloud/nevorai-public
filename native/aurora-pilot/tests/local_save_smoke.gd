extends SceneTree
const State=preload("res://scripts/synthetic_state.gd")
var folder:=""
var path:=""
func _initialize():call_deferred("run")
func check(ok:bool,msg:String):
 if not ok:push_error(msg);quit(1);assert(ok,msg)
func write_invalid(p:String):
 var file:=FileAccess.open(p,FileAccess.WRITE)
 assert(file!=null);file.store_buffer(var_to_bytes({"magic":"wrong"}));file.close()
func frames(n:int):
 for i in range(n):await physics_frame
func run():
 folder="user://aurora_save_test_"+str(Time.get_ticks_usec())
 check(DirAccess.make_dir_recursive_absolute(folder)==OK,"test folder")
 path=folder+"/pilot.save"
 var s=State.new()
 s.enable_local_save(path)
 check(s.save_status=="Partida local nueva","initial save state")
 check(s.buy_scanner() and s.state.credits==65 and FileAccess.file_exists(path) and FileAccess.file_exists(path+".bak"),"durable mirrored scanner")
 check(s.resident_purchase(s.SAIR_ID,Vector2(4.15,24.68),true),"durable resident purchase")
 var snapshot=s.state.duplicate(true)
 var next=State.new()
 next.enable_local_save(path)
 check(next.state==snapshot and next.scanner_range()==7.0 and not next.buy_scanner(),"reload prevents duplicate scanner")
 check(not next.resident_purchase(next.SAIR_ID,Vector2(4.15,24.68),true),"reload prevents repeat resident debit")
 # A fresh scene loads return leg from the valid checkpoint, not from the web.
 var m=load("res://main.tscn").instantiate()
 m.local_save_test_path=path
 root.add_child(m)
 await frames(30)
 check(m.credits==65 and m.receipts==1 and m.resident.phase=="returning","scene restored state")
 check(m.resident.horizontal().distance_to(m.resident.HOME)>1.0,"return not teleported home")
 for i in range(450):
  await physics_frame
  if m.pilot_state.resident_snapshot().goal=="rest":break
 check(m.pilot_state.resident_snapshot().goal=="rest" and m.pilot_state.resident_snapshot().funds==27 and m.credits==65,"physical restored return")
 var saved:Dictionary=m.pilot_state.state.duplicate(true)
 root.remove_child(m);m.free()
 # Mirror recovery still has the latest committed scanner and resident state.
 write_invalid(path)
 var recovered=State.new()
 recovered.enable_local_save(path)
 check(recovered.state==saved and recovered.save_status=="Copia local recuperada","corrupt primary -> exact mirror")
 check(not recovered.buy_scanner(),"mirror prevents duplicate")
 write_invalid(path+".bak")
 var broken=State.new()
 broken.enable_local_save(path)
 check(broken.save_status=="Guardado dañado · conservado" and not broken.buy_scanner() and broken.state.credits==180,"preserve unreadable files, reject mutation")
 var bad=State.new()
 bad.enable_local_save(folder+"/missing/slot.save")
 check(not bad.buy_scanner() and bad.state.credits==180 and bad.state.revision==0,"write failure rejects transaction")
 var invalid=State.new().state.duplicate(true)
 invalid.credits=999
 check(not broken.validate_snapshot(invalid),"invalid economy rejected")
 for name in ["pilot.save","pilot.save.bak","pilot.save.tmp","pilot.save.bak.tmp"]:
  if FileAccess.file_exists(folder+"/"+name):DirAccess.remove_absolute(folder+"/"+name)
 DirAccess.remove_absolute(folder)
 print("PASS local save mirror: 180→65, one scanner, resident return physically resumed, corruption recovery and unwritable save rejects transaction")
 quit(0)
