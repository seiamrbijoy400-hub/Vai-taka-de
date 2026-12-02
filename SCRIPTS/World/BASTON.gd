extends Node2D
export (Array) var portraits

enum { PRE_GAME, SILENCE, CHATTER1, CHATTER2, END_GAME }
var state = PRE_GAME

var game_aborted = false
var p1_ref = null
var p2_ref = null
var lan_role = "none"
var lan_sync_timer = 0.0
var last_lan_sig = ""
var client_ko_shown = false
var host_announced_peer = false

func _ready():
	lan_role = PreloadScript01.get_lan_role()

	# set up the two players, one on the left and one on the right

	var portrait_left = get_node("UI/Left/Portrait_Left")
	var portrait_right = get_node("UI/Right/Portrait_Right")
	var player1
	var player2
	var player1_portrait_index

	if CharacterSelectionManager.player1 == "Moulue":
		player1 = $Moulue
		player2 = $Couillu
		player1_portrait_index = 0
	else:
		player1 = $Couillu
		player2 = $Moulue
		player1_portrait_index = 1

	p1_ref = player1
	p2_ref = player2

	player1.player_number = Player.ONE
	player1.position = Vector2(74, 108)
	player1.scale = Vector2(1, 1)
	player1.connect("energy_changed", get_node("UI/Left"), "set_energy_level")

	player2.player_number = Player.TWO
	player2.position = Vector2(227, 108)
	player2.scale = Vector2(-1, 1)
	player2.connect("energy_changed", get_node("UI/Right"), "set_energy_level")

	if lan_role == "client":
		player1.set_lan_client(true)
		player2.set_lan_client(true)

	portrait_left.texture = portraits[player1_portrait_index]
	portrait_right.texture = portraits[1 - player1_portrait_index]

	# Add crisp P1 / CPU(P2) indicators & clickable Menu exit button
	var hud = Control.new()
	hud.rect_size = Vector2(305, 111)
	hud.mouse_filter = Control.MOUSE_FILTER_IGNORE
	$UI.add_child(hud)
	var p1_txt = "HOST" if lan_role == "client" else "P1"
	var p2_txt = "YOU" if lan_role == "client" else ("FRIEND" if lan_role == "host" else ("P2" if PreloadScript01.get_web_cpu_mode() == "off" else "CPU"))
	PreloadScript01.make_label(hud, p1_txt, Vector2(2, 22), Vector2(28, 9), Color(0.75, 0.95, 1.0, 0.95), Label.ALIGN_CENTER, 0.4)
	PreloadScript01.make_label(hud, p2_txt, Vector2(275, 22), Vector2(28, 9), Color(1.0, 0.80, 0.72, 0.95), Label.ALIGN_CENTER, 0.4)
	PreloadScript01.make_button(hud, "MENU", Vector2(135, 2), Vector2(35, 11), self, "_abort_to_menu", [], 0.4)

	# wait, display Fight.tscn, wait again, remove it

	$Timer.start(2)
	yield($Timer, "timeout")
	var fight = preload("res://SCENES/Fight.tscn").instance()
	add_child(fight)
	$Timer.start(2)
	yield($Timer, "timeout")
	fight.queue_free()

	# start gameplay

	state = SILENCE
	player1.start()
	player2.start()

func _process(delta):
	var cur_role = PreloadScript01.get_lan_role()
	if cur_role != lan_role:
		lan_role = cur_role
		if lan_role == "client" and p1_ref and p2_ref:
			p1_ref.set_lan_client(true)
			p2_ref.set_lan_client(true)
		elif lan_role == "host" and p2_ref:
			p2_ref.ai_mode = "off"

	if lan_role == "client":
		var st = PreloadScript01.lan_poll_state()
		if st != null and p1_ref and p2_ref:
			var host_st = int(st["st"]) if st.has("st") else PRE_GAME
			if host_st >= SILENCE and state == PRE_GAME:
				state = SILENCE
			if host_st >= SILENCE:
				if st.has("p1x") and st.has("p1a") and st.has("p1e"):
					p1_ref.apply_lan_state(st["p1x"], str(st["p1a"]), int(st["p1e"]))
				if st.has("p2x") and st.has("p2a") and st.has("p2e"):
					p2_ref.apply_lan_state(st["p2x"], str(st["p2a"]), int(st["p2e"]))
			if host_st == END_GAME and not client_ko_shown:
				client_ko_shown = true
				stop_game()
				var ko = preload("res://SCENES/Ko.tscn").instance()
				add_child(ko)
	elif lan_role == "host" and p1_ref and p2_ref:
		if OS.has_feature("HTML5") and not host_announced_peer:
			var peer_ok = JavaScript.eval("(window.DB_LAN && window.DB_LAN.isPeerConnected()) || false")
			if bool(peer_ok):
				host_announced_peer = true
				PreloadScript01.lan_push_scene("fight", {
					"p1": CharacterSelectionManager.player1,
					"p2": CharacterSelectionManager.player2
				})
		lan_sync_timer += delta
		var sig = str(state) + "|" + str(p1_ref.anim_node.current_animation) + "|" + str(p1_ref.current_energy) + "|" + str(p2_ref.anim_node.current_animation) + "|" + str(p2_ref.current_energy)
		if lan_sync_timer >= 0.04 or sig != last_lan_sig:
			lan_sync_timer = 0.0
			last_lan_sig = sig
			PreloadScript01.lan_push_state({
				"st": state,
				"p1x": round(p1_ref.position.x * 10.0) / 10.0,
				"p1a": p1_ref.anim_node.current_animation,
				"p1e": int(p1_ref.current_energy),
				"p2x": round(p2_ref.position.x * 10.0) / 10.0,
				"p2a": p2_ref.anim_node.current_animation,
				"p2e": int(p2_ref.current_energy)
			})

##
## The first time either player takes a hit, the neighbors start to complain.
##
func somebody_took_a_hit(_damage):
	if state == SILENCE:
		$Commentaires_des_voisins_01.play()
		state = CHATTER1

##
## When the first stream of complaints finishes, the second stream begins and
## loops.
##
func initial_chatter_finished():
	if state == CHATTER1:
		$Commentaires_des_voisins_02.play()
		state = CHATTER2

func _abort_to_menu():
	if game_aborted or state >= END_GAME:
		return
	game_aborted = true
	var prev_state = state
	play_cancel()
	stop_game()
	$Music/Bernard.stop()
	if prev_state > SILENCE and AudioServer.get_bus_volume_db(1) > -69:
		$Tout_de_meme.play()
		yield(get_tree().create_timer(0.45), "timeout")
	$TransitionScreen.transition()

func _input(event):
	if PreloadScript01.handle_input_event(event):
		return

	if (state > PRE_GAME and state < END_GAME
		and PreloadScript01.is_cancel_press(event)):
		_abort_to_menu()

func play_cancel():
#	$AudioCancel.volume_db = PreloadScript01.bruitages_value
	$AudioCancel.play()

func stop_game():
	state = END_GAME
	$Commentaires_des_voisins_01.stop()
	$Commentaires_des_voisins_02.stop()

func _on_TransitionScreen_transitioned():
	var start_screen = preload("res://SCENES/Start_Screen.tscn")
	var win_screen = preload("res://SCENES/Win_Screen.tscn")
	var _err
	if game_aborted:
		PreloadScript01.lan_push_scene("start")
		_err = get_tree().change_scene_to(start_screen)
	else:
		PreloadScript01.lan_push_scene("win", {"winner": PreloadScript01.winner})
		_err = get_tree().change_scene_to(win_screen)

func _on_moulue_ko():
	if CharacterSelectionManager.player1 == "Moulue":
		PreloadScript01.winner = PreloadScript01.COUILLU_RIGHT
	else:
		PreloadScript01.winner = PreloadScript01.COUILLU_LEFT
	game_over()

func _on_couillu_ko():
	if CharacterSelectionManager.player1 == "Moulue":
		PreloadScript01.winner = PreloadScript01.MOULUE_LEFT
	else:
		PreloadScript01.winner = PreloadScript01.MOULUE_RIGHT
	game_over()

func game_over():
	if state == END_GAME:
		return
	stop_game()
	var ko = preload("res://SCENES/Ko.tscn").instance()
	add_child(ko)
	$Timer.start(2)
	yield($Timer, "timeout")
	ko.queue_free()
	$Timer.start(1)
	yield($Timer, "timeout")
	$Music/Bernard.stop()
	$TransitionScreen.transition()
