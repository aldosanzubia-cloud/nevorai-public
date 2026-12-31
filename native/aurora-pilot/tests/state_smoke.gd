extends SceneTree
const State=preload("res://scripts/synthetic_state.gd")
func _initialize():
 var s=State.new()
 assert(s.state.credits==180 and s.scanner_range()==3.8)
 assert(s.buy_scanner())
 assert(s.state.credits==65 and s.scanner_range()==7.0 and s.state.xp==0 and s.state.gear==["scanner"] and s.state.revision==1)
 var prior=JSON.stringify(s.state)
 assert(not s.buy_scanner())
 assert(prior==JSON.stringify(s.state))
 print("NATIVE SYNTHETIC SCANNER PARITY PASS 180→65 range3.8→7.0, duplicate blocked.")
 quit()
