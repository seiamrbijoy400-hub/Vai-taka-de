extends Control

var reglons = "res://SCENES/Cornillaud.tscn"
var tuto = "res://SCENES/Tuto.tscn"
var changer = "res://SCENES/Option_Screen.tscn"
var chasse = "res://SCENES/Credits.tscn"
var title_scene = "res://SCENES/Title_screen.tscn"
var choice = ""
var ignore_input = false

var menu_buttons = []
var selected_idx := 0
const ITEM_COUNT := 6

func _ready():
	rect_size = Vector2(305, 111)
	var parent_node = get_parent()
	if parent_node.has_node("StartOFF"):
		parent_node.get_node("StartOFF").texture = load("res://ASSETS/GRAPHICS/MISCS/FOND.png")
	for i in range(5):
		var n = get_node_or_null(str(i))
		if n:
			n.visible = false

	selected_idx = int(clamp(PreloadScript01.current_pos, 0, ITEM_COUNT - 1))

	PreloadScript01.make_box(self, Vector2(58, 4), Vector2(189, 103), Color(0.06, 0.05, 0.10, 0.88), Color(0.75, 0.58, 0.35, 0.95))
	PreloadScript01.make_label(self, "DOMESTIQUE BASTON", Vector2(62, 6), Vector2(181, 11), Color(1.0, 0.85, 0.45, 1.0), Label.ALIGN_CENTER, 0.5)

	var labels = [
		"PLAY!",
		PreloadScript01.get_cpu_mode_label(),
		"HOW TO PLAY",
		"OPTIONS",
		"CREDITS",
		"TITLE SCREEN"
	]
	for idx in range(ITEM_COUNT):
		var btn = PreloadScript01.make_button(
			self,
			labels[idx],
			Vector2(70, 19 + idx * 14),
			Vector2(165, 12),
			self,
			"_on_menu_clicked",
			[idx],
			0.5
		)
		menu_buttons.append(btn)
	_refresh_selection()

func _process(_delta):
	if menu_buttons.size() > 1:
		var lbl = PreloadScript01.get_cpu_mode_label()
		if menu_buttons[1].text != lbl:
			menu_buttons[1].text = lbl

func _refresh_selection():
	if menu_buttons.size() > 1:
		menu_buttons[1].text = PreloadScript01.get_cpu_mode_label()
	for i in range(menu_buttons.size()):
		PreloadScript01.set_button_selected(menu_buttons[i], i == selected_idx)

func _move_cursor(delta):
	selected_idx = (selected_idx + delta + ITEM_COUNT) % ITEM_COUNT
	PreloadScript01.current_pos = selected_idx
	if delta > 0:
		play_wooowdown()
	else:
		play_wooow()
	_refresh_selection()

func _on_menu_clicked(idx):
	if ignore_input:
		return
	selected_idx = idx
	PreloadScript01.current_pos = selected_idx
	_refresh_selection()
	_activate_selected(1)

func _activate_selected(cycle_dir = 1):
	if selected_idx == 1:
		PreloadScript01.cycle_cpu_mode(cycle_dir)
		play_valid()
		_refresh_selection()
		return

	ignore_input = true
	if selected_idx == 0:
		choice = reglons
		play_valid()
	elif selected_idx == 2:
		choice = tuto
		play_valid()
	elif selected_idx == 3:
		choice = changer
		play_valid()
	elif selected_idx == 4:
		choice = chasse
		play_valid()
	else:
		choice = title_scene
		$AudioCancel.play()
	get_node("../TransitionScreen").transition()

func _input(event):
	if PreloadScript01.handle_input_event(event) or ignore_input:
		return

	if event.is_action_pressed('P1_down') or event.is_action_pressed('P2_down'):
		_move_cursor(1)
	elif event.is_action_pressed('P1_up') or event.is_action_pressed('P2_up'):
		_move_cursor(-1)
	elif event.is_action_pressed('P1_right') or event.is_action_pressed('P2_right'):
		if selected_idx == 1:
			_activate_selected(1)
		else:
			_move_cursor(1)
	elif event.is_action_pressed('P1_left') or event.is_action_pressed('P2_left'):
		if selected_idx == 1:
			_activate_selected(-1)
		else:
			_move_cursor(-1)
	elif PreloadScript01.is_confirm_press(event):
		_activate_selected(1)
	elif PreloadScript01.is_cancel_press(event):
		selected_idx = ITEM_COUNT - 1
		_activate_selected(1)

func _on_TransitionScreen_transitioned():
	# warning-ignore:return_value_discarded
	get_tree().change_scene(choice)

func play_valid():
	$AudioValid.play()

func play_wooow():
	$AudioWooow.play()

func play_wooowdown():
	$AudioWooowDown.play()
