extends SceneTree
func _initialize():
 call_deferred("go")
func go():
 var p=load("res://assets/explorer-lod.glb")
 print("asset ",p)
 var node=p.instantiate()
 root.add_child(node)
 dump(node)
 node.queue_free()
 await process_frame
 quit()
func dump(node:Node):
 if node is AnimationPlayer: print("AnimationPlayer ",node.name," ",node.get_animation_list())
 if node is Skeleton3D: print("Skeleton3D ",node.name," bones ",node.get_bone_count())
 for c in node.get_children():dump(c)
