extends Node3D
## Original close architectural detail on two verified, existing central
## buildings. Solid stone relief and metal casing; NOT new walls/windows.
## All components are thin exterior skins, no collision, light, shadow,
## navigation, state, texture/atlas files, or imported resource mutation.
const CONTEXT_SHA:="720b23febc401154d3ca0ddb84f4ff2148f4af953e7e4645f2dd367b3dd39e43"
const BANK_STRUCTURE:="097897d8d780000213133cadb2d5c20ffea77c529b04c8d7733ef592a1b3aaf0"
const BANK_ACCENT:="43914c0b896ba11d13e9270a526ff96237d9e1f28368036ab49447592cf0715b"
const BANK_FINISH:="e3d0a680b97dea523abe49e15abab983dfb041e76f80b26d40a4a297d5e2957e"
const HALL_STRUCTURE:="3a186b6826a00dcff918bc56bb93689a0f1db929a73f43bac7d946759f1a57b5"
const HALL_FINISH:="20a41183897a0cc9f62053ba57e4484e9caf095b421416b6c8d1d9f4fa189d84"
const STONE_BANK:=Color("#b8c1ba")
const STONE_BANK_BASE:=Color("#788a8c")
const STONE_HALL:=Color("#c6b8a3")
const STONE_HALL_BASE:=Color("#a59b85")
const GOLD:=Color("#bda578")
const PATINA:=Color("#597b79")
const INK:=Color("#354b50")
const DARK:=Color("#4e5754")
const SILVER:=Color("#91a6a3")
const NEAR_DISTANCE:=[0.0,10.0,15.0]
const EXIT_MARGIN:=1.7
var mounted:=false
var player:Node3D
var quality:Node
var stone:StandardMaterial3D
var metal:StandardMaterial3D
var bank_primary:MeshInstance3D
var hall_primary:MeshInstance3D
var bank_fine:MeshInstance3D
var hall_fine:MeshInstance3D
var bank_center:=Vector3(7.35,0,13.0)
var hall_center:=Vector3(-5.325,0,12.025)
var triangles:=0
var surfaces:=0
var primary_triangles:=0
var fine_triangles:=0
var refreshes:=0
var timer:=0.0
var groups:Array[Node3D]=[]

static func fingerprint(mesh:Mesh)->String:
 if not is_instance_valid(mesh):return ""
 var rows:Array=[]
 for i in range(mesh.get_surface_count()):
  var mat:=mesh.surface_get_material(i)
  rows.append([mesh.surface_get_primitive_type(i) if mesh is ArrayMesh else 3,mat.resource_name if mat else "",mesh.surface_get_arrays(i)])
 return var_to_bytes(rows).hex_encode().sha256_text()

static func shell_matches(bank:Node,hall:Node)->bool:
 if not is_instance_valid(bank) or not is_instance_valid(hall) or not is_instance_valid(bank.branch_host) or not is_instance_valid(hall.structural_mesh) or not is_instance_valid(hall.art_mesh):return false
 if FileAccess.get_sha256("res://assets/context.json")!=CONTEXT_SHA:return false
 if bank.branch_host.global_position.distance_to(Vector3(7.35,0,13.0))>.0001 or absf(bank.floor_top_y-.2509137314558)>.0001 or hall.global_position.length()>.0001:return false
 var check_nodes:Array=[
  [bank.branch_host.get_node_or_null("BankStructureMesh"),BANK_STRUCTURE],
  [bank.branch_host.get_node_or_null("BankAccentMesh"),BANK_ACCENT],
  [bank.branch_host.get_node_or_null("BankInteriorFinish/BankFinishMesh"),BANK_FINISH],
  [hall.structural_mesh,HALL_STRUCTURE],[hall.art_mesh,HALL_FINISH]]
 for row:Array in check_nodes:
  if not row[0] is MeshInstance3D or fingerprint(row[0].mesh)!=row[1]:return false
 return true

func _materials()->void:
 stone=StandardMaterial3D.new();stone.vertex_color_use_as_albedo=true;stone.vertex_color_is_srgb=true
 stone.albedo_texture=preload("res://assets/scans/concrete_wall_009-color.jpg")
 stone.normal_enabled=true;stone.normal_texture=preload("res://assets/scans/concrete_wall_009-normal.png");stone.normal_scale=.40
 stone.roughness=.85;stone.roughness_texture=preload("res://assets/scans/concrete_wall_009-rough.jpg");stone.roughness_texture_channel=BaseMaterial3D.TEXTURE_CHANNEL_RED
 stone.texture_filter=BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
 metal=StandardMaterial3D.new();metal.vertex_color_use_as_albedo=true;metal.vertex_color_is_srgb=true;metal.roughness=.58;metal.metallic=.18

func begin(mat:Material)->SurfaceTool:
 var s:=SurfaceTool.new();s.begin(Mesh.PRIMITIVE_TRIANGLES);s.set_material(mat);return s

func quad(st:SurfaceTool,a:Vector3,b:Vector3,c:Vector3,d:Vector3,hint:Vector3,tint:Color)->void:
 var n:Vector3=(b-a).cross(c-a).normalized()
 if n.dot(hint)<0:n=-n
 var pts:Array=[a,c,b,a,d,c] if (b-a).cross(c-a).dot(n)>0 else [a,b,c,a,c,d]
 var shade:=tint.lightened(.055) if n.y>.5 else (tint.darkened(.18) if n.y<-.5 else tint)
 for p:Vector3 in pts:
  st.set_normal(n)
  var an:=n.abs()
  st.set_uv((Vector2(p.x,p.z) if an.y>.5 else (Vector2(p.z,p.y) if an.x>.5 else Vector2(p.x,p.y)))/1.15)
  st.set_color(shade);st.add_vertex(p)
 triangles+=2

func at(axis:int,plane:float,u:float,y:float)->Vector3:
 return Vector3(plane,y,u) if axis==0 else Vector3(u,y,plane)

## Thin 5-face chamfered skin with genuine beveled profile, no duplicate
## hidden back. u is z on x-facing wall, x on z-facing wall. Front and side
## normal/UV are explicit. Maximum visible relief less than 60 mm.
func slab(st:SurfaceTool,axis:int,plane:float,sign_:float,depth:float,u0:float,u1:float,y0:float,y1:float,tint:Color,bevel:=.008)->void:
 var outward:=Vector3(sign_,0,0) if axis==0 else Vector3(0,0,sign_)
 var u_axis:=Vector3.BACK if axis==0 else Vector3.RIGHT
 var bvl:=minf(bevel,minf((u1-u0)*.22,(y1-y0)*.22))
 var a:=at(axis,plane,u0,y0);var b:=at(axis,plane,u1,y0);var c:=at(axis,plane,u1,y1);var d:=at(axis,plane,u0,y1)
 var e:=at(axis,plane,u0+bvl,y0+bvl)+outward*depth
 var f:=at(axis,plane,u1-bvl,y0+bvl)+outward*depth
 var g:=at(axis,plane,u1-bvl,y1-bvl)+outward*depth
 var h:=at(axis,plane,u0+bvl,y1-bvl)+outward*depth
 quad(st,e,f,g,h,outward,tint)
 quad(st,a,b,f,e,Vector3.DOWN,tint)
 quad(st,d,h,g,c,Vector3.UP,tint)
 quad(st,a,e,h,d,-u_axis,tint)
 quad(st,b,c,g,f,u_axis,tint)

func mesh_group(parent:Node3D,label:String,batches:Array[SurfaceTool])->MeshInstance3D:
 var mesh:=ArrayMesh.new()
 for st:SurfaceTool in batches:
  st.generate_tangents();st.commit(mesh)
 var inst:=MeshInstance3D.new();inst.name=label;inst.mesh=mesh
 inst.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF;parent.add_child(inst);surfaces+=mesh.get_surface_count()
 return inst

func bank_art(parent:Node3D,y:float)->void:
 var s:=begin(stone);var m:=begin(metal);var start:=triangles
 # Side panel casings, staggered stone plinth, bronze cap beneath roof.
 # Solid existing bays remain solid: relief frames, not invented glazing.
 for sign_:float in [-1,1]:
  var p:=sign_*1.579
  for j in range(5):
   var u:=lerpf(-1.18,1.43,float(j)/5.)
   var v:=lerpf(-1.18,1.43,float(j+1)/5.)
   slab(s,2,p,sign_,.023,u+.013,v-.013,y+.19,y+.40,STONE_BANK_BASE.lightened(float(j%3)*.028))
  slab(m,2,p,sign_,.030,-1.18,1.43,y+.414,y+.458,GOLD)
  for cx:float in [-.88,-.22,.44,1.10]:
   var u0:=cx-.293;var u1:=cx+.293
   for uu:float in [u0,u1]:
    slab(m,2,p,sign_,.018,uu-.016,uu+.016,y+.48,y+2.32,INK,.004)
   slab(m,2,p,sign_,.024,u0,u1,y+.48,y+.525,PATINA)
   slab(m,2,p,sign_,.026,u0,u1,y+2.275,y+2.32,GOLD)
  slab(s,2,p,sign_,.018,-1.18,1.43,y+2.36,y+2.61,STONE_BANK)
  # Roof fascia itself, not a projecting canopy. Keep front cyan/sign intact.
  slab(m,2,sign_*1.721,sign_,.022,-1.78,1.62,y+2.802,y+2.837,GOLD,.004)
  slab(m,2,sign_*1.721,sign_,.018,-1.78,1.62,y+2.647,y+2.676,INK,.003)
 # Open west portal: only existing narrow concrete side jambs. Cyan center
 # strip and actual doorway remain unobstructed (2.60 m clear aperture).
 for zz:float in [-1.44,1.44]:
  for offset:float in [-.101,.101]:
   slab(s,0,-1.481,-1,.024,zz+offset-.027,zz+offset+.027,y+.37,y+2.46,STONE_BANK,.005)
  slab(m,0,-1.489,-1,.020,zz-.122,zz+.122,y+.19,y+.32,GOLD)
  slab(m,0,-1.489,-1,.020,zz-.122,zz+.122,y+2.49,y+2.60,PATINA)
 slab(m,0,-1.801,-1,.018,-1.65,1.65,y+2.805,y+2.837,GOLD,.004)
 slab(m,0,-1.801,-1,.017,-1.65,1.65,y+2.642,y+2.667,INK,.003)
 # Back retains opaque solid service panels and stone tile joints.
 for j in range(5):
  var z0:=lerpf(-1.51,1.51,float(j)/5.);var z1:=lerpf(-1.51,1.51,float(j+1)/5.)
  slab(s,0,1.488,1,.023,z0+.013,z1-.013,y+.10,y+.39,STONE_BANK_BASE.lightened(float(j%3)*.026))
 slab(m,0,1.488,1,.030,-1.51,1.51,y+.409,y+.453,GOLD)
 for zz:float in [-1.,0.,1.]:
  for edge:float in [zz-.445,zz+.445]:
   slab(m,0,1.488,1,.020,edge-.017,edge+.017,y+.47,y+2.28,INK,.004)
  slab(m,0,1.488,1,.021,zz-.445,zz+.445,y+.47,y+.51,PATINA)
  slab(m,0,1.488,1,.025,zz-.445,zz+.445,y+2.24,y+2.286,GOLD)
 bank_primary=mesh_group(parent,"BankStoneAndBronze",[s,m]);primary_triangles+=triangles-start
 # Small raised fastening plates and three solid vent fins along the
 # opaque lower bay inserts. Entirely optional detail at close distance.
 m=begin(metal);start=triangles
 for sign_:float in [-1,1]:
  for cx:float in [-.88,-.22,.44,1.10]:
   for k in range(3):
    var yy:=y+.65+float(k)*.083
    slab(m,2,sign_*1.580,sign_,.021,cx-.19,cx+.19,yy,yy+.033,INK,.004)
   for u:float in [cx-.235,cx+.235]:
    slab(m,2,sign_*1.603,sign_,.012,u-.023,u+.023,y+2.285,y+2.318,SILVER,.003)
 bank_fine=mesh_group(parent,"BankCloseFasteners",[m]);fine_triangles+=triangles-start

func hall_art(parent:Node3D)->void:
 var s:=begin(stone);var m:=begin(metal);var start:=triangles
 # Window surrounds are on the original exterior masonry/reveal only.
 # Keep genuinely glazed apertures transparent. Raised sill projects 55mm.
 for side:float in [-1,1]:
  var p:=9.499 if side<0 else 14.551
  for j in range(6):
   var u:=lerpf(-7.90,-2.75,float(j)/6.);var v:=lerpf(-7.90,-2.75,float(j+1)/6.)
   slab(s,2,p,side,.024,u+.017,v-.017,.475,.96,STONE_HALL_BASE.lightened(float(j%3)*.026))
  slab(m,2,p,side,.035,-7.90,-2.75,.973,1.025,DARK)
  for span:Array in [[-7.22,-5.38],[-4.91,-3.07]]:
   var lo:float=span[0];var hi:float=span[1]
   slab(s,2,p,side,.035,lo-.075,lo-.006,1.105,2.60,STONE_HALL)
   slab(s,2,p,side,.035,hi+.006,hi+.075,1.105,2.60,STONE_HALL)
   slab(s,2,p,side,.055,lo-.078,hi+.078,1.096,1.148,STONE_HALL,.006)
   slab(s,2,p,side,.033,lo-.078,hi+.078,2.548,2.61,STONE_HALL)
   slab(m,2,p,side,.020,lo-.06,hi+.06,1.054,1.083,INK,.003)
   slab(m,2,p,side,.025,lo-.05,hi+.05,2.613,2.645,GOLD,.003)
  # Existing opaque roof slab receives stepped metal/stone fascia.
  slab(m,2,p,side,.025,-7.98,-2.67,3.285,3.325,DARK)
  slab(m,2,p,side,.035,-7.98,-2.67,3.385,3.431,GOLD,.005)
 # East face remains open; narrow flank piers only, roof sign exposed.
 for span:Array in [[9.74,10.79],[13.81,14.31]]:
  var lo:float=span[0];var hi:float=span[1];var center:float=(lo+hi)*.5
  slab(s,0,-2.649,1,.026,lo,hi,.47,.75,STONE_HALL_BASE)
  slab(s,0,-2.649,1,.027,lo+.035,hi-.035,.80,2.64,STONE_HALL)
  for x:float in [lo+.11,center,hi-.11]:
   slab(m,0,-2.620,1,.022,x-.026,x+.026,.88,2.50,PATINA,.004)
  slab(m,0,-2.649,1,.029,lo,hi,2.67,2.74,GOLD,.005)
 # Rear solid wall: rusticated pilasters and frame panels, never imaginary
 # windows. Shallow stone blocks vary hue subtly, keep actual facade depth.
 for j in range(5):
  var lo:=lerpf(9.78,14.28,float(j)/5.);var hi:=lerpf(9.78,14.28,float(j+1)/5.)
  slab(s,0,-8.001,-1,.025,lo+.014,hi-.014,.48,.96,STONE_HALL_BASE.lightened(float(j%3)*.022))
 slab(m,0,-8.001,-1,.035,9.78,14.28,.977,1.027,DARK)
 for zz:float in [10.1,11.38,12.65,13.95]:
  slab(s,0,-8.001,-1,.035,zz-.093,zz+.093,1.06,2.92,STONE_HALL)
  slab(m,0,-8.037,-1,.016,zz-.047,zz+.047,1.17,2.82,PATINA,.006)
 slab(s,0,-8.001,-1,.023,9.78,14.28,2.93,3.16,STONE_HALL)
 for side:float in [-1,1]:
  var plane:float=-8.001 if side<0 else -2.649
  slab(m,0,plane,side,.025,9.52,14.53,3.285,3.325,DARK)
  slab(m,0,plane,side,.035,9.52,14.53,3.385,3.431,GOLD,.005)
 hall_primary=mesh_group(parent,"HallBeveledStoneAndBronze",[s,m]);primary_triangles+=triangles-start
 # Small stone panel anchor accents and seam caps, close-distance tier.
 m=begin(metal);start=triangles
 for side:float in [-1,1]:
  var p:=9.499 if side<0 else 14.551
  for span:Array in [[-7.22,-5.38],[-4.91,-3.07]]:
   var lo:float=span[0];var hi:float=span[1]
   for xx:float in [lo-.041,hi+.041]:
    for yy:float in [1.28,2.43]:
     slab(m,2,p+side*.036,side,.010,xx-.017,xx+.017,yy-.023,yy+.023,GOLD,.003)
  for j in range(6):
   var center:=lerpf(-7.90,-2.75,(float(j)+.5)/6.)
   slab(m,2,p+side*.025,side,.012,center-.042,center+.042,.91,.939,STONE_HALL,.003)
 hall_fine=mesh_group(parent,"HallCloseAnchors",[m]);fine_triangles+=triangles-start

func setup(bank:Node,hall:Node,actor:Node3D,settings:Node)->bool:
 if mounted or not shell_matches(bank,hall) or not is_instance_valid(actor) or not is_instance_valid(settings):return false
 player=actor;quality=settings
 _materials()
 var b:=Node3D.new();b.name="BankCloseFacade";b.position=bank.branch_host.global_position;add_child(b);groups.append(b)
 var h:=Node3D.new();h.name="MunicipalCloseFacade";h.position=hall.global_position;add_child(h);groups.append(h)
 bank_art(b,bank.floor_top_y);hall_art(h)
 mounted=triangles==2190 and primary_triangles==1510 and fine_triangles==680 and surfaces==6
 if mounted:
  bank_fine.hide();hall_fine.hide();update_detail()
 return mounted

func update_detail()->void:
 if not mounted or not is_instance_valid(player) or not is_instance_valid(quality):return
 var mode:=clampi(int(quality.current_mode),0,2)
 for row:Array in [[bank_fine,bank_center],[hall_fine,hall_center]]:
  var node:MeshInstance3D=row[0];var center:Vector3=row[1]
  var gap:=Vector2(player.global_position.x-center.x,player.global_position.z-center.z).length()
  var radius:float=NEAR_DISTANCE[mode]+(EXIT_MARGIN if node.visible else 0.)
  node.visible=mode>0 and gap<=radius
 refreshes+=1

func _process(dt:float)->void:
 timer+=dt
 if timer>=.25:
  timer=fposmod(timer,.25);update_detail()
