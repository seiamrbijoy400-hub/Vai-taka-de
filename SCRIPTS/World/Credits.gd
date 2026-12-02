extends Node2D

var ignore_input = false

func _ready():
	if has_node("Credits"):
		$Credits.texture = load("res://ASSETS/GRAPHICS/MISCS/FOND.png")

	var ui = Control.new()
	ui.rect_size = Vector2(305, 111)
	add_child(ui)

	PreloadScript01.make_box(ui, Vector2(24, 6), Vector2(257, 99), Color(0.06, 0.05, 0.10, 0.90), Color(0.75, 0.58, 0.35, 0.95))
	PreloadScript01.make_label(ui, "CREDITS", Vector2(28, 9), Vector2(249, 13), Color(1.0, 0.86, 0.45, 1.0), Label.ALIGN_CENTER, 0.5)
	PreloadScript01.make_label(
		ui,
		"ORIGINAL TEAM:\nFerdi (Pixel Art)  &  Geoff (Code)\nBernard (Music & Sound FX)\nVoices: Bertrand, Matthias, Berengere & Driss\n\nWeb & CPU Edition: English UI, AI & Touch Controls",
		Vector2(30, 24),
		Vector2(245, 58),
		Color(0.95, 0.95, 0.98, 1.0),
		Label.ALIGN_CENTER,
		0.46
	)
	var back_btn = PreloadScript01.make_button(ui, "BACK TO MENU", Vector2(96, 85), Vector2(113, 14), self, "_on_back", [], 0.5)
	PreloadScript01.set_button_selected(back_btn, true)

func _on_back():
	if ignore_input:
		return
	ignore_input = true
	play_cancel()
	$TransitionScreen.transition()

func _input(event):
	if PreloadScript01.handle_input_event(event) or ignore_input:
		return
	if PreloadScript01.is_confirm_press(event) or PreloadScript01.is_cancel_press(event):
		_on_back()

func _on_TransitionScreen_transitioned():
	# warning-ignore:return_value_discarded
	get_tree().change_scene("res://SCENES/Start_Screen.tscn")

func play_cancel():
	$AudioCancel.play()
