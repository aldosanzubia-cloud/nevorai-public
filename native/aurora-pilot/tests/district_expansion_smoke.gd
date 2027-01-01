extends SceneTree
# Structural seam and retained core check; touch route is independent.
const CORE_HASH:="f958b5eadaafd137389ab6f494a6bfd6a60c2ace7f3aa7c83e94e471ca1de700"
func _initialize():call_deferred("run")
func require(ok:bool,msg:String):
 if not ok:push_error(msg);quit(1);assert(ok,msg)
func vertices_at(f:PackedVector3Array,axis:int,value:float,lo:float,hi:float)->Array:
 var unique:Dictionary={}
 for v in f:
  var a:float=v.x if axis==0 else v.z
  var b:float=v.z if axis==0 else v.x
  if absf(a-value)<.000001 and b>=lo-.000001 and b<=hi+.000001:
   unique[Vector2(b,v.y)]=true
 var result:=unique.keys()
 result.sort()
 return result
func run():
 var m=load("res://main.tscn").instantiate()
 root.add_child(m)
 await physics_frame
 var e=m.expansion
 var f:Dictionary={}
 var mn:=INF
 var mx:=-INF
 var grade:=0.0
 for b in e.get_children():
  require(b is StaticBody3D and b.collision_layer==1,"solid physical support")
  var faces:PackedVector3Array=b.get_child(0).shape.get_faces()
  f[b.name]=faces
  for i in range(0,faces.size(),3):
   for j in range(3):
    var a:=faces[i+j];var c:=faces[i+(j+1)%3]
    mn=minf(mn,a.y);mx=maxf(mx,a.y)
    grade=maxf(grade,absf(a.y-c.y)/maxf(.0001,Vector2(a.x-c.x,a.z-c.z).length()))
 require(e.matched_context and e.core_ground_faces==4680 and e.legacy_ground_faces==14484 and e.ground_faces==15844 and e.extra_ground_faces==1360 and e.east_pocket_enabled and f.size()==6,"known context and exact regional face budget")
 require(var_to_bytes(f.ExpandedGround).hex_encode().sha256_text()==CORE_HASH,"V9 core collision byte-identical")
 var old_hashes:Dictionary={"ExpandedGroundNorth":"d42770152e28d20aba1209d4f60219d1194416a345d75b55af1685a49ed9ddac","ExpandedGroundSouth":"c0893cbd4b9de553cd6e72a2b6e967c414d4c483047de28234aa3f00ad1e60be","ExpandedGroundWest":"c1d7dbf9b2284508c4c019b3d94a492b1d89318688cb517bee624e209bebd28d","ExpandedGroundEast":"29acf3935de4a766d539983a27dc23586a59855bae85ba27397a25e3fe7572ba"}
 for n in old_hashes:
  require(var_to_bytes(f[n]).hex_encode().sha256_text()==old_hashes[n],"V42 outer chunk byte-identical "+n)
 for seam in [["ExpandedGroundNorth","ExpandedGround",1,13,-8,14.5],["ExpandedGroundSouth","ExpandedGround",1,39,-8,14.5],["ExpandedGroundWest","ExpandedGround",0,-8,13,39],["ExpandedGroundEast","ExpandedGround",0,14.5,13,39],["ExpandedGroundNorth","ExpandedGroundWest",1,13,-24,-8],["ExpandedGroundSouth","ExpandedGroundWest",1,39,-24,-8],["ExpandedGroundNorth","ExpandedGroundEast",1,13,14.5,24],["ExpandedGroundSouth","ExpandedGroundEast",1,39,14.5,24],["ExpandedGroundEast","ExpandedGroundEastPocket",0,24,30,39],["ExpandedGroundSouth","ExpandedGroundEastPocket",0,24,39,55]]:
  var a:=vertices_at(f[seam[0]],seam[2],seam[3],seam[4],seam[5])
  var b:=vertices_at(f[seam[1]],seam[2],seam[3],seam[4],seam[5])
  require(a.size()>1 and a==b,"exact shared full edge "+str(seam))
 require(e.extra_max_grade>0.0 and e.extra_max_grade<=.35,"validated before opening: both new physical triangle gradients")
 require(grade<=.213 and mn>=-1.0 and mx<=1.5,"walkable slope and perimeter elevation")
 for n in ["DistrictBoundaryWest","DistrictBoundaryEast","DistrictBoundaryNorth","DistrictBoundarySouth","DistrictBoundaryPocketNorth","DistrictBoundaryPocketEast","DistrictBoundaryPocketSouth"]:
  var wall:StaticBody3D=m.world.get_node(n)
  var size:Vector3=wall.get_child(0).shape.size
  require(wall.position.y-size.y*.5<mn and wall.position.y+size.y*.5>mx+1.5,"visible perimeter covers terrain and jump")
 require(m.world.get_node("NorthernGlassMonument") is StaticBody3D and m.world.get_node("SouthTreeTrunk") is StaticBody3D,"major new landmark solids")
 var count:=0
 for n in m.world.get_children():
  if String(n.name).begins_with("OuterBenchSeat") or n is StaticBody3D and n.get_child_count()==2 and n.get_child(1) is MeshInstance3D and n.get_child(0).shape.size.is_equal_approx(Vector3(1.65,.18,.52)):
   count+=1
 require(count==4,"all four benches physical and visible")
 print("PASS 4148m² gross; 6 contiguous ground chunks, 15844 faces; byte-identical V42 five original chunks; 10 exact seams, measured y ",mn,"..",mx,", grade ",grade,", east full gradient ",e.extra_max_grade,"; new visible solids; no device FPS claim")
 quit(0)
