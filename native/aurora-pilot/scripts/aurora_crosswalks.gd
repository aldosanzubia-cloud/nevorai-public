extends Node3D
## Two original municipal pedestrian paint bands over the existing authored
## six-metre street. Decorative only: no physics, traffic, routing or rewards.
const CONTEXT_SHA:="720b23febc401154d3ca0ddb84f4ff2148f4af953e7e4645f2dd367b3dd39e43"
const SITES:=[{"face":193,"z0":27.08,"z1":27.85},{"face":198,"z0":31.05,"z1":31.80}]
const BARS:=9
const BAR_WIDTH:=.43
const EDGE_MARGIN:=.45
const X_STEPS:=2
const Z_STEPS:=4
const LIFT:=.005
var triangles:=0
var crossing_count:=0
var material:StandardMaterial3D
var markings:MeshInstance3D
var weather:Node
var last_wetness:=-1.0
var st:SurfaceTool
func setup(weather_node:Node,context:Node3D)->void:
 weather=weather_node
 name="AuroraPedestrianCrossings"
 # Render-only paint must match the known visual street, not a fallback
 # collision plane that differs slightly around the market.
 if not is_instance_valid(context) or FileAccess.get_sha256("res://assets/context.json")!=CONTEXT_SHA:
  set_process(false);return
 var faces:Variant=JSON.parse_string(FileAccess.get_file_as_string("res://assets/context.json"))
 if not faces is Array or faces.size()<=198:
  set_process(false);return
 for site in SITES:
  var f:Dictionary=faces[site.face]
  if f.get("pbrLabMaterial")!="asphalt" or f.p.size()!=4:
   set_process(false);return
  if not valid_road(f.p,site.z0,site.z1):
   set_process(false);return
 material=StandardMaterial3D.new()
 material.albedo_color=Color.WHITE
 material.vertex_color_use_as_albedo=true
 material.vertex_color_is_srgb=true
 material.roughness=.86
 material.metallic=0.0
 # Reuse original compressed asphalt microdetail; no new texture assets.
 material.normal_enabled=true
 material.normal_texture=load("res://assets/scans/asphalt_02-normal.png")
 material.normal_scale=.20
 material.roughness_texture=load("res://assets/scans/asphalt_02-rough.jpg")
 material.roughness_texture_channel=BaseMaterial3D.TEXTURE_CHANNEL_RED
 material.texture_filter=BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
 st=SurfaceTool.new();st.begin(Mesh.PRIMITIVE_TRIANGLES);st.set_material(material)
 for i in range(SITES.size()):
  var site:Dictionary=SITES[i]
  build_crossing(faces[site.face].p,site.z0,site.z1,i)
  crossing_count+=1
 st.generate_tangents()
 markings=MeshInstance3D.new();markings.name="WornCrosswalkPaint"
 markings.mesh=st.commit()
 markings.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
 add_child(markings)
 sync_wetness()
func valid_road(face:Array,z0:float,z1:float)->bool:
 var a:=Vector3(face[0][0],face[0][1],face[0][2])
 var b:=Vector3(face[1][0],face[1][1],face[1][2])
 var c:=Vector3(face[2][0],face[2][1],face[2][2])
 var d:=Vector3(face[3][0],face[3][1],face[3][2])
 return a.is_finite() and b.is_finite() and c.is_finite() and d.is_finite() and absf(a.y-b.y)<.00001 and absf(c.y-d.y)<.00001 and absf(a.z-b.z)<.00001 and absf(c.z-d.z)<.00001 and z0>a.z and z1<d.z and z0<z1 and absf((b.x-a.x)-6.8)<.0001 and absf((c.x-d.x)-6.8)<.0001
func road_pos(face:Array,offset:float,z:float)->Vector3:
 var a:=Vector3(face[0][0],face[0][1],face[0][2])
 var d:=Vector3(face[3][0],face[3][1],face[3][2])
 var t:float=(z-a.z)/(d.z-a.z)
 return Vector3(lerpf(a.x,d.x,t)+offset,lerpf(a.y,d.y,t)+LIFT,z)
func make_vertex(face:Array,z0:float,z1:float,offset:float,bar:int,crossing:int,ix:int,iz:int)->Array:
 var u:=float(ix)/X_STEPS
 var v:=float(iz)/Z_STEPS
 # Deterministic worn edges and mottling, shared grid points remain watertight.
 var variation:=sin(float(bar*31+crossing*59+ix*11+iz*17)*.39)
 var ox:=offset+u*BAR_WIDTH+.007*variation
 var z:=lerpf(z0,z1,v)+.008*cos(float(bar*19+crossing*47+ix*7+iz*13)*.41)
 # Keep endpoints within the validated rectangular footprint.
 z=clampf(z,z0,z1)
 var p:=road_pos(face,ox,z)
 var col:=Color("#c7c5ae")
 var wear:=.88+.09*sin(float(bar*17+crossing*31+iz*11+ix*23)*.32)
 if ix==0 or ix==X_STEPS or iz==0 or iz==Z_STEPS:wear*=.88
 if ix==1 and (bar+iz+crossing)%5==0:wear*=.68
 return [p,Color(col.r*wear,col.g*wear,col.b*wear,1)]
func build_crossing(face:Array,z0:float,z1:float,crossing:int)->void:
 var stride:float=(6.8-2.0*EDGE_MARGIN-BAR_WIDTH)/(BARS-1)
 var slope:float=(float(face[3][1])-float(face[0][1]))/(float(face[3][2])-float(face[0][2]))
 var normal:=Vector3(0,1,-slope).normalized()
 for bar in range(BARS):
  var vertices:Array=[]
  var offset:=EDGE_MARGIN+float(bar)*stride
  for iz in range(Z_STEPS+1):
   var row:Array=[]
   for ix in range(X_STEPS+1):row.append(make_vertex(face,z0,z1,offset,bar,crossing,ix,iz))
   vertices.append(row)
  for iz in range(Z_STEPS):
   for ix in range(X_STEPS):
    var a:Array=vertices[iz][ix];var b:Array=vertices[iz][ix+1]
    var c:Array=vertices[iz+1][ix+1];var d:Array=vertices[iz+1][ix]
    for v in [a,b,c,a,c,d]:
     var p:Vector3=v[0]
     st.set_normal(normal);st.set_uv((Vector2(p.x,p.z)/4.2).rotated(deg_to_rad(18.0)));st.set_color(v[1]);st.add_vertex(p)
    triangles+=2
func sync_wetness()->void:
 if material==null or not is_instance_valid(weather):return
 var w:float=clampf(weather.wetness,0,1)
 if is_equal_approx(w,last_wetness):return
 last_wetness=w
 # Only this material responds to the existing weather value, without
 # changing rain, puddles, old street materials, collision or weather logic.
 material.albedo_color=Color.WHITE.lerp(Color(.69,.73,.78),w)
 material.roughness=lerpf(.86,.48,w)
func _process(_dt:float)->void:sync_wetness()
