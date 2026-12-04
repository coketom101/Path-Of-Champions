extends SceneTree
# Dev tool: drives a running game with real touch events (as a phone sends them) and checks what happens.
#   xvfb-run -a godot --path . --audio-driver Dummy -s tools/touch_check.gd -- [out dir]
# Prints one "ok"/"FAIL" line per check and "touch check: N failures"; also saves touch_battle.png,
# touch_settings.png and touch_menu.png (1778x800, the layout size on a 20:9 phone) in the out dir. The headless test suite covers the rules;
# this covers what only a running scene tree does: Godot's touch-to-mouse emulation, hover, taps and long-presses.
const TouchInput = preload("res://src/ui/touch_input.gd")
const CardWidget = preload("res://src/ui/card_widget.gd")
const VIEW = Vector2i(1778, 800)

var ui
var frame = 0
var step = 0
var wait_until = 0
var failures = 0
var out_dir = "user://"
var card = null
var hand_before = 0
var tapped = -1

func _initialize():
	var args = OS.get_cmdline_user_args()
	if args.size() > 0:
		out_dir = args[0]
	TouchInput.force = true
	DisplayServer.window_set_size(VIEW)
	root.content_scale_size = VIEW
	ui = load("res://src/ui/main.gd").new()
	ui.save_root = "user://touch_check_profiles"
	ui.size = Vector2(VIEW)
	root.add_child(ui)

func check(ok, label):
	print(("ok   " if ok else "FAIL ") + label)
	if not ok:
		failures += 1

func touch(pos, pressed):
	var e = InputEventScreenTouch.new()
	e.index = 0
	e.position = pos
	e.pressed = pressed
	Input.parse_input_event(e)

# The i-th card of your hand on screen (left to right).
func hand_card(i = 0):
	var cards = []
	for n in _all(ui):
		if n is CardWidget and n.is_visible_in_tree() and n.custom_minimum_size == Vector2(134, 188):
			cards.append(n)
	cards.sort_custom(func(a, b): return a.global_position.x < b.global_position.x)
	return cards[i] if i < cards.size() else null

func _all(n, out = []):
	out.append(n)
	for c in n.get_children():
		_all(c, out)
	return out

func shot(name):
	root.get_texture().get_image().save_png(out_dir.path_join(name))

func _process(_delta):
	frame += 1
	if frame < wait_until:
		return false
	match step:
		0:
			check(ui.touch_input.enabled, "touch support is on")
			var small = 0
			for n in _all(ui):
				if n is BaseButton and n.is_visible_in_tree() and n.size.y < TouchInput.MIN_BUTTON_H:
					small += 1
			check(small == 0, "every button on the menu is finger-sized (%d too small)" % small)
			ui.profile["settings"]["enemy_pace"] = "instant"
			ui.start_game("base:enc_hours", 21)
			ui._on_confirm_mulligan()
			wait_until = frame + 5
		1:
			card = hand_card()
			check(card != null, "a hand card is on screen")
			if card == null:
				return _finish()
			hand_before = ui.game.players[ui.ME]["hand"].size()
			touch(card.get_global_rect().get_center(), true)
			wait_until = frame + 45   # ~0.75 s at 60 fps: past LONG_PRESS
		2:
			touch(card.get_global_rect().get_center(), false)
			wait_until = frame + 3
		3:
			check(ui.touch_input.last_target != null, "the long-press reached a control: %s" % str(ui.touch_input.last_target))
			check(ui.game.players[ui.ME]["hand"].size() == hand_before and ui.selected_hand == -1, "a long-press does not play or select the card")
			check(is_instance_valid(ui.inspect_panel) and ui.inspect_panel.visible, "a long-press shows the enlarged card")
			shot("touch_battle.png")
			# enough mana to play anything, so a tap on the first card must play or select it
			ui.game.players[ui.ME]["mana"] = 10
			ui._refresh()
			wait_until = frame + 5
		4:
			hand_before = ui.game.players[ui.ME]["hand"].size()
			var playable = -1
			for i in range(hand_before):
				if ui.game.can_play(ui.ME, i):
					playable = i
					break
			check(playable >= 0, "a card is playable with 10 mana")
			card = hand_card(max(playable, 0))
			touch(card.get_global_rect().get_center(), true)
			touch(card.get_global_rect().get_center(), false)
			tapped = playable
			wait_until = frame + 5
		5:
			var played = ui.game.players[ui.ME]["hand"].size() < hand_before
			check(played or ui.selected_hand == tapped, "a quick tap plays or selects the card (played: %s, selected: %d)" % [played, ui.selected_hand])
			ui.menus.show_settings()
			wait_until = frame + 3
		6:
			shot("touch_settings.png")
			var before = ui.screen
			root.propagate_notification(Node.NOTIFICATION_WM_GO_BACK_REQUEST)
			wait_until = frame + 3
			check(before != "menu", "settings screen open (%s)" % before)
		7:
			check(ui.screen == "menu", "the back gesture goes back to the menu (now %s)" % ui.screen)
			shot("touch_menu.png")
			return _finish()
	step += 1
	return false

func _finish():
	print("touch check: %d failures" % failures)
	quit(1 if failures > 0 else 0)
	return true
