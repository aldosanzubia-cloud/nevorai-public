extends SceneTree
# Synthetic distance tests check actual imported mesh identity; the physical
# route below drives the real avatar, camera and game update without teleport.
var m
func _initialize():call_deferred("run")
func expect(ok:bool,msg:String)->void:
 if not ok:push_error(msg);quit(1);assert(ok,msg)
func frames(n:int):
 for i in range(n):await physics_frame
func mesh_indices(mesh:Mesh)->int:
 var n:=0
 for i in range(mesh.get_surface_count()):
  var ar:Array=mesh.surface_get_arrays(i)
  n+=(ar[Mesh.ARRAY_INDEX].size() if ar[Mesh.ARRAY_INDEX]!=null and ar[Mesh.ARRAY_INDEX].size()>0 else ar[Mesh.ARRAY_VERTEX].size())/3
 return n
func collider_signature()->Array:
 var result:Array=[]
 for n in m.world.find_children("*","CollisionShape3D",true,false):
  if n.get_parent() is StaticBody3D:
   result.append([str(n.get_path()),n.global_transform,n.shape.get_instance_id()])
 return result
func selected_counts(row:Dictionary)->Vector2i:
 var mesh:Mesh=row.node.mesh
 return Vector2i(mesh_indices(mesh),mesh.get_surface_count())
func run():
 m=load("res://main.tscn").instantiate()
 root.add_child(m)
 await frames(30)
 expect(m.avatar.is_on_floor() and m.shell_loaded and m.clinic_loaded and m.market_art_loaded,"actual complete scene")
 var lod=m.district_lod
 expect(lod.assets.size()==4 and m.quality.current_mode==1,"all four matching authored pairs, balanced by default")
 var counts:Dictionary={"AuroraMarket":[Vector2i(1022,6),Vector2i(486,6)],"AuroraClinic":[Vector2i(424,5),Vector2i(184,4)],"AuroraPlanter0":[Vector2i(28,1),Vector2i(12,1)],"AuroraPlanter1":[Vector2i(28,1),Vector2i(12,1)]}
 var colliders:=collider_signature()
 var labels: Array=m.world.find_children("*","Label3D",true,false)
 var furniture:Node=m.world.get_node("AuthoredMarketInterior")
 var nodes_before=m.world.get_child_count()
 var near_total:=Vector2i.ZERO
 var mid_total:=Vector2i.ZERO
 # Count actual selected base meshes, not the engine's GPU internal LOD result.
 for row in lod.assets:
  var expected:Array=counts[String(row.node.name)]
  expect(row.node.mesh==row.near and row.node.is_visible_in_tree() and selected_counts(row)==expected[0],"original near mesh at spawn")
  expect(Vector2i(mesh_indices(row.mid),row.mid.get_surface_count())==expected[1],"actual authored mid resource")
  near_total+=expected[0];mid_total+=expected[1]
 # Exercise the policy at boundaries and protect close camera even if player far.
 m.set_physics_process(false)
 for mode in range(3):
  for row in lod.assets:
   var p:Vector3=row.node.global_position
   var t:Vector2=lod.thresholds(row.kind,mode)
   var far:=p+Vector3(t.x+.1,0,0)
   var band:=p+Vector3((t.x+t.y)*.5,0,0)
   var close:=p+Vector3(t.y-.1,0,0)
   lod.update(p,p,mode);expect(row.node.mesh==row.near,"near selected at authored origin")
   lod.update(far,far,mode);expect(row.node.mesh==row.mid and selected_counts(row)==counts[String(row.node.name)][1],"real mid mesh selected beyond threshold")
   for i in range(10):
    lod.update(band,band,mode)
    expect(row.node.mesh==row.mid,"mid remains stable in hysteresis band")
   lod.update(far,close,mode);expect(row.node.mesh==row.near,"close camera preserves near geometry")
   lod.update(close,far,mode);expect(row.node.mesh==row.near,"close player preserves near geometry")
   for i in range(10):
    lod.update(band,band,mode)
    expect(row.node.mesh==row.near,"near remains stable in hysteresis band")
 for row in lod.assets:row.node.mesh=row.near
 expect(collider_signature()==colliders and labels==m.world.find_children("*","Label3D",true,false) and furniture==m.world.get_node("AuthoredMarketInterior") and nodes_before==m.world.get_child_count(),"same physical shapes, district signs, furniture and node count")
 m.set_physics_process(true)
 # Actual rendered-model selection changes automatically during travel.
 m.quality.set_mode(m.quality.Preset.SAVING,false)
 await frames(5)
 var market:Dictionary=lod.assets[0]
 expect(market.node.name=="AuroraMarket" and market.node.mesh==market.near,"market initially detailed")
 Input.action_press("back")
 for i in range(340):
  await physics_frame
  if m.avatar.position.x<-7.1 and market.node.mesh==market.mid:break
 Input.action_release("back")
 await frames(12)
 expect(m.avatar.position.x<-6.8 and m.avatar.is_on_floor() and market.node.mesh==market.mid,"physical travel selects lighter market shell")
 expect(selected_counts(market)==Vector2i(486,6) and m.recovery_count==0,"selected base market geometry, no falling")
 Input.action_press("forward")
 for i in range(320):
  await physics_frame
  if m.avatar.position.x>3.4:break
 Input.action_release("forward")
 await frames(12)
 expect(m.avatar.position.x>3.2 and m.avatar.is_on_floor() and market.node.mesh==market.near,"physical approach restores exact high-detail market")
 expect(m.credits==180 and m.receipts==0 and m.gear.is_empty() and collider_signature()==colliders,"physical LOD travel preserves economy, gear and fixed collisions")
 print("PASS authored district LOD: selected base meshes ",near_total.x,"→",mid_total.x," triangles; ",near_total.y,"→",mid_total.y," material surfaces when all far; all profiles/hysteresis/camera protection, real physical west→return route, unchanged colliders, no GPU/FPS claim")
 quit(0)
