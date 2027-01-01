extends Node3D
## Presentation-only clothed civic characters. Reuses the exact credited CC0
## derived explorer rig, skinned anatomy and in-place Idle/Walk clips. The
## original mesh resources are never edited; role art uses local vertex colors
## and bounded imported index LODs. No new textures, lights or colliders.
const SOURCE = preload("res://assets/explorer-lod.glb")
const Tailoring = preload("res://scripts/aurora_civic_tailoring.gd")
const BODY_NAME := "Mesh_0"
const HEAD_NAME := "Original_V138_head"
const PACK_NAME := "Original_V138_pack"
const NEAR_ENTER := 5.0
const NEAR_EXIT := 6.5
const FAR_ENTER := 12.0
const FAR_EXIT := 10.0
const FAR_IDLE_INTERVAL := 1.0/15.0
var role := ""
var actor: CharacterBody3D
var quality: Node
var rig: Node3D
var animation: AnimationPlayer
var rig_meshes: Array[MeshInstance3D] = []
var mesh_levels: Array = []
var triangle_levels: Array[int] = [0,0,0,0]
var selected_triangles := 0
var selected_level := 2
var surfaces := 0
var loaded := false
var pending_idle := 0.0
var idle_settle := 0.0
var far := false
var near := false
var animation_updates := 0

func setup(role_:String, player_:CharacterBody3D)->bool:
 role=role_
 actor=player_
 if role not in ["banker","officer","police","observer","artisan","visitor"]:return false
 rig=SOURCE.instantiate() as Node3D
 if not rig:return false
 add_child(rig)
 rig.scale=Vector3.ONE*(.96 if role=="banker" else (.97 if role=="police" else (.95 if role=="observer" else .92)))
 animation=_find_anim(rig)
 if not animation or not animation.has_animation("Idle") or not animation.has_animation("Walk"):return false
 var source_meshes:=rig.find_children("*","MeshInstance3D",true,false)
 if source_meshes.size()!=3:return false
 for mesh:MeshInstance3D in source_meshes:
  if mesh.name==PACK_NAME:
   # Office staff have no explorer's field backpack. No source resource is freed.
   mesh.get_parent().remove_child(mesh)
   mesh.free()
   continue
  if mesh.name not in [BODY_NAME,HEAD_NAME] or not mesh.mesh is ArrayMesh or mesh.mesh.get_surface_count()!=1:return false
  if not _prepare(mesh):return false
 if rig_meshes.size()!=2 or triangle_levels[0]!=10554:return false
 if triangle_levels[1]>=triangle_levels[0] or triangle_levels[2]>=triangle_levels[1] or triangle_levels[3]>=triangle_levels[2]:return false
 if not _ensure_local_loops():return false
 animation.callback_mode_process=AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
 animation.play("Idle")
 animation.advance(0.0)
 selected_level=-1
 _select(2)
 loaded=true
 return true

func _ensure_local_loops()->bool:
 # Main's explorer already sets these shared imported clips to linear. Never
 # write the shared clip here; isolated fallback setups copy only a clip that
 # needs a loop-mode change into this instance's own animation library.
 var source:=animation.get_animation_library("")
 if not source:return false
 var needs_copy:=false
 for clip in ["Idle","Walk"]:
  if animation.get_animation(clip).loop_mode!=Animation.LOOP_LINEAR:needs_copy=true
 if not needs_copy:return true
 var local:=AnimationLibrary.new()
 for clip in source.get_animation_list():
  var a:=source.get_animation(clip)
  if clip in ["Idle","Walk"] and a.loop_mode!=Animation.LOOP_LINEAR:
   a=a.duplicate() as Animation
   a.loop_mode=Animation.LOOP_LINEAR
  if local.add_animation(clip,a)!=OK:return false
 animation.remove_animation_library("")
 return animation.add_animation_library("",local)==OK

func _find_anim(node:Node)->AnimationPlayer:
 if node is AnimationPlayer:return node
 for child in node.get_children():
  var a:=_find_anim(child)
  if a:return a
 return null

func _prepare(mesh:MeshInstance3D)->bool:
 var source:=mesh.mesh as ArrayMesh
 var arrays:Array=source.surface_get_arrays(0)
 var positions:PackedVector3Array=arrays[Mesh.ARRAY_VERTEX]
 var normals:PackedVector3Array=arrays[Mesh.ARRAY_NORMAL]
 var colors:PackedColorArray=arrays[Mesh.ARRAY_COLOR]
 var indices:PackedInt32Array=arrays[Mesh.ARRAY_INDEX]
 if positions.is_empty() or colors.size()!=positions.size() or normals.size()!=positions.size() or indices.is_empty():return false
 if arrays[Mesh.ARRAY_BONES].size()!=positions.size()*4 or arrays[Mesh.ARRAY_WEIGHTS].size()!=positions.size()*4:return false
 var head:=mesh.name==HEAD_NAME
 for i in range(positions.size()):
  var p:=positions[i]
  var c:=colors[i]
  colors[i]=_face_color(c,p) if head else _uniform_color(c,p)
  var adjusted:=Tailoring.deform(p,head,role)
  if adjusted!=p:
   positions[i]=adjusted
   normals[i]=Tailoring.corrected_normal(p,normals[i],head,role)
 arrays[Mesh.ARRAY_COLOR]=colors
 arrays[Mesh.ARRAY_VERTEX]=positions
 arrays[Mesh.ARRAY_NORMAL]=normals
 var stored=source.get("_surfaces")
 if not stored is Array or stored.size()!=1:return false
 var lods=stored[0].get("lods",[])
 if not lods is Array or lods.size()<6:return false
 # Keep a full face whenever close. Select already validated imported
 # index lists at half/quarter body budgets; far face retains 280 triangles.
 var slots:=[-1,-1 if head else 1,1 if head else 3,5 if head else 5]
 var variants:Array[ArrayMesh]=[]
 for level in range(4):
  var use_indices:=indices
  if slots[level]>=0:
   var raw=lods[slots[level]]
   if not raw is PackedByteArray or raw.is_empty() or raw.size()%6!=0:return false
   use_indices=PackedInt32Array();use_indices.resize(raw.size()/2)
   for j in range(use_indices.size()):
    var k:int=raw.decode_u16(j*2)
    if k>=positions.size():return false
    use_indices[j]=k
   if use_indices.size()>=indices.size() and not head:return false
  # Preserve skinned vertex streams, normal, joint and weight attributes.
  arrays[Mesh.ARRAY_INDEX]=use_indices
  var variant:=ArrayMesh.new()
  var flags:int=source.surface_get_format(0)&Mesh.ARRAY_FLAG_USE_8_BONE_WEIGHTS
  variant.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays,[],{},flags)
  variant.surface_set_material(0,source.surface_get_material(0))
  variant.custom_aabb=source.get_aabb().grow(.08)
  variants.append(variant)
  triangle_levels[level]+=use_indices.size()/3
 mesh_levels.append(variants)
 rig_meshes.append(mesh)
 surfaces+=1
 mesh.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
 return true

func _uniform_color(c:Color,p:Vector3)->Color:
 # Include dark tan cloth/collar on the existing mesh. Skin and gloves
 # remain excluded. Tailor details at real geometry locations.
 var coat:=p.y>.89 and c.r>.22 and c.r<.65 and c.r>c.g*1.12 and c.g>c.b*1.11
 var pants:=p.y<.95 and c.g>c.r*1.12 and c.g>c.b*1.07
 var tone:=clampf(maxf(c.r,maxf(c.g,c.b))/.52,.55,1.2)
 if coat:
  var fabric:=Color(.075,.14,.205) if role=="banker" else Color(.095,.27,.28)
  if role=="police":fabric=Color(.055,.105,.23)
  if role=="observer":fabric=Color(.39,.24,.145)
  if role=="artisan":return Color(.37*tone,.12*tone,.21*tone,c.a)
  if role=="visitor":return Color(.23*tone,.38*tone,.19*tone,c.a)
  # Raised shoulder seam + epaulette use actual existing shoulder vertices,
  # with role-specific palette. No new draw call or overlay mesh.
  if p.y>1.28 and p.y<1.40 and absf(p.x)>.19:
   fabric=Color(.12,.31,.47) if role=="police" else (Color(.11,.19,.27) if role=="banker" else Color(.13,.31,.31))
  # Narrow placket seam, collar and compact high badge.
  if p.z<-.10 and absf(p.x)<.027 and p.y>1.025 and p.y<1.28:
   fabric=Color(.035,.072,.135) if role=="police" else fabric.darkened(.24)
  if p.y>1.28 and absf(p.x)<.10 and p.z<-.07:
   fabric=Color(.14,.23,.34) if role=="police" else Color(.76,.79,.74)
  if p.y>1.18 and p.y<1.26 and p.x>.055 and p.x<.125 and p.z<-.075:
   if role=="police":
    var patch:float=(1.0-smoothstep(.012,.040,absf(p.x-.092)))*(1.0-smoothstep(.012,.045,absf(p.y-1.222)))
    fabric=fabric.lerp(Color(.92,.72,.24),patch*.93)
   else:fabric=Color(.77,.51,.17)
  # Lúmina field staff wear copper-brown jackets, sage cuffs, pale
  # chest piping and their own small observation-ring insignia.
  if role=="observer":
   if p.y>1.27 and absf(p.x)>.18 and p.y<1.40:fabric=Color(.42,.48,.40)
   if p.y>1.08 and p.y<1.115 and p.z<-.055:fabric=Color(.71,.64,.47)
   if p.y>1.18 and p.y<1.26 and p.x>.055 and p.x<.125 and p.z<-.075:
    var radius:=Vector2(p.x-.092,p.y-1.222).length()
    var ring:=smoothstep(.012,.020,radius)*(1.0-smoothstep(.027,.038,radius))
    fabric=Color(.22,.31,.28).lerp(Color(.86,.69,.40),ring)
   if p.y>1.28 and absf(p.x)<.10 and p.z<-.07:fabric=Color(.48,.52,.43)
  return Color(fabric.r*tone,fabric.g*tone,fabric.b*tone,c.a)
 if pants:
  tone=clampf(maxf(c.r,maxf(c.g,c.b))/.287,.78,1.25)
  if role=="observer":return Color(.18*tone,.235*tone,.21*tone,c.a)
  if role=="artisan":return Color(.16*tone,.22*tone,.27*tone,c.a)
  if role=="visitor":return Color(.28*tone,.23*tone,.18*tone,c.a)
  return Color(.095*tone,.115*tone,.155*tone,c.a)
 if p.y<.15:
  tone=clampf((c.r+c.g+c.b)/.3,.6,1.4)
  return Color(.105*tone,.115*tone,.125*tone,c.a)
 return c

func _face_color(c:Color,p:Vector3)->Color:
 var hair:=p.y>1.59 and c.r<.42 and c.g<.35 and c.b<.30 and c.r>c.g*1.07
 if hair:
  var tone:=clampf((c.r+c.g+c.b)/.57,.6,1.5)
  var h:=Color(.22,.215,.20) if role=="banker" else (Color(.065,.046,.035) if role=="police" else Color(.13,.062,.035))
  if role=="observer":h=Color(.235,.095,.048)
  if role=="artisan":h=Color(.095,.049,.038)
  if role=="visitor":h=Color(.28,.18,.095)
  return Color(h.r*tone,h.g*tone,h.b*tone,c.a)
 if c.r>.60 and c.r>c.g*1.10 and c.g>c.b*1.07:
  var tint:=Color(.79,.77,.74) if role=="banker" else (Color(.83,.71,.62) if role=="police" else Color(.93,.88,.83))
  if role=="observer":tint=Color(.88,.78,.69)
  if role=="artisan":tint=Color(.77,.67,.58)
  if role=="visitor":tint=Color(.94,.86,.76)
  return Color(c.r*tint.r,c.g*tint.g,c.b*tint.b,c.a)
 return c

func _select(level:int)->void:
 if level==selected_level:return
 selected_level=level
 for i in range(rig_meshes.size()):rig_meshes[i].mesh=mesh_levels[i][level]
 selected_triangles=triangle_levels[level]

func update_motion(dt:float,speed:float,player_distance:float)->void:
 if not loaded:return
 var distance:=player_distance
 var camera:=get_viewport().get_camera_3d()
 if is_instance_valid(camera):distance=minf(distance,global_position.distance_to(camera.global_position))
 var mode:int=quality.current_mode if is_instance_valid(quality) else 1
 near=distance<NEAR_EXIT if near else distance<=NEAR_ENTER
 far=distance>FAR_EXIT if far else distance>=FAR_ENTER
 var level:=3 if far else 2
 if near:level=0 if mode==2 else (1 if mode==1 else 2)
 elif mode==2 and not far:level=1
 # Civilian crowd roles cap the closest index budget at the existing
 # balanced LOD, reserving full detail for the major characters.
 if role in ["artisan","visitor"]:level=maxi(level,1)
 _select(level)
 var clip:="Walk" if speed>.12 else "Idle"
 if animation.current_animation!=clip:
  _flush_idle()
  idle_settle=0.0
  animation.play(clip,.18)
 animation.speed_scale=clampf(speed/1.65,.55,1.3) if clip=="Walk" else 1.0
 if clip=="Idle":idle_settle+=dt
 else:idle_settle=0.0
 if clip=="Idle" and far and mode<2 and idle_settle>=.25:
  pending_idle+=dt
  if pending_idle>=FAR_IDLE_INTERVAL:_flush_idle()
 else:
  _flush_idle()
  animation.advance(dt)
  animation_updates+=1

func _flush_idle()->void:
 if pending_idle>0.0:
  animation.advance(pending_idle)
  pending_idle=0.0
  animation_updates+=1
