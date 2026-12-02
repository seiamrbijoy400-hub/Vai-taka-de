extends Node2D

var ignore_input = false
var current_page = 0
const PAGES = [
	{
		"title": "HOW TO PLAY (1/6) — MOVEMENT",
		"body": "Move LEFT and RIGHT to walk toward or away from your rival.\nWe call these FORWARD and BACKWARD depending on your side.\nPC: W/A/S/D or Arrows  |  Touch: 8-Way Virtual Stick"
	},
	{
		"title": "HOW TO PLAY (2/6) — ATTACKS (A)",
		"body": "Hold a direction and press A (or tap A for a quick Punch):\n- Forward + Up + A   = SLAP (fast high hit)\n- Forward + A        = PUNCH (solid jab)\n- Forward + Down + A = KICK (low strike)"
	},
	{
		"title": "HOW TO PLAY (3/6) — SPECIALS (B)",
		"body": "Hold a direction and press B:\n- Forward + Up + B   = INSULT (ranged attack!)\n- Forward + B        = FEINT (cancelable trick)\n- Forward + Down + B = HEAVY SLASH (22 DMG!)"
	},
	{
		"title": "HOW TO PLAY (4/6) — DEFENSE",
		"body": "Hold BACKWARD + press A or B to defend:\n- Back + Up + A/B   = JUMP (dodges Kicks & Insults)\n- Back + A/B        = PARRY (blocks Slap, Punch, Slash)\n- Back + Down + A/B = CROUCH (dodges Slaps & Insults)"
	},
	{
		"title": "HOW TO PLAY (5/6) — COUNTERS & RULES",
		"body": "Dodge with the right defense (Jump or Crouch) to unleash an\nunstoppable 30 DMG COUNTER-ATTACK automatically!\nRule: You cannot use the exact same attack 3 times in a row."
	},
	{
		"title": "HOW TO PLAY (6/6) — MODES & SHORTCUTS",
		"body": "Switch between VS CPU (Easy / Normal / Hard) and 2P Local\nanytime from the top bar or Main Menu.\nPress ESC anytime during a match to return to the menu."
	}
]

var title_lbl = null
var body_lbl = null
var prev_btn = null
var next_btn = null

func _ready():
	for i in range(1, 7):
		var n = get_node_or_null("Tuto_0%d" % i)
		if n:
			n.visible = false

	var bg = TextureRect.new()
	bg.texture = load("res://ASSETS/GRAPHICS/MISCS/FOND.png")
	bg.rect_size = Vector2(305, 111)
	add_child(bg)

	var ui = Control.new()
	ui.rect_size = Vector2(305, 111)
	add_child(ui)

	PreloadScript01.make_box(ui, Vector2(12, 6), Vector2(281, 99), Color(0.06, 0.05, 0.10, 0.90), Color(0.75, 0.58, 0.35, 0.95))
	title_lbl = PreloadScript01.make_label(ui, "", Vector2(18, 9), Vector2(269, 13), Color(1.0, 0.86, 0.45, 1.0), Label.ALIGN_CENTER, 0.5)
	body_lbl = PreloadScript01.make_label(ui, "", Vector2(20, 24), Vector2(265, 58), Color(0.95, 0.95, 0.98, 1.0), Label.ALIGN_LEFT, 0.46)

	prev_btn = PreloadScript01.make_button(ui, "< PREV", Vector2(22, 86), Vector2(64, 14), self, "_on_prev", [], 0.5)
	PreloadScript01.make_button(ui, "MAIN MENU", Vector2(110, 86), Vector2(85, 14), self, "_on_menu", [], 0.5)
	next_btn = PreloadScript01.make_button(ui, "NEXT >", Vector2(219, 86), Vector2(64, 14), self, "_on_next", [], 0.5)
	PreloadScript01.set_button_selected(next_btn, true)

	_refresh_page()

func _refresh_page():
	var p = PAGES[current_page]
	title_lbl.text = p["title"]
	body_lbl.text = p["body"]
	prev_btn.visible = current_page > 0
	next_btn.text = "DONE" if current_page == PAGES.size() - 1 else "NEXT >"

func _on_prev():
	if ignore_input or current_page <= 0:
		return
	current_page -= 1
	play_validation()
	_refresh_page()

func _on_next():
	if ignore_input:
		return
	if current_page >= PAGES.size() - 1:
		_on_menu()
		return
	current_page += 1
	play_validation()
	_refresh_page()

func _on_menu():
	if ignore_input:
		return
	ignore_input = true
	play_cancel()
	$TransitionScreen.transition()

func _input(event):
	if PreloadScript01.handle_input_event(event) or ignore_input:
		return
	if PreloadScript01.is_cancel_press(event):
		_on_menu()
	elif event.is_action_pressed('P1_left') or event.is_action_pressed('P2_left'):
		_on_prev()
	elif event.is_action_pressed('P1_right') or event.is_action_pressed('P2_right') or PreloadScript01.is_confirm_press(event):
		_on_next()

func _on_TransitionScreen_transitioned():
	# warning-ignore:return_value_discarded
	get_tree().change_scene("res://SCENES/Start_Screen.tscn")

func play_cancel():
	$AudioCancel.play()

func play_validation():
	$AudioValidation.play()
