extends Node
## Keeps the exploration instance intact during optional, separate arena practice.
## No scene reload, persistent purchases, or rewards cross this boundary.
const AuroraScene=preload("res://main.tscn")
const ArenaScene=preload("res://scenes/aurora_grey_veil_demo.tscn")
@export var local_save_test_path:=""
var aurora:Node3D
var arena:Node3D
var mode:="aurora"
var transitioning:=false
var _window_unfocused:=false
var _app_paused:=false
var _tree_paused:=false
var _wait_frames:=0

func _ready()->void:
 aurora=AuroraScene.instantiate()
 aurora.arena_host_enabled=true
 aurora.local_save_test_path=local_save_test_path
 aurora.arena_requested.connect(_request_arena)
 add_child(aurora)

func _is_suspended()->bool:
 return _window_unfocused or _app_paused or _tree_paused or get_tree().paused

func _notification(what:int)->void:
 match what:
  NOTIFICATION_APPLICATION_FOCUS_OUT,NOTIFICATION_WM_WINDOW_FOCUS_OUT:_window_unfocused=true
  NOTIFICATION_APPLICATION_FOCUS_IN,NOTIFICATION_WM_WINDOW_FOCUS_IN:_window_unfocused=false
  NOTIFICATION_APPLICATION_PAUSED:_app_paused=true
  NOTIFICATION_APPLICATION_RESUMED:_app_paused=false
  NOTIFICATION_PAUSED:_tree_paused=true
  NOTIFICATION_UNPAUSED:_tree_paused=false

func _request_arena()->void:
 if transitioning or mode!="aurora":return
 transitioning=true
 call_deferred("_enter_arena")

func _request_return()->void:
 if transitioning or mode!="arena":return
 transitioning=true
 call_deferred("_return_to_aurora")

func _disconnect_size(node:Node,method:String)->void:
 var callback:=Callable(node,method)
 if get_viewport().size_changed.is_connected(callback):get_viewport().size_changed.disconnect(callback)

func _connect_size(node:Node,method:String)->void:
 var callback:=Callable(node,method)
 if not get_viewport().size_changed.is_connected(callback):get_viewport().size_changed.connect(callback)

func _enter_arena()->void:
 if _is_suspended():
  aurora.arena_transitioning=false
  transitioning=false
  return
 # Main is no longer active, rendered or participating in the physics world.
 # Stop transient sound first; no old timers/positions or save data are reset.
 aurora.clear_touch()
 aurora.avatar.velocity=Vector3.ZERO
 aurora.propagate_notification(NOTIFICATION_APPLICATION_FOCUS_OUT)
 _disconnect_size(aurora,"clear_touch")
 _disconnect_size(aurora,"sync_quality_layout")
 _disconnect_size(aurora.touch_hud,"update_layout")
 remove_child(aurora)
 arena=ArenaScene.instantiate()
 arena.hosted_mode=true
 arena.host_input_locked=true
 arena.return_to_aurora_requested.connect(_request_return)
 add_child(arena)
 arena.encounter.audio.set_sound_mode(aurora.audio.mode)
 arena.hud.apply_snapshot(arena.encounter.get_hud_snapshot())
 mode="arena"
 _wait_frames=2
 transitioning=false

func _return_to_aurora()->void:
 if _is_suspended():
  arena.host_transitioning=false
  transitioning=false
  return
 # Free only the isolated demo, including its viewport connections and audio.
 arena.clear_touch()
 arena.encounter.audio.stop_all()
 _disconnect_size(arena,"clear_touch")
 _disconnect_size(arena.hud,"update_layout")
 remove_child(arena)
 arena.free()
 arena=null
 aurora.arena_input_locked=true
 aurora.arena_transitioning=false
 add_child(aurora)
 aurora.propagate_notification(NOTIFICATION_APPLICATION_FOCUS_IN)
 _connect_size(aurora.touch_hud,"update_layout")
 _connect_size(aurora,"clear_touch")
 _connect_size(aurora,"sync_quality_layout")
 aurora.touch_hud.update_layout()
 aurora.sync_quality_layout()
 aurora.camera.make_current()
 aurora.clear_touch()
 aurora.refresh_hud()
 mode="aurora"
 _wait_frames=2
 transitioning=false

func _keyboard_neutral()->bool:
 for k in [KEY_A,KEY_D,KEY_W,KEY_S,KEY_E,KEY_F,KEY_J,KEY_K,KEY_L,KEY_R,KEY_1,KEY_2,KEY_3,KEY_SPACE,KEY_SHIFT,KEY_ENTER,KEY_ESCAPE,KEY_UP,KEY_DOWN,KEY_LEFT,KEY_RIGHT]:
  if Input.is_physical_key_pressed(k):return false
 for action in ["left","right","forward","back","jump","interact","confirm_trade","cancel_trade","talk_resident"]:
  if Input.is_action_pressed(action):return false
 return not Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT) and not Input.is_mouse_button_pressed(MOUSE_BUTTON_RIGHT)

func _physics_process(_dt:float)->void:
 if transitioning or _is_suspended():return
 if _wait_frames>0:
  _wait_frames-=1
  return
 if not ((mode=="aurora" and is_instance_valid(aurora) and aurora.arena_input_locked) or (mode=="arena" and is_instance_valid(arena) and arena.host_input_locked)):return
 if not _keyboard_neutral():return
 if mode=="aurora" and is_instance_valid(aurora) and aurora.arena_input_locked:
  aurora.clear_touch()
  aurora.arena_input_locked=false
 elif mode=="arena" and is_instance_valid(arena) and arena.host_input_locked:
  arena.clear_touch()
  arena.host_input_locked=false

func _exit_tree()->void:
 # A parked scene has no tree parent to own it on shutdown.
 if is_instance_valid(aurora) and aurora.get_parent()==null:aurora.free()
