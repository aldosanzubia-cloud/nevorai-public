extends SceneTree
var m
func _initialize():call_deferred("run")
func expect(ok:bool,msg:String):
 if not ok:push_error(msg);quit(1);assert(ok,msg)
func close(a:float,b:float)->bool:return absf(a-b)<.0005
func run():
 m=load("res://main.tscn").instantiate()
 root.add_child(m)
 for i in range(25):await physics_frame
 expect(m.shell_loaded and m.context_loaded and m.market_art_loaded,"actual GLB and selected context loaded")
 var ctx=m.world.get_node("OriginalWorldContext")
 expect(ctx.removed_market_faces==160,"exact obsolete furniture and ceiling faces replaced")
 var art=m.world.get_node("AuthoredMarketInterior")
 expect(art.find_children("*","CollisionObject3D",true,false).is_empty(),"new art is render-only")
 var expected:Dictionary={
 "Aurora_Counter":[Vector3(8.75,m.FLOOR_Y,22.7),Vector3(10.85,m.FLOOR_Y+1.46,23.45)],
 "Aurora_Rack_North":[Vector3(11.15,m.FLOOR_Y,23.02),Vector3(11.66,m.FLOOR_Y+1.72,24.68)],
 "Aurora_Rack_South":[Vector3(11.15,m.FLOOR_Y,26),Vector3(11.66,m.FLOOR_Y+1.72,27.42)],
 "Aurora_Overhead":[Vector3(6.67,3.10,25.07),Vector3(10.88,m.FLOOR_Y+3.10,25.33)]}
 var triangles:=0
 var primitives:=0
 for name in expected:
  var part=art.find_child(name,true,false)
  expect(part is MeshInstance3D and part.mesh!=null,"imported named mesh "+name)
  var bb:AABB=part.global_transform*part.get_aabb()
  for axis in range(3):
   expect(bb.position[axis]>=expected[name][0][axis]-.002 and bb.end[axis]<=expected[name][1][axis]+.002,"exact visual envelope "+name+" "+str(bb))
  for i in range(part.mesh.get_surface_count()):
   primitives+=1
   var ar=part.mesh.surface_get_arrays(i)
   var idx:PackedInt32Array=ar[Mesh.ARRAY_INDEX]
   var vertices:PackedVector3Array=ar[Mesh.ARRAY_VERTEX]
   triangles+=int((idx.size() if idx.size()>0 else vertices.size())/3)
 expect(triangles==4834 and primitives==26,"measurable triangle and material primitive budget")
 var bindings={"counter":[Vector3(9.8,m.FLOOR_Y+.53,23.075),Vector3(2.10,1.06,.75)],"rack_north":[Vector3(11.405,m.FLOOR_Y+.86,23.85),Vector3(.51,1.72,1.66)],"rack_south":[Vector3(11.405,m.FLOOR_Y+.86,26.71),Vector3(.51,1.72,1.42)]}
 for name in bindings:
  var body=m.world.get_node(name)
  var shape:BoxShape3D=body.get_child(0).shape
  expect(body.position.distance_to(bindings[name][0])<.002 and shape.size.distance_to(bindings[name][1])<.002,"unchanged original collider "+name)
 expect(m.market_walls.size()==8 and m.weather.surface_count()==3 and m.avatar.is_on_floor() and m.credits==180,"original walls, exterior weather, avatar and synthetic wallet intact")
 Input.action_press("forward")
 for i in range(160):
  await physics_frame
  if m.trade_range():break
 Input.action_release("forward")
 for i in range(18):await physics_frame
 expect(m.trade_range() and m.walked_inside,"physical door entry reaches original cashier")
 expect(m.open_trade() and m.confirm_trade() and m.credits==65 and not m.confirm_trade(),"one old-market scanner receipt and no duplicate")
 Input.action_press("back")
 for i in range(150):
  await physics_frame
  if m.avatar.position.x<4.9:break
 Input.action_release("back")
 for i in range(15):await physics_frame
 expect(m.walked_exit and m.avatar.is_on_floor(),"physical exit from authored interior")
 print("PASS 4 authored GLB meshes: ",triangles," tris / ",primitives," primitives; replaced exactly 160 old faces, no new colliders, exact envelopes, real route 180→65/one receipt and exit, exterior weather intact")
 quit(0)
