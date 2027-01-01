extends Control
## Mobile-first responsive touch HUD for the Velo Gris encounter.
## Zero overlaps across small landscape (640x360..1280x720) and portrait (390x780)
## viewports with notch safe areas. Supports voluntary invitation (Intervenir /
## Cancelar), active combat Salir, outcome Volver libre vs demo Reintentar,
## large tactile power buttons with recharge bars, and strict touch-ID isolation.

signal pulse_pressed
signal shield_pressed
signal dash_pressed
signal sound_pressed
signal restart_pressed
signal accept_pressed
signal decline_pressed
signal exit_pressed
signal free_play_pressed
signal return_aurora_pressed
var hosted_mode:=false
var btn_return_aurora:Button

var safe_rect: Rect2 = Rect2(0.0, 0.0, 1280.0, 720.0)
var portrait: bool = false
var scale_ui: float = 1.0

var vitals_panel: Panel
var mission_panel: Panel
var invite_panel: Panel
var outcome_panel: Panel

var hp_bar: ProgressBar
var hp_label: Label
var energy_bar: ProgressBar
var energy_label: Label
var citizen_bar: ProgressBar
var citizen_label: Label
var mission_label: Label
var outcome_title: Label
var outcome_sub: Label

var btn_sound: Button
var btn_exit: Button
var btn_accept: Button
var btn_decline: Button
var btn_pulse: Button
var btn_shield: Button
var btn_dash: Button
var btn_restart: Button
var btn_free_play: Button

var pulse_cd_bar: ProgressBar
var shield_cd_bar: ProgressBar
var dash_cd_bar: ProgressBar

var tracked_buttons: Array[Button] = []
var held_buttons: Dictionary = {}

var joystick_radius: float = 58.0
var knob_radius: float = 22.0
var idle_center: Vector2 = Vector2(100.0, 560.0)
var joystick_center: Vector2 = Vector2(100.0, 560.0)
var joystick_vector: Vector2 = Vector2.ZERO
var joystick_active: bool = false

var _style_panel: StyleBoxFlat
var _style_btn: StyleBoxFlat
var _style_btn_hover: StyleBoxFlat
var _style_btn_pressed: StyleBoxFlat
var _style_btn_ready: StyleBoxFlat
var _style_btn_cd: StyleBoxFlat
var _style_btn_exit: StyleBoxFlat
var _style_victory: StyleBoxFlat
var _style_defeat: StyleBoxFlat
var _last_snapshot_sig: String = ""
var _outcome_visible: bool = false
var _last_outcome_kind: String = ""


func _ready() -> void:
	name = "GreyVeilHUD"
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_init_styles()
	_build_controls()
	get_viewport().size_changed.connect(update_layout)
	update_layout()


func _make_style(bg: Color, border: Color, radius: int = 10, bw: int = 1, ph: int = 6, pv: int = 4) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.set_border_width_all(bw)
	sb.set_corner_radius_all(radius)
	sb.content_margin_left = ph
	sb.content_margin_right = ph
	sb.content_margin_top = pv
	sb.content_margin_bottom = pv
	return sb


func _make_bar(parent: Control, fill_color: Color, bg_color: Color = Color(0.06, 0.10, 0.14, 0.85)) -> ProgressBar:
	var pb := ProgressBar.new()
	pb.min_value = 0.0
	pb.max_value = 100.0
	pb.value = 100.0
	pb.show_percentage = false
	pb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var bg := StyleBoxFlat.new()
	bg.bg_color = bg_color
	bg.set_corner_radius_all(4)
	var fg := StyleBoxFlat.new()
	fg.bg_color = fill_color
	fg.set_corner_radius_all(4)
	pb.add_theme_stylebox_override("background", bg)
	pb.add_theme_stylebox_override("fill", fg)
	parent.add_child(pb)
	return pb


func _make_label(parent: Control, txt: String, col: Color = Color("#eef6fa")) -> Label:
	var lbl := Label.new()
	lbl.text = txt
	lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	lbl.add_theme_color_override("font_color", col)
	lbl.add_theme_color_override("font_shadow_color", Color(0.0, 0.0, 0.0, 0.8))
	lbl.add_theme_constant_override("shadow_offset_x", 1)
	lbl.add_theme_constant_override("shadow_offset_y", 1)
	parent.add_child(lbl)
	return lbl


func _make_btn(btn_name: String, txt: String, cb: Callable, parent: Control = self) -> Button:
	var b := Button.new()
	b.name = btn_name
	b.text = txt
	b.focus_mode = Control.FOCUS_NONE
	b.mouse_filter = Control.MOUSE_FILTER_STOP
	b.clip_text = true
	b.add_theme_color_override("font_color", Color("#f2f8fb"))
	b.add_theme_color_override("font_hover_color", Color.WHITE)
	b.add_theme_color_override("font_pressed_color", Color.WHITE)
	b.add_theme_stylebox_override("normal", _style_btn)
	b.add_theme_stylebox_override("hover", _style_btn_hover)
	b.add_theme_stylebox_override("pressed", _style_btn_pressed)
	b.pressed.connect(cb)
	parent.add_child(b)
	tracked_buttons.append(b)
	return b


func _init_styles() -> void:
	_style_panel = _make_style(Color(0.04, 0.08, 0.12, 0.84), Color(0.32, 0.66, 0.74, 0.72), 10, 1, 8, 5)
	_style_btn = _make_style(Color(0.05, 0.11, 0.16, 0.90), Color(0.42, 0.74, 0.84, 0.82), 12, 1, 6, 4)
	_style_btn_hover = _make_style(Color(0.09, 0.21, 0.29, 0.94), Color(0.56, 0.88, 0.96, 0.92), 12, 1, 6, 4)
	_style_btn_pressed = _make_style(Color(0.14, 0.31, 0.40, 0.98), Color.WHITE, 12, 2, 6, 4)
	_style_btn_ready = _make_style(Color(0.05, 0.17, 0.22, 0.92), Color(0.34, 0.86, 0.88, 0.90), 12, 2, 6, 4)
	_style_btn_cd = _make_style(Color(0.06, 0.09, 0.12, 0.78), Color(0.42, 0.48, 0.54, 0.60), 12, 1, 6, 4)
	_style_btn_exit = _make_style(Color(0.15, 0.08, 0.09, 0.90), Color(0.86, 0.52, 0.48, 0.85), 12, 1, 6, 4)
	_style_victory = _make_style(Color(0.04, 0.16, 0.18, 0.93), Color("#4de0cc"), 14, 2, 12, 10)
	_style_defeat = _make_style(Color(0.17, 0.06, 0.07, 0.93), Color("#ec7462"), 14, 2, 12, 10)


func _build_controls() -> void:
	# Top-left vitals card (Salud, Energía, Elian)
	vitals_panel = Panel.new()
	vitals_panel.name = "VitalsPanel"
	vitals_panel.mouse_filter = Control.MOUSE_FILTER_STOP
	vitals_panel.add_theme_stylebox_override("panel", _style_panel)
	add_child(vitals_panel)

	hp_bar = _make_bar(vitals_panel, Color("#40d49f"))
	hp_label = _make_label(vitals_panel, "Salud 100/100")
	energy_bar = _make_bar(vitals_panel, Color("#3ad6f0"))
	energy_label = _make_label(vitals_panel, "Energía 100/100")
	citizen_bar = _make_bar(vitals_panel, Color("#e8c36b"))
	citizen_label = _make_label(vitals_panel, "Elian 100/100")

	# Top-center mission & villains panel
	mission_panel = Panel.new()
	mission_panel.name = "MissionPanel"
	mission_panel.mouse_filter = Control.MOUSE_FILTER_STOP
	mission_panel.add_theme_stylebox_override("panel", _style_panel)
	add_child(mission_panel)
	mission_label = _make_label(mission_panel, "Explora libremente. Acércate al Relé de Alba si deseas intervenir.\nKael 110 [Sabotaje] · Vesper 95 [Sabotaje]")

	# Top-right compact audio button + active-encounter Salir button
	btn_sound = _make_btn("BtnSound", "Sonido: Normal", func(): sound_pressed.emit())
	btn_exit = _make_btn("BtnExit", "Salir", func(): exit_pressed.emit())
	btn_exit.add_theme_stylebox_override("normal", _style_btn_exit)
	btn_exit.visible = false
	if hosted_mode:
		btn_return_aurora=_make_btn("BtnReturnAurora","Volver a Aurora",func():return_aurora_pressed.emit())
		btn_return_aurora.add_theme_stylebox_override("normal", _style_btn_ready)

	# Voluntary invitation panel (shown in discovery when near relay; replaces power dock)
	invite_panel = Panel.new()
	invite_panel.name = "InvitePanel"
	invite_panel.mouse_filter = Control.MOUSE_FILTER_STOP
	invite_panel.visible = false
	invite_panel.add_theme_stylebox_override("panel", _style_panel)
	add_child(invite_panel)
	btn_accept = _make_btn("BtnAccept", "Intervenir", func(): accept_pressed.emit(), invite_panel)
	btn_accept.add_theme_stylebox_override("normal", _style_btn_ready)
	btn_decline = _make_btn("BtnDecline", "Cancelar", func(): decline_pressed.emit(), invite_panel)
	btn_decline.add_theme_stylebox_override("normal", _style_btn_exit)

	# Bottom-right grouped power buttons with built-in recharge bars (shown during alert/combat)
	btn_dash = _make_btn("BtnDash", "Esquiva · Listo", func(): dash_pressed.emit())
	btn_shield = _make_btn("BtnShield", "Escudo · Listo", func(): shield_pressed.emit())
	btn_pulse = _make_btn("BtnPulse", "Pulso · Listo", func(): pulse_pressed.emit())
	btn_dash.visible = false
	btn_shield.visible = false
	btn_pulse.visible = false

	dash_cd_bar = _make_bar(btn_dash, Color("#73eaf6"))
	shield_cd_bar = _make_bar(btn_shield, Color("#4ae0c8"))
	pulse_cd_bar = _make_bar(btn_pulse, Color("#39d8f2"))

	# Outcome modal banner (Victory / Defeat) with Demo Restart + Return to Free Play
	outcome_panel = Panel.new()
	outcome_panel.name = "OutcomePanel"
	outcome_panel.mouse_filter = Control.MOUSE_FILTER_STOP
	outcome_panel.visible = false
	outcome_panel.add_theme_stylebox_override("panel", _style_victory)
	add_child(outcome_panel)

	outcome_title = _make_label(outcome_panel, "VICTORIA")
	outcome_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	outcome_sub = _make_label(outcome_panel, "Relé estabilizado · Elian a salvo")
	outcome_sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	btn_restart = _make_btn("BtnRestart", "Jugar de nuevo", func(): restart_pressed.emit(), outcome_panel)
	btn_free_play = _make_btn("BtnFreePlay", "Volver libre", func(): free_play_pressed.emit(), outcome_panel)


func update_layout() -> void:
	var v: Vector2 = get_viewport().get_visible_rect().size
	var safe := Rect2(Vector2.ZERO, v)
	if OS.get_name() == "Android":
		var a: Rect2i = DisplayServer.get_display_safe_area()
		var w: Vector2i = DisplayServer.window_get_size()
		var p: Vector2i = DisplayServer.window_get_position()
		var s: float = minf(float(w.x) / maxf(v.x, 1.0), float(w.y) / maxf(v.y, 1.0))
		var orig := (Vector2(w) - v * s) * 0.5
		var cut := Rect2((Vector2(a.position - p) - orig) / maxf(s, 0.001), Vector2(a.size) / maxf(s, 0.001)).intersection(Rect2(Vector2.ZERO, v))
		if cut.size.x >= v.x * 0.5 and cut.size.y >= v.y * 0.5:
			safe = cut
	apply_layout(v, safe)


func apply_layout(v: Vector2, safe: Rect2) -> void:
	if v.x <= 0.0 or v.y <= 0.0:
		v = Vector2(1280.0, 720.0)
	if safe.size.x <= 0.0 or safe.size.y <= 0.0:
		safe = Rect2(Vector2.ZERO, v)
	size = v
	safe_rect = safe
	portrait = safe.size.y > safe.size.x
	scale_ui = maxf(0.25, minf(safe.size.x / 1280.0, safe.size.y / 720.0))

	var pad: float = clampf(roundf(minf(safe.size.x, safe.size.y) * 0.024), 6.0, 14.0)
	var gap: float = clampf(roundf(minf(safe.size.x, safe.size.y) * 0.016), 6.0, 12.0)

	if portrait:
		var sound_w: float = 112.0
		var sound_h: float = 46.0
		var vit_w: float = safe.size.x - 2.0 * pad - sound_w - gap
		var vit_h: float = 78.0
		vitals_panel.position = Vector2(safe.position.x + pad, safe.position.y + pad)
		vitals_panel.size = Vector2(vit_w, vit_h)
		btn_sound.position = Vector2(safe.end.x - pad - sound_w, safe.position.y + pad)
		btn_sound.size = Vector2(sound_w, sound_h)

		mission_panel.position = Vector2(safe.position.x + pad, vitals_panel.position.y + vit_h + gap)
		mission_panel.size = Vector2(safe.size.x - 2.0 * pad, 56.0)

		btn_exit.position = Vector2(safe.end.x - pad - sound_w, mission_panel.position.y + mission_panel.size.y + gap)
		btn_exit.size = Vector2(sound_w, 46.0)
		if hosted_mode:
			btn_return_aurora.position=btn_exit.position
			btn_return_aurora.size=btn_exit.size
			btn_exit.position.x=btn_return_aurora.position.x-gap-sound_w

		var btn_h: float = 54.0
		var bot_y: float = safe.end.y - pad - btn_h
		var pow_w: float = floorf((safe.size.x - 2.0 * pad - 2.0 * gap) / 3.0)
		btn_dash.position = Vector2(safe.position.x + pad, bot_y)
		btn_dash.size = Vector2(pow_w, btn_h)
		btn_shield.position = Vector2(btn_dash.position.x + pow_w + gap, bot_y)
		btn_shield.size = Vector2(pow_w, btn_h)
		btn_pulse.position = Vector2(btn_shield.position.x + pow_w + gap, bot_y)
		btn_pulse.size = Vector2(pow_w, btn_h)

		var inv_h: float = btn_h + 12.0
		invite_panel.position = Vector2(safe.position.x + pad, safe.end.y - pad - inv_h)
		invite_panel.size = Vector2(safe.size.x - 2.0 * pad, inv_h)

		joystick_radius = clampf(roundf(safe.size.x * 0.14), 46.0, 62.0)
		knob_radius = roundf(joystick_radius * 0.38)
		idle_center = Vector2(safe.position.x + pad + joystick_radius + 6.0, invite_panel.position.y - 16.0 - joystick_radius)
	else:
		var top_h: float = clampf(roundf(safe.size.y * 0.195), 62.0, 114.0)
		var btn_h: float = clampf(roundf(safe.size.y * 0.138), 46.0, 82.0)
		var sound_h: float = clampf(roundf(safe.size.y * 0.128), 44.0, 66.0)
		var sound_w: float = clampf(roundf(safe.size.x * 0.165), 104.0, 186.0)
		var vit_w: float = clampf(roundf(safe.size.x * 0.255), 156.0, 300.0)

		vitals_panel.position = Vector2(safe.position.x + pad, safe.position.y + pad)
		vitals_panel.size = Vector2(vit_w, top_h)

		btn_sound.position = Vector2(safe.end.x - pad - sound_w, safe.position.y + pad)
		btn_sound.size = Vector2(sound_w, sound_h)
		btn_exit.position = Vector2(btn_sound.position.x, btn_sound.position.y + sound_h + gap)
		btn_exit.size = Vector2(sound_w, sound_h)
		if hosted_mode:
			btn_return_aurora.position=Vector2(btn_exit.position.x,btn_exit.position.y+sound_h+gap)
			btn_return_aurora.size=Vector2(sound_w,sound_h)

		var mis_x: float = vitals_panel.position.x + vit_w + gap
		var mis_w: float = maxf(160.0, btn_sound.position.x - gap - mis_x)
		mission_panel.position = Vector2(mis_x, safe.position.y + pad)
		mission_panel.size = Vector2(mis_w, top_h)

		var bot_y: float = safe.end.y - pad - btn_h
		var pow_w: float = clampf(floorf((safe.size.x * 0.56 - 2.0 * gap) / 3.0), 96.0, 194.0)
		btn_pulse.position = Vector2(safe.end.x - pad - pow_w, bot_y)
		btn_pulse.size = Vector2(pow_w, btn_h)
		btn_shield.position = Vector2(btn_pulse.position.x - gap - pow_w, bot_y)
		btn_shield.size = Vector2(pow_w, btn_h)
		btn_dash.position = Vector2(btn_shield.position.x - gap - pow_w, bot_y)
		btn_dash.size = Vector2(pow_w, btn_h)

		var dock_w: float = btn_pulse.position.x + pow_w - btn_dash.position.x
		var inv_h: float = btn_h + 12.0
		invite_panel.position = Vector2(btn_dash.position.x, safe.end.y - pad - inv_h)
		invite_panel.size = Vector2(dock_w, inv_h)

		joystick_radius = clampf(roundf(minf(safe.size.x * 0.092, safe.size.y * 0.16)), 46.0, 82.0)
		knob_radius = roundf(joystick_radius * 0.38)
		idle_center = Vector2(safe.position.x + pad + joystick_radius + 6.0, safe.end.y - pad - joystick_radius - 2.0)

	# Layout voluntary invite buttons side-by-side inside invite_panel
	var inv_pad: float = 6.0
	var inv_gap: float = 8.0
	var inv_btn_w: float = floorf((invite_panel.size.x - 2.0 * inv_pad - inv_gap) * 0.5)
	var inv_btn_h: float = maxf(46.0, invite_panel.size.y - 2.0 * inv_pad)
	btn_accept.position = Vector2(inv_pad, inv_pad)
	btn_accept.size = Vector2(inv_btn_w, inv_btn_h)
	btn_decline.position = Vector2(inv_pad + inv_btn_w + inv_gap, inv_pad)
	btn_decline.size = Vector2(inv_btn_w, inv_btn_h)

	if not joystick_active:
		joystick_center = idle_center
	else:
		joystick_center = clamp_joystick_center(joystick_center)

	# Layout interior vital bars & power recharge bars
	_layout_vitals()
	_layout_power_bar(btn_pulse, pulse_cd_bar)
	_layout_power_bar(btn_shield, shield_cd_bar)
	_layout_power_bar(btn_dash, dash_cd_bar)

	# Layout outcome card centered inside safe area with 2 side-by-side buttons
	var ow: float = minf(safe.size.x - 2.0 * pad, clampf(roundf(safe.size.x * 0.62), 300.0, 480.0))
	var oh: float = clampf(roundf(safe.size.y * 0.40), 138.0, 200.0)
	outcome_panel.position = Vector2(safe.position.x + roundf((safe.size.x - ow) * 0.5), safe.position.y + roundf((safe.size.y - oh) * 0.5))
	outcome_panel.size = Vector2(ow, oh)
	_fit_label_box(outcome_title, ow - 24.0, roundf(oh * 0.28), 28)
	outcome_title.position = Vector2(12.0, 10.0)
	_fit_label_box(outcome_sub, ow - 24.0, roundf(oh * 0.24), 16)
	outcome_sub.position = Vector2(12.0, 12.0 + roundf(oh * 0.27))
	var rb_gap: float = 10.0
	var rb_w: float = floorf((ow - 24.0 - rb_gap) * 0.5)
	var rb_h: float = 48.0
	var rb_y: float = oh - 12.0 - rb_h
	btn_restart.position = Vector2(12.0, rb_y)
	btn_restart.size = Vector2(rb_w, rb_h)
	btn_free_play.position = Vector2(12.0 + rb_w + rb_gap, rb_y)
	btn_free_play.size = Vector2(rb_w, rb_h)

	_fit_all_text()
	queue_redraw()


func _layout_vitals() -> void:
	var iw: float = maxf(60.0, vitals_panel.size.x - 16.0)
	var ih: float = maxf(36.0, vitals_panel.size.y - 10.0)
	var row_h: float = floorf(ih / 3.0)
	var rows := [
		[hp_label, hp_bar],
		[energy_label, energy_bar],
		[citizen_label, citizen_bar],
	]
	for i in range(rows.size()):
		var lbl: Label = rows[i][0]
		var bar: ProgressBar = rows[i][1]
		var ry: float = 5.0 + float(i) * row_h
		var bar_h: float = clampf(roundf(row_h * 0.34), 5.0, 9.0)
		var lbl_h: float = maxf(10.0, row_h - bar_h - 1.0)
		_fit_label_box(lbl, iw, lbl_h, 15)
		lbl.position = Vector2(8.0, ry)
		bar.position = Vector2(8.0, ry + lbl_h)
		bar.size = Vector2(iw, bar_h)


func _layout_power_bar(btn: Button, bar: ProgressBar) -> void:
	var bar_h: float = clampf(roundf(btn.size.y * 0.13), 5.0, 9.0)
	bar.position = Vector2(8.0, btn.size.y - bar_h - 4.0)
	bar.size = Vector2(maxf(20.0, btn.size.x - 16.0), bar_h)


func _fit_label_box(lbl: Label, avail_w: float, avail_h: float, max_fs: int) -> void:
	if not is_instance_valid(lbl) or avail_w <= 12.0 or avail_h <= 8.0:
		return
	var font: Font = lbl.get_theme_font("font")
	var lines := lbl.text.split("\n")
	var chosen: int = 8
	for fs in range(max_fs, 7, -1):
		var total_h: float = font.get_height(fs) * float(lines.size()) + float(maxi(0, lines.size() - 1)) * 1.5
		var fits: bool = total_h <= avail_h + 0.5
		if fits:
			for line: String in lines:
				if font.get_string_size(line, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x > avail_w + 0.5:
					fits = false
					break
		if fits:
			chosen = fs
			break
	lbl.add_theme_font_size_override("font_size", chosen)
	lbl.add_theme_constant_override("line_spacing", 1)
	lbl.size = Vector2(avail_w, avail_h)


func _fit_button_text(btn: Button) -> void:
	if not is_instance_valid(btn) or btn.size.x <= 12.0:
		return
	var font: Font = btn.get_theme_font("font")
	var sb: StyleBox = btn.get_theme_stylebox("normal")
	var pad_x: float = sb.get_content_margin(SIDE_LEFT) + sb.get_content_margin(SIDE_RIGHT) if sb != null else 12.0
	var avail: float = maxf(20.0, btn.size.x - pad_x)
	var target: int = roundi(clampf(btn.size.y * 0.28, 12.0, 20.0))
	var chosen: int = 9
	for fs in range(target, 8, -1):
		if font.get_string_size(btn.text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x <= avail:
			chosen = fs
			break
	btn.add_theme_font_size_override("font_size", chosen)


func _fit_all_text() -> void:
	_fit_label_box(mission_label, maxf(40.0, mission_panel.size.x - 16.0), maxf(24.0, mission_panel.size.y - 10.0), 17)
	mission_label.position = Vector2(8.0, 5.0)
	for b: Button in tracked_buttons:
		_fit_button_text(b)


func apply_snapshot(snap: Dictionary) -> void:
	var inv_avail: bool = bool(snap.get("invitation_available", false))
	var sim_paused: bool = bool(snap.get("simulation_paused", false))
	var sig := "%s|%s|%s|%s|%d|%d|%d|%s|%s|%d|%d|%.1f|%.1f|%.1f|%s|%s|%s" % [
		str(snap.phase),
		str(inv_avail),
		str(sim_paused),
		str(snap.status_message),
		roundi(float(snap.player_hp)),
		roundi(float(snap.player_energy)),
		roundi(float(snap.citizen_hp)),
		str(snap.kael_state),
		str(snap.vesper_state),
		ceili(float(snap.kael_hp)),
		ceili(float(snap.vesper_hp)),
		float(snap.pulse_cd),
		float(snap.shield_cd),
		float(snap.dash_cd),
		str(snap.shield_active),
		str(snap.dash_active),
		str(snap.sound_label),
	]
	if sig == _last_snapshot_sig:
		return
	_last_snapshot_sig = sig

	var ph: String = str(snap.phase)
	var in_combat: bool = ph in ["alert", "combat"]
	var show_invite: bool = (ph == "discovery" and inv_avail)

	btn_dash.visible = in_combat
	btn_shield.visible = in_combat
	btn_pulse.visible = in_combat
	btn_exit.visible = in_combat
	invite_panel.visible = show_invite

	hp_bar.max_value = float(snap.player_max_hp)
	hp_bar.value = float(snap.player_hp)
	hp_label.text = "Salud %d/%d" % [ceili(maxf(0.0, float(snap.player_hp))), roundi(float(snap.player_max_hp))]

	energy_bar.max_value = float(snap.player_max_energy)
	energy_bar.value = float(snap.player_energy)
	energy_label.text = "Energía %d/%d" % [roundi(maxf(0.0, float(snap.player_energy))), roundi(float(snap.player_max_energy))]

	citizen_bar.max_value = float(snap.citizen_max_hp)
	citizen_bar.value = float(snap.citizen_hp)
	citizen_label.text = "Elian %d/%d" % [ceili(maxf(0.0, float(snap.citizen_hp))), roundi(float(snap.citizen_max_hp))]

	mission_label.text = "%s\nKael %d [%s] · Vesper %d [%s]" % [
		str(snap.status_message),
		ceili(maxf(0.0, float(snap.kael_hp))),
		str(snap.kael_state),
		ceili(maxf(0.0, float(snap.vesper_hp))),
		str(snap.vesper_state),
	]
	_fit_label_box(mission_label, maxf(40.0, mission_panel.size.x - 16.0), maxf(24.0, mission_panel.size.y - 10.0), 17)
	mission_label.position = Vector2(8.0, 5.0)
	_layout_vitals()

	btn_sound.text = str(snap.sound_label)
	_fit_button_text(btn_sound)
	_fit_button_text(btn_exit)
	_fit_button_text(btn_accept)
	_fit_button_text(btn_decline)

	_update_power_btn(btn_pulse, pulse_cd_bar, "Pulso", float(snap.pulse_cd), float(snap.pulse_cd_max), false, float(snap.player_energy) >= float(snap.pulse_cost))
	_update_power_btn(btn_shield, shield_cd_bar, "Escudo", float(snap.shield_cd), float(snap.shield_cd_max), bool(snap.shield_active), float(snap.player_energy) >= float(snap.shield_cost))
	_update_power_btn(btn_dash, dash_cd_bar, "Esquiva", float(snap.dash_cd), float(snap.dash_cd_max), bool(snap.dash_active), float(snap.player_energy) >= float(snap.dash_cost))

	var finished: bool = ph in ["victory", "defeat"]
	if finished != _outcome_visible or ph != _last_outcome_kind:
		_outcome_visible = finished
		_last_outcome_kind = ph
		outcome_panel.visible = finished
		if finished:
			clear_actions()
			set_joystick(false)
			var is_win: bool = ph == "victory"
			outcome_panel.add_theme_stylebox_override("panel", _style_victory if is_win else _style_defeat)
			outcome_title.text = "¡VICTORIA!" if is_win else "FRACASO"
			outcome_title.add_theme_color_override("font_color", Color("#5ef0db") if is_win else Color("#ff8f7e"))
			outcome_sub.text = "Relé estabilizado · Elian a salvo" if is_win else ("Elian quedó sin resguardo" if str(snap.defeat_reason) == "citizen_lost" else "Fuera de combate")
			btn_restart.text = "Jugar de nuevo" if is_win else "Reintentar"
			btn_free_play.text = "Volver libre"
			_fit_label_box(outcome_title, outcome_panel.size.x - 24.0, roundf(outcome_panel.size.y * 0.28), 28)
			_fit_label_box(outcome_sub, outcome_panel.size.x - 24.0, roundf(outcome_panel.size.y * 0.24), 16)
			_fit_button_text(btn_restart)
			_fit_button_text(btn_free_play)
		queue_redraw()


func _update_power_btn(btn: Button, bar: ProgressBar, label_name: String, cd: float, cd_max: float, active_flag: bool, has_energy: bool) -> void:
	if active_flag:
		btn.text = label_name + " · Activo"
		bar.value = 100.0
		btn.add_theme_stylebox_override("normal", _style_btn_ready)
	elif cd > 0.01:
		btn.text = "%s · %.1fs" % [label_name, cd]
		bar.value = clampf((1.0 - cd / maxf(cd_max, 0.01)) * 100.0, 0.0, 100.0)
		btn.add_theme_stylebox_override("normal", _style_btn_cd)
	elif not has_energy:
		btn.text = label_name + " · Baja E"
		bar.value = 18.0
		btn.add_theme_stylebox_override("normal", _style_btn_cd)
	else:
		btn.text = label_name + " · Listo"
		bar.value = 100.0
		btn.add_theme_stylebox_override("normal", _style_btn_ready)
	_fit_button_text(btn)


func clamp_joystick_center(c: Vector2) -> Vector2:
	var r: float = joystick_radius + 4.0
	var max_x: float = maxf(safe_rect.position.x + r, btn_dash.position.x - r - 12.0 if not portrait else safe_rect.end.x - r)
	var min_y: float = (mission_panel.get_global_rect().end.y if portrait else vitals_panel.get_global_rect().end.y) + r + 8.0
	var max_y: float = (invite_panel.position.y - r - 8.0) if portrait else (safe_rect.end.y - r)
	return Vector2(
		clampf(c.x, safe_rect.position.x + r, max_x),
		clampf(c.y, min_y, maxf(min_y, max_y))
	)


func set_joystick(active: bool, c: Vector2 = Vector2.ZERO, vec: Vector2 = Vector2.ZERO) -> void:
	var next_c := clamp_joystick_center(c) if active else idle_center
	var next_v := vec if active else Vector2.ZERO
	if joystick_active == active and joystick_center == next_c and joystick_vector == next_v:
		return
	joystick_active = active
	joystick_center = next_c
	joystick_vector = next_v
	queue_redraw()


func joystick_rect() -> Rect2:
	return Rect2(idle_center - Vector2(joystick_radius, joystick_radius), Vector2(joystick_radius * 2.0, joystick_radius * 2.0))


func button_at(pos: Vector2) -> Button:
	for b: Button in tracked_buttons:
		if b.is_visible_in_tree() and b.get_global_rect().has_point(pos):
			return b
	return null


func is_ui_hit(pos: Vector2) -> bool:
	if button_at(pos) != null:
		return true
	if vitals_panel.is_visible_in_tree() and vitals_panel.get_global_rect().has_point(pos):
		return true
	if mission_panel.is_visible_in_tree() and mission_panel.get_global_rect().has_point(pos):
		return true
	if invite_panel.is_visible_in_tree() and invite_panel.get_global_rect().has_point(pos):
		return true
	if outcome_panel.is_visible_in_tree() and outcome_panel.get_global_rect().has_point(pos):
		return true
	return false


func handle_touch_button(event: InputEventScreenTouch) -> bool:
	if event.pressed:
		if held_buttons.has(event.index):
			return true
		var b := button_at(event.position)
		if b == null:
			return false
		held_buttons[event.index] = b
		return true
	if held_buttons.has(event.index):
		var b: Button = held_buttons[event.index]
		held_buttons.erase(event.index)
		if not event.canceled and is_instance_valid(b) and b.is_visible_in_tree() and not b.disabled and b.get_global_rect().has_point(event.position):
			b.pressed.emit()
		return true
	return false


func clear_actions() -> void:
	held_buttons.clear()


func _draw() -> void:
	if _outcome_visible or safe_rect.size.x <= 0.0:
		return
	var c := joystick_center
	var alpha: float = 0.88 if joystick_active else 0.56
	draw_circle(c, joystick_radius, Color(0.03, 0.07, 0.10, 0.48 if joystick_active else 0.28))
	draw_arc(c, joystick_radius, 0.0, TAU, 40, Color(0.45, 0.84, 0.88, alpha), 2.2, true)
	var k := c + joystick_vector * (joystick_radius - knob_radius)
	draw_circle(k, knob_radius, Color(0.05, 0.20, 0.24, 0.90))
	draw_arc(k, knob_radius, 0.0, TAU, 24, Color(0.72, 0.98, 0.98, alpha), 2.4, true)
