extends SceneTree
# Validates real imported and instantiated resources, not a synthetic FPS test.
const Source = preload("res://assets/explorer-lod.glb")
const Art = preload("res://scripts/aurora_civic_humanoid.gd")
const Tailoring = preload("res://scripts/aurora_civic_tailoring.gd")
var checks:=0
func _initialize():call_deferred("run")
func require(ok:bool,label:String)->void:
 checks+=1
 if not ok:push_error(label);quit(1);assert(ok,label)
func run()->void:
 # Isolated art initialization before hero modifies shared imported looping.
 var untouched:=Source.instantiate()
 root.add_child(untouched)
 var initial:AnimationPlayer=untouched.find_children("*","AnimationPlayer",true,false)[0]
 var modes:=[initial.get_animation("Idle").loop_mode,initial.get_animation("Walk").loop_mode]
 var isolated:=Art.new();root.add_child(isolated)
 require(isolated.setup("banker",null),"isolated art setup succeeds")
 require(initial.get_animation("Idle").loop_mode==modes[0] and initial.get_animation("Walk").loop_mode==modes[1],"no shared source animation mutation")
 require(isolated.animation.get_animation("Idle").loop_mode==Animation.LOOP_LINEAR and isolated.animation.get_animation("Walk").loop_mode==Animation.LOOP_LINEAR,"instance loops configured")
 isolated.free();untouched.free()
 var world=load("res://main.tscn").instantiate()
 root.add_child(world)
 for i in range(40):await physics_frame
 var base:=Source.instantiate()
 root.add_child(base)
 var bank=world.bank
 var hall=world.city_hall
 var b=bank.banker_art
 var e=hall.officer_art
 require(is_instance_valid(b) and is_instance_valid(e),"both civic art instances loaded")
 var mesh_b:MeshInstance3D=b.rig_meshes[0]
 var mesh_e:MeshInstance3D=e.rig_meshes[0]
 require(mesh_b.mesh!=mesh_e.mesh,"distinct local role resources")
 var source_meshes=base.find_children("*","MeshInstance3D",true,false)
 require(source_meshes.size()==3,"base scene retains explorer backpack")
 for pair in [[b,bank.banker],[e,hall.officer]]:
  var art=pair[0]
  var actor:CharacterBody3D=pair[1]
  require(art.loaded and art.rig_meshes.size()==2 and art.surfaces==2 and art.triangle_levels==[10554,5670,2834,1360],"exact four LOD budgets and two rendered meshes")
  require(art.rig.find_children("*","MeshInstance3D",true,false).size()==2,"no field pack")
  var skeleton:Skeleton3D=art.rig.find_children("*","Skeleton3D",true,false)[0]
  require(skeleton.get_bone_count()==53,"original rig bone count")
  require(art.animation.has_animation("Idle") and art.animation.has_animation("Walk"),"actual in-place motion")
  var collision:CollisionShape3D=actor.get_node_or_null("CollisionShape3D")
  if not collision:collision=actor.find_children("*","CollisionShape3D",true,false)[0]
  require(collision.shape is CapsuleShape3D and is_equal_approx(collision.shape.radius,.22) and is_equal_approx(collision.shape.height,1.60) and is_equal_approx(collision.position.y,.80),"old exact collision capsule")
  require(actor.collision_layer==4 and actor.collision_mask==3,"old collision masks")
  for mi in range(2):
   var src:MeshInstance3D=source_meshes[mi]
   var source_arrays=src.mesh.surface_get_arrays(0)
   var mat=src.mesh.surface_get_material(0)
   var near:MeshInstance3D=art.rig_meshes[mi]
   require(near.cast_shadow==GeometryInstance3D.SHADOW_CASTING_SETTING_OFF and near.skin==src.skin and near.skeleton==src.skeleton,"same bind and no new shadow")
   for level in range(4):
    var variant:ArrayMesh=art.mesh_levels[mi][level]
    var arrays=variant.surface_get_arrays(0)
    require(arrays[Mesh.ARRAY_VERTEX].size()==source_arrays[Mesh.ARRAY_VERTEX].size(),"vertex count intact")
    require(arrays[Mesh.ARRAY_BONES]==source_arrays[Mesh.ARRAY_BONES],"bone stream intact")
    var weights:PackedFloat32Array=arrays[Mesh.ARRAY_WEIGHTS];var original:PackedFloat32Array=source_arrays[Mesh.ARRAY_WEIGHTS]
    for i in range(weights.size()):require(absf(weights[i]-original[i])<.00003,"same skin weight")
    require(variant.surface_get_material(0)==mat,"reuse original material resource")
    require(arrays[Mesh.ARRAY_COLOR]!=source_arrays[Mesh.ARRAY_COLOR],"office color distinct from explorer")
    for i in range(arrays[Mesh.ARRAY_VERTEX].size()):
     var original_position:Vector3=source_arrays[Mesh.ARRAY_VERTEX][i]
     var expected:Vector3=Tailoring.deform(original_position,mi==1,art.role)
     require(arrays[Mesh.ARRAY_VERTEX][i].distance_to(expected)<.00001,"exact bounded V46 bind-pose tailoring")
     if original_position==expected:
      require(arrays[Mesh.ARRAY_NORMAL][i].distance_to(source_arrays[Mesh.ARRAY_NORMAL][i])<.001,"unchanged region normals")
     else:
      var expected_normal:=Tailoring.corrected_normal(original_position,source_arrays[Mesh.ARRAY_NORMAL][i],mi==1,art.role)
      require(arrays[Mesh.ARRAY_NORMAL][i].distance_to(expected_normal)<.002,"normal is corrected against local deformation")
    for index in arrays[Mesh.ARRAY_INDEX]:require(index>=0 and index<arrays[Mesh.ARRAY_VERTEX].size(),"valid LOD indices")
  # Verify motion drives blend from actual speed, the shared physical body
  # remains untouched by visual update. Manual visual test isolates physics.
  var start:=actor.position
  world.quality.set_mode(2,false)
  art.update_motion(1.0/60.0,0.8,1.0)
  require(art.selected_level==0 and art.selected_triangles==10554 and art.animation.current_animation=="Walk","near Alto real walk clip")
  var pose_start:=skeleton.get_bone_pose_rotation(6)
  for i in range(20):art.update_motion(1.0/60.0,.85,1.0)
  require(skeleton.get_bone_pose_rotation(6)!=pose_start and actor.position==start,"moving skeleton, not physics")
  world.quality.set_mode(1,false);art.update_motion(1.0/60.0,0.8,1.0)
  require(art.selected_level==1 and art.selected_triangles==5670,"near Balanced budget")
  world.quality.set_mode(0,false);art.update_motion(1.0/60.0,0.0,1.0)
  require(art.selected_level==2 and art.selected_triangles==2834 and art.animation.current_animation=="Idle","near Saving returns idle")
  # Source player and camera are distant at this position on original spawn.
  world.camera.current=false
  for i in range(30):art.update_motion(1.0/60.0,0.0,30.0)
  require(art.selected_level==3 and art.selected_triangles==1360,"bounded distant LOD")
  var updates:int=art.animation_updates
  for i in range(120):art.update_motion(1.0/60.0,0.0,30.0)
  require(art.animation_updates-updates<=32 and art.animation_updates-updates>=25,"distant idle bounded to 15Hz")
  require(actor.position==start,"render-only cadence")
 require(b.mesh_levels[0][0].surface_get_arrays(0)[Mesh.ARRAY_COLOR]!=e.mesh_levels[0][0].surface_get_arrays(0)[Mesh.ARRAY_COLOR],"distinct civic uniforms")
 require(world.credits==180 and world.receipts==0,"initial wallet and receipts untouched")
 print("PASS civic humanoids: two derived 53-joint rigged NPCs; 10554/5670/2834/1360 tris each, 2 surfaces, ",checks," actual resource/anim checks, no phone FPS measurements")
 quit(0)
