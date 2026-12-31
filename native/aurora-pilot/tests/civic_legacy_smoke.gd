extends SceneTree
const S=preload("res://scripts/synthetic_state.gd")
func _initialize():
 var args:=OS.get_cmdline_user_args()
 assert(not args.is_empty())
 for i in range(args.size()):
  var source:String=args[i]
  var path:="user://civic_legacy_"+str(i)+".save"
  var bytes:=FileAccess.get_file_as_bytes(source)
  assert(not bytes.is_empty())
  var f:=FileAccess.open(path,FileAccess.WRITE)
  f.store_buffer(bytes);f.close()
  var s=S.new()
  s.enable_local_save(path)
  assert(s.save_status=="Partida local recuperada")
  assert(FileAccess.get_file_as_bytes(path)==bytes)
  assert(not s.state.has("civic"))
  var old:Dictionary=s.state.duplicate(true)
  assert(s.civic_activate("oren",S.CIVIC_SOURCE,S.CIVIC_SOURCE,true,true))
  assert(s.state.schema_version==6)
  for k in old:
   if k!="schema_version":assert(old[k]==s.state[k])
  var exact:Dictionary=s.state.duplicate(true)
  var persisted:=FileAccess.get_file_as_bytes(path)
  var resumed=S.new()
  resumed.enable_local_save(path)
  assert(resumed.state==exact and FileAccess.get_file_as_bytes(path)==persisted)
  for suffix in ["",".bak"]:DirAccess.remove_absolute(path+suffix)
 print("PASS ",args.size()," historical saves; old bytes unchanged on load, exact prior ledgers at activation, reload")
 quit()
