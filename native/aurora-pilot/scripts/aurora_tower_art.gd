extends Node3D
## Closed architectural landmark, original thin solid footprint. V35 gives
## the original two folded front faces a complete shell, not a new building.
## No doors open, no interior and no collision change.
const PANELS=[
 [Vector3(8.71691354,.39652482,8.10182004),Vector3(10.35027035,.39652482,8.41150268),Vector3(10.35027035,6.25386796,8.11100733),Vector3(8.92924992,6.25386796,7.84158344)],
 [Vector3(10.35027035,.39652482,8.41150268),Vector3(11.98362717,.39652482,8.10182004),Vector3(11.77129078,6.25386796,7.84158344),Vector3(10.35027035,6.25386796,8.11100733)]
]
const BACK_Z:=7.83
const BANDS:=[.075,.285,.445,.605,.765,.925]
var triangles:=0
var recesses:=0
var closed_panels:=0
var wrapped_faces:=0
var foundation_segments:=0
var _glass:StandardMaterial3D
var _environment:Environment
var _timer:=0.0

func setup(environment:Environment,ground:Node3D=null)->void:
 _environment=environment
 var concrete=StandardMaterial3D.new()
 concrete.albedo_texture=preload("res://assets/scans/concrete_wall_009-color.jpg")
 concrete.albedo_color=Color(.74,.73,.68)
 concrete.normal_enabled=true
 concrete.normal_texture=preload("res://assets/scans/concrete_wall_009-normal.png")
 concrete.normal_scale=.42
 concrete.roughness=.85
 concrete.roughness_texture=preload("res://assets/scans/concrete_wall_009-rough.jpg")
 concrete.roughness_texture_channel=BaseMaterial3D.TEXTURE_CHANNEL_RED
 concrete.texture_filter=BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
 _glass=StandardMaterial3D.new()
 _glass.roughness=.16
 _glass.metallic=0.0
 _glass.vertex_color_use_as_albedo=true
 _glass.albedo_color=Color(.24,.34,.39)
 var panel=StandardMaterial3D.new()
 panel.albedo_color=Color(.18,.23,.24)
 panel.roughness=.68
 var trim=StandardMaterial3D.new()
 trim.albedo_color=Color(.63,.66,.62)
 trim.roughness=.48
 trim.metallic=.35
 var tools:Array[SurfaceTool]=[]
 for mat in [concrete,_glass,panel,trim]:
  mat.cull_mode=BaseMaterial3D.CULL_DISABLED
  var st=SurfaceTool.new()
  st.begin(Mesh.PRIMITIVE_TRIANGLES)
  st.set_material(mat)
  tools.append(st)
 for idx in range(PANELS.size()):
  var p:Array=PANELS[idx]
  _front(tools,p,idx)
  _wrap_back(tools,p,idx)
 # Close the shell around the front fold: both narrow returns and the two
 # roof and underfloor halves meet at the original authored seam.
 var left:Array=PANELS[0]
 var right:Array=PANELS[1]
 _quad(tools[0],_rear(left[0]),left[0],left[3],_rear(left[3]))
 _quad(tools[0],right[1],_rear(right[1]),_rear(right[2]),right[2])
 wrapped_faces+=2
 for p in PANELS:
  _quad(tools[3],p[3],p[2],_rear(p[2]),_rear(p[3]))
  _quad(tools[0],_rear(p[0]),_rear(p[1]),p[1],p[0])
  wrapped_faces+=2
 if is_instance_valid(ground) and ground.has_method("ground_height"):
  # Connect the actual visual base edge to the independent ground surface,
  # sampled densely along the original footprint. No collision construction.
  for p in PANELS:
   _foundation(tools[0],p[0],p[1],ground)
   _foundation(tools[0],_rear(p[1]),_rear(p[0]),ground)
  _foundation(tools[0],_rear(left[0]),left[0],ground)
  _foundation(tools[0],right[1],_rear(right[1]),ground)
 var mesh=ArrayMesh.new()
 for i in range(tools.size()):
  if i==0:tools[i].generate_tangents()
  tools[i].commit(mesh)
 var instance=MeshInstance3D.new()
 instance.name="RecessedGlassAndStone"
 instance.mesh=mesh
 add_child(instance)
 _update_glass_tint()

func _front(tools:Array[SurfaceTool],p:Array,index:int)->void:
 # Plinth, crown and solid piers preserve the exact old front outline.
 _rect(tools[2],p,0,1,0,.045)
 _rect(tools[0],p,0,1,.045,.075)
 _rect(tools[2],p,0,1,.925,.965)
 _rect(tools[3],p,0,1,.965,.976)
 _rect(tools[0],p,0,1,.976,1)
 _rect(tools[0],p,0,.075,.075,.925)
 _rect(tools[0],p,.925,1,.075,.925)
 for row in range(5):
  var lo:float=BANDS[row]
  var hi:float=BANDS[row+1]
  var v0:=lo+.020
  var v1:=hi-.010
  # The dark spandrel and bright thin sill divide each row. All recesses
  # actually replace the plane beneath them; no overlapping backing sheet.
  _rect(tools[2],p,.075,.925,lo,lo+.014)
  _rect(tools[3],p,.075,.925,lo+.014,v0)
  _rect(tools[2],p,.075,.925,v1,hi)
  _rect(tools[3],p,.486,.514,v0,v1)
  for bay in range(2):
   var u0:=.075 if bay==0 else .514
   var u1:=.486 if bay==0 else .925
   if row==0:
    # Closed opaque service enclosure: no doorway, no opening, no handle.
    _opening(tools[0],tools[2],p,u0,u1,v0,v1,.032,Color.WHITE)
    for slat in range(4):
     var y:=v0+.018+float(slat)*.023
     _rect(tools[3],p,u0+.045,u1-.045,y,y+.006,.024)
    closed_panels+=1
   else:
    # Distinct but restrained tones across glazed bays. Reflected sky tint
    # above is multiplied by these baked vertex colors, no new texture.
    var tone:=Color(.82,.94,1.0) if (row+bay+index)%3==0 else Color(.66,.79,.86)
    if (row+bay*2+index)%7==0:tone=Color(.94,.88,.74)
    _opening(tools[0],tools[1],p,u0,u1,v0,v1,.042,tone)
    recesses+=1

func _foundation(st:SurfaceTool,from:Vector3,to:Vector3,ground:Node3D)->void:
 var segments:=maxi(1,ceili(from.distance_to(to)/.24))
 for i in range(segments):
  var a:=from.lerp(to,float(i)/segments)
  var b:=from.lerp(to,float(i+1)/segments)
  var low_a:=Vector3(a.x,minf(a.y-.005,float(ground.ground_height(a.x,a.z))-.015),a.z)
  var low_b:=Vector3(b.x,minf(b.y-.005,float(ground.ground_height(b.x,b.z))-.015),b.z)
  _quad(st,low_a,low_b,b,a)
  foundation_segments+=1

func _rear(point:Vector3)->Vector3:
 return Vector3(point.x,point.y,BACK_Z)

func _wrap_back(tools:Array[SurfaceTool],front:Array,index:int)->void:
 # Reverse u for an outward -Z normal. The shallow cladding is closed solid
 # and meets side returns and roof; it does not claim more internal depth.
 var p:Array=[_rear(front[1]),_rear(front[0]),_rear(front[3]),_rear(front[2])]
 _rect(tools[0],p,0,.10,0,1)
 _rect(tools[0],p,.90,1,0,1)
 _rect(tools[2],p,.10,.90,0,.075)
 _rect(tools[2],p,.10,.90,.925,.965)
 _rect(tools[3],p,.10,.90,.965,1)
 for row in range(5):
  var lo:float=BANDS[row]
  var hi:float=BANDS[row+1]
  _rect(tools[3],p,.10,.90,lo,lo+.016)
  _rect(tools[2],p,.10,.90,hi-.012,hi)
  _rect(tools[0],p,.10,.20,lo+.016,hi-.012)
  _rect(tools[0],p,.80,.90,lo+.016,hi-.012)
  _rect(tools[3],p,.475,.525,lo+.016,hi-.012)
  for bay in range(2):
   var u0:=.20 if bay==0 else .525
   var u1:=.475 if bay==0 else .80
   if row==0:
    _rect(tools[2],p,u0,u1,lo+.016,hi-.012)
   else:
    # Narrow opaque tinted rear panes. They all share the front glass
    # material, with a darker baked tone appropriate to the shadow side.
    var tone:=Color(.58,.72,.79) if (row+bay+index)%2==0 else Color(.72,.84,.88)
    _rect(tools[1],p,u0,u1,lo+.016,hi-.012,0.0,tone)
  wrapped_faces+=1

func _point(p:Array,u:float,v:float,depth:float=0.0)->Vector3:
 var point:Vector3=p[0].lerp(p[1],u).lerp(p[3].lerp(p[2],u),v)
 point.z-=depth
 return point

func _rect(st:SurfaceTool,p:Array,u0:float,u1:float,v0:float,v1:float,depth:float=0.0,tone:=Color.WHITE)->void:
 _quad(st,_point(p,u0,v0,depth),_point(p,u1,v0,depth),_point(p,u1,v1,depth),_point(p,u0,v1,depth),tone)

func _opening(frame:SurfaceTool,pane:SurfaceTool,p:Array,u0:float,u1:float,v0:float,v1:float,depth:float,tone:Color)->void:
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
 _quad(pane,aa,bb,cc,dd,tone)

func _quad(st:SurfaceTool,a:Vector3,b:Vector3,c:Vector3,d:Vector3,tone:=Color.WHITE)->void:
 # Use per-triangle normals because the folded/tapered facade has small
 # non-planar quads. Dominant planar face projection keeps UVs coherent.
 for points in [[a,c,b],[a,d,c]]:
  var norm:Vector3=(points[2]-points[0]).cross(points[1]-points[0]).normalized()
  if norm.length_squared()<.9:continue
  var an:=norm.abs()
  for v:Vector3 in points:
   var uv:Vector2=(Vector2(v.x,v.z) if an.y>=an.x and an.y>=an.z else (Vector2(v.z,v.y) if an.x>an.z else Vector2(v.x,v.y)))/1.8
   st.set_normal(norm)
   st.set_uv(uv)
   var tint:=tone
   if tone!=Color.WHITE and (v==c or v==d):tint=tone.lightened(.12)
   st.set_color(tint)
   st.add_vertex(v)
  triangles+=1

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
 _glass.albedo_color=Color(.16,.22,.25).lerp(sky.sky_horizon_color,.38)
