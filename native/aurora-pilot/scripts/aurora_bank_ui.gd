extends Control
## Compact tactile modal panel for Banco de Aurora.
## Opened only via physical proximity at the bank branch/banker.
## Supports checking wallet/account balance and two-step confirmed Vélix
## deposits and withdrawals with exact total conservation (no loans/interest).
signal opened_changed(value: bool)
signal transfer_requested(kind: String, amount: int, expected_seq: int, expected_revision: int)

const PRESET_AMOUNTS: Array[int] = [10, 25, 50]

var opened := false
var safe_rect := Rect2()
var scale_ui := 1.0
var portrait := false
var panel_rect := Rect2()
var held_actions: Dictionary = {}

var mode := "deposit"
var pending_amount := 0
var last_snapshot: Dictionary = {"wallet": 0, "balance": 0, "total": 0, "deposits": 0, "withdrawals": 0, "seq": 0, "revision": 0}
var _feedback := ""
var _balance_text:=""
var _confirm_text:=""
var _balance_rect:=Rect2()
var _confirm_rect:=Rect2()
var _body_font:=17

var frame: Panel
var heading: Label
var balance_label: Label
var confirm_label: Label
var deposit_tab: Button
var withdraw_tab: Button
var amount_buttons: Array[Button] = []
var amount_all_button: Button
var confirm_button: Button
var clear_button: Button
var close_button: Button

func _ready() -> void:
 mouse_filter = Control.MOUSE_FILTER_IGNORE
 frame = Panel.new()
 frame.name = "BankFrame"
 frame.mouse_filter = Control.MOUSE_FILTER_STOP
 frame.add_theme_stylebox_override("panel", _style(Color(0.022, 0.046, 0.062, 0.97), Color(0.82, 0.67, 0.36, 0.92), 18))
 add_child(frame)

 heading = _make_label("🏦 BANCO DE AURORA", true)
 balance_label = _make_label("")
 balance_label.autowrap_mode = TextServer.AUTOWRAP_OFF
 confirm_label = _make_label("")
 confirm_label.autowrap_mode = TextServer.AUTOWRAP_OFF
 confirm_label.add_theme_color_override("font_color", Color(0.95, 0.90, 0.64))

 deposit_tab = _make_button("⬇ Depositar", true)
 deposit_tab.name = "BankModeDeposit"
 deposit_tab.pressed.connect(func(): set_mode("deposit"))
 withdraw_tab = _make_button("⬆ Retirar", false)
 withdraw_tab.name = "BankModeWithdraw"
 withdraw_tab.pressed.connect(func(): set_mode("withdraw"))

 for amt in PRESET_AMOUNTS:
  var b := _make_button("%d VÉL" % amt, false)
  b.name = "BankAmount%d" % amt
  var captured_amt: int = amt
  b.pressed.connect(func(): select_amount(captured_amt))
  amount_buttons.append(b)
 amount_all_button = _make_button("Todo", false)
 amount_all_button.name = "BankAmountAll"
 amount_all_button.pressed.connect(func(): select_amount(_available_funds()))

 confirm_button = _make_button("✓ Confirmar", true)
 confirm_button.name = "BankConfirm"
 confirm_button.pressed.connect(_emit_transfer)
 clear_button = _make_button("✕ Cancelar", false)
 clear_button.name = "BankCancelSelection"
 clear_button.pressed.connect(_cancel_selection)
 close_button = _make_button("‹ Cerrar", false)
 close_button.name = "BankClose"
 close_button.pressed.connect(close)

 frame.visible = false

func _style(bg: Color, edge: Color, radius: int) -> StyleBoxFlat:
 var sb := StyleBoxFlat.new()
 sb.bg_color = bg
 sb.border_color = edge
 sb.set_border_width_all(2)
 sb.set_corner_radius_all(radius)
 return sb

func _make_label(content: String, is_title := false) -> Label:
 var l := Label.new()
 l.text = content
 l.mouse_filter = Control.MOUSE_FILTER_IGNORE
 l.clip_text=true
 l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
 l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
 l.add_theme_color_override("font_color", Color(0.95, 0.87, 0.62) if is_title else Color(0.92, 0.97, 0.98))
 frame.add_child(l)
 return l

func _make_button(content: String, primary: bool) -> Button:
 var b := Button.new()
 b.text = content
 b.focus_mode = Control.FOCUS_NONE
 b.mouse_filter = Control.MOUSE_FILTER_STOP
 b.clip_text = true
 b.add_theme_color_override("font_color", Color(0.96, 1.0, 1.0))
 b.add_theme_color_override("font_hover_color", Color.WHITE)
 b.add_theme_color_override("font_pressed_color", Color.WHITE)
 b.add_theme_color_override("font_disabled_color", Color(0.56, 0.64, 0.66))
 _apply_button_theme(b, primary)
 frame.add_child(b)
 return b

func _apply_button_theme(b: Button, primary: bool) -> void:
 var base := Color(0.07, 0.25, 0.27, 0.98) if primary else Color(0.07, 0.11, 0.15, 0.98)
 var edge := Color(0.84, 0.69, 0.37, 0.94) if primary else Color(0.46, 0.62, 0.68, 0.80)
 b.add_theme_stylebox_override("normal", _style(base, edge, 12))
 b.add_theme_stylebox_override("hover", _style(base.lightened(0.14), edge, 12))
 b.add_theme_stylebox_override("pressed", _style(base.lightened(0.24), Color.WHITE, 12))
 b.add_theme_stylebox_override("disabled", _style(Color(0.035, 0.058, 0.075, 0.90), Color(0.26, 0.36, 0.40, 0.68), 12))

func _all_buttons() -> Array[Button]:
 var out: Array[Button] = [deposit_tab, withdraw_tab]
 out.append_array(amount_buttons)
 out.append_array([amount_all_button, confirm_button, clear_button, close_button])
 return out

func _rect(c: Control, r: Rect2) -> void:
 c.position = r.position
 c.size = r.size

func _available_funds() -> int:
 return int(last_snapshot.wallet) if mode == "deposit" else int(last_snapshot.balance)

func apply_layout(v: Vector2, safe: Rect2, ui_scale: float, is_portrait := false) -> void:
 size = v
 safe_rect = safe
 scale_ui = clampf(ui_scale, 0.2, 1.0)
 portrait = is_portrait or safe.size.y > safe.size.x
 _layout()

func _layout() -> void:
 if not is_instance_valid(frame) or safe_rect.size.x < 100.0 or safe_rect.size.y < 100.0:
  return
 clear_actions()
 var width := minf(safe_rect.size.x - 16.0, 368.0 if portrait else 680.0)
 var height := minf(safe_rect.size.y - 16.0, 520.0 if portrait else 450.0)
 panel_rect = Rect2(safe_rect.get_center() - Vector2(width, height) * 0.5, Vector2(width, height))
 _rect(frame, panel_rect)

 var small := safe_rect.size.y < 420.0 and not portrait
 var pad := 10.0 if small or portrait else 16.0
 var gap := 6.0 if small or portrait else 10.0
 var inner := width - 2.0 * pad

 var head_font := 15 if portrait and width < 330.0 else (17 if small or portrait else 21)
 var body_font := 13 if small or portrait else 17
 _body_font=body_font
 # Clear wrapping history before resizing; old font/width cannot inflate labels.
 balance_label.text=""
 confirm_label.text=""
 var btn_font := 14 if small or portrait else 17
 heading.add_theme_font_size_override("font_size", head_font)
 balance_label.add_theme_font_size_override("font_size", body_font)
 confirm_label.add_theme_font_size_override("font_size", body_font)
 for b in _all_buttons():
  b.add_theme_font_size_override("font_size", btn_font)

 var all_controls: Array[Control] = [heading, balance_label, confirm_label]
 for b in _all_buttons():
  all_controls.append(b)
 for c in all_controls:
  c.reset_size()

 var head_h := maxf(24.0, float(heading.get_combined_minimum_size().y))
 var btn_h := 44.0 if small else (46.0 if portrait else 50.0)
 var bal_h := 54.0 if portrait else (42.0 if small else 52.0)

 var y := pad
 _rect(heading, Rect2(pad, y, inner, head_h))
 y += head_h + 2.0
 _balance_rect=Rect2(pad,y,inner,bal_h)
 _rect(balance_label,_balance_rect)
 y += bal_h + gap

 # Mode selector row (Depositar / Retirar).
 var half_w := (inner - gap) * 0.5
 _rect(deposit_tab, Rect2(pad, y, half_w, btn_h))
 _rect(withdraw_tab, Rect2(pad + half_w + gap, y, inner - half_w - gap, btn_h))
 y += btn_h + gap

 # Amount selector row (2x2 large buttons in portrait, 1x4 in landscape/desktop).
 var amts: Array[Button] = []
 amts.append_array(amount_buttons)
 amts.append(amount_all_button)
 if portrait:
  for i in range(4):
   var col_i := i % 2
   var row_i := i / 2
   var bx := pad + (half_w + gap) * float(col_i)
   var by := y + (btn_h + gap) * float(row_i)
   _rect(amts[i], Rect2(bx, by, half_w, btn_h))
  y += btn_h * 2.0 + gap * 2.0
 else:
  var q_w := (inner - gap * 3.0) * 0.25
  for i in range(4):
   _rect(amts[i], Rect2(pad + (q_w + gap) * float(i), y, q_w, btn_h))
  y += btn_h + gap

 # Footer buttons anchored to bottom, leaving clean room for confirmation prompt.
 if portrait:
  var bottom_y := height - pad - btn_h
  var confirm_y := bottom_y - gap - btn_h
  var fb_h := maxf(38.0, confirm_y - y - gap)
  _confirm_rect=Rect2(pad,y,inner,fb_h)
  _rect(confirm_label,_confirm_rect)
  _rect(confirm_button, Rect2(pad, confirm_y, inner, btn_h))
  _rect(clear_button, Rect2(pad, bottom_y, half_w, btn_h))
  _rect(close_button, Rect2(pad + half_w + gap, bottom_y, inner - half_w - gap, btn_h))
 else:
  var foot_y := height - pad - btn_h
  var fb_h := maxf(34.0, foot_y - y - gap)
  _confirm_rect=Rect2(pad,y,inner,fb_h)
  _rect(confirm_label,_confirm_rect)
  var c_w := (inner - gap * 2.0) * 0.48
  var x_w := (inner - gap * 2.0) * 0.26
  var cl_w := inner - gap * 2.0 - c_w - x_w
  _rect(confirm_button, Rect2(pad, foot_y, c_w, btn_h))
  _rect(clear_button, Rect2(pad + c_w + gap, foot_y, x_w, btn_h))
  _rect(close_button, Rect2(pad + c_w + gap + x_w + gap, foot_y, cl_w, btn_h))

 _fit_texts()

func _wrap_lines(value:String,font:Font,font_size:int,width:float)->String:
 var lines:=PackedStringArray()
 for paragraph in value.split("\n"):
  var line:=""
  for word in paragraph.split(" ",false):
   var proposed:=word if line.is_empty() else line+" "+word
   if not line.is_empty() and font.get_string_size(proposed,HORIZONTAL_ALIGNMENT_LEFT,-1,font_size).x>width:
    lines.append(line)
    line=word
   else:line=proposed
  lines.append(line)
 return "\n".join(lines)

func _fit_label(label:Label,value:String,rect:Rect2,preferred:int)->void:
 if rect.size.x<=0 or rect.size.y<=0:return
 var font:=label.get_theme_font("font")
 var decided:=preferred
 var wrapped:=value
 for fs in range(preferred,11,-1):
  var candidate:=_wrap_lines(value,font,fs,maxf(1,rect.size.x-4))
  var lines:=candidate.split("\n")
  var fits:=float(lines.size())*font.get_height(fs)+float(maxi(0,lines.size()-1))*label.get_theme_constant("line_spacing")<=rect.size.y-2
  for line in lines:
   if font.get_string_size(line,HORIZONTAL_ALIGNMENT_LEFT,-1,fs).x>rect.size.x-2:fits=false
  decided=fs
  wrapped=candidate
  if fits:break
 label.text=""
 label.add_theme_font_size_override("font_size",decided)
 label.reset_size()
 _rect(label,rect)
 label.text=wrapped

func _fit_texts()->void:
 _fit_label(balance_label,_balance_text,_balance_rect,_body_font)
 _fit_label(confirm_label,_confirm_text,_confirm_rect,_body_font)

func set_mode(next_mode: String) -> void:
 if not opened or next_mode not in ["deposit", "withdraw"]:
  return
 if mode == next_mode and pending_amount == 0:
  return
 clear_actions()
 mode = next_mode
 pending_amount = 0
 _feedback = ""
 _refresh_controls()

func select_amount(amount: int) -> void:
 if not opened:
  return
 clear_actions()
 var avail := _available_funds()
 if amount <= 0 or amount > avail:
  pending_amount = 0
  _feedback = "Fondos insuficientes para ese monto."
 else:
  pending_amount = amount
  _feedback = ""
 _refresh_controls()

func _cancel_selection() -> void:
 if not opened:
  return
 clear_actions()
 pending_amount = 0
 _feedback = "Operación cancelada."
 _refresh_controls()

func _emit_transfer() -> void:
 if not opened or pending_amount <= 0 or pending_amount > _available_funds():
  return
 var amt := pending_amount
 var kind := mode
 var seq := int(last_snapshot.seq)
 var revision := int(last_snapshot.revision)
 clear_actions()
 pending_amount = 0
 transfer_requested.emit(kind, amt, seq, revision)

func _refresh_controls() -> void:
 var wallet := int(last_snapshot.wallet)
 var balance := int(last_snapshot.balance)
 var total := int(last_snapshot.total)
 _balance_text = "Cartera: %d VÉL · Cuenta: %d VÉL\nTotal: %d VÉL · Sin préstamos ni intereses" % [wallet,balance,total]

 _apply_button_theme(deposit_tab, mode == "deposit")
 _apply_button_theme(withdraw_tab, mode == "withdraw")
 deposit_tab.text = "⬇ Depositar" if mode != "deposit" else "● ⬇ Depositar"
 withdraw_tab.text = "⬆ Retirar" if mode != "withdraw" else "● ⬆ Retirar"

 var avail := _available_funds()
 for i in range(PRESET_AMOUNTS.size()):
  var amt := PRESET_AMOUNTS[i]
  var b := amount_buttons[i]
  b.disabled = amt > avail
  _apply_button_theme(b, pending_amount == amt and not b.disabled)
 amount_all_button.disabled = avail <= 0
 amount_all_button.text = "Todo (%d)" % avail if avail > 0 else "Todo (0)"
 _apply_button_theme(amount_all_button, pending_amount > 0 and pending_amount == avail and not amount_all_button.disabled)

 if pending_amount > avail:
  pending_amount = 0

 var can_confirm := pending_amount > 0 and pending_amount <= avail
 confirm_button.disabled = not can_confirm
 clear_button.disabled = pending_amount <= 0
 if can_confirm:
  var after_w := wallet - pending_amount if mode == "deposit" else wallet + pending_amount
  var after_b := balance + pending_amount if mode == "deposit" else balance - pending_amount
  var verb := "depósito" if mode == "deposit" else "retiro"
  confirm_button.text = "✓ Confirmar %d VÉL" % pending_amount
  _confirm_text = "¿Confirmar %s de %d VÉL? (Cartera %d · Cuenta %d)" % [verb, pending_amount, after_w, after_b]
 else:
  confirm_button.text = "✓ Confirmar"
  if not _feedback.is_empty():
   _confirm_text = _feedback
  elif avail <= 0:
   _confirm_text = "No hay Vélix disponibles para %s." % ("depositar" if mode == "deposit" else "retirar")
  else:
   _confirm_text = "Elige un monto y pulsa Confirmar."

 _fit_texts()

func sync_state(snap: Dictionary, feedback := "") -> void:
 var changed:bool=snap!=last_snapshot
 var had_selection:=pending_amount>0
 if not changed and feedback.is_empty():return
 if changed:
  clear_actions()
  pending_amount=0
  _feedback=""
 last_snapshot=snap.duplicate(true)
 if changed and had_selection:
  _feedback="La partida cambió. Elige el monto de nuevo."
 if not feedback.is_empty():
  _feedback = feedback
 _refresh_controls()

func open(snap: Dictionary) -> void:
 if opened:
  sync_state(snap)
  return
 clear_actions()
 mode = "deposit"
 pending_amount = 0
 _feedback = ""
 opened = true
 frame.visible = true
 sync_state(snap)
 # Reopening the same ledger still resets mode, pending buttons and feedback.
 _refresh_controls()
 _layout()
 opened_changed.emit(true)

func close() -> void:
 if not opened:
  return
 clear_actions()
 pending_amount = 0
 opened = false
 frame.visible = false
 opened_changed.emit(false)

func button_at(p: Vector2) -> Button:
 if not opened:
  return null
 for b in _all_buttons():
  if is_instance_valid(b) and b.is_visible_in_tree() and b.get_global_rect().has_point(p):
   return b
 return null

func handle_touch(event: InputEventScreenTouch) -> bool:
 if not opened:
  return false
 if event.canceled:
  clear_actions()
  return true
 if event.pressed:
  if not held_actions.has(event.index):
   # Own first press even over modal background; duplicate IDs cannot retarget.
   held_actions[event.index] = button_at(event.position)
  return true
 if not held_actions.has(event.index):
  return true
 var b: Button = held_actions[event.index]
 held_actions.erase(event.index)
 if not event.canceled and is_instance_valid(b) and b.is_visible_in_tree() and not b.disabled and b.get_global_rect().has_point(event.position):
  b.pressed.emit()
 return true

func handle_drag(event: InputEventScreenDrag) -> bool:
 if not opened:
  return false
 if held_actions.has(event.index):
  var b: Button = held_actions[event.index]
  if is_instance_valid(b) and not b.get_global_rect().has_point(event.position):
   held_actions[event.index] = null
 return true

func clear_actions() -> void:
 held_actions.clear()

func _notification(what: int) -> void:
 if what in [NOTIFICATION_APPLICATION_FOCUS_OUT, NOTIFICATION_APPLICATION_PAUSED, NOTIFICATION_WM_WINDOW_FOCUS_OUT]:
  clear_actions()
  close()
