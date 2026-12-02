extends Control

var current_vpos := 0
var current_hpos := 2
var ignore_input = false

var level_buttons = [] # 3x4 grid
var back_btn = null

func _ready():
	rect_size = Vector2(305, 111)
	var parent_node = get_parent()
	if parent_node.has_node("OptionsOFF"):
		parent_node.get_node("OptionsOFF").texture = load("res://ASSETS/GRAPHICS/MISCS/FOND.png")

	for r in range(3):
		for c in range(4):
			var n = get_node_or_null(str(r) + "_" + str(c))
			if n:
				n.visible = false

	PreloadScript01.make_box(self, Vector2(24, 6), Vector2(257, 99), Color(0.06, 0.05, 0.10, 0.90), Color(0.75, 0.58, 0.35, 0.95))
	PreloadScript01.make_label(self, "AUDIO OPTIONS", Vector2(28, 9), Vector2(249, 12), Color(1.0, 0.86, 0.45, 1.0), Label.ALIGN_CENTER, 0.5)

	var row_names = ["COMMENTARY", "SOUND FX", "MUSIC"]
	var col_names = ["OFF", "LOW", "MED", "MAX"]

	for r in range(3):
		var y = 26 + r * 19
		PreloadScript01.make_label(self, row_names[r], Vector2(32, y), Vector2(88, 14), Color(0.92, 0.92, 0.98, 1.0), Label.ALIGN_LEFT, 0.5)
		var row_btns = []
		for c in range(4):
			var x = 124 + c * 37
			var btn = PreloadScript01.make_button(self, col_names[c], Vector2(x, y), Vector2(34, 14), self, "_on_level_clicked", [r, c], 0.45)
			row_btns.append(btn)
		level_buttons.append(row_btns)

	back_btn = PreloadScript01.make_button(self, "BACK TO MENU", Vector2(96, 85), Vector2(113, 14), self, "_on_back_pressed", [], 0.5)
	current_hpos = PreloadScript01.commentaires
	_refresh_ui()

func _get_saved_level(row):
	if row == 0:
		return PreloadScript01.commentaires
	elif row == 1:
		return PreloadScript01.bruitages
	return PreloadScript01.musique

func _refresh_ui():
	for r in range(3):
		var saved = _get_saved_level(r)
		for c in range(4):
			var btn = level_buttons[r][c]
			var is_cursor = (r == current_vpos and c == current_hpos)
			var is_active = (c == saved)
			if is_cursor:
				PreloadScript01.set_button_selected(btn, true)
			elif is_active:
				btn.add_stylebox_override("normal", PreloadScript01._make_btn_style(Color(0.22, 0.46, 0.30, 0.92), Color(0.55, 0.95, 0.65, 0.95)))
				btn.add_color_override("font_color", Color(0.9, 1.0, 0.9, 1.0))
			else:
				PreloadScript01.set_button_selected(btn, false)
	PreloadScript01.set_button_selected(back_btn, current_vpos == 3)

func _on_level_clicked(r, c):
	if ignore_input:
		return
	current_vpos = r
	current_hpos = c
	_apply_level(r, c)
	_refresh_ui()

func _apply_level(r, c):
	if r == 0:
		PreloadScript01.commentaires = c
	elif r == 1:
		PreloadScript01.bruitages = c
	elif r == 2:
		PreloadScript01.musique = c
	PreloadScript01.apply_audio_settings()
	PreloadScript01.save_settings()
	play_validation()

func _on_back_pressed():
	if ignore_input:
		return
	ignore_input = true
	play_cancel()
	get_node("../TransitionScreen").transition()

func _input(event):
	if PreloadScript01.handle_input_event(event) or ignore_input:
		return

	if event.is_action_pressed('P1_down') or event.is_action_pressed('P2_down'):
		current_vpos = (current_vpos + 1) % 4
		if current_vpos < 3:
			current_hpos = _get_saved_level(current_vpos)
		play_wooowdown()
		_refresh_ui()
	elif event.is_action_pressed('P1_up') or event.is_action_pressed('P2_up'):
		current_vpos = (current_vpos + 3) % 4
		if current_vpos < 3:
			current_hpos = _get_saved_level(current_vpos)
		play_wooow()
		_refresh_ui()
	elif event.is_action_pressed('P1_right') or event.is_action_pressed('P2_right'):
		if current_vpos < 3:
			current_hpos = (current_hpos + 1) % 4
			play_wooowdown()
			_apply_level(current_vpos, current_hpos)
			_refresh_ui()
	elif event.is_action_pressed('P1_left') or event.is_action_pressed('P2_left'):
		if current_vpos < 3:
			current_hpos = (current_hpos + 3) % 4
			play_wooow()
			_apply_level(current_vpos, current_hpos)
			_refresh_ui()
	elif PreloadScript01.is_confirm_press(event):
		if current_vpos == 3:
			_on_back_pressed()
		else:
			_apply_level(current_vpos, current_hpos)
			_refresh_ui()
	elif PreloadScript01.is_cancel_press(event):
		_on_back_pressed()

func _on_TransitionScreen_transitioned():
	# warning-ignore:return_value_discarded
	get_tree().change_scene("res://SCENES/Start_Screen.tscn")

func play_validation():
	$AudioValid.play()

func play_cancel():
	$AudioCancel.play()

func play_wooow():
	$AudioWooow.play()

func play_wooowdown():
	$AudioWooowDown.play()
