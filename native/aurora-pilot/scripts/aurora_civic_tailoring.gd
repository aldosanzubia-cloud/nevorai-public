extends RefCounted
## V46: bounded bind-pose tailoring of the existing authored civic humanoids.
## No new topology, UVs, textures, skeleton transforms or animation retargeting.
## The foot sole height is invariant; neck vertices stay at their original
## positions. Smooth masks taper all local edits before reaching other joints.
const EPS:=0.0005
static func deform(p:Vector3,head:bool,role:String)->Vector3:
 var q:=p
 if head:
  var blend:=smoothstep(1.466,1.557,p.y)
  # Shorter/narrower cranium above the neck, with a more defined lower jaw
  # than the upper skull. Retain subtle distinct role silhouettes.
  var upper:=smoothstep(1.555,1.64,p.y)
  var width:=lerpf(.98,.875,upper)
  var depth:=lerpf(.99,.91,upper)
  var identity:=Vector3(1.025,1.0,.99) if role=="banker" else (Vector3(1.035,.99,1.02) if role=="police" else Vector3(.945,1.015,.965))
  if role=="observer":identity=Vector3(.99,1.0,1.045)
  q.x=p.x*lerpf(1.0,width*identity.x,blend)
  q.z=p.z*lerpf(1.0,depth*identity.z,blend)
  q.y=p.y-(p.y-1.466)*.13*blend
  return q
 # Reduce the extreme boot silhouette about the existing ankle/heel centers.
 # No change to y: sole contact remains the exact original animation geometry.
 var foot:=1.0-smoothstep(.105,.195,p.y)
 if foot>0.0:
  var cx:=.232*signf(p.x)
  q.x=lerpf(p.x,cx+(p.x-cx)*.82,foot)
  q.z=lerpf(p.z,.035+(p.z-.035)*.84,foot)
  return q
 # Widen the jacket shoulder locally with smooth falloff before the arm and
 # collar; do not modify hand, joint positions, waist, or shoulder weights.
 var shoulder:=smoothstep(1.16,1.28,p.y)*(1.0-smoothstep(1.385,1.45,p.y))
 shoulder*=smoothstep(.08,.18,absf(p.x))*(1.0-smoothstep(.29,.41,absf(p.x)))
 q.x=p.x*(1.0+.095*shoulder)
 q.z=p.z*(1.0+.025*shoulder)
 return q
static func corrected_normal(p:Vector3,n:Vector3,head:bool,role:String)->Vector3:
 # For deformations with a position-dependent blend, normals need the full
 # inverse transpose of the local Jacobian (not scalar component rescaling).
 var x:=(deform(p+Vector3.RIGHT*EPS,head,role)-deform(p-Vector3.RIGHT*EPS,head,role))/(2.0*EPS)
 var y:=(deform(p+Vector3.UP*EPS,head,role)-deform(p-Vector3.UP*EPS,head,role))/(2.0*EPS)
 var z:=(deform(p+Vector3.BACK*EPS,head,role)-deform(p-Vector3.BACK*EPS,head,role))/(2.0*EPS)
 var jac:=Basis(x,y,z)
 if jac.determinant()<=.25:return n.normalized()
 return (jac.inverse().transposed()*n).normalized()
