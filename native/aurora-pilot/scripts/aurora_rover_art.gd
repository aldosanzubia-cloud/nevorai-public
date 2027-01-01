extends Node3D
## Original civilian Aurora utility rover. Presentation only, one opaque body
## batch and four shared wheel meshes. Geometry is in metres, local -Z forward.
const WHEEL_RADIUS:=.27
const ENVELOPE:=Vector3(1.50,1.48,2.50)
const PAINT:=Color("#527f77")
const UPPER:=Color("#739998")
const SHADE:=Color("#3d605e")
const DARK:=Color("#28383b")
const GLASS:=Color("#284758")
const GLASS_TINT:=Color("#314f61")
const METAL:=Color("#8e9e9e")
const LAMP:=Color("#f2dfaa")
const TAIL:=Color("#bd6750")
var near_triangles:=0
var far_triangles:=0
var selected_triangles:=0
var surfaces:=0
var body:MeshInstance3D
var wheels:Array[MeshInstance3D]=[]
var near_body_mesh:ArrayMesh
var far_body_mesh:ArrayMesh
var near_wheel_mesh:ArrayMesh
var far_wheel_mesh:ArrayMesh
var far_active:=false
var lod_mode:=-1
var wheel_angle:=0.0
var _body_uv_active:=false
const PAINT_COLOR=preload("res://assets/rover/rover_paint_color.png")
const PAINT_NORMAL=preload("res://assets/rover/rover_paint_normal.png")
const PAINT_ROUGH=preload("res://assets/rover/rover_paint_rough.png")

func _ready()->void:
 name="AuroraRoverArt"
 var body_mat:=_material(.49,.12)
 # One shared atlas: photographic modulation only on paint/upper coat;
 # trim, glass and lamps sample neutral patches. Same surface and LOD.
 body_mat.albedo_texture=PAINT_COLOR
 body_mat.normal_enabled=true
 body_mat.normal_texture=PAINT_NORMAL
 body_mat.normal_scale=.28
 body_mat.roughness_texture=PAINT_ROUGH
 body_mat.roughness_texture_channel=BaseMaterial3D.TEXTURE_CHANNEL_RED
 body_mat.texture_filter=BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
 var wheel_mat:=_material(.82,.04)
 near_body_mesh=_body(body_mat,false)
 far_body_mesh=_body(body_mat,true)
 near_wheel_mesh=_wheel(wheel_mat,false)
 far_wheel_mesh=_wheel(wheel_mat,true)
 body=_attach(near_body_mesh,"RoverBody",Vector3.ZERO)
 for side in [-1.0,1.0]:
  for z in [-.82,.82]:
   wheels.append(_attach(near_wheel_mesh,"Wheel%d"%wheels.size(),Vector3(side*.61,WHEEL_RADIUS,z)))
 near_triangles=_count(near_body_mesh)+4*_count(near_wheel_mesh)
 far_triangles=_count(far_body_mesh)+4*_count(far_wheel_mesh)
 selected_triangles=near_triangles
 surfaces=5

func _material(rough:float,metal:float)->StandardMaterial3D:
 var m:=StandardMaterial3D.new()
 m.vertex_color_use_as_albedo=true
 m.roughness=rough
 m.metallic=metal
 m.metallic_specular=.35
 return m

func _batch(m:StandardMaterial3D)->SurfaceTool:
 var s:=SurfaceTool.new()
 s.begin(Mesh.PRIMITIVE_TRIANGLES)
 s.set_material(m)
 return s

func _tri(s:SurfaceTool,a:Vector3,b:Vector3,c:Vector3,out:Vector3,col:Color)->void:
 var n:Vector3=(b-a).cross(c-a).normalized()
 if n.length_squared()<.5:return
 var ps:Array[Vector3]=[a,c,b]
 if n.dot(out)<0.0:
  n=-n
  ps=[a,b,c]
 for p in ps:
  s.set_normal(n)
  s.set_color(col)
  if _body_uv_active:s.set_uv(_body_uv(p,n,col))
  s.add_vertex(p)

# Face-local planar coordinates using the dominant outward normal, in
# body metres. Each triangle has a non-zero projected UV area and shares
# its face orientation with its neighbour; SurfaceTool computes tangents.
func _body_uv(p:Vector3,n:Vector3,col:Color)->Vector2:
 var an:=n.abs()
 var uv:Vector2
 if an.x>=an.y and an.x>=an.z:
  uv=Vector2((p.z+1.28)/2.56,1.0-p.y/1.48)
  if n.x<0:uv.x=1.0-uv.x
 elif an.y>=an.z:
  uv=Vector2((p.x+.77)/1.54,(p.z+1.28)/2.56)
  if n.y<0:uv.y=1.0-uv.y
 else:
  uv=Vector2((p.x+.77)/1.54,1.0-p.y/1.48)
  if n.z>0:uv.x=1.0-uv.x
 if col==PAINT or col==UPPER:
  return Vector2(.03,.03)+uv*.69
 return Vector2(.84,.84)+uv*.12

func _quad(s:SurfaceTool,a:Vector3,b:Vector3,c:Vector3,d:Vector3,out:Vector3,col:Color)->void:
 _tri(s,a,b,c,out,col)
 _tri(s,a,c,d,out,col)

func _box(s:SurfaceTool,p:Vector3,size:Vector3,col:Color)->void:
 var h:=size*.5
 var a:=p+Vector3(-h.x,-h.y,-h.z)
 var b:=p+Vector3(h.x,-h.y,-h.z)
 var c:=p+Vector3(h.x,h.y,-h.z)
 var d:=p+Vector3(-h.x,h.y,-h.z)
 var e:=p+Vector3(-h.x,-h.y,h.z)
 var f:=p+Vector3(h.x,-h.y,h.z)
 var g:=p+Vector3(h.x,h.y,h.z)
 var j:=p+Vector3(-h.x,h.y,h.z)
 _quad(s,a,b,c,d,Vector3.FORWARD,col)
 _quad(s,e,f,g,j,Vector3.BACK,col)
 _quad(s,a,e,j,d,Vector3.LEFT,col)
 _quad(s,b,f,g,c,Vector3.RIGHT,col)
 _quad(s,d,c,g,j,Vector3.UP,col)
 _quad(s,a,b,f,e,Vector3.DOWN,col)

func _ring(z:float,w:float,h:float)->Array[Vector3]:
 return [
  Vector3(-w+.06,.33,z),Vector3(w-.06,.33,z),
  Vector3(w,.43,z),Vector3(w,h-.065,z),
  Vector3(w-.08,h,z),Vector3(-w+.08,h,z),
  Vector3(-w,h-.065,z),Vector3(-w,.43,z)
 ]

func _body(m:StandardMaterial3D,far:bool)->ArrayMesh:
 _body_uv_active=true
 var s:=_batch(m)
 # Low bonnet, broadened mid-body and distinct rising rear deck.
 var rings:Array=[_ring(-1.18,.47,.62),_ring(-.96,.52,.69),_ring(-.48,.54,.77),_ring(.65,.54,.77),_ring(1.16,.49,.72)]
 for k in range(rings.size()-1):
  var a:Array=rings[k]
  var b:Array=rings[k+1]
  for i in range(8):
   var j:=(i+1)%8
   var normal:Vector3=(a[i]+a[j])*.5-Vector3(0,.53,a[i].z)
   _quad(s,a[i],a[j],b[j],b[i],normal,DARK if i in [0,1,7] else UPPER if i in [3,4,5] else PAINT)
 for k in [0,rings.size()-1]:
  var r:Array=rings[k]
  for i in range(8):
   _tri(s,Vector3(0,.52,r[0].z),r[i],r[(i+1)%8],Vector3.FORWARD if k==0 else Vector3.BACK,PAINT)
 # Separate, tapered cabin with thick glazing in dark frames. The downward
 # roof slopes front/back; windows are flush inset panels on the cabin faces.
 var a:=Vector3(-.49,.755,-.48);var b:=Vector3(.49,.755,-.48)
 var c:=Vector3(.40,1.30,-.14);var d:=Vector3(-.40,1.30,-.14)
 var e:=Vector3(-.49,.755,.84);var f:=Vector3(.49,.755,.84)
 var g:=Vector3(.40,1.30,.58);var j:=Vector3(-.40,1.30,.58)
 _quad(s,a,b,c,d,Vector3(0,1,-1),DARK)
 _quad(s,e,f,g,j,Vector3(0,1,1),DARK)
 _quad(s,a,e,j,d,Vector3.LEFT,DARK)
 _quad(s,b,f,g,c,Vector3.RIGHT,DARK)
 _quad(s,d,c,g,j,Vector3.UP,UPPER)
 # windscreen and hatch are slightly outward along the actual plane normal
 _quad(s,a.lerp(d,.12).lerp(b.lerp(c,.12),.075)+Vector3(0,.002,-.004),b.lerp(c,.12).lerp(a.lerp(d,.12),.075)+Vector3(0,.002,-.004),b.lerp(c,.92).lerp(a.lerp(d,.92),.075)+Vector3(0,.002,-.004),a.lerp(d,.92).lerp(b.lerp(c,.92),.075)+Vector3(0,.002,-.004),Vector3(0,1,-1),GLASS)
 _quad(s,e.lerp(j,.17).lerp(f.lerp(g,.17),.11)+Vector3(0,.002,.004),f.lerp(g,.17).lerp(e.lerp(j,.17),.11)+Vector3(0,.002,.004),f.lerp(g,.90).lerp(e.lerp(j,.90),.11)+Vector3(0,.002,.004),e.lerp(j,.90).lerp(f.lerp(g,.90),.11)+Vector3(0,.002,.004),Vector3(0,1,1),GLASS_TINT)
 for side in [-1.0,1.0]:
  # Side glass split into passenger windows; gap is a structural B pillar.
  for interval in [Vector2(.06,.49),Vector2(.54,.94)]:
   var p0:=_side_corner(side,interval.x,.16)
   var p1:=_side_corner(side,interval.y,.16)
   var p2:=_side_corner(side,interval.y,.91)
   var p3:=_side_corner(side,interval.x,.91)
   _quad(s,p0,p1,p2,p3,Vector3(side,0,0),GLASS_TINT)
  # Broad rocker bar, shaped tire arches and subtle bumper corners.
  _box(s,Vector3(side*.54,.42,0),Vector3(.11,.10,1.02),DARK)
  for z in [-.82,.82]:
   _arch(s,side,z,8 if far else 12)
  _box(s,Vector3(side*.29,.596,-1.188),Vector3(.27,.075,.026),LAMP)
  _box(s,Vector3(side*.39,.626,1.169),Vector3(.13,.09,.023),TAIL)
  if not far:
   _box(s,Vector3(side*.551,.69,-.02),Vector3(.023,.036,.115),DARK)
   _box(s,Vector3(side*.551,.69,.46),Vector3(.023,.036,.115),DARK)
   _box(s,Vector3(side*.552,.582,.24),Vector3(.012,.19,.012),SHADE)
   # mirrors, door hinges and compact top cargo rails, all visibly civilian.
   _box(s,Vector3(side*.57,.965,-.31),Vector3(.18,.087,.10),DARK)
   _box(s,Vector3(side*.57,.965,-.251),Vector3(.13,.060,.013),METAL)
   _box(s,Vector3(side*.31,1.325,.23),Vector3(.042,.05,.64),DARK)
   _box(s,Vector3(side*.31,1.37,-.045),Vector3(.07,.05,.08),METAL)
   _box(s,Vector3(side*.31,1.37,.50),Vector3(.07,.05,.08),METAL)
 # Physical visual bumper (no collision) stays within 2.5m.
 _box(s,Vector3(0,.375,-1.20),Vector3(1.01,.15,.08),DARK)
 _box(s,Vector3(0,.38,1.19),Vector3(1.02,.15,.09),DARK)
 _box(s,Vector3(0,.52,-1.187),Vector3(.34,.12,.02),DARK)
 _box(s,Vector3(0,.57,1.169),Vector3(.22,.06,.017),METAL)
 if not far:
  for x in [-.12,-.06,0.0,.06,.12]:
   _box(s,Vector3(x,.52,-1.201),Vector3(.018,.09,.012),METAL)
  for z in [-.045,.50]:
   _box(s,Vector3(0,1.39,z),Vector3(.68,.028,.055),DARK)
  _box(s,Vector3(0,.775,.98),Vector3(.23,.025,.07),SHADE)
 s.generate_tangents()
 _body_uv_active=false
 return s.commit()

func _side_corner(side:float,u:float,v:float)->Vector3:
 # Bilinear interpolation on the coplanar side wall; glass offset is 4mm.
 var front:=Vector3(side*lerpf(.49,.40,v),lerpf(.755,1.30,v),lerpf(-.48,-.14,v))
 var rear:=Vector3(front.x,front.y,lerpf(.84,.58,v))
 return front.lerp(rear,u)+Vector3(side*.004,0,0)

func _arch(s:SurfaceTool,side:float,z:float,segments:int)->void:
 # Half radial rocker fender trims follow tires without masking contact.
 for i in range(segments):
  var a:=PI*float(i)/segments
  var b:=PI*float(i+1)/segments
  var x:=side*.673
  var a0:=Vector3(x,.27+sin(a)*.282,z+cos(a)*.282)
  var b0:=Vector3(x,.27+sin(b)*.282,z+cos(b)*.282)
  var a1:=Vector3(x,.27+sin(a)*.33,z+cos(a)*.33)
  var b1:=Vector3(x,.27+sin(b)*.33,z+cos(b)*.33)
  _quad(s,a0,b0,b1,a1,Vector3(side,0,0),DARK)
  _quad(s,a1,b1,Vector3(side*.53,b1.y,b1.z),Vector3(side*.53,a1.y,a1.z),Vector3(0,sin((a+b)*.5),cos((a+b)*.5)),SHADE)

func _wheel_ring(s:SurfaceTool,x0:float,x1:float,r0:float,r1:float,c:Color,n:int)->void:
 for i in range(n):
  var a:=TAU*float(i)/n
  var b:=TAU*float(i+1)/n
  _quad(s,Vector3(x0,cos(a)*r0,sin(a)*r0),Vector3(x0,cos(b)*r0,sin(b)*r0),Vector3(x1,cos(b)*r1,sin(b)*r1),Vector3(x1,cos(a)*r1,sin(a)*r1),Vector3(0,cos((a+b)*.5),sin((a+b)*.5)),c)

func _cap(s:SurfaceTool,x:float,r0:float,r1:float,c:Color,n:int)->void:
 var out:=Vector3(signf(x),0,0)
 for i in range(n):
  var a:=TAU*float(i)/n
  var b:=TAU*float(i+1)/n
  var p:=Vector3(x,cos(a)*r1,sin(a)*r1)
  var q:=Vector3(x,cos(b)*r1,sin(b)*r1)
  if r0==0.0:
   _tri(s,Vector3(x,0,0),p,q,out,c)
  else:
   _quad(s,Vector3(x,cos(a)*r0,sin(a)*r0),p,q,Vector3(x,cos(b)*r0,sin(b)*r0),out,c)

func _wheel(m:StandardMaterial3D,far:bool)->ArrayMesh:
 var s:=_batch(m)
 var n:=8 if far else 16
 _wheel_ring(s,-.105,-.080,.235,.27,DARK,n)
 _wheel_ring(s,-.080,.080,.27,.27,Color("#22292a"),n)
 _wheel_ring(s,.080,.105,.27,.235,DARK,n)
 for side in [-1.0,1.0]:
  var x:float=side*.105
  _cap(s,x,.14,.235,Color("#394447"),n)
  _cap(s,x+side*.001,0.0,.14,METAL,n)
  if not far:
   _cap(s,x+side*.002,0.0,.047,SHADE,n)
   for j in range(5):
    var ang:=TAU*float(j)/5.0
    var d:=Vector3(0,cos(ang),sin(ang))
    var t:=Vector3(0,-sin(ang),cos(ang))*.016
    var c:=Vector3(x+side*.003,0,0)+d*.095
    _quad(s,c-d*.042-t,c+d*.042-t,c+d*.042+t,c-d*.042+t,Vector3(side,0,0),DARK)
 return s.commit()

func _attach(mesh:ArrayMesh,label:String,at:Vector3)->MeshInstance3D:
 var node:=MeshInstance3D.new()
 node.name=label
 node.mesh=mesh
 node.position=at
 node.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
 add_child(node)
 return node

func _count(mesh:ArrayMesh)->int:
 return int(mesh.surface_get_array_len(0)/3)

func update_motion(distance:float,player_pos:Vector3,camera_pos:Vector3,mode:int)->void:
 if not is_instance_valid(body):return
 if is_finite(distance):
  wheel_angle=fposmod(wheel_angle-clampf(distance,-50.0,50.0)/WHEEL_RADIUS,TAU)
  for w in wheels:w.rotation.x=wheel_angle
 var use_far:=false
 if player_pos.is_finite() and camera_pos.is_finite() and mode in [0,1,2]:
  var d2:=minf(global_position.distance_squared_to(player_pos),global_position.distance_squared_to(camera_pos))
  var entry:float=[13.0,18.0,24.0][mode]
  var exit:float=[10.5,15.0,20.0][mode]
  use_far=d2>=exit*exit if far_active and lod_mode==mode else d2>=entry*entry
 lod_mode=mode
 if use_far==far_active:return
 far_active=use_far
 body.mesh=far_body_mesh if far_active else near_body_mesh
 for w in wheels:w.mesh=far_wheel_mesh if far_active else near_wheel_mesh
 selected_triangles=far_triangles if far_active else near_triangles
