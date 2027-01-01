extends Node3D
## Original clustered leaf cards, 5 bounded spatial batches, one shared mesh.
## Alpha scissor (not blended), no collision, lights, shadows or shader.
## V54: bounded CPU shear of nearby original cards; their roots stay planted.
const PATCHES:=[Vector2(-11,5),Vector2(9,-10),Vector2(-14,33),Vector2(-6.7,33.3),Vector2(-5,51)]
const BOUNDS:=Vector2(2.1,2.1)
const MAX_PER_PATCH:=48
const NEAR_COUNTS:=[12,28,48]
const FAR_COUNTS:=[4,8,16]
const NEAR_ENTER:=[9.0,13.0,17.0]
const NEAR_EXIT:=[11.0,15.0,20.0]
const RANGES:=[14.0,22.0,34.0]
const WIND_HZ:=[10.0,15.0,20.0]
const MAX_WIND_LEAN:=.54
# Keep grass off paths, old central core, resources, furniture and service pads.
const RESERVED:=[
 [Vector2(-15,19),3.0],[Vector2(17,8),3.0],[Vector2(-12,46),3.0],
 [Vector2(10.35,8.13),4.6],[Vector2(-6.5,7),1.6],[Vector2(6.7,-1),1.6],
 [Vector2(-6.8,-10),1.6],[Vector2(6.8,-19),1.6],
 [Vector2(8.43,41.4),1.2],[Vector2(-5.6,-5),1.8],[Vector2(5.6,46),1.8],
 [Vector2(-18,25),1.8],[Vector2(18,25),1.8],[Vector2(0,41),2.2],[Vector2(.5,50.1),2.1]
]
var triangle_count:=0
var batches:Array[MultiMeshInstance3D]=[]
var instance_points:Array[Array]=[]
var shared_mesh:ArrayMesh
var terrain:Node3D
var quality:Node
var landscape:Node3D
var last_mode:=-1
var explorer:Node3D
var near_flags:Array[bool]=[]
var poll:=0.0
var rng:=RandomNumberGenerator.new()
var climate:Node
# Exact CPU mirrors of the transform arguments sent to RenderingServer.
# Dummy/headless renderer discards GPU instance storage.
var rest_transforms:Array[Array]=[]
var current_transforms:Array[Array]=[]
var animated_counts:Array[int]=[]
var wind_elapsed:=0.0
var wind_poll:=0.0
var wind_updates:=0
var wind_writes:=0
var wind_suspended:=false
var last_wind:=Vector2.ZERO

func setup(ground:Node3D,quality_node:Node,paths:Node3D,avatar:Node3D,weather_node:Node=null)->void:
 terrain=ground;quality=quality_node;landscape=paths;explorer=avatar;climate=weather_node
 rng.seed=882014
 make_blades()
 for i in range(PATCHES.size()):make_patch(PATCHES[i],i)
 apply_mode()

func make_blades()->void:
 var mat:=StandardMaterial3D.new()
 mat.albedo_texture=load("res://assets/terrain/aurora-grass-cluster.png")
 mat.vertex_color_use_as_albedo=true
 mat.vertex_color_is_srgb=true
 mat.roughness=.95
 mat.metallic=0.0
 mat.cull_mode=BaseMaterial3D.CULL_DISABLED
 mat.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
 mat.alpha_scissor_threshold=.42
 mat.texture_filter=BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
 var st:=SurfaceTool.new();st.begin(Mesh.PRIMITIVE_TRIANGLES);st.set_material(mat)
 for i in range(2):
  var angle:=.21+PI*.5*float(i)
  var side:=Vector3(cos(angle),0,sin(angle))*.175
  var p:=[-side,side,side+Vector3.UP*.31,-side+Vector3.UP*.31]
  var uv:=[Vector2(0,1),Vector2(1,1),Vector2(1,0),Vector2(0,0)]
  for k in [0,2,1,0,3,2]:
   st.set_normal(Vector3.UP)
   st.set_color(Color.WHITE)
   st.set_uv(uv[k]);st.add_vertex(p[k])
  triangle_count+=2
 shared_mesh=st.commit()

func eligible(p:Vector2)->bool:
 if p.x < -23.0 or p.x > 23.0 or p.y < -20.0 or p.y > 54.0:return false
 # Reserve the subsequent civic depot and workshop footprints and ramps.
 if p.x>=-15.35 and p.x<=-8.65 and p.y>=-5.35 and p.y<=3.15:return false
 if p.x>=-15.35 and p.x<=-8.65 and p.y>=35.35 and p.y<=41.75:return false
 # The only visual exception in the old core is the verified original
 # grassy strip across from the clinic (earth faces85/86, not sidewalk).
 var clinic_grass:=p.x>=-7.8 and p.x<=-5.8 and p.y>=31.7 and p.y<=35.0
 if p.x > -8.3 and p.x < 14.8 and p.y > 12.7 and p.y < 39.3 and not clinic_grass:return false
 if p.x > -5.7 and p.x < 5.9 and p.y > 7.7 and p.y < 44.5:return false
 for r in RESERVED:
  if p.distance_to(r[0])<float(r[1]):return false
 if is_instance_valid(landscape):
  for route in landscape.route_points:
   for i in range(route.size()-1):
    if p.distance_to(Geometry2D.get_closest_point_to_segment(p,route[i],route[i+1]))<1.32:return false
 return true

func make_patch(center:Vector2,index:int)->void:
 var points:Array[Vector2]=[]
 var centers:Array[Vector2]=[]
 for attempt in range(2400):
  var p:=center+Vector2(rng.randf_range(-BOUNDS.x,BOUNDS.x),rng.randf_range(-BOUNDS.y,BOUNDS.y))
  if index==3 and not(p.x>=-7.58 and p.x<=-6.02 and p.y>=31.92 and p.y<=34.78):continue
  if not eligible(p):continue
  var far:=true
  for previous in centers:
   if p.distance_to(previous)<.43:far=false;break
  if not far:continue
  var group:Array[Vector2]=[]
  var r:=rng.randf_range(.105,.17)
  var angle:=rng.randf_range(0,TAU)
  for j in range(4):
   var q:=p+Vector2.from_angle(angle+TAU*float(j)/4.0)*r
   if not eligible(q):break
   if index==3 and not(q.x>=-7.8 and q.x<=-5.8 and q.y>=31.7 and q.y<=35.0):break
   group.append(q)
  if group.size()!=4:continue
  centers.append(p);points.append_array(group)
  if points.size()==MAX_PER_PATCH:break
 assert(points.size()==MAX_PER_PATCH,"bounded grass patch placement")
 var mm:=MultiMesh.new()
 mm.transform_format=MultiMesh.TRANSFORM_3D
 mm.use_colors=true;mm.mesh=shared_mesh
 mm.instance_count=points.size()
 var batch:=MultiMeshInstance3D.new();batch.name="GrassPatch%d"%index
 batch.multimesh=mm
 batch.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
 batch.position=Vector3(center.x,terrain.ground_height(center.x,center.y),center.y)
 add_child(batch)
 var positions:Array[Vector3]=[]
 var transforms:Array[Transform3D]=[]
 var bounds:=AABB()
 for i in range(points.size()):
  var p:Vector2=points[i]
  var scale_:=rng.randf_range(.70,1.19)
  var b:=Basis(Vector3.UP,rng.randf_range(0,TAU))*Basis.from_scale(Vector3(scale_,scale_,scale_))
  # Authored terrain sample is already used by the walkable district and path.
  var pos:=Vector3(p.x,terrain.ground_height(p.x,p.y)+.012,p.y)
  positions.append(pos)
  var rest:=Transform3D(b,pos-batch.position)
  transforms.append(rest)
  mm.set_instance_transform(i,rest)
  # Root + widest rotated card + maximum tip lean, so a moving tuft
  # cannot be clipped by a rest-pose-only batch bounding box.
  var extent:=scale_*(.175+.31*MAX_WIND_LEAN)
  var tuft:=AABB(rest.origin-Vector3(extent,0,extent),Vector3(2*extent,.31*scale_,2*extent))
  bounds=tuft if i==0 else bounds.merge(tuft)
  var tint:=rng.randf_range(.84,1.0)
  mm.set_instance_color(i,Color(tint,tint,tint,1))
 mm.custom_aabb=bounds
 batches.append(batch);instance_points.append(positions);near_flags.append(false)
 rest_transforms.append(transforms)
 current_transforms.append(transforms.duplicate())
 animated_counts.append(0)

func apply_mode()->void:
 if not is_instance_valid(quality):return
 var mode:int=quality.current_mode
 var camera:=get_viewport().get_camera_3d()
 for i in range(batches.size()):
  var b:=batches[i]
  var dist:=INF
  if is_instance_valid(explorer):dist=explorer.global_position.distance_to(b.global_position)
  if is_instance_valid(camera):dist=minf(dist,camera.global_position.distance_to(b.global_position))
  var near:bool=dist<(NEAR_EXIT[mode] if near_flags[i] else NEAR_ENTER[mode])
  if last_mode!=mode or near!=near_flags[i]:
   # Restore only changed transforms leaving the animated budget, not all
   # instances, even on a quality downgrade or a quick distance transition.
   if not wind_suspended and not get_tree().paused:
    _restore_from(i,NEAR_COUNTS[mode] if near else 0)
   b.multimesh.visible_instance_count=NEAR_COUNTS[mode] if near else FAR_COUNTS[mode]
   b.visibility_range_end=RANGES[mode]
   near_flags[i]=near
 last_mode=mode

func _process(dt:float)->void:
 poll+=dt
 if poll>=.2 or (is_instance_valid(quality) and quality.current_mode!=last_mode):
  poll=0.0
  apply_mode()
 update_wind(dt)

func _write_transform(patch:int,index:int,value:Transform3D)->void:
 if current_transforms[patch][index]==value:return
 current_transforms[patch][index]=value
 batches[patch].multimesh.set_instance_transform(index,value)
 wind_writes+=1

func _restore_from(patch:int,index:int)->void:
 for j in range(index,animated_counts[patch]):
  _write_transform(patch,j,rest_transforms[patch][j])
 animated_counts[patch]=mini(index,animated_counts[patch])

# At most one pass per render frame, with no catch-up burst. No instance whose
# root is outside the near budget is animated. Shearing Y preserves the exact
# authored X/Z axes, ground position, yaw, width and all bottom vertices.
func update_wind(dt:float)->void:
 if wind_suspended or get_tree().paused or not is_instance_valid(quality) or not is_instance_valid(climate):return
 var mode:int=quality.current_mode
 var airflow:Vector2=climate.foliage_wind()
 var step:=clampf(dt,0.0,.15)
 if step<=0.0:return
 wind_elapsed+=step*lerpf(1.7,3.8,clampf(airflow.length()/MAX_WIND_LEAN,0.0,1.0))
 wind_poll+=step
 var period:float=1.0/WIND_HZ[mode]
 if wind_poll+0.0000001<period:return
 wind_poll=fmod(maxf(wind_poll,period),period)
 last_wind=airflow
 wind_updates+=1
 var direction:=airflow.normalized()
 for i in range(batches.size()):
  # Far tufts stay at rest; a suspension may defer a pending restoration.
  var count:int=NEAR_COUNTS[mode] if near_flags[i] else 0
  _restore_from(i,count)
  for j in range(count):
   var rest:Transform3D=rest_transforms[i][j]
   var p:Vector3=instance_points[i][j]
   # Advancing spatial wave creates coherent gusts across the patch, not
   # unrelated random motion and not a frame-rate-dependent random stream.
   var gust:=.62+.38*sin(wind_elapsed-Vector2(p.x,p.z).dot(direction)*2.7)
   var bend:=airflow*gust*rest.basis.y.length()
   var tilted:=rest
   tilted.basis.y+=Vector3(bend.x,0,bend.y)
   _write_transform(i,j,tilted)
  animated_counts[i]=count

func _notification(what:int)->void:
 if what in [NOTIFICATION_APPLICATION_FOCUS_OUT,NOTIFICATION_APPLICATION_PAUSED,NOTIFICATION_WM_WINDOW_FOCUS_OUT]:
  wind_suspended=true
  wind_poll=0.0
 elif what in [NOTIFICATION_APPLICATION_FOCUS_IN,NOTIFICATION_APPLICATION_RESUMED,NOTIFICATION_WM_WINDOW_FOCUS_IN]:
  wind_suspended=false
  wind_poll=0.0
