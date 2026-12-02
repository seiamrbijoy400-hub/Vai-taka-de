extends Node2D


#Start Screen variables
var current_pos := 0
var previous_pos := 0
var current_node := "0"
var previous_node := "4"

#colors constants!
const WHITE = Color(1,1,1,0)
const BLACK = Color(0.45,0.5,0.5,1)
const VIOLET = Color(1,1,1,1)
const HALF = Color(1,0.55,0.84,0.5)

#Sound levels constants
const MORE_THAN_FULL_LEVEL: float = 7.5
const NORMAL_LEVEL: float = 0.0
const HALF_LEVEL: float = -7.5
const NO_SOUND_LEVEL: float = -80.0

#Option Screen default cursor position
var commentaires := 2
var bruitages := 2
var musique := 2

#winners
enum { MOULUE_LEFT, MOULUE_RIGHT, COUILLU_LEFT, COUILLU_RIGHT }
var winner = MOULUE_LEFT

# CPU opponent mode: "off", "easy", "normal", "hard"
var cpu_mode := "normal"
const SETTINGS_PATH = "user://settings.cfg"

func _ready():
	# Switch from low-res 305x111 Viewport stretch to native-resolution 2D stretch
	# so UI/text is razor-sharp on Phone, Tablet, and PC while pixel art stays crisp.
	get_tree().set_screen_stretch(SceneTree.STRETCH_MODE_2D, SceneTree.STRETCH_ASPECT_KEEP, Vector2(305, 111))
	load_settings()
	get_web_cpu_mode()

func _process(_delta):
	if not OS.has_feature("HTML5"):
		return
	var role = get_lan_role()
	if role == "host":
		var raw = JavaScript.eval("(window.DB_LAN && window.DB_LAN.drainRemoteInputs()) || ''")
		if typeof(raw) == TYPE_STRING and raw != "":
			var parsed = parse_json(raw)
			if typeof(parsed) == TYPE_ARRAY:
				for item in parsed:
					if typeof(item) == TYPE_DICTIONARY and item.has("a") and item.has("p"):
						var act = str(item["a"])
						var prs = bool(item["p"])
						if prs:
							Input.action_press(act)
						else:
							Input.action_release(act)
						var ev = InputEventAction.new()
						ev.action = act
						ev.pressed = prs
						Input.parse_input_event(ev)
	elif role == "client":
		var sraw = JavaScript.eval("(window.DB_LAN && window.DB_LAN.consumePendingScene()) || ''")
		if typeof(sraw) == TYPE_STRING and sraw != "":
			var msg = parse_json(sraw)
			if typeof(msg) == TYPE_DICTIONARY and msg.has("scene"):
				var sc = str(msg["scene"])
				if msg.has("p1"):
					CharacterSelectionManager.player1 = str(msg["p1"])
				if msg.has("p2"):
					CharacterSelectionManager.player2 = str(msg["p2"])
				if msg.has("winner"):
					winner = int(msg["winner"])
				if sc == "fight":
					MusicController.stop_music()
					get_tree().change_scene("res://SCENES/BASTON.tscn")
				elif sc == "win":
					get_tree().change_scene("res://SCENES/Win_Screen.tscn")
				elif sc == "start":
					MusicController.play_music()
					get_tree().change_scene("res://SCENES/Start_Screen.tscn")

func level_index_to_db(idx):
	if idx == 0:
		return NO_SOUND_LEVEL
	elif idx == 1:
		return HALF_LEVEL
	elif idx == 2:
		return NORMAL_LEVEL
	return MORE_THAN_FULL_LEVEL

func apply_audio_settings():
	AudioServer.set_bus_volume_db(1, level_index_to_db(commentaires))
	AudioServer.set_bus_volume_db(2, level_index_to_db(bruitages))
	AudioServer.set_bus_volume_db(3, level_index_to_db(musique))

func save_settings():
	var cfg = ConfigFile.new()
	cfg.set_value("audio", "commentaires", commentaires)
	cfg.set_value("audio", "bruitages", bruitages)
	cfg.set_value("audio", "musique", musique)
	cfg.save(SETTINGS_PATH)

func load_settings():
	var cfg = ConfigFile.new()
	if cfg.load(SETTINGS_PATH) == OK:
		commentaires = int(clamp(int(cfg.get_value("audio", "commentaires", 2)), 0, 3))
		bruitages = int(clamp(int(cfg.get_value("audio", "bruitages", 2)), 0, 3))
		musique = int(clamp(int(cfg.get_value("audio", "musique", 2)), 0, 3))
	apply_audio_settings()

func get_lan_role():
	if OS.has_feature("HTML5"):
		var r = JavaScript.eval("(window.DB_LAN && window.DB_LAN.getRole()) || 'none'")
		if typeof(r) == TYPE_STRING and r in ["none", "host", "client"]:
			return r
	return "none"

func lan_push_scene(scene_name, extra = {}):
	if OS.has_feature("HTML5") and get_lan_role() == "host":
		var payload = extra.duplicate()
		payload["scene"] = scene_name
		var j = JSON.print(payload)
		JavaScript.eval("if(window.DB_LAN){window.DB_LAN.sendScene(" + j + ");}")

func lan_push_state(state_dict):
	if OS.has_feature("HTML5") and get_lan_role() == "host":
		var j = JSON.print(state_dict)
		JavaScript.eval("if(window.DB_LAN){window.DB_LAN.sendState(" + j + ");}")

func lan_poll_state():
	if OS.has_feature("HTML5") and get_lan_role() == "client":
		var raw = JavaScript.eval("(window.DB_LAN && window.DB_LAN.consumeLatestState()) || ''")
		if typeof(raw) == TYPE_STRING and raw != "":
			var parsed = parse_json(raw)
			if typeof(parsed) == TYPE_DICTIONARY:
				return parsed
	return null

func get_web_cpu_mode():
	if get_lan_role() != "none":
		cpu_mode = "off"
		return "off"
	if OS.has_feature("HTML5"):
		var val = JavaScript.eval("(window.DB_WEB_CONFIG && window.DB_WEB_CONFIG.cpuMode) || 'normal'")
		if typeof(val) == TYPE_STRING and val in ["off", "easy", "normal", "hard"]:
			cpu_mode = val
	return cpu_mode

func set_web_cpu_mode(mode):
	if not mode in ["off", "easy", "normal", "hard"]:
		return
	cpu_mode = mode
	if OS.has_feature("HTML5"):
		JavaScript.eval("if(window.DB_SYNC_CPU_MODE){window.DB_SYNC_CPU_MODE('" + mode + "');}")

func get_cpu_mode_label():
	var role = get_lan_role()
	if role == "host":
		return "MODE: LAN HOST (P1)"
	elif role == "client":
		return "MODE: LAN GUEST (P2)"
	var m = get_web_cpu_mode()
	if m == "easy":
		return "MODE: VS CPU (EASY)"
	elif m == "normal":
		return "MODE: VS CPU (NORMAL)"
	elif m == "hard":
		return "MODE: VS CPU (HARD)"
	return "MODE: 2P LOCAL"

func cycle_cpu_mode(step):
	if get_lan_role() != "none":
		return
	var order = ["normal", "hard", "off", "easy"]
	var cur = get_web_cpu_mode()
	var idx = order.find(cur)
	if idx == -1:
		idx = 0
	idx = (idx + step + order.size()) % order.size()
	set_web_cpu_mode(order[idx])

##
## Shared pixel-art English UI builders
##
func make_box(parent, pos, size, bg_color = Color(0.08, 0.07, 0.12, 0.90), border_color = Color(0.58, 0.52, 0.72, 0.95)):
	var panel = Panel.new()
	panel.rect_position = pos
	panel.rect_size = size
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var sb = StyleBoxFlat.new()
	sb.bg_color = bg_color
	sb.border_color = border_color
	sb.set_border_width_all(1)
	sb.set_corner_radius_all(2)
	panel.add_stylebox_override("panel", sb)
	parent.add_child(panel)
	return panel

func make_label(parent, text, pos, size, color = Color(1, 1, 1, 1), align = Label.ALIGN_CENTER, scale_f = 0.52):
	var lbl = Label.new()
	lbl.text = text
	lbl.rect_position = pos
	lbl.rect_size = Vector2(size.x / scale_f, size.y / scale_f)
	lbl.rect_scale = Vector2(scale_f, scale_f)
	lbl.align = align
	lbl.valign = Label.VALIGN_CENTER
	lbl.autowrap = true
	lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	lbl.add_color_override("font_color", color)
	lbl.add_color_override("font_color_shadow", Color(0, 0, 0, 0.9))
	lbl.add_constant_override("shadow_offset_x", 1)
	lbl.add_constant_override("shadow_offset_y", 1)
	parent.add_child(lbl)
	return lbl

func _make_btn_style(bg, border):
	var sb = StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.set_border_width_all(1)
	sb.set_corner_radius_all(2)
	return sb

func make_button(parent, text, pos, size, target = null, method = "", args = [], scale_f = 0.52):
	var btn = Button.new()
	btn.rect_position = pos
	btn.rect_size = Vector2(size.x / scale_f, size.y / scale_f)
	btn.rect_scale = Vector2(scale_f, scale_f)
	btn.text = text
	btn.focus_mode = Control.FOCUS_NONE
	btn.add_stylebox_override("normal", _make_btn_style(Color(0.13, 0.11, 0.19, 0.88), Color(0.45, 0.40, 0.58, 0.9)))
	btn.add_stylebox_override("hover", _make_btn_style(Color(0.24, 0.18, 0.34, 0.95), Color(0.88, 0.72, 0.95, 1.0)))
	btn.add_stylebox_override("pressed", _make_btn_style(Color(0.75, 0.25, 0.25, 0.98), Color(1, 1, 1, 1)))
	btn.add_stylebox_override("focus", _make_btn_style(Color(0.13, 0.11, 0.19, 0.88), Color(0.45, 0.40, 0.58, 0.9)))
	btn.add_color_override("font_color", Color(0.92, 0.92, 0.96, 1))
	btn.add_color_override("font_color_hover", Color(1, 0.95, 0.72, 1))
	btn.add_color_override("font_color_pressed", Color(1, 1, 1, 1))
	if target != null and method != "":
		btn.connect("pressed", target, method, args)
	parent.add_child(btn)
	return btn

func set_button_selected(btn, selected):
	if selected:
		btn.add_stylebox_override("normal", _make_btn_style(Color(0.70, 0.24, 0.26, 0.95), Color(1.0, 0.85, 0.55, 1.0)))
		btn.add_color_override("font_color", Color(1, 0.98, 0.82, 1))
	else:
		btn.add_stylebox_override("normal", _make_btn_style(Color(0.13, 0.11, 0.19, 0.86), Color(0.45, 0.40, 0.58, 0.85)))
		btn.add_color_override("font_color", Color(0.88, 0.88, 0.94, 1))

##
## Handles input events common to all scene trees. Returns true if the event
## was handled, false if not.
##
func handle_input_event(event):
	if event.is_action_pressed('full_screen'):
		OS.window_fullscreen = !OS.window_fullscreen
		return true
	return false

func is_confirm_press(event):
	if event.is_action_pressed('P1_a') or event.is_action_pressed('P2_a'):
		return true
	if event is InputEventKey and event.pressed and not event.echo:
		return event.scancode in [ KEY_ENTER, KEY_KP_ENTER, KEY_SPACE ]
	return false

func is_cancel_press(event):
	if event.is_action_pressed('ui_cancel'):
		return true
	if event is InputEventKey and event.pressed and not event.echo:
		return event.scancode in [ KEY_ESCAPE, KEY_BACKSPACE ]
	return false

##
## Returns true if the given event is a key or joypad button press.
##
func is_key_or_button_press(event):
	if event is InputEventJoypadButton:
		return event.pressed
	if event is InputEventKey:
		return event.pressed and not event.scancode in [ KEY_ALT, KEY_CONTROL, KEY_SHIFT, KEY_META ]
	return false
