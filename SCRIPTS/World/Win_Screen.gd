extends Node2D

var ignore_input = true
var next_scene_path = "res://SCENES/Start_Screen.tscn"

func _ready():
	var quote = ""
	var winner_title = ""
	match PreloadScript01.winner:
		PreloadScript01.MOULUE_LEFT:
			$Moulue_Win_left.modulate.a = 1.0
			$Moulue_Sound.play()
			winner_title = "P1 MOULUE WINS!"
			quote = "\"Call your buddy and pack your bags — tonight you're sleeping at your mom's!\""
		PreloadScript01.MOULUE_RIGHT:
			$Moulue_Win_right.modulate.a = 1.0
			$Moulue_Sound.play()
			winner_title = ("CPU" if PreloadScript01.get_web_cpu_mode() != "off" else "P2") + " MOULUE WINS!"
			quote = "\"Call your buddy and pack your bags — tonight you're sleeping at your mom's!\""
		PreloadScript01.COUILLU_LEFT:
			$Couillu_Win_left.modulate.a = 1.0
			$Couillu_Sound.play()
			winner_title = "P1 COUILLU WINS!"
			quote = "\"I'm warning you — one more slap and I'm losing my lunch right here!\""
		PreloadScript01.COUILLU_RIGHT:
			$Couillu_Win_right.modulate.a = 1.0
			$Couillu_Sound.play()
			winner_title = ("CPU" if PreloadScript01.get_web_cpu_mode() != "off" else "P2") + " COUILLU WINS!"
			quote = "\"I'm warning you — one more slap and I'm losing my lunch right here!\""

	var ui = Control.new()
	ui.rect_size = Vector2(305, 111)
	add_child(ui)

	# Clean English speech box covering French speech bubble
	PreloadScript01.make_box(ui, Vector2(72, 18), Vector2(160, 62), Color(0.98, 0.96, 0.88, 0.97), Color(0.15, 0.12, 0.22, 1.0))
	PreloadScript01.make_label(ui, winner_title, Vector2(76, 20), Vector2(152, 14), Color(0.75, 0.15, 0.15, 1.0), Label.ALIGN_CENTER, 0.5)
	var qlbl = PreloadScript01.make_label(ui, quote, Vector2(77, 35), Vector2(150, 42), Color(0.12, 0.10, 0.18, 1.0), Label.ALIGN_CENTER, 0.45)
	qlbl.add_color_override("font_color_shadow", Color(0, 0, 0, 0))

	# Action bar
	var is_guest = (PreloadScript01.get_lan_role() == "client")
	if is_guest:
		PreloadScript01.make_label(ui, "WAITING FOR HOST TO REMATCH OR EXIT...", Vector2(45, 92), Vector2(215, 14), Color(1.0, 0.92, 0.65, 1.0), Label.ALIGN_CENTER, 0.45)
	else:
		var rematch_btn = PreloadScript01.make_button(ui, "REMATCH", Vector2(76, 92), Vector2(72, 14), self, "_on_rematch", [], 0.5)
		PreloadScript01.set_button_selected(rematch_btn, true)
		PreloadScript01.make_button(ui, "MAIN MENU", Vector2(156, 92), Vector2(72, 14), self, "_on_menu", [], 0.5)

	# Brief grace delay so last attack key doesn't accidentally skip victory screen
	yield(get_tree().create_timer(0.35), "timeout")
	ignore_input = false

func _on_rematch():
	if ignore_input or PreloadScript01.get_lan_role() == "client":
		return
	ignore_input = true
	next_scene_path = "res://SCENES/BASTON.tscn"
	PreloadScript01.lan_push_scene("fight", {
		"p1": CharacterSelectionManager.player1,
		"p2": CharacterSelectionManager.player2
	})
	$TransitionScreen.transition()

func _on_menu():
	if ignore_input or PreloadScript01.get_lan_role() == "client":
		return
	ignore_input = true
	next_scene_path = "res://SCENES/Start_Screen.tscn"
	PreloadScript01.lan_push_scene("start")
	$TransitionScreen.transition()

func _input(event):
	if PreloadScript01.handle_input_event(event) or ignore_input:
		return
	if PreloadScript01.is_confirm_press(event):
		_on_rematch()
	elif PreloadScript01.is_cancel_press(event):
		_on_menu()

func _on_TransitionScreen_transitioned():
	# warning-ignore:return_value_discarded
	get_tree().change_scene(next_scene_path)
