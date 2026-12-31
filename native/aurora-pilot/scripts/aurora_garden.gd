extends Node3D
const State=preload("res://scripts/synthetic_state.gd")
## Physical, authored raised bed with one persistent seed cycle. All materials
## and meshes are original procedural geometry; visuals never award resources.
var stage:="empty"
var plant_visual:Node3D
var seed_visual:MeshInstance3D
var flower_visual:Node3D
var near_label:Label3D
var soil_material:StandardMaterial3D
var reserve_indicator:MeshInstance3D
var _last_moisture:=-1

func mat(color:Color,roughness:=.85,metalness:=0.0,emission:=Color.BLACK)->StandardMaterial3D:
 var m:=StandardMaterial3D.new()
 m.albedo_color=color;m.roughness=roughness;m.metallic=metalness
 if emission!=Color.BLACK:
  m.emission_enabled=true;m.emission=emission;m.emission_energy_multiplier=.85
 return m

func mesh_part(parent:Node3D,id:String,mesh:Mesh,position_:Vector3,material:Material)->MeshInstance3D:
 var part:=MeshInstance3D.new();part.name=id;part.mesh=mesh
 part.position=position_;part.material_override=material;parent.add_child(part)
 return part

func block(parent:Node3D,id:String,at:Vector3,dimensions:Vector3,material:Material)->MeshInstance3D:
 var m:=BoxMesh.new();m.size=dimensions
 return mesh_part(parent,id,m,at,material)

# Chamfered eight-sided basin detail (36 triangles) rather than square blocks.
func chamfered(size_:Vector3,cut:float)->ArrayMesh:
 var x:=size_.x*.5;var z:=size_.z*.5;var h:=size_.y*.5
 var ring:Array[Vector2]=[Vector2(-x+cut,-z),Vector2(x-cut,-z),Vector2(x,-z+cut),Vector2(x,z-cut),Vector2(x-cut,z),Vector2(-x+cut,z),Vector2(-x,z-cut),Vector2(-x,-z+cut)]
 var st:=SurfaceTool.new();st.begin(Mesh.PRIMITIVE_TRIANGLES)
 for i in range(8):
  var a:=ring[i];var b:=ring[(i+1)%8]
  var a0:=Vector3(a.x,-h,a.y);var b0:=Vector3(b.x,-h,b.y)
  var a1:=Vector3(a.x,h,a.y);var b1:=Vector3(b.x,h,b.y)
  # Godot clockwise front faces.
  for p in [a0,b0,b1,a0,b1,a1,Vector3(0,h,0),a1,b1,Vector3(0,-h,0),b0,a0]:st.add_vertex(p)
 st.generate_normals()
 return st.commit()

func stem(parent:Node3D,from:Vector3,to:Vector3,radius:float,material:Material)->void:
 var mesh:=CylinderMesh.new()
 mesh.radial_segments=6;mesh.rings=1;mesh.top_radius=radius*.68;mesh.bottom_radius=radius;mesh.height=from.distance_to(to)
 var part=mesh_part(parent,"Stem",mesh,(from+to)*.5,material)
 part.basis=Basis(Quaternion(Vector3.UP,(to-from).normalized()))

# Ridged leaves with curved silhouettes and baked per-vertex light gradients.
func blade(length:float,width:float)->ArrayMesh:
 var st:=SurfaceTool.new();st.begin(Mesh.PRIMITIVE_TRIANGLES)
 var pts:Array[Vector3]=[
  Vector3.ZERO,Vector3(-width*.40,.09,length*.30),Vector3(-width*.50,.12,length*.61),
  Vector3(0,.05,length),Vector3(width*.50,.12,length*.61),Vector3(width*.40,.09,length*.30),
  Vector3(0,.18,length*.48)]
 var colors:Array[Color]=[Color(.14,.42,.24),Color(.30,.62,.32),Color(.32,.70,.38),Color(.45,.78,.50),Color(.32,.64,.37),Color(.28,.58,.32),Color(.24,.83,.57)]
 for i in range(6):
  for k in [i,(i+1)%6,6]:
   st.set_color(colors[k]);st.add_vertex(pts[k])
 st.generate_normals()
 return st.commit()

func _ready()->void:
 name="LumenGarden"
 position=Vector3(State.GARDEN_POINT.x,.23,State.GARDEN_POINT.y)
 var stone=mat(Color(.23,.30,.29),.76)
 var trim=mat(Color(.36,.45,.40),.54,.35)
 var copper=mat(Color(.39,.30,.17),.40,.46)
 var soil=mat(Color(.22,.13,.07),.94)
 soil_material=soil
 mesh_part(self,"Foundation",chamfered(Vector3(1.30,.19,1.53),.12),Vector3(0,.07,0),stone)
 mesh_part(self,"RaisedBasin",chamfered(Vector3(1.43,.29,1.66),.13),Vector3(0,.28,0),trim)
 mesh_part(self,"SoilInset",chamfered(Vector3(1.20,.12,1.43),.11),Vector3(0,.42,0),soil)
 for side in [-1,1]:
  block(self,"CopperSpine",Vector3(side*.53,.47,0),Vector3(.025,.045,1.30),copper)
  for zz in [-.59,.59]:
   mesh_part(self,"CornerCap",chamfered(Vector3(.19,.07,.19),.04),Vector3(side*.59,.43,zz),stone)
 var body:=StaticBody3D.new();body.name="GardenCollider";body.collision_layer=1;body.collision_mask=2
 var col:=CollisionShape3D.new();var shape:=BoxShape3D.new();shape.size=Vector3(1.41,.48,1.64);col.shape=shape;col.position.y=.24
 body.add_child(col);add_child(body)
 # Visible sensor housing, directed toward pedestrian approach.
 block(self,"MoistureSensor",Vector3(.54,.52,.57),Vector3(.16,.18,.18),stone)
 reserve_indicator=block(self,"SensorFace",Vector3(.63,.54,.57),Vector3(.024,.11,.12),mat(Color(.21,.67,.50),.45,.25,Color(.10,.57,.40)))
 var seed:=SphereMesh.new();seed.radius=.055;seed.height=.11;seed.radial_segments=8;seed.rings=3
 seed_visual=mesh_part(self,"PlantedSeed",seed,Vector3(0,.49,0),mat(Color(.13,.77,.56),.30,.12,Color(.03,.74,.48)))
 plant_visual=Node3D.new();plant_visual.name="LivingPlant";plant_visual.position.y=.48;add_child(plant_visual)
 var stem_material:=mat(Color(.20,.45,.26),.78)
 var leaf_material:=mat(Color.WHITE,.70)
 leaf_material.vertex_color_use_as_albedo=true
 leaf_material.cull_mode=BaseMaterial3D.CULL_DISABLED
 var leaf=blade(.41,.20)
 stem(plant_visual,Vector3.ZERO,Vector3(.03,.79,0),.028,stem_material)
 for i in range(6):
  var height:=.14+float(i)*.082
  var azimuth:=float(i)*2.399963
  var part:=mesh_part(plant_visual,"RidgedLeaf"+str(i),leaf,Vector3(.03,height,0),leaf_material)
  part.rotation.y=azimuth
  part.rotation.x=-.20+float(i%3)*.12
  part.scale=Vector3.ONE*(1.10-float(i)*.075)
 flower_visual=Node3D.new();flower_visual.name="LuminousFlower";flower_visual.position=Vector3(.03,.80,0);plant_visual.add_child(flower_visual)
 var petal_material:=mat(Color(.22,.61,.72),.45,.12,Color(.03,.22,.31))
 petal_material.cull_mode=BaseMaterial3D.CULL_DISABLED
 petal_material.vertex_color_use_as_albedo=true
 var petal=blade(.27,.14)
 for i in range(5):
  var p:=mesh_part(flower_visual,"Petal"+str(i),petal,Vector3.ZERO,petal_material)
  p.rotation.y=TAU*float(i)/5.0
  p.rotation.x=-.25
 var bulb:=SphereMesh.new();bulb.radius=.068;bulb.height=.15;bulb.radial_segments=10;bulb.rings=4
 mesh_part(flower_visual,"LumenCore",bulb,Vector3(0,.07,0),mat(Color(.46,.90,.91),.35,.05,Color(.21,.66,.72)))
 near_label=Label3D.new();near_label.text="Huerto de Lúmina";near_label.position=Vector3(0,1.48,0)
 near_label.billboard=BaseMaterial3D.BILLBOARD_ENABLED;near_label.font_size=35;near_label.outline_size=8;near_label.pixel_size=.004
 near_label.visible=false;add_child(near_label)
 update_state({"planted":false,"harvested":false,"moisture":0,"growth":0,"ticks":0},"empty")

func update_state(garden:Dictionary,stage_:String)->void:
 stage=stage_
 seed_visual.visible=stage=="planted"
 plant_visual.visible=stage in ["sprout","flower","mature"]
 flower_visual.visible=stage in ["flower","mature"]
 if plant_visual.visible:
  plant_visual.scale=Vector3.ONE*lerpf(.35,1.0,clampf(float(garden.growth)/1000.0,0.0,1.0))
 if _last_moisture!=garden.moisture:
  _last_moisture=garden.moisture
  var wet:=float(garden.moisture)/1000.0
  soil_material.albedo_color=Color(.22,.13,.07).lerp(Color(.10,.075,.046),wet)
  soil_material.roughness=lerpf(.94,.68,wet)
  var indicator:=reserve_indicator.material_override as StandardMaterial3D
  indicator.albedo_color=Color(.59,.34,.13).lerp(Color(.10,.65,.50),wet)
  indicator.emission=indicator.albedo_color*.8
 if stage=="empty":near_label.text="Huerto de Lúmina"
 elif stage=="harvested":near_label.text="Huerto cosechado"
 elif stage=="mature":near_label.text="Fibra lista · Cosecha"
 else:near_label.text="Crecimiento %d%% · Humedad %d%%" % [roundi(garden.growth/10.0),roundi(garden.moisture/10.0)]

func update_proximity(distance:float,unlocked:bool)->void:
 near_label.visible=distance<8.0 and unlocked
