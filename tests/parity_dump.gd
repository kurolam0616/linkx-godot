extends SceneTree

## Parity dump against the reference JS engine.
## usage: godot --headless --script tests/parity_dump.gd -- scenarios.json out.json

func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	var src := args[0] if args.size() > 0 else "/workspace/.ekko-tmp/parity/scenarios.json"
	var dst := args[1] if args.size() > 1 else "/workspace/.ekko-tmp/parity/gd_out.json"

	var f := FileAccess.open(src, FileAccess.READ)
	var games: Array = JSON.parse_string(f.get_as_text())
	f.close()

	var res := {"ors": [], "games": []}
	for cells_list: Array in LinkxEngine.ors:
		var one: Array = []
		for cells: Array in cells_list:
			var arr: Array = []
			for c: Vector2i in cells:
				arr.append([c.x, c.y])
			one.append(arr)
		res["ors"].append(one)

	var e := LinkxEngine.new()
	for sc: Array in games:
		e.reset()
		var fits: Array = []
		var states: Array = []
		for mv: Array in sc:
			var s: int = int(mv[0])
			var o: int = int(mv[1])
			var a: int = int(mv[2])
			var who: int = int(mv[3])
			var r := e.fit(s, o, a)
			fits.append(r)
			if r >= 0:
				e.place(s, o, a, r, who)
			var all: Array = []
			for ss in range(7):
				for oo in range(LinkxEngine.ors[ss].size()):
					for aa in range(9):
						all.append(e.fit(ss, oo, aa))
			states.append(all)
		var w1 := e.check_wins(1)
		var w2 := e.check_wins(2)
		var inv: Array = []
		for row in e.inv:
			inv.append(Array(row))
		var bd: Array = []
		for v in e.bd:
			bd.append(int(v))
		res["games"].append({
			"fits": fits,
			"states": states,
			"bd": bd,
			"h": Array(e.h),
			"inv": inv,
			"g1": e.big_group(1),
			"g2": e.big_group(2),
			"w1": _win(w1),
			"w2": _win(w2),
		})

	var out := FileAccess.open(dst, FileAccess.WRITE)
	out.store_string(JSON.stringify(res))
	out.close()
	print("games ", games.size())
	quit()


func _win(w: Dictionary) -> Variant:
	if w.is_empty():
		return null
	var g: Array = []
	for i in w["group"]:
		g.append(int(i))
	g.sort()
	return {"axis": String(w["axis"]), "group": g}
