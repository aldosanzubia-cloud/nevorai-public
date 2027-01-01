extends Node3D
## Connects original north canopy to the existing planter. No new collider.
var triangles:=0
var root_y:=0.0
var trunk_top:=Vector3(-6.94,4.15,8.31)
func setup(expansion:Node,grounded_bed:=false)->void:
 root_y=expansion.ground_height(-6.5,7.0)+.25
 var st=SurfaceTool.new()
 st.begin(Mesh.PRIMITIVE_TRIANGLES)
 var mat=StandardMaterial3D.new()
 mat.vertex_color_use_as_albedo=true
 mat.roughness=.95
 st.set_material(mat)
 _tube(st,[Vector3(-6.5,root_y,7.0),Vector3(-6.53,root_y+.19,7.02),Vector3(-6.62,1.62,7.27),Vector3(-6.78,2.79,7.70),trunk_top],[.31,.22,.17,.14,.105],10,grounded_bed)
 _tube(st,[Vector3(-6.78,2.79,7.70),Vector3(-6.40,3.46,8.0),Vector3(-5.98,4.28,8.37)],[.13,.10,.045],8)
 _tube(st,[Vector3(-6.87,3.44,8.02),Vector3(-7.17,3.98,8.33),Vector3(-7.47,4.51,8.62)],[.12,.08,.04],8)
 if grounded_bed:
  # Decorative tapered roots stay entirely inside the existing solid bed.
  var soil_y:float=expansion.ground_height(-6.5,7.0)+.26
  var center:=Vector3(-6.5,soil_y,7.0)
  for i in range(4):
   var angle:float=.28+float(i)*1.557
   var d:=Vector3(cos(angle),0,sin(angle))
   _tube(st,[center+d*.13+Vector3.UP*.035,center+d*.34+Vector3.UP*.010,center+d*.49-Vector3.UP*.04],[.092,.058,.025],6)
 var instance=MeshInstance3D.new()
 instance.name="RootedTrunkAndForks"
 instance.mesh=st.commit()
 add_child(instance)

func _tube(st:SurfaceTool,centers:Array,radii:Array,n:int,close_base:=false)->void:
 var rings=[]
 for i in range(centers.size()):
  var c:Vector3=centers[i]
  var axis:Vector3=(centers[min(i+1,centers.size()-1)]-centers[max(0,i-1)]).normalized()
  var right:=axis.cross(Vector3.FORWARD).normalized()
  var forward:=axis.cross(right).normalized()
  var ring=[]
  for j in range(n):
   var a:=TAU*float(j)/n
   ring.append(c+(right*cos(a)+forward*sin(a))*float(radii[i])*(1+.08*sin(j*3.0)))
  rings.append(ring)
 for i in range(rings.size()-1):
  for j in range(n):
   var k:=(j+1)%n
   var a:Vector3=rings[i][j]
   var b:Vector3=rings[i][k]
   var c:Vector3=rings[i+1][k]
   var d:Vector3=rings[i+1][j]
   var normal:=(b-a).cross(d-a).normalized()
   var mid:Vector3=(a+b+c+d)*.25
   var center:Vector3=(centers[i]+centers[i+1])*.5
   var flip:=normal.dot(mid-center)<0
   if flip:normal=-normal
   var color:=Color(.25,.15,.085).lerp(Color(.46,.31,.18),.25+.20*sin(j*3.9)+.08*sin(i*4.1+j))
   for v in ([a,b,c,a,c,d] if flip else [a,c,b,a,d,c]):
    st.set_normal(normal)
    st.set_color(color)
    st.add_vertex(v)
   triangles+=2
 # The original tilted trunk's first ring is partly above soil. Keep
 # every old vertex; connect the exact ring to a buried ring below it.
 if close_base:
  var first:Array=rings[0]
  var lower_y:=INF
  for p in first:lower_y=minf(lower_y,p.y)
  lower_y-=.025
  for j in range(n):
   var k:=(j+1)%n
   var c:Vector3=first[k];var d:Vector3=first[j]
   var a:=Vector3(d.x,lower_y,d.z);var b:=Vector3(c.x,lower_y,c.z)
   var normal:Vector3=(b-a).cross(d-a).normalized()
   var mid:Vector3=(a+b+c+d)*.25
   var center:Vector3=centers[0]
   var flip:bool=normal.dot(Vector3(mid.x-center.x,0,mid.z-center.z))<0
   if flip:normal=-normal
   var color:=Color(.25,.15,.085).lerp(Color(.46,.31,.18),.25+.20*sin(j*3.9)+.08*sin(j))
   for v in ([a,b,c,a,c,d] if flip else [a,c,b,a,d,c]):
    st.set_normal(normal)
    st.set_color(color)
    st.add_vertex(v)
   triangles+=2
