extends Node3D
const State=preload("res://scripts/synthetic_state.gd")
var store
var explorer:CharacterBody3D
var terrain:Node3D
var wood:Node3D
var stone:Node3D
var site:Node3D
var supplies:Dictionary={}
var completed:Node3D
var marker:Label3D
var solid_posts:Node3D
var last_snapshot:Dictionary={}
func setup(state,actor:CharacterBody3D,district:Node3D)->void:
 store=state;explorer=actor;terrain=district
 wood=location("MaderaCaida",State.WOOD_POINT)
 stone=location("PiedraSuelta",State.STONE_POINT)
 site=location("RefugioDelBosque",State.WORK_POINT)
 var bark=material(Color(.31,.19,.10))
 var grain=material(Color(.62,.42,.23))
 var slate=material(Color(.39,.46,.48))
 var jade=material(Color(.18,.44,.39))
 var w:=Node3D.new();wood.add_child(w);supplies.wood=w
 for i in range(2):
  var cylinder:=CylinderMesh.new();cylinder.radial_segments=8;cylinder.rings=0;cylinder.top_radius=.15;cylinder.bottom_radius=.18;cylinder.height=.94
  var log_item=part(w,cylinder,Vector3(0,.20,(i-.5)*.43),bark)
  log_item.rotation.z=PI/2
  for x in [-.47,.47]:
   var disk:=CylinderMesh.new();disk.radial_segments=8;disk.rings=0;disk.top_radius=.14;disk.bottom_radius=.14;disk.height=.016
   part(w,disk,Vector3(x,.20,(i-.5)*.43),grain).rotation.z=PI/2
 label(wood,"MADERA CAÍDA · 2 unidades",Vector3(0,1.1,0))
 var st:=Node3D.new();stone.add_child(st);supplies.stone=st
 for i in range(2):
  var rock:=SphereMesh.new();rock.radial_segments=7;rock.rings=3;rock.radius=.23;rock.height=.32
  var body=part(st,rock,Vector3((i-.5)*.53,.17,0),slate)
  body.scale=Vector3(1.2,.86,1);body.rotation.y=i*.7
 label(stone,"PIEDRA SUELTA · 2 unidades",Vector3(0,1.1,0))
 box(site,Vector3(0,.07,0),Vector3(2.5,.14,2.10),slate)
 completed=Node3D.new();site.add_child(completed)
 solid_posts=Node3D.new();solid_posts.name="BuiltShelterCollision";site.add_child(solid_posts)
 # Visual canopy is open, with posts clear of the interaction point.
 for x in [-1.1,1.1]:
  for z in [-.88,.88]:
   box(completed,Vector3(x,.15,z),Vector3(.30,.23,.30),slate)
   box(completed,Vector3(x,1.12,z),Vector3(.12,2,.12),bark)
 for x in [-.66,0,.66]:
  box(completed,Vector3(x,2.17,0),Vector3(.56,.10,2.32),jade)
 for z in [-.88,.88]:
  box(completed,Vector3(0,2.06,z),Vector3(2.45,.12,.12),grain)
 marker=label(site,"",Vector3(0,2.65,0))
 update_state()
func material(c:Color)->StandardMaterial3D:
 var m:=StandardMaterial3D.new();m.albedo_color=c;m.roughness=.84;return m
func location(id:String,p:Vector2)->Node3D:
 var n:=Node3D.new();n.name=id;add_child(n);n.position=Vector3(p.x,terrain.ground_height(p.x,p.y),p.y);return n
func part(parent:Node3D,mesh:Mesh,p:Vector3,mat:Material)->MeshInstance3D:
 var n:=MeshInstance3D.new();n.mesh=mesh;n.material_override=mat;n.position=p;parent.add_child(n);return n
func box(parent:Node3D,p:Vector3,sz:Vector3,m:Material)->void:
 var b:=BoxMesh.new();b.size=sz;part(parent,b,p,m)
func label(parent:Node3D,title:String,p:Vector3)->Label3D:
 var n:=Label3D.new();n.text=title;n.position=p;n.billboard=BaseMaterial3D.BILLBOARD_ENABLED;n.font_size=36;n.outline_size=6;n.pixel_size=.004;parent.add_child(n);return n
func update_state()->void:
 var w:Dictionary=store.work_snapshot()
 if w==last_snapshot:return
 last_snapshot=w
 wood.visible=not w.wood_collected
 stone.visible=not w.stone_collected
 completed.visible=w.built
 marker.text="REFUGIO RESTAURADO" if w.built else "REFUGIO · 2 maderas + 2 piedras"
 if w.built and solid_posts.get_child_count()==0:
  for x in [-1.1,1.1]:
   for z in [-.88,.88]:solid(Vector3(x,1.13,z),Vector3(.20,2.02,.20))
  solid(Vector3(0,2.17,0),Vector3(1.88,.10,2.32))
func solid(p:Vector3,sz:Vector3)->void:
 var body:=StaticBody3D.new();body.collision_layer=1;body.collision_mask=2;body.position=p
 var c:=CollisionShape3D.new();var shape:=BoxShape3D.new();shape.size=sz;c.shape=shape;body.add_child(c);solid_posts.add_child(body)
func physical_pos()->Vector2:return Vector2(explorer.position.x,explorer.position.z)
func line_clear(id:String)->bool:
 var target:=wood if id=="wood" else (stone if id=="stone" else site)
 var ray:=PhysicsRayQueryParameters3D.create(explorer.global_position+Vector3(0,1.25,0),target.global_position+Vector3(0,.75,0),1)
 ray.exclude=[explorer.get_rid()]
 return explorer.get_world_3d().direct_space_state.intersect_ray(ray).is_empty()
func ready_action()->String:
 if not explorer.is_on_floor():return ""
 for id in ["wood","stone","build"]:
  if store.work_available(id) and store.work_position_valid(id,physical_pos()) and line_clear(id):return id
 return ""
func interact()->String:
 var id:=ready_action()
 if id.is_empty() or not store.work_action(id,physical_pos(),explorer.is_on_floor(),line_clear(id)):return ""
 update_state()
 return "Refugio restaurado · 2 maderas y 2 piedras utilizadas" if id=="build" else ("Recogiste 2 maderas" if id=="wood" else "Recogiste 2 piedras")
func hint()->String:
 var w:Dictionary=store.work_snapshot()
 if w.built:return "Refugio restaurado"
 if not w.wood_collected:return "Madera · Pradera oeste %.0f m" % physical_pos().distance_to(State.WOOD_POINT)
 if not w.stone_collected:return "Piedra · Pradera este %.0f m" % physical_pos().distance_to(State.STONE_POINT)
 return "Refugio · Mirador %.0f m" % physical_pos().distance_to(State.WORK_POINT)
