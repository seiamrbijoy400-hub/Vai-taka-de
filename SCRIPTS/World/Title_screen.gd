extends Node2D

var ignore_input = false
var prompt_lbl = null
var pulse_t := 0.0

func _ready():
	randomize()
	MusicController.play_music()
	if has_node("Title/Sprite"):
		$Title/Sprite.visible = false
	if has_node("Title/AnimationPlayer"):
		$Title/AnimationPlayer.stop()
	var ui = Control.new()
	ui.rect_size = Vector2(305, 111)
	ui.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(ui)
	PreloadScript01.make_box(ui, Vector2(45, 91), Vector2(215, 15), Color(0.06, 0.05, 0.10, 0.85), Color(0.85, 0.65, 0.35, 0.95))
	prompt_lbl = PreloadScript01.make_label(
		ui,
		"TAP OR PRESS ANY KEY TO START",
		Vector2(47, 92),
		Vector2(211, 13),
		Color(1.0, 0.94, 0.72, 1.0),
		Label.ALIGN_CENTER,
		0.5
	)

func _process(delta):
	if prompt_lbl:
		pulse_t += delta * 3.5
		prompt_lbl.modulate.a = 0.65 + 0.35 * sin(pulse_t)

func _input(event):
	if PreloadScript01.handle_input_event(event) or ignore_input:
		return
	var pointer_tap = (event is InputEventMouseButton and event.pressed and event.button_index == BUTTON_LEFT)
	if pointer_tap or PreloadScript01.is_key_or_button_press(event):
		ignore_input = true
		play_validation()
		$TransitionScreen.transition()

func _on_TransitionScreen_transitioned():
	# warning-ignore:return_value_discarded
	get_tree().change_scene("res://SCENES/Start_Screen.tscn")

func play_validation():
	$AudioValid.play()
