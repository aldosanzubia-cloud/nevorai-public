extends Node3D
## V51 prototype: a read-only civic weather and impact observatory.
## Local authoring frame retained from first prototype. Cardinal transform
## places the revised plot x9..13.4,z-1.45..1.85, facing south (+Z).
## No modification to previous terrain.
const SITE_OFFSET:=Vector3(30.0,-.071,-14.65)
const SITE_YAW:=-PI*.5
const PLOT:=Rect2(Vector2(13.2,16.6),Vector2(3.3,4.4))
const RAMP:=Rect2(Vector2(16.5,17.9),Vector2(1.25,1.8))
const FLOOR:=.53
const BOTTOM:=.10
const CEILING:=2.92
const CONSOLE:=Vector3(13.58,1.45,18.8)
const STONE:=Color("#bbb6a6")
const DARK:=Color("#425c5c")
const METAL:=Color("#667f7a")
const COPPER:=Color("#a47b51")
const GLASS:=Color("#375c67")
# V55: the original celestial observation ring remains the core of this
# paired passive weather collector. Its decorative housing is entirely
# above the non-accessible roof, within the established building footprint.
const BASE_TRIANGLES:=1168
const COLLECTOR_TRIANGLES:=70
const COLLECTOR_COLOR:=Color("#59888a")
var triangles:=0
var surfaces:=0
var collider_count:=0
var terrain_min:=0.0
var terrain_max:=0.0
var world_terrain_min:=0.0
var world_terrain_max:=0.0
var ramp_max_grade:=0.0
var ramp_faces:=PackedVector3Array()
var enabled:=false
var _solid:StaticBody3D
var _physical:Array[PackedVector3Array]=[]
var _visual:Array[PackedVector3Array]=[]
var _foundation:SurfaceTool
var _walls:SurfaceTool
var _detail:SurfaceTool
var _console_count:=0
# V52 presentation only. It follows actual simulation sources; the screen
# never creates weather, events, save data, HUD or collision geometry.
const READOUT_PERIOD:=0.25
const READOUT_DISTANCES:=[2.7,3.5,4.2]
const SHORT_IMPACT:={
 "idle":"SIN IMPACTO", "warning":"ALERTA", "falling":"EN DESCENSO",
 "waiting_clear":"EVACUAR ZONA", "impact":"IMPACTO CONFIRMADO",
 "complete":"CRÁTER REGISTRADO", "error":"NO DISPONIBLE"
}
var readout:Node3D
var readout_weather:Label3D
var readout_impact:Label3D
var readout_updates:=0
var readout_samples:=0
var _readout_actor:Node3D
var _readout_weather_source:Node
var _readout_impact_source:Node
var _readout_quality:Node
var _readout_clock:Timer

func _clip(poly:PackedVector3Array,axis:int,edge:float,greater:bool)->PackedVector3Array:
 var out:=PackedVector3Array()
 if poly.is_empty():return out
 var a:=poly[-1]
 var ia:=a[axis]>=edge if greater else a[axis]<=edge
 for b in poly:
  var ib:=b[axis]>=edge if greater else b[axis]<=edge
  if ia!=ib:out.append(a.lerp(b,(edge-a[axis])/(b[axis]-a[axis])))
  if ib:out.append(b)
  a=b;ia=ib
 return out

func _clipped(face:PackedVector3Array,rect:Rect2)->PackedVector3Array:
 var p:=_clip(face,0,rect.position.x,true)
 p=_clip(p,0,rect.end.x,false)
 p=_clip(p,2,rect.position.y,true)
 return _clip(p,2,rect.end.y,false)

func _range(rect:Rect2,faces:Array[PackedVector3Array])->Vector2:
 var lo:=INF;var hi:=-INF
 for f in faces:
  for v in _clipped(f,rect):
   lo=minf(lo,v.y);hi=maxf(hi,v.y)
 return Vector2(lo,hi)

func _height(faces:Array[PackedVector3Array],p:Vector2)->float:
 var h:=-INF
 for f in faces:
  var a:=Vector2(f[0].x,f[0].z)
  var b:=Vector2(f[1].x,f[1].z)-a
  var c:=Vector2(f[2].x,f[2].z)-a
  var denom:=b.cross(c)
  if absf(denom)<.0000001:continue
  var q:=p-a;var u:=q.cross(c)/denom;var v:=b.cross(q)/denom
  if u<-.00001 or v<-.00001 or u+v>1.00001:continue
  h=maxf(h,f[0].y+(f[1].y-f[0].y)*u+(f[2].y-f[0].y)*v)
 return h

func _terrain(p:Vector2)->float:
 var a:=_height(_physical,p);var b:=_height(_visual,p)
 return maxf(a,b) if is_finite(a) and is_finite(b) else -INF

func _model_point(p:Vector3)->Vector3:
 # Inverse cardinal transform, exact axes to avoid trigonometric drift.
 return Vector3(p.z-SITE_OFFSET.z,p.y-SITE_OFFSET.y,SITE_OFFSET.x-p.x)

func _candidate(face:PackedVector3Array)->bool:
 # Filter cheaply before exact footprint clipping; full ground remains intact.
 var lo:=Vector2(INF,INF);var hi:=Vector2(-INF,-INF)
 for v in face:lo=lo.min(Vector2(v.x,v.z));hi=hi.max(Vector2(v.x,v.z))
 return lo.x<=RAMP.end.x+.001 and hi.x>=PLOT.position.x-.001 and lo.y<=PLOT.end.y+.001 and hi.y>=PLOT.position.y-.001

func setup(expansion:Node3D)->bool:
 if enabled or not is_instance_valid(expansion) or not expansion.matched_context:return false
 for bname in ["ExpandedGroundNorth"]:
  var b:=expansion.get_node_or_null(bname)
  if not b or b.get_child_count()!=1:return false
  var s=b.get_child(0).shape
  if not s is ConcavePolygonShape3D:return false
  var pts:PackedVector3Array=s.get_faces()
  for i in range(0,pts.size(),3):
   var f:=PackedVector3Array([_model_point(pts[i]),_model_point(pts[i+1]),_model_point(pts[i+2])])
   if _candidate(f):_physical.append(f)
 for row in expansion.triangles:
  var f:=PackedVector3Array([_model_point(row[0]),_model_point(row[1]),_model_point(row[2])])
  if _candidate(f):_visual.append(f)
 var p:=_range(PLOT,_physical);var v:=_range(PLOT,_visual)
 terrain_min=minf(p.x,v.x);terrain_max=maxf(p.y,v.y)
 world_terrain_min=terrain_min+SITE_OFFSET.y;world_terrain_max=terrain_max+SITE_OFFSET.y
 if not p.is_finite() or not v.is_finite() or BOTTOM>terrain_min-.02 or FLOOR<terrain_max+.045:return false
 # Build ramp top on actual upper physical/rendered surface, grounding outer
 # toe with 1cm lip; linear join to exact platform surface. Dense test before
 # any world nodes/collisions are created.
 var grid:Array[PackedVector3Array]=[]
 for i in range(5):
  var row:=PackedVector3Array()
  var x:=lerpf(RAMP.position.x,RAMP.end.x,i/4.0)
  for j in range(10):
   var z:=lerpf(RAMP.position.y,RAMP.end.y,j/9.0)
   var ground:=_terrain(Vector2(RAMP.end.x,z))
   if not is_finite(ground):return false
   row.append(Vector3(x,lerpf(FLOOR,ground+.012,i/4.0),z))
  grid.append(row)
 for i in range(4):
  for j in range(9):
   var a:Vector3=grid[i][j];var b:Vector3=grid[i+1][j];var c:Vector3=grid[i+1][j+1];var d:Vector3=grid[i][j+1]
   for f in [PackedVector3Array([a,b,c]),PackedVector3Array([a,c,d])]:
    var n:Vector3=(f[1]-f[0]).cross(f[2]-f[0]).normalized()
    var grade:=Vector2(n.x,n.z).length()/absf(n.y)
    ramp_max_grade=maxf(ramp_max_grade,grade)
    if grade>.23:return false
    for u in range(9):
     for w in range(9-u):
      var q:Vector3=f[0]+(f[1]-f[0])*(u/8.0)+(f[2]-f[0])*(w/8.0)
      if q.y<_terrain(Vector2(q.x,q.z))+.002:return false
    # Godot clockwise viewed above: cross points down.
    if n.y<0:ramp_faces.append_array(f)
    else:ramp_faces.append_array(PackedVector3Array([f[0],f[2],f[1]]))
 if ramp_faces.is_empty():return false
 name="AuroraObservatory"
 position=SITE_OFFSET
 rotation.y=SITE_YAW
 _solid=StaticBody3D.new();_solid.name="ObservatoryStructure";_solid.collision_layer=1;_solid.collision_mask=6;add_child(_solid)
 _foundation=_batch(_material("concrete_pavement_02","normal.webp","arm.jpg",BaseMaterial3D.TEXTURE_CHANNEL_GREEN))
 _walls=_batch(_material("concrete_wall_009","normal.png","rough.jpg",BaseMaterial3D.TEXTURE_CHANNEL_RED))
 var m:=StandardMaterial3D.new();m.vertex_color_use_as_albedo=true;m.roughness=.64;m.metallic=.14
 _detail=_batch(m)
 _build(grid)
 _commit(_foundation,"MineralPaving")
 _commit(_walls,"FramedConcrete")
 _commit(_detail,"CivicInstrument")
 if triangles!=BASE_TRIANGLES+COLLECTOR_TRIANGLES or surfaces!=3:return false
 enabled=true
 return true

func _material(stem:String,normal:String,rough:String,channel:int)->StandardMaterial3D:
 var m:=StandardMaterial3D.new()
 m.albedo_texture=load("res://assets/scans/"+stem+"-color.jpg")
 m.normal_texture=load("res://assets/scans/"+stem+"-"+normal)
 m.roughness_texture=load("res://assets/scans/"+stem+"-"+rough)
 m.roughness_texture_channel=channel
 m.vertex_color_use_as_albedo=true;m.vertex_color_is_srgb=true
 m.normal_enabled=true;m.normal_scale=.42;m.roughness=.84
 m.texture_filter=BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
 return m

func _batch(m:StandardMaterial3D)->SurfaceTool:
 var s:=SurfaceTool.new();s.begin(Mesh.PRIMITIVE_TRIANGLES);s.set_material(m);return s

func _tri(s:SurfaceTool,a:Vector3,b:Vector3,c:Vector3,n_hint:Vector3,color:Color)->void:
 var n:Vector3=(b-a).cross(c-a).normalized()
 if n.length_squared()<.5:return
 var points:Array[Vector3]=[a,c,b]
 if n.dot(n_hint)<0:
  n=-n;points=[a,b,c]
 for p in points:
  s.set_normal(n);s.set_color(color)
  s.set_uv(Vector2(p.x,p.z)/1.8 if absf(n.y)>.5 else (Vector2(p.z,p.y) if absf(n.x)>.5 else Vector2(p.x,p.y))/1.8)
  s.add_vertex(p)

func _quad(s:SurfaceTool,a:Vector3,b:Vector3,c:Vector3,d:Vector3,n:Vector3,color:Color)->void:
 _tri(s,a,b,c,n,color);_tri(s,a,c,d,n,color)

func _box(s:SurfaceTool,center:Vector3,sz:Vector3,color:Color,collision:=false)->void:
 var h:=sz*.5
 var a:=center+Vector3(-h.x,-h.y,-h.z);var b:=center+Vector3(h.x,-h.y,-h.z)
 var c:=center+Vector3(h.x,h.y,-h.z);var d:=center+Vector3(-h.x,h.y,-h.z)
 var e:=center+Vector3(-h.x,-h.y,h.z);var f:=center+Vector3(h.x,-h.y,h.z)
 var g:=center+Vector3(h.x,h.y,h.z);var j:=center+Vector3(-h.x,h.y,h.z)
 _quad(s,a,b,c,d,Vector3.FORWARD,color);_quad(s,e,f,g,j,Vector3.BACK,color)
 _quad(s,a,e,j,d,Vector3.LEFT,color);_quad(s,b,f,g,c,Vector3.RIGHT,color)
 _quad(s,d,c,g,j,Vector3.UP,color);_quad(s,a,b,f,e,Vector3.DOWN,color)
 if collision:
  var sh:=BoxShape3D.new();sh.size=sz
  var col:=CollisionShape3D.new();col.shape=sh;col.position=center;_solid.add_child(col);collider_count+=1

func _ring(s:SurfaceTool,center:Vector3,rad:float,width:float,color:Color)->void:
 # Vertical annular instrument, parallel to west wall; not a weapon.
 for i in range(24):
  var a:=TAU*i/24.0;var b:=TAU*(i+1)/24.0
  var ua:=Vector3(0,cos(a),sin(a));var ub:=Vector3(0,cos(b),sin(b))
  for face in [-1.0,1.0]:
   var offset:=Vector3(face*.018,0,0)
   _quad(s,center+ua*rad+offset,center+ub*rad+offset,center+ub*(rad-width)+offset,center+ua*(rad-width)+offset,Vector3(face,0,0),color)
  _quad(s,center+ua*rad-Vector3(.018,0,0),center+ub*rad-Vector3(.018,0,0),center+ub*rad+Vector3(.018,0,0),center+ua*rad+Vector3(.018,0,0),(ua+ub).normalized(),color)
  _quad(s,center+ua*(rad-width)-Vector3(.018,0,0),center+ub*(rad-width)-Vector3(.018,0,0),center+ub*(rad-width)+Vector3(.018,0,0),center+ua*(rad-width)+Vector3(.018,0,0),-(ua+ub).normalized(),color)

func _build(grid:Array[PackedVector3Array])->void:
 # Main floor and enclosing wall collision boxes are exactly their art.
 _box(_foundation,Vector3(14.85,(BOTTOM+FLOOR)*.5,18.8),Vector3(3.30,FLOOR-BOTTOM,4.40),Color.WHITE,true)
 var mid:=(FLOOR+CEILING)*.5;var tall:=CEILING-FLOOR
 _box(_walls,Vector3(13.33,mid,18.8),Vector3(.26,tall,4.40),Color.WHITE,true)
 for z in [16.73,20.87]:
  _box(_walls,Vector3(14.98,mid,z),Vector3(3.04,tall,.26),Color.WHITE,true)
 # East entrance opening 1.80m; no door or invisible obstruction.
 for z in [17.25,20.35]:
  _box(_walls,Vector3(16.39,mid,z),Vector3(.22,tall,1.30),Color.WHITE,true)
  _box(_detail,Vector3(16.46,mid,z),Vector3(.075,tall-.06,.22),METAL)
  _box(_detail,Vector3(16.47,2.44,z),Vector3(.057,.48,.78),GLASS)
 # Real lintel: the sign is mounted on the facade, not suspended in air.
 _box(_detail,Vector3(16.39,2.815,18.8),Vector3(.22,.21,1.82),DARK,true)
 # Flat physical underside; wedge roof rises to western ridge, all within lot.
 _box(_detail,Vector3(14.85,CEILING+.095,18.8),Vector3(3.30,.19,4.40),DARK,true)
 var a:=Vector3(13.20,3.11,16.6);var b:=Vector3(16.50,3.11,16.6)
 var c:=Vector3(16.50,3.11,21.0);var d:=Vector3(13.20,3.11,21.0)
 var e:=Vector3(14.05,3.40,16.6);var f:=Vector3(14.05,3.40,21.0)
 _quad(_detail,a,d,f,e,Vector3.UP,METAL)
 _quad(_detail,e,f,c,b,Vector3.UP,METAL)
 _tri(_detail,a,e,b,Vector3.FORWARD,DARK);_tri(_detail,d,c,f,Vector3.BACK,DARK)
 # Decorative roof wedge gets an exact concave collider, not a floating
 # invisible plane. Players cannot walk through its visible skin.
 var top:=ConcavePolygonShape3D.new()
 top.set_faces(PackedVector3Array([a,e,f,a,f,d,e,b,c,e,c,f,a,b,e,d,f,c]))
 var roof_pitch:=CollisionShape3D.new();roof_pitch.shape=top;_solid.add_child(roof_pitch);collider_count+=1
 # Original roof instrument: two supports frame a small civic observation
 # ring. Clear of pedestrian routes, above the accessible roof underside.
 for z in [18.51,19.09]:
  _box(_detail,Vector3(14.13,3.59,z),Vector3(.14,.44,.09),DARK)
 _ring(_detail,Vector3(14.18,3.86,18.8),.40,.065,COPPER)
 _ring(_detail,Vector3(14.20,3.86,18.8),.27,.032,METAL)
 for z in [16.66,20.94]:
  _box(_detail,Vector3(14.85,2.99,z),Vector3(3.29,.09,.11),COPPER)
 # Atlas-free opaque painted window/recess framing on the inner wall. All
 # instrument art is flush to the wall or above head height walkway.
 _box(_detail,CONSOLE,Vector3(.23,.72,1.40),DARK,true)
 # Only the console glass darkens into a readable monitor. All 36
 # existing box vertices and other exterior glass remain unchanged.
 _box(_detail,CONSOLE+Vector3(.121,.10,0),Vector3(.012,.36,1.17),Color(.018,.035,.042))
 for z in [-.46,-.23,0.0,.23,.46]:
  _box(_detail,CONSOLE+Vector3(.129,-.26,z),Vector3(.015,.039,.09),METAL)
 var center:=Vector3(13.53,2.27,18.8)
 _ring(_detail,center,.47,.061,COPPER)
 _ring(_detail,center+Vector3(.043,0,0),.35,.025,METAL)
 _box(_detail,center+Vector3(.07,0,0),Vector3(.04,.13,.13),Color("#82a5a2"))
 # Existing ground-bound access, exact visual/physical surface.
 for i in range(0,ramp_faces.size(),3):
  _tri(_foundation,ramp_faces[i],ramp_faces[i+1],ramp_faces[i+2],Vector3.UP,Color.WHITE)
 for j in [0,9]:
  for i in range(4):
   var p:Vector3=grid[i][j];var q:Vector3=grid[i+1][j]
   _quad(_foundation,p,q,Vector3(q.x,BOTTOM,q.z),Vector3(p.x,BOTTOM,p.z),Vector3(0,0,-1 if j==0 else 1),STONE)
 for j in range(9):
  var p:Vector3=grid[4][j];var q:Vector3=grid[4][j+1]
  _quad(_foundation,p,q,Vector3(q.x,BOTTOM,q.z),Vector3(p.x,BOTTOM,p.z),Vector3.RIGHT,STONE)
 var ramp:=ConcavePolygonShape3D.new();ramp.set_faces(ramp_faces)
 var col:=CollisionShape3D.new();col.shape=ramp;_solid.add_child(col);collider_count+=1
 var sign:=Label3D.new();sign.name="ObservatorySign";sign.text="OBSERVATORIO · LÚMINA";sign.position=Vector3(16.507,2.825,18.8)
 sign.rotation.y=PI/2;sign.font_size=42;sign.pixel_size=.0031;sign.outline_size=1;sign.modulate=Color("#e5d7b5");add_child(sign)
 # Append only, after every original vertex, so the entire V54 visual
 # prefix (including the readable screen) is byte-preserved.
 for side in [-1.0,1.0]:_collector_fin(side)

func _collector_fin(side:float)->void:
 # Copper plinth passes through the pitched roof skin to visibly anchor
 # the fin. No separate collision, material, light, node or texture.
 _box(_detail,Vector3(14.13,3.36,18.8+side*1.17),Vector3(.55,.18,1.10),COPPER)
 # Outline in the (height, lateral distance) plane: a broad, chamfered
 # shoulder leans toward the existing small copper observation ring.
 # Five corners of the face plus the cropped inner shoulder make six.
 var contour:=PackedVector2Array([
  Vector2(3.44,.72),Vector2(3.44,1.66),Vector2(3.76,1.62),
  Vector2(4.43,.91),Vector2(4.34,.63),Vector2(3.87,.65)
 ])
 var back:=13.91;var front:=14.37
 var a:=PackedVector3Array();var b:=PackedVector3Array()
 for p in contour:
  a.append(Vector3(back,p.x,18.8+side*p.y))
  b.append(Vector3(front,p.x,18.8+side*p.y))
 for i in range(1,contour.size()-1):
  _tri(_detail,a[0],a[i],a[i+1],Vector3.LEFT,METAL)
  _tri(_detail,b[0],b[i],b[i+1],Vector3.RIGHT,STONE)
 var center:=Vector3((back+front)*.5,3.91,18.8+side*1.12)
 for i in range(contour.size()):
  var j:=(i+1)%contour.size()
  var hint:=(a[i]+a[j]+b[i]+b[j])*.25-center
  _quad(_detail,a[i],a[j],b[j],b[i],hint,COPPER if i in [2,3] else DARK)
 # Recessed sensor-face illusion via a small, opaque offset inset. The
 # facing surface has a narrow warm stone border and no artificial glow.
 var face:=PackedVector2Array([
  Vector2(3.56,.87),Vector2(3.56,1.48),Vector2(3.71,1.44),
  Vector2(4.20,.91),Vector2(3.88,.79)
 ])
 var panel:=PackedVector3Array()
 for p in face:panel.append(Vector3(front+.007,p.x,18.8+side*p.y))
 for i in range(1,panel.size()-1):
  _tri(_detail,panel[0],panel[i],panel[i+1],Vector3.RIGHT,COLLECTOR_COLOR)

func _commit(s:SurfaceTool,label:String)->void:
 # The all-face UV projection is planar. Tangents needed for the normal maps.
 s.generate_tangents()
 var mesh:=s.commit()
 var n:=MeshInstance3D.new();n.name=label;n.mesh=mesh;n.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF;add_child(n)
 triangles+=mesh.surface_get_array_len(0)/3;surfaces+=1

func configure_readout(actor:Node3D,weather:Node,meteorite:Node,quality:Node)->void:
 if not enabled or is_instance_valid(readout):return
 if not is_instance_valid(actor) or not is_instance_valid(weather) or not is_instance_valid(meteorite) or not is_instance_valid(quality):return
 _readout_actor=actor;_readout_weather_source=weather;_readout_impact_source=meteorite;_readout_quality=quality
 readout=Node3D.new();readout.name="ConsoleReadout";readout.visible=false;add_child(readout)
 _readout_line("ReadoutTitle",1.66,24,"LÚMINA · ESTADO LOCAL",Color("#c8dcd6"))
 readout_weather=_readout_line("WeatherReadout",1.55,30,"",Color("#e4f7ee"))
 readout_impact=_readout_line("ImpactReadout",1.44,28,"",Color("#e4f7ee"))
 _readout_clock=Timer.new()
 _readout_clock.name="ConsoleRefresh"
 _readout_clock.process_callback=Timer.TIMER_PROCESS_PHYSICS
 _readout_clock.wait_time=READOUT_PERIOD
 add_child(_readout_clock)
 _readout_clock.timeout.connect(_sample_readout)
 _sample_readout()
 _readout_clock.start()

func _readout_line(label_name:String,y:float,px:int,initial_text:String,tint:Color)->Label3D:
 var line:=Label3D.new();line.name=label_name
 line.font=ThemeDB.fallback_font
 line.font_size=px;line.pixel_size=.0021;line.outline_size=0
 line.shaded=false;line.no_depth_test=false
 line.billboard=BaseMaterial3D.BILLBOARD_DISABLED
 line.alpha_cut=Label3D.ALPHA_CUT_DISCARD
 # Mounted 2mm in front of the existing glass face at X=13.707.
 line.position=Vector3(CONSOLE.x+.129,y,CONSOLE.z);line.rotation.y=PI/2
 line.text=initial_text;line.modulate=tint
 readout.add_child(line)
 return line

func _sample_readout()->void:
 if not is_instance_valid(readout):return
 readout_samples+=1
 if not enabled or not is_instance_valid(_readout_actor) or not is_instance_valid(_readout_weather_source) or not is_instance_valid(_readout_impact_source) or not is_instance_valid(_readout_quality):
  readout.visible=false
  return
 var p:=_readout_actor.global_position
 var q:=_model_point(p)
 var limit:float=READOUT_DISTANCES[clampi(int(_readout_quality.current_mode),0,2)]
 # The screen is only needed inside the existing observatory. Do not
 # touch font meshes or status text when the actor is elsewhere.
 var wanted:=covered(p) and Vector2(q.x,q.z).distance_squared_to(Vector2(CONSOLE.x,CONSOLE.z))<=limit*limit
 if not wanted:
  readout.visible=false
  return
 var weather_name:String=_readout_weather_source.weather_name
 var phase:String=_readout_impact_source.phase
 var wt: String="CLIMA · "+weather_name.to_upper()
 var it: String="METEORITO · "+String(SHORT_IMPACT.get(phase,"NO DISPONIBLE"))
 var alert:=phase in ["warning","falling","waiting_clear","impact","error"]
 var wc:=Color("#a9e8f5") if weather_name in ["Lluvia","Tormenta eléctrica"] else Color("#e4f7ee")
 var ic:=Color("#ffd29a") if alert else (Color("#acdfeb") if phase=="complete" else Color("#e4f7ee"))
 var changed:=false
 if readout_weather.text!=wt:
  readout_weather.text=wt;changed=true
 if readout_impact.text!=it:
  readout_impact.text=it;changed=true
 if readout_weather.modulate!=wc:
  readout_weather.modulate=wc;changed=true
 if readout_impact.modulate!=ic:
  readout_impact.modulate=ic;changed=true
 if changed:readout_updates+=1
 readout.visible=true

func covered(p:Vector3)->bool:
 if not enabled or not p.is_finite():return false
 var q:=_model_point(p)
 return q.x>=13.45 and q.x<=16.43 and q.z>=16.86 and q.z<=20.74 and q.y>=FLOOR-.06 and q.y<=CEILING-1.0

func inside(p:Vector3)->bool:return covered(p)

func interaction_ready(actor:CharacterBody3D)->bool:
 if not is_instance_valid(actor) or not actor.is_on_floor() or not covered(actor.global_position):return false
 var p:=actor.global_position
 var local:=_model_point(p)
 if Vector2(local.x,local.z).distance_to(Vector2(CONSOLE.x,CONSOLE.z))>1.65:return false
 var query:=PhysicsRayQueryParameters3D.create(p+Vector3.UP*1.1,to_global(CONSOLE+Vector3(.125,.1,0)),1)
 query.exclude=[actor.get_rid()]
 return actor.get_world_3d().direct_space_state.intersect_ray(query).is_empty()

func read_status(weather:Node,meteorite:Node)->String:
 if not enabled or not is_instance_valid(weather) or not is_instance_valid(meteorite):return ""
 var event: String={"idle":"Sin impacto registrado", "warning":"Alerta de meteorito", "falling":"Meteorito en descenso", "waiting_clear":"Aléjate de la zona de impacto", "impact":"Impacto confirmado","complete":"Cráter registrado","error":"Evento no disponible"}.get(meteorite.phase,"Estado no disponible")
 return "Observatorio · %s · %s"%[weather.weather_name,event]
