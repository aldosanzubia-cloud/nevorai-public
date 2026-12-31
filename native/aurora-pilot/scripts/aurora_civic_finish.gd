extends RefCounted
## Original painted architectural detailing. One opaque, unshadowed surface per
## building, no colliders, transparent glass, actual reflection or new lights.
var surface:SurfaceTool
var triangles:=0
func quad(a:Vector3,b:Vector3,c:Vector3,d:Vector3,n:Vector3,lower:Color,upper:Color)->void:
 # clockwise front face (Godot) with an interpolated tint, no texture dependency.
 for v in [[a,lower],[b,lower],[c,upper],[a,lower],[c,upper],[d,upper]]:
  surface.set_normal(n);surface.set_color(v[1]);surface.add_vertex(v[0])
 triangles+=2
func front(x0:float,x1:float,y0:float,y1:float,z:float,lower:Color,upper:Color)->void:
 quad(Vector3(x1,y0,z),Vector3(x0,y0,z),Vector3(x0,y1,z),Vector3(x1,y1,z),Vector3.BACK,lower,upper)
func side(x:float,z0:float,z1:float,y0:float,y1:float,east:bool,lower:Color,upper:Color)->void:
 var a:=Vector3(x,y0,z0 if east else z1)
 var b:=Vector3(x,y0,z1 if east else z0)
 quad(a,b,Vector3(x,y1,b.z),Vector3(x,y1,a.z),Vector3.RIGHT if east else Vector3.LEFT,lower,upper)
func back(x0:float,x1:float,y0:float,y1:float,z:float,lower:Color,upper:Color)->void:
 quad(Vector3(x0,y0,z),Vector3(x1,y0,z),Vector3(x1,y1,z),Vector3(x0,y1,z),Vector3.FORWARD,lower,upper)
func relief(x0:float,x1:float,y0:float,y1:float,z0:float,z1:float,color:Color)->void:
 # Attached five-sided trim; rear face is hidden at existing front wall.
 var dark:=color.darkened(.24);var light:=color.lightened(.13)
 front(x0,x1,y0,y1,z1,dark,color)
 quad(Vector3(x0,y0,z1),Vector3(x0,y0,z0),Vector3(x0,y1,z0),Vector3(x0,y1,z1),Vector3.LEFT,dark,color)
 quad(Vector3(x1,y0,z0),Vector3(x1,y0,z1),Vector3(x1,y1,z1),Vector3(x1,y1,z0),Vector3.RIGHT,dark,color)
 quad(Vector3(x1,y1,z1),Vector3(x0,y1,z1),Vector3(x0,y1,z0),Vector3(x1,y1,z0),Vector3.UP,light,light)
 quad(Vector3(x0,y0,z1),Vector3(x1,y0,z1),Vector3(x1,y0,z0),Vector3(x0,y0,z0),Vector3.DOWN,dark,dark)
func build(id:String,bounds:Rect2,top:float)->ArrayMesh:
 surface=SurfaceTool.new()
 surface.begin(Mesh.PRIMITIVE_TRIANGLES)
 var material:=StandardMaterial3D.new()
 material.albedo_color=Color.WHITE
 material.vertex_color_use_as_albedo=true
 material.roughness=.78
 material.metallic=0.0
 surface.set_material(material)
 triangles=0
 var depot:=id=="depot"
 var x0:=bounds.position.x;var x1:=bounds.end.x;var z0:=bounds.position.y;var z1:=bounds.end.y;var depth:=bounds.size.y
 # A warm freight depot and a cooler service workshop, one restrained palette.
 var plinth_dark:=Color("#675a48") if depot else Color("#405859")
 var plinth_light:=Color("#9c8c73") if depot else Color("#728783")
 var frame:=Color("#746453") if depot else Color("#4d6266")
 var seam_dark:=Color("#665745") if depot else Color("#3c5559")
 var seam_light:=Color("#b3a18a") if depot else Color("#91a4a0")
 var accent:=Color("#b48a4c") if depot else Color("#537f85")
 var glass_dark:=Color("#203b43") if depot else Color("#203d48")
 var glass_mid:=Color("#587276") if depot else Color("#527a87")
 var glass_sky:=Color("#a4b6b1") if depot else Color("#a1bbc0")
 # Opaque glazing gradients on the actual panes, keeping the central mullion.
 for cx in [-14.02,-9.98]:
  for limits in [Vector2(cx-.586,cx-.043),Vector2(cx+.043,cx+.586)]:
   front(limits.x,limits.y,top+1.06,top+1.52,z1+.072,glass_dark,glass_mid)
   front(limits.x,limits.y,top+1.52,top+1.98,z1+.072,glass_mid,glass_sky)
  # Dimensional sills/drip edges convey scale and actual facade depth.
  relief(cx-.72,cx+.72,top+.905,top+.958,z1-.002,z1+.155,frame)
  relief(cx-.72,cx+.72,top+2.075,top+2.12,z1-.002,z1+.105,frame)
 # Sign backing stays above the existing walk-through opening.
 relief(-13.06,-10.94,top+2.66,top+2.94,z1-.002,z1+.123,Color("#384349") if depot else Color("#263f44"))
 front(-13.0,-11.0,top+2.665,top+2.69,z1+.125,accent,accent)
 # Low mineral plinths correspond to existing solid side walls and facade bays.
 for segment in [Vector2(x0+.03,-13.13),Vector2(-10.87,x1-.03)]:
  front(segment.x,segment.y,top-.16,top+.105,z1+.009,plinth_dark,plinth_light)
  front(segment.x,segment.y,top+.295,top+.325,z1+.009,seam_dark,frame)
 for x in [-14.86,-9.14]:
  front(x-.026,x+.026,top+.36,top+2.70,z1+.011,seam_dark,seam_light)
 # Side cladding: painted plinth, eave finish, and repeated construction seams.
 # Vent grilles are closed industrial accents, not inaccessible door/window promises.
 for east in [false,true]:
  var x:=x1+.009 if east else x0-.009
  var off:=.004 if east else -.004
  side(x,z0+.04,z1-.04,top-.16,top+.23,east,plinth_dark,plinth_light)
  side(x,z0+.04,z1-.04,top+.23,top+.27,east,seam_dark,frame)
  side(x,z0+.04,z1-.04,top+2.745,top+2.82,east,accent,accent.lightened(.10))
  side(x,z0+.04,z1-.04,top+2.83,top+2.90,east,seam_dark,frame)
  for t in [.25,.5,.75]:
   var z:float=z0+depth*float(t)
   side(x,z-.025,z+.005,top+.32,top+2.73,east,seam_dark,seam_dark)
   side(x,z+.005,z+.033,top+.32,top+2.73,east,seam_light,seam_light)
  # Two differently placed small service grilles, no door openings.
  var cz:=z0+depth*(.17 if depot else .82)
  var y:=top+(2.20 if depot else 1.66)
  side(x,cz-.34,cz+.34,y-.26,y+.26,east,seam_light,seam_light)
  side(x+off,cz-.29,cz+.29,y-.215,y+.215,east,Color("#263e43"),Color("#3a4d51"))
  for i in range(3):
   var row:=y-.15+i*.14
   side(x+off*2.0,cz-.285,cz+.285,row,row+.036,east,frame.lightened(.14),frame)
 # Rear faces receive the same grounded finish, not additional false glazing.
 back(x0+.04,x1-.04,top-.16,top+.23,z0-.009,plinth_dark,plinth_light)
 back(x0+.04,x1-.04,top+2.745,top+2.82,z0-.009,accent,accent.lightened(.10))
 return surface.commit()
