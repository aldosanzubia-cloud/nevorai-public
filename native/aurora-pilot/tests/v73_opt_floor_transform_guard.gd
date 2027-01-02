extends SceneTree
## Integrator-only regression: exact full visible-floor Transform3D invalidates
## the PR56 cache before use. The live game plaza is fixed; these are deliberately
## synthetic, bounded floor movements in the local diagnostic arena, not gameplay.
var checks:=0
func _initialize():call_deferred("run")
func check(ok:bool,msg:String)->void:
 checks+=1
 if not ok:push_error(msg);quit(1);assert(ok,msg)
func run():
 var d=load("res://scenes/aurora_grey_veil_demo.tscn").instantiate()
 root.add_child(d)
 for i in range(4):await physics_frame
 var e=d.encounter
 var r=e.kael.rig_ctrl
 var p=e.plaza_art
 var orig:Transform3D=p.global_transform
 for lv in [0,1,2]:
  r.select_lod(lv)
  for detail in [false,true]:
   p.detail_batch_node.visible=detail
   for loc in [Vector3(5.5,0.0,5.5),Vector3(1.2207,0.0,8.9)]:
    e.kael.position=loc
    e.kael.rotation.y=0.0 if loc.x>5.0 else PI*0.5
    for xf in [Transform3D(orig.basis,orig.origin+Vector3(0,0.02,0)),Transform3D(Basis(Vector3.RIGHT,.01),orig.origin),Transform3D(Basis(Vector3.UP,.02),orig.origin),Transform3D(Basis.from_scale(Vector3(1.,1.03,1.)),orig.origin)]:
     p.global_transform=orig
     r.reset_pose();r.step_animation(1./60,"idle",0.,false);r._gcache_valid=false;r._ground_rig_to_floor("idle",0.)
     check(r._gcache_valid,"actual starting horizontal cache")
     var h:int=r.ground_cache_hits;var misses:int=r.ground_cache_misses
     p.global_transform=xf
     r._ground_rig_to_floor("idle",0.)
     var updated:float=r.rig.position.y
     check(r.ground_cache_hits==h and r.ground_cache_misses==misses+1,"changed floor transform invalidated before hit")
     if xf.basis!=Basis.IDENTITY:check(not r._gcache_valid,"nonhorizontal transformed floor never cached")
     else:check(r._gcache_floor_transform==xf,"horizontal translation snapshot updated")
     r._gcache_valid=false;r._ground_rig_to_floor("idle",0.)
     check(absf(r.rig.position.y-updated)<=.0002,"updated offset equals forced fresh")
     p.global_transform=orig
     r._ground_rig_to_floor("idle",0.)
     var restored:float=r.rig.position.y
     r._gcache_valid=false;r._ground_rig_to_floor("idle",0.)
     check(absf(r.rig.position.y-restored)<=.0002,"restore transform offset equals forced fresh")
 p.global_transform=orig
 print("PASS integrator transformed floor cache guard ",checks," checks (3 LODs, 2 detail modes, 2 real floor locations, 4 synthetic transforms); no Android FPS")
 root.remove_child(d);d.free();quit()
