extends Node2D

var baston = preload("res://SCENES/BASTON.tscn")
var retour = preload("res://SCENES/Start_Screen.tscn")
var next_screen
var cds
var ignore_input = false

var header_mode_btn = null
var p1_lbl = null
var p2_lbl = null

func _ready():
	var ui = Control.new()
	ui.rect_size = Vector2(305, 111)
	ui.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(ui)

	# Cover French top banner with crisp English header + mode switcher
	PreloadScript01.make_box(ui, Vector2(0, 0), Vector2(305, 21), Color(0.05, 0.04, 0.08, 0.96), Color(0.55, 0.45, 0.65, 0.8))
	PreloadScript01.make_label(ui, "CHOOSE YOUR FIGHTER", Vector2(6, 2), Vector2(142, 17), Color(1.0, 0.90, 0.55, 1.0), Label.ALIGN_LEFT, 0.5)
	header_mode_btn = PreloadScript01.make_button(ui, PreloadScript01.get_cpu_mode_label(), Vector2(168, 3), Vector2(131, 14), self, "_on_cycle_mode", [], 0.5)

	# Bottom bar with fighter names & clickable actions
	PreloadScript01.make_box(ui, Vector2(0, 93), Vector2(305, 18), Color(0.05, 0.04, 0.08, 0.94), Color(0.55, 0.45, 0.65, 0.8))
	p1_lbl = PreloadScript01.make_label(ui, "", Vector2(4, 95), Vector2(82, 14), Color(0.75, 0.95, 1.0, 1.0), Label.ALIGN_LEFT, 0.45)
	p2_lbl = PreloadScript01.make_label(ui, "", Vector2(219, 95), Vector2(82, 14), Color(1.0, 0.80, 0.72, 1.0), Label.ALIGN_RIGHT, 0.45)

	PreloadScript01.make_button(ui, "BACK", Vector2(89, 95), Vector2(36, 13), self, "_on_back_pressed", [], 0.45)
	PreloadScript01.make_button(ui, "SWAP", Vector2(128, 95), Vector2(40, 13), self, "_on_swap_pressed", [], 0.45)
	var fight_btn = PreloadScript01.make_button(ui, "FIGHT!", Vector2(171, 95), Vector2(45, 13), self, "_on_fight_pressed", [], 0.45)
	PreloadScript01.set_button_selected(fight_btn, true)

	_refresh_labels()

func _refresh_labels():
	var role = PreloadScript01.get_lan_role()
	var p2_tag = "P2" if (PreloadScript01.get_web_cpu_mode() == "off" or role != "none") else "CPU"
	if role == "host":
		p2_tag = "FRIEND"
	if p1_lbl:
		p1_lbl.text = "P1: " + CharacterSelectionManager.player1.to_upper()
	if p2_lbl:
		p2_lbl.text = p2_tag + ": " + CharacterSelectionManager.player2.to_upper()
	if header_mode_btn:
		header_mode_btn.text = PreloadScript01.get_cpu_mode_label()

func _on_cycle_mode():
	if ignore_input:
		return
	PreloadScript01.cycle_cpu_mode(1)
	play_validation()
	_refresh_labels()

func _on_swap_pressed():
	if ignore_input or cds:
		return
	if $AnimatedSprite.animation == "C_M":
		$AnimatedSprite.play("M_C")
		play_counterslide()
	else:
		$AnimatedSprite.play("C_M")
		play_slide()
	CharacterSelectionManager.swap()
	_refresh_labels()

func _on_fight_pressed():
	if ignore_input:
		return
	ignore_input = true
	next_screen = baston
	play_validation()
	MusicController.stop_music()
	PreloadScript01.lan_push_scene("fight", {
		"p1": CharacterSelectionManager.player1,
		"p2": CharacterSelectionManager.player2
	})
	$TransitionScreen.transition()

func _on_back_pressed():
	if ignore_input:
		return
	ignore_input = true
	next_screen = retour
	play_cancel()
	$TransitionScreen.transition()

func _input(event):
	if PreloadScript01.handle_input_event(event) or ignore_input:
		return

	elif (event.is_action_pressed('P1_right') or
		  event.is_action_pressed('P1_left') or
		  event.is_action_pressed('P2_right') or
		  event.is_action_pressed('P2_left') or
		  event.is_action_pressed('P1_up') or
		  event.is_action_pressed('P1_down') or
		  event.is_action_pressed('P2_up') or
		  event.is_action_pressed('P2_down')):
		_on_swap_pressed()

	elif PreloadScript01.is_confirm_press(event):
		_on_fight_pressed()

	elif event.is_action_pressed('P1_x') or event.is_action_pressed('P2_x'):
		toggle_cds(CharacterSelectionManager.player1)

	elif event.is_action_pressed('P1_y') or event.is_action_pressed('P2_y'):
		toggle_cds(CharacterSelectionManager.player2)

	elif PreloadScript01.is_cancel_press(event):
		_on_back_pressed()

func toggle_cds(who):
	if not cds:
		cds = who
		play_validation()
		$Moulue_cds.modulate.a = 1 if who == "Moulue" else 0
		$Couillu_cds.modulate.a = 1 if who == "Couillu" else 0
	elif cds == who:
		cds = null
		play_cancel()
		$Moulue_cds.modulate.a = 0
		$Couillu_cds.modulate.a = 0

func _on_TransitionScreen_transitioned():
	var _err = get_tree().change_scene_to(next_screen)

func play_validation():
	$AudioValid.play()

func play_cancel():
	$AudioCancel.play()

func play_slide():
	$AudioSlide.play()

func play_counterslide():
	$AudioCounterSlide.play()
