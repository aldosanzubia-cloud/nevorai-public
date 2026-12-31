extends SceneTree
## Synthetic schema-contract fixtures only. Files are generated into an explicit
## empty temporary directory selected by the test runner, never a player's save.
const S=preload("res://scripts/synthetic_state.gd")
const Local=preload("res://scripts/aurora_local_save.gd")
var folder:String
func save(d:Dictionary,n:String):
 var path=folder.path_join(n+".save")
 var s=S.new()
 assert(not FileAccess.file_exists(path))
 assert(s.validate_snapshot(d))
 assert(Local.new(path).commit(d,s.validate_snapshot))
func _initialize():
 var args:=OS.get_cmdline_user_args()
 assert(args.size()==1)
 folder=args[0]
 assert(DirAccess.dir_exists_absolute(folder))
 var s=S.new()
 var a=s.state.duplicate(true)
 a.schema_version=1
 for k in ["garden","discovery_receipt","resources"]:a.erase(k)
 save(a,"schema1")
 a.schema_version=2;a.discovery_receipt=null;a.resources={"lumina_seed":0}
 save(a,"schema2")
 save(s.state,"schema3")
 assert(s.work_action("wood",S.WOOD_POINT,true,true));save(s.state,"schema4")
 assert(s.health_exposure("player",150.0,.8,true,false));save(s.state,"schema5")
 print("PASS generated five synthetic schema1–5 fixtures")
 quit(0)
