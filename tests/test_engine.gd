extends SceneTree

## Rule + AI test suite.  godot --headless --script tests/test_engine.gd

var fails := 0
var checks := 0


func _initialize() -> void:
	test_tables()
	test_gravity()
	test_place_unplace()
	test_wins()
	test_stalemate()
	test_ai_tactics()
	test_ai_strength()
	test_ai_speed()
	print("----------------------------------------")
	print("checks: %d   failures: %d" % [checks, fails])
	print("RESULT: %s" % ("PASS" if fails == 0 else "FAIL"))
	quit(1 if fails > 0 else 0)


func ok(cond: bool, label: String) -> void:
	checks += 1
	if not cond:
		fails += 1
		print("  FAIL  ", label)


func eq(a: Variant, b: Variant, label: String) -> void:
	ok(a == b, "%s (got %s, want %s)" % [label, str(a), str(b)])


# ---------------------------------------------------------------- tables
func test_tables() -> void:
	var counts: Array = []
	for s in range(7):
		counts.append(LinkxEngine.ors[s].size())
	eq(counts, [1, 2, 2, 4, 4, 4, 8], "orientation counts")
	# every orientation normalized to min 0
	for s in range(7):
		for o in range(LinkxEngine.ors[s].size()):
			var mx := 99
			var my := 99
			for c: Vector2i in LinkxEngine.ors[s][o]:
				mx = mini(mx, c.x)
				my = mini(my, c.y)
			ok(mx == 0 and my == 0, "shape %d orient %d normalized" % [s, o])


# ---------------------------------------------------------------- gravity
func test_gravity() -> void:
	var e := LinkxEngine.new()
	eq(e.fit(0, 0, 4), 8, "single on empty board lands on floor")
	e.place(0, 0, 4, 8, 1)
	eq(e.fit(0, 0, 4), 7, "second single stacks")
	eq(e.fit(1, 0, 4), -1, "domino needs a flat shelf")
	# level shelf supports the domino
	e.place(0, 0, 5, 8, 2)
	eq(e.fit(1, 0, 4), 7, "domino across equal columns lands")
	# out of bounds
	eq(e.fit(1, 0, 8), -1, "domino hanging off the right edge rejected")
	# over the top
	for i in range(9):
		e.h[i] = 9
	eq(e.fit(0, 0, 0), -1, "no room above the board")
	# vertical piece: K > 8 must be rejected
	var e2 := LinkxEngine.new()
	for i in range(9):
		e2.h[i] = 8
	eq(e2.fit(0, 0, 0), 0, "single fits in last row")
	e2.place(0, 0, 0, 0, 1)
	eq(e2.fit(0, 0, 0), -1, "column is full")


func test_place_unplace() -> void:
	var e := LinkxEngine.new()
	var before_bd := e.bd.duplicate()
	var before_h := e.h.duplicate()
	var before_inv := [e.inv[0].duplicate(), e.inv[1].duplicate()]
	var r := e.fit(5, 2, 3)
	e.place(5, 2, 3, r, 1)
	ok(e.bd != before_bd, "board changed")
	eq(int(e.inv[0][5]), 1, "inventory decremented")
	e.unplace(5, 2, 3, r, 1)
	eq(Array(e.bd), Array(before_bd), "unplace restores board")
	eq(Array(e.h), Array(before_h), "unplace restores heights")
	eq([Array(e.inv[0]), Array(e.inv[1])], [Array(before_inv[0]), Array(before_inv[1])], "unplace restores inventory")


# ---------------------------------------------------------------- wins
func _set_row(e: LinkxEngine, row: int, who: int, cols: Array) -> void:
	for c: int in cols:
		e.bd[row * 9 + c] = who
		e.h[c] = maxi(int(e.h[c]), 9 - row)


func test_wins() -> void:
	var e := LinkxEngine.new()
	_set_row(e, 8, 1, range(9))
	var w := e.check_wins(1)
	eq(String(w.get("axis", "")), "lr", "full bottom row connects left-right")
	eq(int(w["group"].size()), 9, "win group size")

	e.reset()
	for r in range(9):
		e.bd[r * 9 + 4] = 2
	var w2 := e.check_wins(2)
	eq(String(w2.get("axis", "")), "tb", "vertical line connects top-bottom")

	# diagonal connection counts (8-way)
	e.reset()
	for i in range(9):
		e.bd[i * 9 + i] = 1
	var w3 := e.check_wins(1)
	eq(String(w3.get("axis", "")), "lr", "diagonal counts as connected")

	# gap is not a win
	e.reset()
	for c in range(8):
		e.bd[8 * 9 + c] = 1
	ok(e.check_wins(1).is_empty(), "eight in a row without reaching the border is not a win")

	# opponent colour does not complete the path
	e.reset()
	for c in range(9):
		e.bd[8 * 9 + c] = 1 if c != 4 else 2
	ok(e.check_wins(1).is_empty(), "mixed colours never connect")


func test_stalemate() -> void:
	var e := LinkxEngine.new()
	# player 1: 5 connected cells, player 2: 3 connected cells
	for c in range(5):
		e.bd[8 * 9 + c] = 1
	for c in range(6, 9):
		e.bd[8 * 9 + c] = 2
	eq(e.big_group(1), 5, "p1 biggest group")
	eq(e.big_group(2), 3, "p2 biggest group")
	# no legal move for either side
	for c in range(9):
		e.h[c] = 9
	ok(not e.has_move(1) and not e.has_move(2), "board is locked")


# ------------------------------------------------------------------- AI
func _play_out(e: LinkxEngine, ai: LinkxAI, ai_who: int, rng: RandomNumberGenerator) -> int:
	## returns winner (1/2/3 draw)
	var turn := 0
	var guard := 0
	while guard < 400:
		guard += 1
		e.turn = turn
		var who := turn + 1
		if not e.has_move(who):
			var other := 3 - who
			if not e.has_move(other):
				var g1 := e.big_group(1)
				var g2 := e.big_group(2)
				return 1 if g1 > g2 else (2 if g2 > g1 else 3)
			turn = 1 - turn
			continue
		var m: Dictionary
		if who == ai_who:
			m = ai.ai_pick(who)
		else:
			var ms := e.all_moves(who)
			m = ms[rng.randi() % ms.size()]
		if m.is_empty():
			turn = 1 - turn
			continue
		e.place(m["s"], m["o"], m["a"], m["r"], who)
		if not e.check_wins(who).is_empty():
			return who
		turn = 1 - turn
	return 3


func test_ai_tactics() -> void:
	var e := LinkxEngine.new()
	var ai := LinkxAI.new(e, 7)
	# P1 has 8 cells of row 8; any single at column 8 wins instantly
	for c in range(8):
		e.bd[8 * 9 + c] = 1
		e.h[c] = 1
	e.inv = [[2, 2, 2, 2, 2, 2, 2], [2, 2, 2, 2, 2, 2, 2]]
	var m := ai.ai_pick(1)
	ok(not m.is_empty(), "AI returns a move")
	e.place(m["s"], m["o"], m["a"], m["r"], 1)
	ok(not e.check_wins(1).is_empty(), "AI instantly takes the winning move")
	e.unplace(m["s"], m["o"], m["a"], m["r"], 1)

	# blocking: opponent threatens the same win, AI must block
	e.reset()
	var ai2 := LinkxAI.new(e, 7)
	for c in range(8):
		e.bd[8 * 9 + c] = 2
		e.h[c] = 1
	var m2 := ai2.ai_pick(1)
	var blocks := false
	for d: Vector2i in LinkxEngine.ors[int(m2["s"])][int(m2["o"])]:
		if int(m2["a"]) + d.x == 8 and int(m2["r"]) + d.y == 8:
			blocks = true
	ok(blocks, "AI blocks the opponent's winning cell")


func test_ai_strength() -> void:
	var wins := 0
	var losses := 0
	var draws := 0
	var games := 60
	for g in range(games):
		var e := LinkxEngine.new()
		var rng := RandomNumberGenerator.new()
		rng.seed = 1000 + g
		var ai := LinkxAI.new(e, g)
		var ai_who := 1 + (g % 2)
		var w := _play_out(e, ai, ai_who, rng)
		if w == ai_who:
			wins += 1
		elif w == 3:
			draws += 1
		else:
			losses += 1
	print("  AI vs random: %d games -> AI %d wins, %d losses, %d draws" % [games, wins, losses, draws])
	ok(wins >= int(games * 0.9), "AI wins >= 90%% against random (got %.0f%%)" % (100.0 * float(wins) / float(games)))


func test_ai_speed() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 99
	var worst := 0.0
	var samples := 0
	for rep in range(12):
		var e := LinkxEngine.new()
		var ai := LinkxAI.new(e, rep)
		var moves := 5 + rep * 2
		for i in range(moves):
			var who := 1 + (i % 2)
			var ms := e.all_moves(who)
			if ms.is_empty():
				break
			var m: Dictionary = ms[rng.randi() % ms.size()]
			e.place(m["s"], m["o"], m["a"], m["r"], who)
		if e.winning_moves(1).size() > 0 or e.winning_moves(2).size() > 0:
			continue
		if e.all_moves(1).size() < 12:
			continue
		var t := Time.get_ticks_usec()
		var pick := ai.ai_pick(1)
		var ms := (Time.get_ticks_usec() - t) / 1000.0
		ok(not pick.is_empty(), "AI picks a move at depth %d" % moves)
		worst = maxf(worst, ms)
		samples += 1
	print("  AI think time: worst %.1f ms over %d mid-game samples" % [worst, samples])
	ok(samples >= 3, "collected at least 3 mid-game timing samples")
	ok(worst < 250.0, "AI think time under 250ms")
