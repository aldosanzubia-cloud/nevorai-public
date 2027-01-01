extends MultiMeshInstance3D
## V47: one bounded instanced, feathered ring mesh on registered authored
## road puddles. No new surface collision, shader texture, save, or weather
## state. The same pool is reused; no particle/node allocation per impact.
const MAX_INSTANCES:=18
const RING_SEGMENTS:=12
const RING_TRIANGLES:=48
const MAX_RADIUS:=.235
const RAIN_THRESHOLD:=.18
const WET_THRESHOLD:=.25
const PROFILE_RINGS:=[1,2,3]
const PROFILE_DISTANCE:=[6.0,9.0,11.0]
var sites:Array[Dictionary]=[]
var clock:=0.0
var active_count:=0
var last_mode:=1
var active_rows:Array[Dictionary]=[]
var _row_pool:Array[Dictionary]=[]
# Godot MultiMesh 3D (3 rows by 4 floats) + instance RGBA, one upload.
var instance_buffer:=PackedFloat32Array()
func setup(rows:Array[Dictionary])->void:
 name="AuroraRainRipples"
 sites=rows.duplicate(true)
 cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
 var mat:=StandardMaterial3D.new()
 mat.vertex_color_use_as_albedo=true
 mat.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
 mat.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA
 mat.cull_mode=BaseMaterial3D.CULL_DISABLED
 mat.render_priority=1
 var st:=SurfaceTool.new()
 st.begin(Mesh.PRIMITIVE_TRIANGLES)
 st.set_material(mat)
 # Feathered annulus: two concentric strips, transparent inner/outer edges.
 for i in range(RING_SEGMENTS):
  var a:=TAU*float(i)/RING_SEGMENTS
  var b:=TAU*float(i+1)/RING_SEGMENTS
  var u:=Vector3(cos(a),0,sin(a))
  var v:=Vector3(cos(b),0,sin(b))
  for band in range(2):
   var r0:float=[.71,.86][band]
   var r1:float=[.86,1.0][band]
   var alpha0:float=[0.0,1.0][band]
   var alpha1:float=[1.0,0.0][band]
   for row in [[u*r0,alpha0],[v*r1,alpha1],[v*r0,alpha0],[u*r0,alpha0],[u*r1,alpha1],[v*r1,alpha1]]:
    st.set_color(Color(1,1,1,row[1]))
    st.set_normal(Vector3.UP)
    st.add_vertex(row[0])
 var mesh:=st.commit()
 multimesh=MultiMesh.new()
 multimesh.transform_format=MultiMesh.TRANSFORM_3D
 multimesh.use_colors=true
 multimesh.mesh=mesh
 multimesh.instance_count=MAX_INSTANCES
 instance_buffer.resize(MAX_INSTANCES*16)
 _row_pool.clear()
 for i in range(MAX_INSTANCES):
  _row_pool.append({"site":0,"slot":0,"center":Vector3.ZERO,"radius":0.0,"opacity":0.0,"age":0.0})
 clear()
func clear()->void:
 active_count=0
 active_rows.clear()
 if multimesh:multimesh.visible_instance_count=0
 visible=false
func update_ripples(dt:float,rain:float,wet:float,observer:Vector3,covered:bool,mode:int,shelter:Callable)->void:
 if not multimesh or covered or rain<=RAIN_THRESHOLD or wet<=WET_THRESHOLD or not observer.is_finite():
  clear()
  return
 # A bounded presentation clock: same motion rate at 30/60 Hz and no
 # giant leap after application suspension. No random generator or state.
 clock=fposmod(clock+clampf(dt,0.0,.10),3600.0)
 last_mode=clampi(mode,0,2)
 active_count=0
 active_rows.clear()
 var near_distance:float=PROFILE_DISTANCE[last_mode]
 var slots:int=PROFILE_RINGS[last_mode]
 for index in range(sites.size()):
  var site:Dictionary=sites[index]
  var center:Vector2=site.center
  var distance:=Vector2(observer.x-center.x,observer.z-center.y).length()
  if distance>=near_distance:continue
  var distance_fade:=1.0-smoothstep(near_distance*.72,near_distance,distance)
  for slot in range(slots):
   if active_count>=MAX_INSTANCES:break
   var duration:=.89+float((index+slot)%3)*.12
   var time:=clock+float(index)*.183+float(slot)*.371
   var t:=fposmod(time,duration)/duration
   var cycle:=floorf(time/duration)
   # Deterministic changing impact position inside each puddle's solid
   # inner portion. The complete outer ring stays inside its footprint.
   var angle:=float(index)*2.399+float(slot)*2.07+cycle*2.41
   var offset:=Vector2(cos(angle)*float(site.rx)*.26,sin(angle)*float(site.rz)*.26)
   var point:=center+offset
   var slope:float=site.slope
   var y:float=site.y+slope*(point.y-center.y)
   var impact_position:=Vector3(point.x,y+.019,point.y)
   if shelter.is_valid() and bool(shelter.call(impact_position)):continue
   var radius:=lerpf(.045,MAX_RADIUS,t)
   var opacity:=smoothstep(0.0,.14,t)*(1.0-smoothstep(.45,1.0,t))
   opacity*=smoothstep(RAIN_THRESHOLD,.80,rain)*smoothstep(WET_THRESHOLD,.80,wet)*distance_fade*.72
   # Offset matches the actual rendered road slope and remains 11 mm
   # above the puddle plane. Shadow-free, one shared transparent material.
   var basis:=Basis(Vector3(radius,0,0),Vector3(0,1,-slope).normalized()*radius,Vector3(0,slope*radius,radius))
   var transform_:=Transform3D(basis,impact_position)
   var color:=Color(.77,.87,.92,opacity)
   var base:=active_count*16
   instance_buffer[base+0]=transform_.basis.x.x;instance_buffer[base+1]=transform_.basis.y.x;instance_buffer[base+2]=transform_.basis.z.x;instance_buffer[base+3]=transform_.origin.x
   instance_buffer[base+4]=transform_.basis.x.y;instance_buffer[base+5]=transform_.basis.y.y;instance_buffer[base+6]=transform_.basis.z.y;instance_buffer[base+7]=transform_.origin.y
   instance_buffer[base+8]=transform_.basis.x.z;instance_buffer[base+9]=transform_.basis.y.z;instance_buffer[base+10]=transform_.basis.z.z;instance_buffer[base+11]=transform_.origin.z
   instance_buffer[base+12]=color.r;instance_buffer[base+13]=color.g;instance_buffer[base+14]=color.b;instance_buffer[base+15]=color.a
   var row:Dictionary=_row_pool[active_count]
   row.site=index;row.slot=slot;row.center=impact_position;row.radius=radius;row.opacity=opacity;row.age=t
   active_rows.append(row)
   active_count+=1
 if active_count>0:multimesh.buffer=instance_buffer
 multimesh.visible_instance_count=active_count
 visible=active_count>0
