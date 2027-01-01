extends Node3D
## Architectural finish for the existing accessible bank. All quads are
## surfaces on the original floor, ceiling, walls, counter or portal pillars.
## This script creates no body/collision/light. The west portal stays open.

var triangles: int = 0
var surfaces: int = 0
var art_mesh: MeshInstance3D

func _scan_material(stem: String, normal_name: String, rough_name: String, channel: int) -> StandardMaterial3D:
 var m := StandardMaterial3D.new()
 m.vertex_color_use_as_albedo = true
 m.vertex_color_is_srgb = true
 m.albedo_texture = load("res://assets/scans/" + stem + "-color.jpg")
 m.normal_enabled = true
 m.normal_texture = load("res://assets/scans/" + normal_name)
 m.normal_scale = .35
 m.roughness = .83
 m.roughness_texture = load("res://assets/scans/" + rough_name)
 m.roughness_texture_channel = channel
 m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
 return m

func _plain_material(roughness_:float, metallic_:float=0.0)->StandardMaterial3D:
 var m:=StandardMaterial3D.new()
 m.vertex_color_use_as_albedo=true
 m.vertex_color_is_srgb=true
 m.roughness=roughness_
 m.metallic=metallic_
 return m

func _batch(mat:Material)->SurfaceTool:
 var st:=SurfaceTool.new()
 st.begin(Mesh.PRIMITIVE_TRIANGLES)
 st.set_material(mat)
 return st

func _quad(st:SurfaceTool,center:Vector3,u:Vector3,v:Vector3,normal:Vector3,color:Color,scale_:float=1.0)->void:
 # Godot uses clockwise front faces; choose winding for supplied normal.
 var a:=center-u-v
 var b:=center+u-v
 var c:=center+u+v
 var d:=center-u+v
 var us:=u.length()/scale_
 var vs:=v.length()/scale_
 var uv:=[Vector2(0,0),Vector2(2.0*us,0),Vector2(2.0*us,2.0*vs),Vector2(0,2.0*vs)]
 var points:=[a,b,c,d]
 var order:=[0,2,1,0,3,2] if u.cross(v).dot(normal)>0.0 else [0,1,2,0,2,3]
 for i:int in order:
  st.set_normal(normal)
  st.set_uv(uv[i])
  st.set_color(color)
  st.add_vertex(points[i])
 triangles+=2

func setup(floor_y:float)->void:
 name="BankInteriorFinish"
 var pavement:=_batch(_scan_material("concrete_pavement_02","concrete_pavement_02-normal.webp","concrete_pavement_02-arm.jpg",BaseMaterial3D.TEXTURE_CHANNEL_GREEN))
 var wood:=_batch(_scan_material("wood_floor","wood_floor-normal.png","wood_floor-rough.jpg",BaseMaterial3D.TEXTURE_CHANNEL_RED))
 var metal:=_batch(_plain_material(.43,.34))
 var panels:=_batch(_plain_material(.76))
 var floor_col:=Color("#9dacad")
 var wood_col:=Color("#b1a28a")
 var frame_col:=Color("#526873")
 var dark_col:=Color("#2f4854")
 var inset_col:=Color("#405d69")
 var bright_col:=Color("#88b2b4")
 var pale_col:=Color("#c4cfca")
 # The original floor/plinth collision remains at floor_y. Skin is only
 # 2 mm above it (never a raised step) and includes the full bank platform.
 _quad(pavement,Vector3(0,floor_y+.002,0),Vector3(1.499,0,0),Vector3(0,0,1.599),Vector3.UP,floor_col,1.2)
 # Low floor edge inlays along existing wall strips and entry threshold.
 # Keep separate quads slightly above the finish, not a solid obstacle.
 for side:float in [-1.,1.]:
  _quad(metal,Vector3(-.12,floor_y+.004,side*1.295),Vector3(1.34,0,0),Vector3(0,0,.020),Vector3.UP,frame_col)
 _quad(metal,Vector3(-1.44,floor_y+.004,0),Vector3(.018,0,0),Vector3(0,0,1.16),Vector3.UP,Color("#bda572"))
 # Doorway portal surrounds are on the original physical corner pillars;
 # the center remains an unobstructed 2.60m-wide opening.
 for side:float in [-1.,1.]:
  for offset:float in [-.095,.095]:
   _quad(metal,Vector3(-1.483,floor_y+1.333,side*1.44+offset),Vector3(0,0,.028),Vector3(0,1.105,0),Vector3.LEFT,frame_col)
  _quad(panels,Vector3(-1.483,floor_y+.115,side*1.44),Vector3(0,0,.132),Vector3(0,.105,0),Vector3.LEFT,dark_col)
  _quad(metal,Vector3(-1.483,floor_y+2.535,side*1.44),Vector3(0,0,.132),Vector3(0,.09,0),Vector3.LEFT,frame_col)
 # Matte roof fascia backing, inside the footprint and behind original sign.
 _quad(panels,Vector3(-1.803,floor_y+2.78,0),Vector3(0,0,1.65),Vector3(0,.06,0),Vector3.LEFT,dark_col)
 # Ceiling plane is 3mm below original roof underside, with opaque panels
 # and thin architectural seams instead of extra dynamic lights.
 _quad(panels,Vector3(-.12,floor_y+2.637,0),Vector3(1.30,0,0),Vector3(0,0,1.33),Vector3.DOWN,pale_col)
 for zz:float in [-.90,-.30,.30,.90]:
  _quad(metal,Vector3(-.10,floor_y+2.635,zz),Vector3(1.255,0,0),Vector3(0,0,.014),Vector3.DOWN,frame_col)
 for xx:float in [-.88,.25,.96]:
  _quad(metal,Vector3(xx,floor_y+2.635,-.0),Vector3(.012,0,0),Vector3(0,0,.285),Vector3.DOWN,frame_col)
 # Warm acoustic wainscot, above baseboard and under opaque framed wall
 # panels. Entirely flush on the inside face of the two existing solid walls.
 for side:float in [-1.,1.]:
  var inward:=Vector3(0,0,-side)
  var z:=side*1.346
  _quad(wood,Vector3(.115,floor_y+.472,z),Vector3(1.315,0,0),Vector3(0,.328,0),inward,wood_col,.9)
  _quad(metal,Vector3(.115,floor_y+.09,z),Vector3(1.315,0,0),Vector3(0,.053,0),inward,frame_col)
  _quad(metal,Vector3(.115,floor_y+.835,z),Vector3(1.315,0,0),Vector3(0,.025,0),inward,frame_col)
  for k in range(3):
   var cx:=-.79+float(k)*.90
   _quad(panels,Vector3(cx,floor_y+1.59,z),Vector3(.42,0,0),Vector3(0,.65,0),inward,dark_col)
   _quad(panels,Vector3(cx,floor_y+1.59,side*1.344),Vector3(.395,0,0),Vector3(0,.615,0),inward,inset_col)
   _quad(metal,Vector3(cx,floor_y+2.19,side*1.342),Vector3(.37,0,0),Vector3(0,.012,0),inward,bright_col)
  # Same design rhythm on the outside without a pretend window or opening.
  var outward:=Vector3(0,0,side)
  _quad(metal,Vector3(.12,floor_y+.10,side*1.574),Vector3(1.31,0,0),Vector3(0,.085,0),outward,frame_col)
  for k in range(4):
   var cx:=-.88+float(k)*.66
   _quad(panels,Vector3(cx,floor_y+1.40,side*1.574),Vector3(.295,0,0),Vector3(0,.92,0),outward,dark_col)
   _quad(panels,Vector3(cx,floor_y+1.40,side*1.576),Vector3(.268,0,0),Vector3(0,.885,0),outward,inset_col)
   _quad(metal,Vector3(cx,floor_y+2.28,side*1.578),Vector3(.245,0,0),Vector3(0,.014,0),outward,bright_col)
 # Counter cladding stays flush against west solid desk face; neither
 # terminal interaction nor original 0.90m desk collider is replaced.
 _quad(wood,Vector3(-.433,floor_y+.45,0),Vector3(0,0,.91),Vector3(0,.38,0),Vector3.LEFT,wood_col,1.1)
 for zz:float in [-.60,0.0,.60]:
  _quad(metal,Vector3(-.435,floor_y+.457,zz),Vector3(0,0,.015),Vector3(0,.375,0),Vector3.LEFT,frame_col)
 _quad(metal,Vector3(-.435,floor_y+.065,0),Vector3(0,0,.91),Vector3(0,.014,0),Vector3.LEFT,frame_col)
 # Flanking panels provide a coherent teller backdrop and retain the
 # original central vault emblem and Mateo's movement corridor.
 for zz:float in [-.97,.97]:
  _quad(wood,Vector3(1.237,floor_y+1.48,zz),Vector3(0,0,.30),Vector3(0,1.01,0),Vector3.LEFT,wood_col,.9)
  _quad(metal,Vector3(1.235,floor_y+2.43,zz),Vector3(0,0,.27),Vector3(0,.014,0),Vector3.LEFT,bright_col)
 # Rear exterior identity: cladding is opaque and remains flush to wall.
 for zz:float in [-1.0,0.0,1.0]:
  _quad(panels,Vector3(1.484,floor_y+1.35,zz),Vector3(0,0,.45),Vector3(0,.94,0),Vector3.RIGHT,inset_col)
  _quad(metal,Vector3(1.486,floor_y+2.275,zz),Vector3(0,0,.42),Vector3(0,.018,0),Vector3.RIGHT,frame_col)
 var mesh:=ArrayMesh.new()
 for st:SurfaceTool in [pavement,wood,metal,panels]:
  st.generate_tangents()
  st.commit(mesh)
  surfaces+=1
 art_mesh=MeshInstance3D.new()
 art_mesh.name="BankFinishMesh"
 art_mesh.mesh=mesh
 art_mesh.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
 add_child(art_mesh)
