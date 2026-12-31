extends SceneTree
var m
func _initialize():call_deferred("run")
func expect(ok:bool,msg:String):
 if not ok:push_error(msg);quit(1);assert(ok,msg)
func run():
 m=load("res://main.tscn").instantiate();root.add_child(m)
 await physics_frame
 var n=m.resident
 var state=m.pilot_state
 expect(n.art_loaded,"actual Sair authored GLB and clips")
 expect(not m.talk_to_resident(),"far dialogue denied")
 expect(not state.resident_purchase(n.ID,n.horizontal(),true),"far purchase denied")
 var last:Vector2=n.horizontal()
 var path:=0.0
 var arrived:=false
 var maxstep:=0.0
 for i in range(600):
  await physics_frame
  var pos:Vector2=n.horizontal()
  var step:=pos.distance_to(last);maxstep=maxf(maxstep,step);path+=step;last=pos
  var r:Dictionary=state.resident_snapshot()
  if r.market_receipt!=null:
   expect(r.market_receipt.paid==13 and r.market_receipt.provisions==52 and r.funds==27 and r.supply==52,"own funds/provisions parity")
   expect(absf(state.state.local_market_stock-79.98375)<.00000001,"normalized municipal reserve parity")
   expect(Vector2(r.market_receipt.x,r.market_receipt.z).distance_to(Vector2(4.15,25.2))<=1.0 and path>2.9,"actual market arrival, not teleport")
   expect(m.credits==180 and m.gear.is_empty() and m.receipts==0,"player unchanged")
   arrived=true
   break
  expect(r.funds==40 and r.supply==0 and state.state.local_market_stock==80.0,"no early charge")
 expect(arrived and maxstep<.07,"bounded physical resident route")
 expect(n.talk_ready(),"near real resident interaction")
 m.talk_btn.pressed.emit()
 expect("52" in m.dialogue_label.text and state.resident_snapshot().met,"contextual Spanish dialogue, met memory")
 expect(not state.resident_purchase(n.ID,n.horizontal(),true),"duplicate resident debit refused")
 var returned:=false
 for i in range(600):
  await physics_frame
  var pos:Vector2=n.horizontal()
  maxstep=maxf(maxstep,pos.distance_to(last));last=pos
  if state.resident_snapshot().goal=="rest":returned=true;break
 expect(returned and n.horizontal().distance_to(n.HOME)<.2 and maxstep<.07,"physical return")
 expect(state.resident_snapshot().funds==27 and state.resident_snapshot().supply==52 and state.resident_snapshot().revision==2,"one receipt and one return")
 expect(not m.talk_to_resident() and m.credits==180,"far dialogue denied; player untouched")
 print("PASS Sair actual physical street→market→return, 13 own funds/52 supplies/.01625 reserve, Spanish memory, scanner unchanged, maxstep ",maxstep)
 quit(0)
