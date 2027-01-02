extends Node3D
const SHIFT=0.0
const EARTH_MACRO:=preload("res://assets/terrain/aurora-earth-macro-v72.png")

static func earth_macro_uv(v:Vector3)->Vector2:
 return Vector2((v.x+64.0)/128.0,(v.z+24.0)/96.0)
const MunicipalHall=preload("res://scripts/aurora_municipal_hall.gd")
const MARKET_CONTEXT_SHA="720b23febc401154d3ca0ddb84f4ff2148f4af953e7e4645f2dd367b3dd39e43"
var replace_market_interior:=false
var removed_market_faces:=0
var meteorite_earth_start:=-1
var meteorite_earth_vertices:=0
var meteorite_visual:MeshInstance3D
var meteorite_earth_mesh:MeshInstance3D
var replace_tower_facade:=false
var removed_tower_faces:=0
var replace_planter_beds:=false
var removed_planter_faces:=0
var replace_north_canopy:=false
var removed_north_canopy_faces:=0
var replace_street_lamps:=false
var removed_street_lamp_faces:=0
# Extend the existing scanned avenue material batches over the three flat
# end sections of the exact authored street. No vertex, collision or asset
# changes. Repair patches and the rest of the stone/paving batches are not
# reclassified: their original visual identity and fallback are preserved.
const AVENUE_CONTINUITY={
 173:"asphalt",208:"asphalt",213:"asphalt",
 174:"marketpaving",176:"marketpaving",209:"marketpaving",211:"marketpaving",214:"marketpaving",216:"marketpaving",
 175:"concretewall",177:"concretewall",210:"concretewall",212:"concretewall",215:"concretewall",217:"concretewall"
}
const MAPS={"asphalt":["asphalt_02",4.2,"normal.png","rough.jpg"],"marketpaving":["concrete_pavement_02",1.8,"normal.webp","arm.jpg"],"concretewall":["concrete_wall_009",1.8,"normal.png","rough.jpg"],"woodfloor":["wood_floor",1.7,"normal.png","rough.jpg"]}
func material_key(face:Dictionary,face_index:int,exact_context:bool)->String:
 var key:=str(face.get("pbrLabMaterial",face.get("material","plain")))
 if exact_context and AVENUE_CONTINUITY.has(face_index):
  return AVENUE_CONTINUITY[face_index]
 if key=="asphalt" and not face.has("pbrLabMaterial"):return "plain_asphalt"
 return key
func _ready():
 var src=JSON.parse_string(FileAccess.get_file_as_string("res://assets/context.json"))
 assert(src is Array)
 var buckets={}
 var exact_context:=FileAccess.get_sha256("res://assets/context.json")==MARKET_CONTEXT_SHA
 var replace:=replace_market_interior and exact_context
 for face_index in range(src.size()):
  if replace_tower_facade and exact_context and face_index>=458 and face_index<=479:
   removed_tower_faces+=1
   continue
  var f=src[face_index]
  # Exact legacy shallow planter slabs only. The pinned context asset
  # stays unchanged; skip their visual quads for matching grounded beds.
  if replace_planter_beds and exact_context and ((face_index>=1234 and face_index<=1238) or (face_index>=1246 and face_index<=1260)):
   removed_planter_faces+=1
   continue
  # Replace only the six old north broadleaf cards, preserving the
  # intervening bark face and every other plant. The pinned asset and
  # fallback remain unchanged if the new canopy does not validate.
  if replace_north_canopy and exact_context and (face_index==1239 or (face_index>=1241 and face_index<=1245)):
   removed_north_canopy_faces+=1
   continue
  # Four exact original fixtures. Keep every face in unpinned/fallback context.
  if replace_street_lamps and exact_context and face_index>=781 and face_index<=864:
   removed_street_lamp_faces+=1
   continue
  if replace and face_index>=485 and face_index<=644:
   removed_market_faces+=1
   continue
  if f.get("opacity",1.0)<1.0 and f.c==[13,22,31]:continue
  var key:=material_key(f,face_index,exact_context)
  var alpha=float(f.get("opacity",1.0))
  var id=key+":"+str(snappedf(alpha,0.05))
  if not buckets.has(id):
   var st=SurfaceTool.new();st.begin(Mesh.PRIMITIVE_TRIANGLES);st.set_material(make_material(key,alpha));buckets[id]=st
  var st:SurfaceTool=buckets[id]
  if face_index==116 and key=="earth":meteorite_earth_start=meteorite_earth_vertices
  var p:Array=f.p
  if p.size()<3: continue
  var a=vec(p[0]);var col=Color(float(f.c[0])/255.0,float(f.c[1])/255.0,float(f.c[2])/255.0)
  if MAPS.has(key): col=Color.WHITE
  # Original clinic exterior context accents, not indoor decor.
  if face_index>=680 and face_index<=689 or face_index>=695 and face_index<=714:
   var grey:float=col.get_luminance()
   col=col.lerp(Color(grey,grey,grey),.58)
   col*=Color(.91,.91,.93,1.0)
  for i in range(1,p.size()-1):
   var b=vec(p[i]);var c=vec(p[i+1]);var cross=(b-a).cross(c-a)
   if cross.length_squared()<0.00000001:continue
   var n=cross.normalized();var outward=n
   if f.get("plane") is Array:outward=Vector3(f.plane[0],f.plane[1],f.plane[2])
   elif abs(n.y)>0.92:outward=Vector3.UP
   var flip=outward.dot(n)<0.0
   if flip:n=-n
   var keys:Array=[0,i,i+1] if flip else [0,i+1,i]
   var clipped:bool=exact_context and face_index in MunicipalHall.CUT_CONTEXT_FACES
   var originals:=PackedVector3Array()
   for k:int in keys:originals.append(vec(p[k]))
   var rendered:=PackedVector3Array()
   if clipped:
    var inside:PackedVector3Array=MunicipalHall.inside_polygon(originals)
    # Only split triangles with a positive-area parcel intersection.
    var cut:=false
    for j:int in range(1,inside.size()-1):
     if (inside[j]-inside[0]).cross(inside[j+1]-inside[0]).length_squared()>1e-10:
      cut=true
      break
    if cut:
     for poly:PackedVector3Array in MunicipalHall.outside_polygons(originals):
      for j:int in range(1,poly.size()-1):
       if (poly[j]-poly[0]).cross(poly[j+1]-poly[0]).length_squared()>1e-10:
        rendered.append_array(PackedVector3Array([poly[0],poly[j],poly[j+1]]))
    else:rendered=originals
   else:rendered=originals
   for q:int in range(rendered.size()):
    var k:int=keys[q] if not clipped else 0
    var v:Vector3=rendered[q];var uv=Vector2.ZERO
    if f.get("pineUV") is Array and k<f.pineUV.size():uv=Vector2(f.pineUV[k][0],f.pineUV[k][1])
    elif key=="leafCard":uv=[Vector2(0,0),Vector2(1,0),Vector2(1,1),Vector2(0,1)][k%4]
    else:
     var s:float=MAPS[key][1] if MAPS.has(key) else (2.7 if key=="earth" else 1.8)
     var an=n.abs();uv=(Vector2(v.x,v.z) if an.y>=an.x and an.y>=an.z else (Vector2(v.z,v.y+SHIFT) if an.x>an.z else Vector2(v.x,v.y+SHIFT)))/s
    # Same continuous world coordinate transform at shared road vertices.
    if key=="asphalt":uv=uv.rotated(deg_to_rad(18.0))
    var tint:Color=col
    # Continuous world-space macro tint, identical at shared vertices.
    # The baked tile combines grass clusters and granular earth at one sample.
    if key=="earth":
     if clipped:
      # Interpolate the exact original vertex tints so the retained
      # outside surface shades identically across the newly split edges.
      var e0:Vector3=originals[1]-originals[0]
      var e1:Vector3=originals[2]-originals[0]
      var d:Vector3=v-originals[0]
      var det:float=e0.dot(e0)*e1.dot(e1)-e0.dot(e1)*e0.dot(e1)
      var w1:float=(e1.dot(e1)*d.dot(e0)-e0.dot(e1)*d.dot(e1))/det
      var w2:float=(e0.dot(e0)*d.dot(e1)-e0.dot(e1)*d.dot(e0))/det
      tint=_earth_tint(originals[0],col)*(1.0-w1-w2)+_earth_tint(originals[1],col)*w1+_earth_tint(originals[2],col)*w2
     else:tint=_earth_tint(v,col)
    if key=="earth":st.set_uv2(earth_macro_uv(v))
    st.set_normal(n);st.set_uv(uv);st.set_color(tint);st.add_vertex(v)
    if key=="earth" and alpha>.98:meteorite_earth_vertices+=1
 for id in buckets:
  var st:SurfaceTool=buckets[id]
  if MAPS.has(id.get_slice(":",0)) or id.get_slice(":",0)=="earth":st.generate_tangents()
  var mi=MeshInstance3D.new();mi.name="Context_"+id.replace(":","_");mi.mesh=st.commit();add_child(mi)
  if id.get_slice(":",0)=="earth":meteorite_earth_mesh=mi
func _earth_tint(v:Vector3,col:Color)->Color:
 var variation:=.97+.04*sin(v.x*.24+v.z*.17)+.025*cos(v.z*.31-v.x*.11)
 return Color(clampf(col.r*variation,0,1),clampf(col.g*variation,0,1),clampf(col.b*variation,0,1),col.a)
func vec(v)->Vector3:return Vector3(v[0],v[1]-SHIFT,v[2])
func make_material(key:String,alpha:float)->StandardMaterial3D:
 var m=StandardMaterial3D.new();m.vertex_color_use_as_albedo=true;m.vertex_color_is_srgb=true;m.roughness=0.83;m.cull_mode=BaseMaterial3D.CULL_DISABLED
 # Existing texture maps remain sampled; these set the dielectric dry multipliers.
 match key:
  "asphalt","plain_asphalt":m.roughness=.90;m.metallic=0.0
  "marketpaving","paving":m.roughness=.80;m.metallic=0.0
  "earth":m.roughness=.95;m.metallic=0.0
  "concretewall":m.roughness=.85;m.metallic=0.0
  "woodfloor":m.roughness=.70;m.metallic=0.0
 if key in ["asphalt","plain_asphalt","marketpaving","paving","earth"]:
  m.texture_filter=BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
 if MAPS.has(key):
  var d=MAPS[key];var base="res://assets/scans/"+d[0]+"-"
  m.albedo_texture=load(base+"color.jpg");m.normal_enabled=true;m.normal_texture=load(base+d[2]);m.normal_scale=0.65;m.roughness_texture=load(base+d[3]);m.roughness_texture_channel=BaseMaterial3D.TEXTURE_CHANNEL_GREEN if d[3]=="arm.jpg" else BaseMaterial3D.TEXTURE_CHANNEL_RED
  if d[3]=="arm.jpg":m.ao_enabled=true;m.ao_texture=m.roughness_texture;m.ao_texture_channel=BaseMaterial3D.TEXTURE_CHANNEL_RED
  if key=="asphalt":
   m.albedo_texture=load("res://assets/scans/asphalt_02-soft-color.jpg")
   m.normal_scale=.42
 elif key=="earth":
  m.albedo_texture=load("res://assets/terrain/aurora-earth-layers-v15.png")
  m.roughness_texture=load("res://assets/terrain/aurora-earth-orm-v15.png")
  m.roughness_texture_channel=BaseMaterial3D.TEXTURE_CHANNEL_GREEN
  m.texture_repeat=true
  # Retain original microdetail and weather-controlled material. The second
  # UV set is a static, nonrepeating world-scale RGB multiplier.
  m.detail_enabled=true
  m.detail_uv_layer=BaseMaterial3D.DETAIL_UV_2
  m.detail_blend_mode=BaseMaterial3D.BLEND_MODE_MUL
  m.detail_albedo=EARTH_MACRO
 elif key in ["pineCard","leafCard"]:
  m.albedo_texture=load("res://assets/scans/pine-needles.png" if key=="pineCard" else "res://assets/scans/branch-v28.png");m.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR;m.alpha_scissor_threshold=0.35
 elif alpha<0.98:
  m.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA;m.albedo_color=Color(1,1,1,alpha)
 if key=="glass":m.roughness=0.25
 return m

func supports_meteorite()->bool:
 if meteorite_earth_start<0 or FileAccess.get_sha256("res://assets/context.json")!=MARKET_CONTEXT_SHA:return false
 var earth:=meteorite_earth_mesh
 if earth==null or earth.mesh.get_surface_count()!=1 or not earth.get_active_material(0) is StandardMaterial3D:return false
 var a:=earth.mesh.surface_get_arrays(0)
 if a[Mesh.ARRAY_VERTEX].size()!=meteorite_earth_vertices or a[Mesh.ARRAY_INDEX]!=null or a[Mesh.ARRAY_NORMAL].size()!=meteorite_earth_vertices or a[Mesh.ARRAY_COLOR].size()!=meteorite_earth_vertices or a[Mesh.ARRAY_TEX_UV].size()!=meteorite_earth_vertices:return false
 for k in range(Mesh.ARRAY_MAX):
  if a[k]!=null and a[k].size()>0 and a[k].size()%meteorite_earth_vertices!=0:return false
 if meteorite_earth_start+6>meteorite_earth_vertices:return false
 var unique:Dictionary={}
 for i in range(meteorite_earth_start,meteorite_earth_start+6):
  var v:Vector3=a[Mesh.ARRAY_VERTEX][i]
  if v.x not in [16.0,24.0] or v.z not in [-16.0,-8.0]:return false
  unique[Vector2(v.x,v.z)]=true
 return unique.size()==4
func prepare_meteorite(district:Node3D)->Dictionary:
 if is_instance_valid(meteorite_visual) or not supports_meteorite():return {}
 var earth:=meteorite_earth_mesh
 var old:=earth.mesh
 var active_material:Material=earth.get_active_material(0)
 var a:=old.surface_get_arrays(0)
 var face_points:PackedVector3Array=a[Mesh.ARRAY_VERTEX].slice(meteorite_earth_start,meteorite_earth_start+6)
 var face_colors:PackedColorArray=a[Mesh.ARRAY_COLOR].slice(meteorite_earth_start,meteorite_earth_start+6)
 # Replace exactly the six vertices of authored earth face 116; preserve other vertices and material.
 for k in range(Mesh.ARRAY_MAX):
  if k==Mesh.ARRAY_INDEX or a[k]==null or a[k].size()==0:continue
  var arr=a[k]
  if arr.size()%meteorite_earth_vertices!=0:return {}
  var stride:=int(arr.size()/meteorite_earth_vertices)
  for i in range(6*stride):arr.remove_at(meteorite_earth_start*stride)
  a[k]=arr
 var remaining:=ArrayMesh.new()
 remaining.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,a)
 if remaining.get_surface_count()!=1:return {}
 remaining.surface_set_material(0,old.surface_get_material(0))
 var surface:=SurfaceTool.new()
 surface.begin(Mesh.PRIMITIVE_TRIANGLES)
 # North collision grid aligns at 16.5,17.5,...23.5 and integer z.
 # Include face116 original outer boundary exactly; altered collision stays inside.
 var xs:Array[float]=[16.,16.5,17.5,18.5,19.5,20.5,21.5,22.5,23.5,24.]
 var zs:Array[float]=[-16.,-15.,-14.,-13.,-12.,-11.,-10.,-9.,-8.]
 for j in range(zs.size()-1):
  for i in range(xs.size()-1):
   var points:Array[Vector2]=[Vector2(xs[i],zs[j]),Vector2(xs[i+1],zs[j]),Vector2(xs[i+1],zs[j+1]),Vector2(xs[i],zs[j+1])]
   for q in [0,1,2,0,2,3]:
    var p:=points[q]
    var ratio:=clampf(1.0-p.distance_to(Vector2(20,-12))/3.0,0.0,1.0)
    # Match the original face116 interpolation, including macro tint at
    # every outer seam point; the crater color changes only within radius 3.
    var col:=meteorite_original_tint(p,face_points,face_colors)
    col=col.lerp(Color(.17,.13,.10),smoothstep(0.,.72,ratio))
    surface.set_uv(p/2.7)
    surface.set_uv2(earth_macro_uv(Vector3(p.x,0.0,p.y)))
    surface.set_color(col)
    surface.add_vertex(Vector3(p.x,district.ground_height(p.x,p.y)+(0.0 if district.meteorite_crater else district.meteorite_delta(p.x,p.y)),p.y))
 surface.generate_normals()
 surface.generate_tangents()
 var crater_mesh:=surface.commit()
 if crater_mesh==null or crater_mesh.get_surface_count()!=1 or crater_mesh.surface_get_array_len(0)!=432:return {}
 return {"earth":earth,"old":old,"remaining":remaining,"crater":crater_mesh,"material":active_material}

func install_meteorite(district:Node3D,prepared:Dictionary={})->bool:
 if is_instance_valid(meteorite_visual):return true
 if not district.meteorite_crater:return false
 if prepared.is_empty():prepared=prepare_meteorite(district)
 if prepared.is_empty() or prepared.earth!=meteorite_earth_mesh or meteorite_earth_mesh.mesh!=prepared.old:return false
 meteorite_earth_mesh.mesh=prepared.remaining
 meteorite_earth_mesh.set_surface_override_material(0,prepared.material)
 meteorite_visual=MeshInstance3D.new()
 meteorite_visual.name="PersistentMeteoriteCrater"
 meteorite_visual.mesh=prepared.crater
 # Keep exact V15 wet/dry material instance and its ORM/filter contract.
 meteorite_visual.material_override=prepared.material
 add_child(meteorite_visual)
 return true

func meteorite_original_tint(p:Vector2,points:PackedVector3Array,colors:PackedColorArray)->Color:
 for i in [0,3]:
  var a:=Vector2(points[i].x,points[i].z)
  var ab:=Vector2(points[i+1].x,points[i+1].z)-a
  var ac:=Vector2(points[i+2].x,points[i+2].z)-a
  var ap:=p-a
  var denom:=ab.cross(ac)
  if absf(denom)<.000001:continue
  var u:=ap.cross(ac)/denom
  var v:=ab.cross(ap)/denom
  if u>=-.00001 and v>=-.00001 and u+v<=1.00001:
   return colors[i]*(1.0-u-v)+colors[i+1]*u+colors[i+2]*v
 return colors[0]
