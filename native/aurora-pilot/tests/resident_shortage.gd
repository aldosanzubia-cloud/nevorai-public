extends SceneTree
var m
func _initialize():call_deferred("run")
func expect(ok:bool,msg:String):
 if not ok:push_error(msg);quit(1);assert(ok,msg)
func run():
 m=load("res://main.tscn").instantiate();root.add_child(m)
 var n=m.resident;var store=m.pilot_state
 # Synthetic depleted municipal reserve (no live data).
 store.state.local_market_stock=0.0
 var arrived=false
 for i in range(600):
  await physics_frame
  if n.waiting_shortage:arrived=true;break
 expect(arrived and n.phase=="waiting" and n.is_on_floor(),"resident waits physically at market when reserve empty")
 expect(n.horizontal().distance_to(n.BUY_AT)<.16 and store.resident_snapshot().market_receipt==null,"no fictitious purchase")
 var before=JSON.stringify(store.state)
 for i in range(140):
  await physics_frame
  expect(before==JSON.stringify(store.state),"waiting/retry causes no state mutation")
 expect(n.phase=="waiting" and n.waiting_shortage,"resident does not falsely rest")
 # Synthetic reserve restored by fixture only, not a claimed autonomous replenishment.
 store.state.local_market_stock=80.0
 var done=false
 for i in range(600):
  await physics_frame
  if store.resident_snapshot().goal=="rest":done=true;break
 expect(done and store.resident_snapshot().market_receipt.paid==13 and store.resident_snapshot().supply==52,"real purchase only after stock made available")
 expect(m.credits==180 and m.receipts==0 and store.resident_snapshot().revision==2,"separate NPC ledger")
 print("PASS no stock → actual wait and retry → one receipt after synthetic restock → physically returned")
 quit(0)
