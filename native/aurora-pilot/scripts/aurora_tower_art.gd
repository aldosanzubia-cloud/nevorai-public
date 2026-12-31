extends Node3D
## Original closed glass sculpture: no walkable interior or collision changes.
## Front coordinates exactly match source quads 458 and 464.
const PANELS=[
 [Vector3(8.71691354,.39652482,8.10182004),Vector3(10.35027035,.39652482,8.41150268),Vector3(10.35027035,6.25386796,8.11100733),Vector3(8.92924992,6.25386796,7.84158344)],
 [Vector3(10.35027035,.39652482,8.41150268),Vector3(11.98362717,.39652482,8.10182004),Vector3(11.77129078,6.25386796,7.84158344),Vector3(10.35027035,6.25386796,8.11100733)]
]
var triangles:=0
var recesses:=0
var closed_panels:=0
var _glass:StandardMaterial3D
var _environment:Environment
var _timer:=0.0

func setup(environment:Environment)->void:
 _environment=environment
 var concrete=StandardMaterial3D.new()
 concrete.albedo_texture=preload("res://assets/scans/concrete_wall_009-color.jpg")
 concrete.albedo_color=Color(.64,.65,.65)
 concrete.normal_enabled=true
 concrete.normal_texture=preload("res://assets/scans/concrete_wall_009-normal.png")
 concrete.normal_scale=.42
 concrete.roughness=.85
 concrete.metallic=0.0
 _glass=StandardMaterial3D.new()
 _glass.roughness=.1
 _glass.metallic=0.0
 _glass.albedo_color=Color(.24,.34,.39)
 var panel=StandardMaterial3D.new()
 panel.albedo_color=Color(.27,.30,.31)
 panel.roughness=.63
 var trim=StandardMaterial3D.new()
 trim.albedo_color=Color(.53,.55,.52)
 trim.roughness=.52
 var tools:Array[SurfaceTool]=[]
 for mat in [concrete,_glass,panel,trim]:
  mat.cull_mode=BaseMaterial3D.CULL_DISABLED
  var st=SurfaceTool.new()
  st.begin(Mesh.PRIMITIVE_TRIANGLES)
  st.set_material(mat)
  tools.append(st)
 for p in PANELS:
  # Through base/upper cap, plus shared jambs and floors. The rectangular
  # openings do not overlap any full sheet behind them.
  _rect(tools[0],p,0,1,0,.055)
  _rect(tools[0],p,0,1,.965,1)
  _rect(tools[0],p,0,.075,.055,.965)
  _rect(tools[0],p,.925,1,.055,.965)
  # Lower row: recessed closed service doors; no entrance or new collider.
  var bands:=[.055,.295,.465,.635,.805,.965]
  for i in range(5):
   var v0:float=bands[i]+.012
   var v1:float=bands[i+1]-.012
   _rect(tools[0],p,.075,.925,bands[i],v0)
   _rect(tools[0],p,.075,.925,v1,bands[i+1])
   _opening(tools[0],tools[2 if i==0 else 1],p,.075,.925,v0,v1,.040 if i==0 else .055)
   if i==0:
    closed_panels+=1
    # Visibly closed split and raised paired handles.
    _rect(tools[3],p,.495,.505,v0,v1,-.02)
    _rect(tools[3],p,.43,.46,.177,.205,-.023)
    _rect(tools[3],p,.54,.57,.177,.205,-.023)
   else:recesses+=1
 var mesh=ArrayMesh.new()
 for i in range(tools.size()):
  if i==0:tools[i].generate_tangents()
  tools[i].commit(mesh)
 var instance=MeshInstance3D.new()
 instance.name="RecessedGlassAndStone"
 instance.mesh=mesh
 add_child(instance)
 _update_glass_tint()

func _point(p:Array,u:float,v:float,depth:float=0.0)->Vector3:
 var point:Vector3=p[0].lerp(p[1],u).lerp(p[3].lerp(p[2],u),v)
 point.z-=depth
 return point

func _rect(st:SurfaceTool,p:Array,u0:float,u1:float,v0:float,v1:float,depth:float=0.0)->void:
 _quad(st,_point(p,u0,v0,depth),_point(p,u1,v0,depth),_point(p,u1,v1,depth),_point(p,u0,v1,depth))

func _opening(frame:SurfaceTool,pane:SurfaceTool,p:Array,u0:float,u1:float,v0:float,v1:float,depth:float)->void:
 var a:=_point(p,u0,v0)
 var b:=_point(p,u1,v0)
 var c:=_point(p,u1,v1)
 var d:=_point(p,u0,v1)
 var aa:=_point(p,u0,v0,depth)
 var bb:=_point(p,u1,v0,depth)
 var cc:=_point(p,u1,v1,depth)
 var dd:=_point(p,u0,v1,depth)
 _quad(frame,a,b,bb,aa)
 _quad(frame,b,c,cc,bb)
 _quad(frame,c,d,dd,cc)
 _quad(frame,d,a,aa,dd)
 _quad(pane,aa,bb,cc,dd)

func _quad(st:SurfaceTool,a:Vector3,b:Vector3,c:Vector3,d:Vector3)->void:
 var norm:=(b-a).cross(d-a).normalized()
 if norm.length_squared()<.9:return
 # Godot's front face is clockwise. Material texture takes world-scale UV.
 for v in [a,c,b,a,d,c]:
  var uv:=Vector2(v.x+v.z,v.y)/1.8
  if absf(norm.y)>.85:uv=Vector2(v.x,v.z)/1.8
  st.set_normal(norm)
  st.set_uv(uv)
  st.add_vertex(v)
 triangles+=2

func _process(delta:float)->void:
 _timer+=delta
 if _timer>=.2:
  _timer=0.0
  _update_glass_tint()

func _update_glass_tint()->void:
 if _environment==null or _environment.sky==null:return
 var sky=_environment.sky.sky_material as ProceduralSkyMaterial
 if sky==null:return
 # Opaque reflective-look tint, follows weather; not screen-space reflection.
 _glass.albedo_color=Color(.16,.22,.25).lerp(sky.sky_horizon_color,.30)
