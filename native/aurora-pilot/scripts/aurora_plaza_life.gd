extends Node3D
## Two neighbours on clear, disjoint meadow circuits beside Aurora's mosaic.
## The old route at z=49 remains unobstructed. No external scheduling or
## economy is implied: a meeting needs both actual grounded participants.
const Citizen=preload("res://scripts/aurora_plaza_citizen.gd")
const NEMI:Array[Vector2]=[Vector2(3.1,51.65),Vector2(3.1,53.4),Vector2(4.8,52.65)]
const IVO:Array[Vector2]=[Vector2(8.0,51.65),Vector2(8.0,53.4),Vector2(6.0,52.65)]
const MEETING_TIME:=2.8
var members:Array=[]
var meetings:=0
var meeting_elapsed:=0.0
var rain_active:=false
var weather:Node
var player:CharacterBody3D
var enabled:=false

func setup(avatar:CharacterBody3D,weather_node:Node,quality:Node,ground:Node3D,coverage:=Callable())->bool:
 player=avatar
 weather=weather_node
 for spec in [["artisan",NEMI,"Nemi"],["visitor",IVO,"Ivo"]]:
  var npc:=Citizen.new()
  npc.name=spec[2]
  add_child(npc)
  if not npc.setup(spec[0],spec[1],avatar,ground,quality,coverage):
   return false
  members.append(npc)
 members[0].peer=members[1]
 members[1].peer=members[0]
 enabled=true
 return true

func nearby():
 var best=null
 for npc in members:
  if npc.talk_ready() and (best==null or npc.player_distance()<best.player_distance()):best=npc
 return best

func _physics_process(dt:float)->void:
 if not enabled or not is_instance_valid(weather):return
 var raining:bool=weather.rain_strength>.30
 if raining!=rain_active:
  rain_active=raining
  meeting_elapsed=0.0
  for npc in members:npc.rain_changed(raining)
 if rain_active:return
 var a=members[0]
 var b=members[1]
 var ready:bool=a.arrived() and b.arrived() and a.player_distance()>=a.YIELD and b.player_distance()>=b.YIELD
 if not ready:
  meeting_elapsed=0.0
  if a.phase=="meeting":a.phase="waiting"
  if b.phase=="meeting":b.phase="waiting"
  return
 if a.phase in ["waiting","meeting"] and b.phase in ["waiting","meeting"]:
  a.phase="meeting";b.phase="meeting"
  meeting_elapsed+=dt
  if meeting_elapsed>=MEETING_TIME:
   meetings+=1
   meeting_elapsed=0.0
   a.end_meeting();b.end_meeting()
