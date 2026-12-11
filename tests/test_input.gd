extends SceneTree

## Gamepad / keyboard integration test against the real main scene.
## godot --headless --script tests/test_input.gd

var fails := 0
var checks := 0
var main: Node


func _initialize() -> void:
	root.add_child(load("res://scenes/main.tscn").instantiate())
	_run.call_deferred()


func ok(cond: bool, label: String) -> void:
	checks += 1
	if not cond:
		fails += 1
		print("  FAIL  ", label)
	else:
		print("  ok    ", label)


func _frames(n: int = 2) -> void:
	for _i in range(n):
		await process_frame


func _joy(btn: int, pressed: bool) -> void:
	var ev := InputEventJoypadButton.new()
	ev.button_index = btn
	ev.pressed = pressed
	ev.device = 0
	Input.parse_input_event(ev)


func _joy_tap(btn: int) -> void:
	_joy(btn, true)
	await _frames(2)
	_joy(btn, false)
	await _frames(2)


func _key(code: int, pressed: bool) -> void:
	var ev := InputEventKey.new()
	ev.physical_keycode = code
	ev.keycode = code
	ev.pressed = pressed
	Input.parse_input_event(ev)


func _key_tap(code: int) -> void:
	_key(code, true)
	await _frames(2)
	_key(code, false)
	await _frames(2)


func _run() -> void:
	await _frames(6)
	main = root.get_child(root.get_child_count() - 1)
	ok(main != null, "main scene instantiated")
	ok(main.mode == main.Mode.TITLE, "boots into the title screen")

	# ---- actions registered
	for a in ["lk_left", "lk_right", "lk_up", "lk_down", "lk_rotate", "lk_drop", "lk_menu"]:
		ok(InputMap.has_action(a), "action %s exists" % a)

	# gamepad buttons are bound to the actions
	var has_joy := false
	for ev: InputEvent in InputMap.action_get_events("lk_drop"):
		if ev is InputEventJoypadButton and ev.button_index == JOY_BUTTON_A:
			has_joy = true
	ok(has_joy, "pad A is bound to drop")
	has_joy = false
	for ev: InputEvent in InputMap.action_get_events("lk_rotate"):
		if ev is InputEventJoypadButton and ev.button_index == JOY_BUTTON_B:
			has_joy = true
	ok(has_joy, "pad B is bound to rotate")
	has_joy = false
	for ev: InputEvent in InputMap.action_get_events("lk_menu"):
		if ev is InputEventJoypadButton and ev.button_index == JOY_BUTTON_START:
			has_joy = true
	ok(has_joy, "pad Start is bound to the menu")

	# ---- start a match through the menu (pad A on the focused button)
	main._start_game(false)
	await _frames(4)
	ok(main.mode == main.Mode.PLAY, "game started")
	ok(main.engine.occupancy() == 0, "empty board")

	# ---- dpad moves the column
	var c0: int = main.sel_col
	_joy(JOY_BUTTON_DPAD_RIGHT, true)
	await _frames(3)
	_joy(JOY_BUTTON_DPAD_RIGHT, false)
	await _frames(2)
	ok(main.sel_col == mini(c0 + 1, 8), "dpad right moves the column (%d -> %d)" % [c0, main.sel_col])

	# ---- analog stick moves the column too
	c0 = main.sel_col
	var ax := InputEventJoypadMotion.new()
	ax.axis = JOY_AXIS_LEFT_X
	ax.axis_value = -1.0
	ax.device = 0
	Input.parse_input_event(ax)
	await _frames(3)
	var zero := InputEventJoypadMotion.new()
	zero.axis = JOY_AXIS_LEFT_X
	zero.axis_value = 0.0
	zero.device = 0
	Input.parse_input_event(zero)
	await _frames(2)
	ok(main.sel_col == maxi(c0 - 1, 0), "left stick moves the column (%d -> %d)" % [c0, main.sel_col])

	# ---- pad B rotates the selected piece (use a shape with several orientations)
	main.selw[0] = 6
	main.oiw[0] = 0
	await _frames(2)
	var o0: int = main.oiw[0]
	await _joy_tap(JOY_BUTTON_B)
	ok(main.oiw[0] != o0, "pad B rotates the piece (orient %d -> %d)" % [o0, main.oiw[0]])

	# ---- an unplaceable piece must be refused (gravity support rule)
	var occ_bad: int = main.engine.occupancy()
	await _joy_tap(JOY_BUTTON_A)
	ok(main.engine.occupancy() == occ_bad, "unsupported L piece is refused")
	ok(main.toast.text != "", "a reason is shown to the player")

	# ---- pad A drops the piece
	main.selw[0] = 1
	main.oiw[0] = 0
	await _frames(2)
	var occ0: int = main.engine.occupancy()
	await _joy_tap(JOY_BUTTON_A)
	ok(main.engine.occupancy() > occ0, "pad A drops a piece (%d -> %d)" % [occ0, main.engine.occupancy()])
	await _frames(3)
	ok(main.engine.turn == 1, "turn passes to the CPU")
	ok(main.busy, "input is locked while the CPU thinks")

	# ---- pad Start pauses (works mid game, not only on the human's turn)
	await _joy_tap(JOY_BUTTON_START)
	ok(main.mode == main.Mode.PAUSE, "pad Start opens the pause menu")
	await _frames(2)
	main._resume()
	await _frames(2)
	ok(main.mode == main.Mode.PLAY, "resume returns to play")

	# ---- keyboard still drives everything
	await _frames(2)
	if main.engine.turn == 1:
		# let the CPU finish so the keyboard test targets the human turn
		await create_timer(1.2).timeout
		await _frames(4)
	var k0: int = main.sel_col
	await _key_tap(KEY_LEFT)
	ok(main.sel_col == maxi(k0 - 1, 0), "left arrow moves the column (%d -> %d)" % [k0, main.sel_col])
	await _key_tap(KEY_Z)
	await _frames(2)
	var occ1: int = main.engine.occupancy()
	await _key_tap(KEY_SPACE)
	ok(main.engine.occupancy() > occ1, "space drops a piece")

	# ---- two player mode: player 2 is a human
	main._show_title()
	main.two_p = true
	main._start_game(true)
	await _frames(4)
	main.engine.turn = 0
	await _frames(2)
	await _joy_tap(JOY_BUTTON_A)
	await _frames(3)
	ok(main.engine.turn == 1, "2P mode passes the turn to player 2")
	ok(main._human_act(), "player 2 may act in 2P mode")
	await _joy_tap(JOY_BUTTON_A)
	await _frames(3)
	ok(main.engine.occupancy() >= 2, "player 2 can drop with the pad")

	print("----------------------------------------")
	print("checks: %d   failures: %d" % [checks, fails])
	print("RESULT: %s" % ("PASS" if fails == 0 else "FAIL"))
	quit(1 if fails > 0 else 0)
