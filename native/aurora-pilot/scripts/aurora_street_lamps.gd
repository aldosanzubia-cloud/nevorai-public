extends Node3D
## Four original Aurora municipal fixtures, batched by two opaque materials.
## Geometry follows existing pole collider and head footprint; emissive
## diffuser indicates poor weather only, without claiming ground illumination.
const CENTERS := [Vector2(-4.7,15.0),Vector2(4.7,15.0),Vector2(-4.7,25.0),Vector2(4.7,25.0)]
const METAL := Color("#486467")
const DARK := Color("#243c40")
const TRIM := Color("#92a6a0")
const MARK := Color("#ba9c5d")
const LENS := Color("#ecd7ac")
var triangles:=0
var surfaces:=0
var diffuser_material:StandardMaterial3D
var _metal:SurfaceTool
var _lens:SurfaceTool
var _center:=Vector2.ZERO
var _side:=1.0
var _built:=false

func material(roughness:float,metallic:float)->StandardMaterial3D:
 var mat:=StandardMaterial3D.new()
 mat.vertex_color_use_as_albedo=true
 mat.vertex_color_is_srgb=true
 mat.roughness=roughness
 mat.metallic=metallic
 mat.metallic_specular=.35
 return mat

func surface(mat:StandardMaterial3D)->SurfaceTool:
 var s:=SurfaceTool.new()
 s.begin(Mesh.PRIMITIVE_TRIANGLES)
 s.set_material(mat)
 return s

func vertex(p:Vector3)->Vector3:
 return Vector3(_center.x+p.x*_side,p.y,_center.y+p.z)

func tri(s:SurfaceTool,a:Vector3,b:Vector3,c:Vector3,out:Vector3,col:Color)->void:
 var wa:=vertex(a);var wb:=vertex(b);var wc:=vertex(c)
 var desired:=Vector3(out.x*_side,out.y,out.z)
 var normal:Vector3=(wb-wa).cross(wc-wa).normalized()
 if normal.dot(desired)>0.0:
  var swap:=wb
  wb=wc
  wc=swap
  normal=-normal
 for p in [wa,wb,wc]:
  s.set_normal(-normal)
  s.set_color(col)
  s.add_vertex(p)
 triangles+=1

func quad(s:SurfaceTool,a:Vector3,b:Vector3,c:Vector3,d:Vector3,n:Vector3,col:Color)->void:
 tri(s,a,b,c,n,col)
 tri(s,a,c,d,n,col)

# Pole rings: eight sides entirely inside the original .14m square collider.
# Bottom extends to soil beneath paved sites; visible collar spans the
# sidewalk variations. No additional walk-blocking geometry.
func ring(cx:float,y:float,cz:float,r:float,axis:=Vector2.UP)->PackedVector3Array:
 var v:=PackedVector3Array()
 for i in range(8):
  var a:=TAU*float(i)/8.0
  v.append(Vector3(cx-axis.y*r*cos(a),y+axis.x*r*cos(a),cz+r*sin(a)))
 return v

func join(s:SurfaceTool,a:PackedVector3Array,b:PackedVector3Array,ca:Vector3,cb:Vector3,col:Color)->void:
 for i in range(a.size()):
  var j:=(i+1)%a.size()
  var n:Vector3=(a[i]+a[j]+b[i]+b[j])*.25-(ca+cb)*.5
  quad(s,a[i],a[j],b[j],b[i],n,col)

func cap(s:SurfaceTool,r:PackedVector3Array,center:Vector3,out:Vector3,col:Color)->void:
 # Convex polygons, fan triangulation without a duplicate center vertex.
 for i in range(1,r.size()-1):
  tri(s,r[0],r[i],r[i+1],out,col)

func tube(s:SurfaceTool,profile:Array,col:Color,close_start:=false,close_end:=false)->void:
 var prev:=PackedVector3Array()
 var last:=Vector3.ZERO
 for row in profile:
  var center:Vector3=row[0]
  var r:=ring(center.x,center.y,center.z,row[1],row[2])
  if prev.is_empty():
   if close_start:cap(s,r,center,Vector3(-row[2].x,row[2].y,0),col)
  else:join(s,prev,r,last,center,col)
  prev=r
  last=center
 if close_end:
  var axis:Vector2=profile.back()[2]
  cap(s,prev,last,Vector3(axis.x,-axis.y,0),col)

func levels(y:float,r:float)->Array:
 return [Vector3(0,y,0),r,Vector2.UP]

func head_ring(y:float,inset:float)->PackedVector3Array:
 # Bevelled aerodynamic octagon within the original head envelope.
 var pts:=[Vector2(.23,-.08),Vector2(.30,-.12),Vector2(.72,-.12),Vector2(.83,-.065),Vector2(.83,.065),Vector2(.72,.12),Vector2(.30,.12),Vector2(.23,.08)]
 var r:=PackedVector3Array()
 for p:Vector2 in pts:
  var q:=Vector2(.53,0)+(p-Vector2(.53,0))*(1.0-inset)
  r.append(Vector3(q.x,y,q.y))
 return r

func head(y:float)->void:
 var a:=head_ring(y-.052,.15)
 var b:=head_ring(y-.02,0.0)
 var c:=head_ring(y+.061,.13)
 var ca:=Vector3(.53,y-.052,0)
 var cb:=Vector3(.53,y-.02,0)
 var cc:=Vector3(.53,y+.061,0)
 join(_metal,a,b,ca,cb,DARK)
 join(_metal,b,c,cb,cc,METAL)
 cap(_metal,c,cc,Vector3.UP,METAL)
 # Flat underside and an inset downward diffuser, both opaque and distinct.
 cap(_metal,a,ca,Vector3.DOWN,DARK)
 var d:=head_ring(y-.067,.27)
 var e:=head_ring(y-.053,.27)
 join(_lens,d,e,Vector3(.53,y-.067,0),Vector3(.53,y-.053,0),LENS)
 cap(_lens,d,Vector3(.53,y-.067,0),Vector3.DOWN,LENS)

func fixture()->void:
 # Short socket, taper and maintenance collar. Shared geometry only.
 # Existing poles have a 3.3m solid envelope; decorative arm stays overhead.
 var high:=3.43 if _center.y>20.0 else 3.402
 tube(_metal,[levels(.075,.067),levels(.32,.067),levels(.37,.055)],DARK,false,true)
 tube(_metal,[levels(.37,.055),levels(1.07,.050),levels(high-.18,.036)],METAL,false,false)
 tube(_metal,[levels(.38,.056),levels(.414,.056)],TRIM,false,false)
 tube(_metal,[levels(.455,.054),levels(.49,.054)],MARK,false,false)
 # Integrated cantilever with smoothly joined mitered rings.
 tube(_metal,[[Vector3(0,high-.18,0),.036,Vector2.UP],[Vector3(.06,high-.06,0),.036,Vector2(-.6,-.8)],[Vector3(.20,high+.048,0),.034,Vector2(-.96,-.28)],[Vector3(.46,high+.065,0),.033,Vector2.LEFT]],METAL,false,false)
 head(high+.085)

func finish(s:SurfaceTool,node_name:String)->bool:
 var mesh:=s.commit()
 if mesh==null or mesh.get_surface_count()!=1:return false
 var arrays:Array=mesh.surface_get_arrays(0)
 var v:PackedVector3Array=arrays[Mesh.ARRAY_VERTEX]
 if v.size()==0 or v.size()%3!=0:return false
 for p in v:
  if not p.is_finite():return false
 var mi:=MeshInstance3D.new()
 mi.name=node_name
 mi.mesh=mesh
 mi.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
 add_child(mi)
 surfaces+=1
 return true

func setup()->bool:
 if _built:return true
 name="AuroraStreetLamps"
 _metal=surface(material(.55,.42))
 diffuser_material=material(.48,0.0)
 diffuser_material.emission_enabled=true
 diffuser_material.emission=Color("#ffd6a0")
 _lens=surface(diffuser_material)
 for p in CENTERS:
  _center=p
  _side=1.0 if p.x<0 else -1.0
  fixture()
 if not finish(_metal,"StreetLampMetal") or not finish(_lens,"StreetLampDiffusers"):return false
 _metal=null
 _lens=null
 _built=true
 set_gloom(0.0)
 return true

func set_gloom(gloom:float)->void:
 if diffuser_material==null or not is_finite(gloom):return
 # Gloom is already evaluated every .2s by DistrictWeather.
 # This is a self-lit surface, not a dynamic OmniLight or baked pool.
 diffuser_material.emission_energy_multiplier=lerpf(.035,.72,smoothstep(.18,.82,clampf(gloom,0.0,1.0)))
