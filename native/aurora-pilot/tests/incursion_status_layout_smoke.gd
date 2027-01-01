extends SceneTree
func _initialize():call_deferred("run")
func run():
 var m=load("res://main.tscn").instantiate();m.local_save_test_path="user://probe-"+str(Time.get_ticks_usec())+".save";root.add_child(m)
 await physics_frame
 m.set_physics_process(false)
 var hud:Label=m.hud
 var h:Control=m.touch_hud
 var checks:=0
 var failures:=0
 for pair in [[Vector2(1280,720),Rect2(36,8,1208,685)],[Vector2(1024,600),Rect2(18,5,980,590)],[Vector2(844,390),Rect2(22,6,800,372)],[Vector2(740,360),Rect2(18,5,704,350)],[Vector2(390,780),Rect2(0,44,390,702)],[Vector2(320,650),Rect2(0,28,320,594)]]:
  h.apply_layout(pair[0],pair[1]);m.sync_quality_layout();m.refresh_hud()
  for s in ["Nara en Paseo Sur · Acércate al punto médico · Ambulancia en punto\nDefensa en pausa · Guardado local","Salud 72% · Fatiga · Clínica 25 m\nDefensa en pausa · Guardado · copia pendiente","Nara en camino · 20 m al punto Paseo Sur · Ambulancia: vía obstruida\nDefensa en pausa · Guardado dañado, conservado","ALERTA: meteorito · 8 s · aléjate 4 m del impacto\nDefensa en pausa · Guardado local","180 Vélix · Pradera oeste · Tormenta eléctrica\nDefensa 1/2 · Izel en ruta · 25s · Lior +8s\nGuardado local","180 Vélix · Nueva zona urbana · Tormenta eléctrica\nDefensa en pausa · Regresa al Umbral 88 m\nGuardado local"]:
   h.set_status(s,true)
   await physics_frame
   var inside:bool=h.status_panel.encloses(h.status.get_global_rect())
   checks+=1
   if not inside or hud.get_visible_line_count()!=hud.get_line_count() or hud.text!=s:
    failures+=1;push_error("Active defense HUD overflow or lost text: "+str(pair[0])+" "+s)
   for button in [m.phone.open_button,m.offer_btn,m.jump_btn,m.talk_btn]:
    if button.is_visible_in_tree():
     checks+=1
     if hud.get_global_rect().intersects(button.get_global_rect()):failures+=1;push_error("Defense HUD overlays control: "+str(pair[0]))
   checks+=1
   if m.quality.panel.visible and hud.get_global_rect().intersects(m.quality.panel.get_global_rect()):failures+=1;push_error("Defense HUD overlaps settings")
  h.set_status("180 Vélix · Lúmina · Pradera oeste · Despejado\nBusca el eco · 8 m\nGuardado local",false)
  await physics_frame
  var expected:int=clampi(roundi(15.0*h.scale_ui),11,16) if h.portrait else maxi(8,roundi(22.0*h.scale_ui))
  checks+=1
  if h.defense_status_mode or hud.get_theme_font_size("font_size")!=expected or hud.has_theme_constant_override("line_spacing"):
   failures+=1;push_error("Defense-only font not restored")
 print("PASS V60 HUD layout ",checks," checks at six canvas/safe-area breakpoints; ",failures," failures; synthetic status text, headless geometry")
 quit(int(failures>0))
