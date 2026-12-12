extends SceneTree

## Full gamepad walk-through of every screen (title / play / pause / game over).
## Every event is sent with device = 1 on purpose: it proves the bindings are
## device-agnostic (a pad that enumerates as #1 must still drive the UI).
## godot --headless --script tests/test_pad_ui.gd

const DEV := 1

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


func _frames(n: int = 3) -> void:
	for _i in range(n):
		await process_frame


func _joy(btn: int, pressed: bool) -> void:
	var ev := InputEventJoypadButton.new()
	ev.button_index = btn
	ev.pressed = pressed
	ev.device = DEV
	Input.parse_input_event(ev)


func _tap(btn: int) -> void:
	_joy(btn, true)
	await _frames(3)
	_joy(btn, false)
	await _frames(3)


func _axis(axis: int, value: float) -> void:
	var ev := InputEventJoypadMotion.new()
	ev.axis = axis
	ev.axis_value = value
	ev.device = DEV
	Input.parse_input_event(ev)


func _stick(axis: int, value: float) -> void:
	_axis(axis, value)
	await _frames(3)
	_axis(axis, 0.0)
	await _frames(3)


func _run() -> void:
	await _frames(6)
	main = root.get_child(root.get_child_count() - 1)

	print("--- bindings ---")
	for pair in [["lk_drop", JOY_BUTTON_A], ["lk_drop", JOY_BUTTON_Y],
			["lk_rotate", JOY_BUTTON_B], ["lk_menu", JOY_BUTTON_START],
			["lk_cancel", JOY_BUTTON_BACK], ["lk_left", JOY_BUTTON_DPAD_LEFT],
			["lk_right", JOY_BUTTON_DPAD_RIGHT], ["lk_up", JOY_BUTTON_DPAD_UP],
			["lk_down", JOY_BUTTON_DPAD_DOWN]]:
		var found := false
		var all_dev := true
		for ev: InputEvent in InputMap.action_get_events(String(pair[0])):
			if ev is InputEventJoypadButton and ev.button_index == int(pair[1]):
				found = true
				if ev.device != -1:
					all_dev = false
		ok(found, "%s bound to pad button %d" % [pair[0], pair[1]])
		ok(all_dev, "%s pad events match any device id" % pair[0])

	print("--- title screen ---")
	ok(main.mode == main.Mode.TITLE, "boots to title")
	ok(main.menu_i == 2, "focus starts on the VS CPU button (menu_i=%d)" % main.menu_i)

	await _tap(JOY_BUTTON_DPAD_UP)
	ok(main.menu_i == 1, "dpad up -> starter P2 (menu_i=%d)" % main.menu_i)
	await _tap(JOY_BUTTON_BACK)                       # cancel is a no-op on title
	ok(main.mode == main.Mode.TITLE, "cancel on title changes nothing")
	await _tap(JOY_BUTTON_A)
	ok(main.first_turn == 1, "A on the focused starter picks P2 first")
	await _tap(JOY_BUTTON_DPAD_LEFT)
	ok(main.menu_i == 0 and main.first_turn == 0, "left walks back to the P1 starter")
	await _tap(JOY_BUTTON_DPAD_UP)
	ok(main.menu_i == main.menu.size() - 1,
			"dpad up from the first item wraps to the last (%d)" % main.menu.size())
	await _tap(JOY_BUTTON_DPAD_DOWN)
	ok(main.menu_i == 0, "dpad down from the last item wraps to the first")
	await _tap(JOY_BUTTON_DPAD_DOWN)
	await _tap(JOY_BUTTON_DPAD_DOWN)
	ok(main.menu_i == 2, "two more downs land on VS CPU (menu_i=%d)" % main.menu_i)

	print("--- start a match with A ---")
	await _tap(JOY_BUTTON_A)
	await _frames(4)
	ok(main.mode == main.Mode.PLAY, "A starts the match")
	ok(main.engine.occupancy() == 0, "the same A press did not also drop a piece")

	print("--- in game ---")
	var c0: int = main.sel_col
	await _tap(JOY_BUTTON_DPAD_RIGHT)
	ok(main.sel_col == mini(c0 + 1, 8), "dpad right moves the column")
	await _stick(JOY_AXIS_LEFT_X, -1.0)
	ok(main.sel_col == c0, "left stick moves the column back")
	main.selw[0] = 6
	main.oiw[0] = 0
	await _frames(2)
	await _tap(JOY_BUTTON_B)
	ok(main.oiw[0] == 1, "B rotates")
	await _tap(JOY_BUTTON_X)
	ok(main.oiw[0] == 2, "X rotates")
	await _tap(JOY_BUTTON_RIGHT_SHOULDER)
	ok(main.oiw[0] == 3, "RB rotates clockwise")
	await _tap(JOY_BUTTON_LEFT_SHOULDER)
	ok(main.oiw[0] == 2, "LB rotates counter-clockwise")
	main.selw[0] = 1
	main.oiw[0] = 0
	await _frames(2)
	var occ: int = main.engine.occupancy()
	await _tap(JOY_BUTTON_Y)
	ok(main.engine.occupancy() > occ, "Y also drops (alternate confirm)")

	print("--- pause menu ---")
	await _frames(4)
	await _tap(JOY_BUTTON_START)
	ok(main.mode == main.Mode.PAUSE, "Start opens pause")
	ok(main.menu.size() == 3, "pause has 3 entries (continue / title / quit)")
	ok(main.menu_i == 0, "pause focus starts on 繼續遊戲")
	await _tap(JOY_BUTTON_DPAD_DOWN)
	ok(main.menu_i == 1, "dpad down -> 返回主選單")
	await _tap(JOY_BUTTON_DPAD_UP)
	ok(main.menu_i == 0, "dpad up -> 繼續遊戲")
	await _tap(JOY_BUTTON_A)
	ok(main.mode == main.Mode.PLAY, "A resumes the match")
	await _frames(2)
	await _tap(JOY_BUTTON_START)
	ok(main.mode == main.Mode.PAUSE, "Start re-opens pause")
	await _tap(JOY_BUTTON_START)                      # Start again = cancel
	ok(main.mode == main.Mode.PLAY, "Start closes the pause menu too")
	await _frames(2)
	await _tap(JOY_BUTTON_BACK)                       # Back is cancel as well
	ok(main.mode == main.Mode.PLAY, "Back is a no-op while playing")
	await _tap(JOY_BUTTON_START)
	await _tap(JOY_BUTTON_DPAD_DOWN)
	await _tap(JOY_BUTTON_A)
	await _frames(3)
	ok(main.mode == main.Mode.TITLE, "pause -> 返回主選單 returns to the title")

	print("--- game over overlay ---")
	main._start_game(false)
	await _frames(4)
	main._finish(1, "test", [])
	await create_timer(1.4).timeout
	await _frames(4)
	ok(main.mode == main.Mode.OVER, "game over mode")
	ok(main.over_ov.visible, "result overlay is visible")
	ok(main.menu.size() == 2, "result overlay has 2 entries")
	await _tap(JOY_BUTTON_DPAD_DOWN)
	ok(main.menu_i == 1, "dpad down -> 返回主選單")
	await _tap(JOY_BUTTON_DPAD_UP)
	ok(main.menu_i == 0, "dpad up -> 再來一局")
	await _tap(JOY_BUTTON_A)
	await _frames(4)
	ok(main.mode == main.Mode.PLAY, "A starts another match")
	main._finish(2, "test", [])
	await create_timer(1.4).timeout
	await _frames(4)
	await _tap(JOY_BUTTON_DPAD_DOWN)
	await _tap(JOY_BUTTON_A)
	await _frames(3)
	ok(main.mode == main.Mode.TITLE, "A on 返回主選單 goes back to the title")

	print("--- 2P mode ---")
	main._start_game(true)
	await _frames(4)
	ok(main.mode == main.Mode.PLAY, "2P match started")
	await _tap(JOY_BUTTON_A)
	await _frames(4)
	ok(main.engine.turn == 1, "P1 moved, turn passes to P2")
	ok(main._human_act(), "P2 is human in 2P mode")
	await _tap(JOY_BUTTON_A)
	await _frames(3)
	ok(main.engine.occupancy() >= 2, "P2 drops with the pad")

	print("--- force quit combo ---")
	ok(main._exit_hold == 0.0, "no force-quit hold at rest")
	_joy(JOY_BUTTON_START, true)
	_joy(JOY_BUTTON_BACK, true)
	await _frames(8)
	ok(main._exit_hold > 0.0, "Start+Select starts the force-quit timer")
	_joy(JOY_BUTTON_BACK, false)
	await _frames(4)
	ok(main._exit_hold == 0.0, "releasing Select resets the timer")
	_joy(JOY_BUTTON_START, false)
	await _frames(2)

	print("--- title has a quit entry ---")
	main._show_title()
	await _frames(3)
	ok(main.menu.size() == 5, "title menu has 5 entries (4 + 退出遊戲)")
	ok(main.menu[4] is GradButton and main.menu[4].label_text == "退出遊戲",
			"the last title entry is 退出遊戲")

	print("----------------------------------------")
	print("checks: %d   failures: %d" % [checks, fails])
	print("RESULT: %s" % ("PASS" if fails == 0 else "FAIL"))
	quit(1 if fails > 0 else 0)
