extends Node3D
const Citizen=preload("res://scripts/aurora_inhabitant.gd")
var members:Array=[]
func setup(avatar:CharacterBody3D,weather:Node,ground:Node3D)->void:
 var robot:Array[Vector2]=[Vector2(-19,-15),Vector2(-14,-15),Vector2(-14,-9),Vector2(-19,-9)]
 var astral:Array[Vector2]=[Vector2(17,46),Vector2(21,46),Vector2(21,50),Vector2(17,50)]
 for spec in [["robot",robot],["astral",astral]]:
  var npc=Citizen.new()
  npc.name="MunicipalT07" if spec[0]=="robot" else "AstralAylin"
  var route:Array[Vector2]=spec[1]
  npc.setup(spec[0],route,avatar,weather,ground.ground_height(route[0].x,route[0].y))
  add_child(npc)
  members.append(npc)
func nearby():
 var best=null
 var distance:=INF
 for n in members:
  if n.talk_ready() and n.player_distance()<distance:
   best=n;distance=n.player_distance()
 return best
