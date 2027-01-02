extends RefCounted
## Authored original close-up anatomy. Continuous elliptical cross sections,
## curved pinnae, tapered paws and brush tail share the seven legacy surfaces.
## No texture, alpha layer, external model or gameplay dependency.
var coat:Color
var accent:Color
var cream:=Color("#ede4d0")
var dark:=Color("#273637")
var gold:=Color("#d9a85b")
var mat:StandardMaterial3D

func start()->SurfaceTool:
 var s:=SurfaceTool.new();s.begin(Mesh.PRIMITIVE_TRIANGLES);s.set_material(mat);return s

func finish(s:SurfaceTool)->ArrayMesh:
 s.index();return s.commit()

func emit(s:SurfaceTool,p:Array[Vector3],n:Array[Vector3],c:Array[Color])->void:
 var order:=[0,1,2]
 if (p[1]-p[0]).cross(p[2]-p[0]).dot(n[0]+n[1]+n[2])>0.:order=[0,2,1]
 for i in order:
  s.set_normal(n[i]);s.set_color(c[i]);s.add_vertex(p[i])

func tint(base:Color,p:Vector3,ang:float,scheme:int)->Color:
 # Authored softly varying coat, deliberately not a tiled noisy material.
 var noise:=sin(p.x*36.0+p.z*11.0)*sin(p.y*21.0+p.z*29.0)
 var result:=base.lerp(base.darkened(.16),.5+.5*sin(ang))
 if scheme==1:
  # Dorsal blue-green saddle and warm pale underfur (same lúxido palette).
  result=base.lerp(cream,smoothstep(.06,.67,-sin(ang))*.85)
  var stripe:=smoothstep(-.02,.55,sin(ang))*smoothstep(-.38,.66,cos(p.z*7.8+1.2))
  result=result.lerp(accent,stripe*.84)
 elif scheme==2:
  # Muzzle and cheek lighter below eye line.
  result=base.lerp(cream,smoothstep(.02,.88,-sin(ang))*.88).lerp(accent,smoothstep(.25,.95,sin(ang))*.25)
 elif scheme==3:
  # Dark toes fade smoothly into lower leg.
  result=base.lerp(dark,smoothstep(.22,.46,-p.y)*.94)
 elif scheme==4:
  # One continuous brush with silver tip and wide dark saddle.
  result=base.lerp(accent,smoothstep(.14,.30,p.z)*.90).lerp(cream,smoothstep(.44,.62,p.z))
 return result.lightened(maxf(0,noise*.05)).darkened(maxf(0,-noise*.055))

# Each section contains centre, horizontal radius, vertical (axis Z) or
# anterior-posterior (axis Y) radius. Ends closed with pole fans. Normals
# derive from the tangent to neighbouring actual rings, not flat facets.
func loft(s:SurfaceTool,sections:Array,segments:int,base:Color,axis:int,scheme:int=0)->void:
 var ring_points:Array=[];var ring_normals:Array=[];var ring_colors:Array=[]
 for i in range(sections.size()):
  var v:Array=sections[i];var ps:Array[Vector3]=[];var cs:Array[Color]=[]
  for j in range(segments):
   var a:=TAU*float(j)/segments
   var r:Vector3=Vector3(cos(a)*v[1],sin(a)*v[2],0) if axis==2 else Vector3(cos(a)*v[1],0,sin(a)*v[2])
   var pt:Vector3=v[0]+r;ps.append(pt);cs.append(tint(base,pt,a,scheme))
  ring_points.append(ps);ring_colors.append(cs)
 for i in range(sections.size()):
  var ns:Array[Vector3]=[]
  for j in range(segments):
   var tangential:Vector3=ring_points[i][(j+1)%segments]-ring_points[i][posmod(j-1,segments)]
   var longitudinal:Vector3=ring_points[mini(i+1,sections.size()-1)][j]-ring_points[maxi(i-1,0)][j]
   var normal:=tangential.cross(longitudinal).normalized()
   var radial:Vector3=ring_points[i][j]-sections[i][0]
   if normal.dot(radial)<0:normal=-normal
   ns.append(normal)
  ring_normals.append(ns)
 for i in range(sections.size()-1):
  for j in range(segments):
   var k:=(j+1)%segments
   emit(s,[ring_points[i][j],ring_points[i+1][j],ring_points[i+1][k]],[ring_normals[i][j],ring_normals[i+1][j],ring_normals[i+1][k]],[ring_colors[i][j],ring_colors[i+1][j],ring_colors[i+1][k]])
   emit(s,[ring_points[i][j],ring_points[i+1][k],ring_points[i][k]],[ring_normals[i][j],ring_normals[i+1][k],ring_normals[i][k]],[ring_colors[i][j],ring_colors[i+1][k],ring_colors[i][k]])
 for i in [0,sections.size()-1]:
  var mid:Vector3=sections[i][0];var toward:Vector3=mid-sections[1 if i==0 else i-1][0];var nn:=toward.normalized()
  for j in range(segments):
   var k:=(j+1)%segments
   emit(s,[mid,ring_points[i][j],ring_points[i][k]],[nn,nn,nn],[base,ring_colors[i][j],ring_colors[i][k]])

func oval(s:SurfaceTool,p:Vector3,r:Vector3,c:Color,seg:int,rings:int,basis:=Basis.IDENTITY)->void:
 # Smooth tiny eyes, nose and pads; no separate materials/draws.
 # use explicit parametric ellipsoid with pole fans
 for j in range(seg):
  for i in range(rings):
   var u:=Vector3(sin(PI*i/rings)*cos(TAU*j/seg),cos(PI*i/rings),sin(PI*i/rings)*sin(TAU*j/seg))
   var v:=Vector3(sin(PI*(i+1)/rings)*cos(TAU*j/seg),cos(PI*(i+1)/rings),sin(PI*(i+1)/rings)*sin(TAU*j/seg))
   var w:=Vector3(sin(PI*(i+1)/rings)*cos(TAU*(j+1)/seg),cos(PI*(i+1)/rings),sin(PI*(i+1)/rings)*sin(TAU*(j+1)/seg))
   var k:=Vector3(sin(PI*i/rings)*cos(TAU*(j+1)/seg),cos(PI*i/rings),sin(PI*i/rings)*sin(TAU*(j+1)/seg))
   if i<rings-1:ell_face(s,[u,v,w],p,r,c,basis)
   if i>0:ell_face(s,[u,w,k],p,r,c,basis)

func ell_face(s:SurfaceTool,uvw:Array[Vector3],p:Vector3,r:Vector3,c:Color,b:Basis)->void:
 var vs:Array[Vector3]=[];var ns:Array[Vector3]=[]
 for u in uvw:vs.append(p+b*(u*r));ns.append((b*(u/r)).normalized())
 emit(s,vs,ns,[c,c,c])

func build(wild:bool,shared:StandardMaterial3D)->Array[ArrayMesh]:
 coat=Color("#a58058") if wild else Color("#87ada5")
 accent=Color("#48696d") if wild else Color("#397a76")
 mat=shared
 var meshes:Array[ArrayMesh]=[]
 var s:=start()
 # Shoulder, chest, waist, haunch and neck are a single skin, not floating ovals.
 loft(s,[
  [Vector3(0,.596,-.475),.095,.105],
  [Vector3(0,.579,-.390),.147,.152],
  [Vector3(0,.492,-.276),.211,.245],
  [Vector3(0,.486,-.145),.211,.231],
  [Vector3(0,.477,.012),.181,.205],
  [Vector3(0,.489,.165),.161,.194],
  [Vector3(0,.491,.284),.193,.215],
  [Vector3(0,.517,.370),.155,.174],
  [Vector3(0,.524,.420),.065,.086]],16,coat,2,1)
 meshes.append(finish(s))
 s=start()
 # Integrated wedge head, cheekbones, muzzle bridge, lower jaw and nose.
 loft(s,[
  [Vector3(0,.025,-.365),.058,.051],
  [Vector3(0,.007,-.315),.074,.055],
  [Vector3(0,-.012,-.240),.102,.076],
  [Vector3(0,.025,-.157),.135,.117],
  [Vector3(0,.060,-.068),.168,.149],
  [Vector3(0,.067,.040),.159,.147],
  [Vector3(0,.052,.103),.120,.111],
  [Vector3(0,.046,.155),.066,.074]],16,coat,2,2)
 oval(s,Vector3(0,.016,-.363),Vector3(.063,.038,.031),dark,12,5)
 # Tapered jaw volume and a narrow dark lip, connected into the muzzle.
 loft(s,[[Vector3(0,-.048,-.325),.045,.017],[Vector3(0,-.059,-.245),.086,.026],[Vector3(0,-.052,-.150),.098,.042]],12,cream,2,0)
 for side:float in [-1.,1.]:
  # pointed ear with curved pinna and dark inner colour, not round antennas.
  loft(s,[
   [Vector3(side*.100,.142,.026),.077,.062],
   [Vector3(side*.133,.214,.030),.074,.046],
   [Vector3(side*.151,.298,.033),.056,.034],
   [Vector3(side*.158,.365,.040),.030,.023],
   [Vector3(side*.160,.411,.050),.008,.008]],14,coat,1,0)
  loft(s,[
   [Vector3(side*.124,.174,-.019),.039,.012],
   [Vector3(side*.142,.237,-.012),.043,.012],
   [Vector3(side*.153,.300,.002),.031,.009],
   [Vector3(side*.158,.373,.019),.008,.004]],10,accent,1,0)
  # Recessed almond eye, copper iris, pupil and subtle specular highlight.
  var eye_basis:=Basis(Vector3.UP,side*.45)
  oval(s,Vector3(side*.113,.082,-.146),Vector3(.034,.024,.030),dark,12,6,eye_basis)
  oval(s,Vector3(side*.133,.083,-.164),Vector3(.017,.017,.012),gold,10,4,eye_basis)
  oval(s,Vector3(side*.139,.083,-.172),Vector3(.008,.013,.006),dark,8,4,eye_basis)
  oval(s,Vector3(side*.139,.091,-.177),Vector3(.0035,.0035,.0035),cream,6,3)
 meshes.append(finish(s))
 s=start()
 # Tail bends gently upward, tapering through a single flowing brush shape.
 loft(s,[
  [Vector3(0,.006,-.025),.058,.065],
  [Vector3(0,.029,.061),.085,.090],
  [Vector3(0,.057,.159),.104,.111],
  [Vector3(0,.089,.268),.119,.125],
  [Vector3(0,.132,.366),.110,.121],
  [Vector3(0,.183,.466),.088,.102],
  [Vector3(0,.221,.549),.056,.067],
  [Vector3(0,.249,.611),.018,.025]],16,coat,2,4)
 meshes.append(finish(s))
 for hind:bool in [false,true]:
  for _side in range(2):
   s=start()
   # Upper leg blends into chest/haunch; visible hock bends naturally,
   # slender distal leg broadens into a single paw with subtle toe lobes.
   loft(s,[
    [Vector3(0,.032,.008),.055,.073],
    [Vector3(0,-.065,.035 if hind else .004),.088 if hind else .073,.108 if hind else .083],
    [Vector3(0,-.152,.065 if hind else -.012),.067,.079],
    [Vector3(0,-.235,.090 if hind else .012),.047,.054],
    [Vector3(0,-.316,.048 if hind else .012),.035,.047],
    [Vector3(0,-.385,.012),.042,.051],
    [Vector3(0,-.421,-.035),.066,.088],
    [Vector3(0,-.459,-.039),.057,.079],
    [Vector3(0,-.477,-.035),.044,.061]],14,coat,1,3)
   for j in range(3):
    oval(s,Vector3((j-1)*.032,-.443,-.104),Vector3(.023,.024,.040),dark,8,4)
   meshes.append(finish(s))
 return meshes
