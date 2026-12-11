class_name LinkxAI
extends RefCounted

## 2-ply tactical AI — same evaluation shape as the reference build:
## immediate wins > blocking > (opponent reply search + threat distance).

var e: LinkxEngine
var rng := RandomNumberGenerator.new()


func _init(engine: LinkxEngine, seed_value: int = -1) -> void:
	e = engine
	if seed_value >= 0:
		rng.seed = seed_value
	else:
		rng.randomize()


@warning_ignore("integer_division")
func eval_for(who: int) -> int:
	var best := 0
	for g: PackedInt32Array in e.groups(who):
		var l := 9
		var r := -1
		var t := 9
		var b := -1
		for idx: int in g:
			var row: int = idx / LinkxEngine.NCOL
			var c: int = idx % LinkxEngine.NCOL
			if c < l:
				l = c
			if c > r:
				r = c
			if row < t:
				t = row
			if row > b:
				b = row
		var span := maxi(r - l, b - t) + 1
		var v := span * 6 + g.size()
		if l == 0 or r == 8:
			v += 4
		if t == 0 or b == 8:
			v += 4
		if v > best:
			best = v
	return best


## Cheapest connection cost from one border to the opposite one.
## Cost: empty cell = 1, own cell = 0, enemy cell = impassable.
@warning_ignore("integer_division")
func bdist(who: int, vert: bool) -> int:
	var cost := PackedInt32Array()
	cost.resize(LinkxEngine.NCELL)
	var dist := PackedInt32Array()
	dist.resize(LinkxEngine.NCELL)
	dist.fill(99)
	var bk: Array = []
	for d in range(85):
		bk.append(PackedInt32Array())
	for i in range(LinkxEngine.NCELL):
		var v := int(e.bd[i])
		cost[i] = 1 if v == 0 else (0 if v == who else -1)

	for k in range(9):
		var i := k if vert else k * 9
		if cost[i] >= 0 and cost[i] < dist[i]:
			dist[i] = cost[i]
			bk[cost[i]].append(i)

	for d in range(85):
		var bucket: PackedInt32Array = bk[d]
		for bi in range(bucket.size()):
			var idx: int = bucket[bi]
			if dist[idx] != d:
				continue
			var r: int = idx / 9
			var c: int = idx % 9
			for dy in range(-1, 2):
				for dx in range(-1, 2):
					if dx == 0 and dy == 0:
						continue
					var nr := r + dy
					var nc := c + dx
					if nr >= 0 and nr < 9 and nc >= 0 and nc < 9:
						var j: int = nr * 9 + nc
						var w := cost[j]
						if w >= 0 and d + w < dist[j]:
							dist[j] = d + w
							bk[d + w].append(j)

	var best := 99
	for k in range(9):
		var idx := (72 + k) if vert else (k * 9 + 8)
		if dist[idx] < best:
			best = dist[idx]
	return best


func threat(who: int) -> int:
	return mini(bdist(who, false), bdist(who, true))


func _blocks(move_keys: Array, theirs: Array) -> int:
	var n := 0
	for t: Dictionary in theirs:
		var keys: Array = t["keys"]
		for tk in keys:
			if move_keys.has(tk):
				n += 1
				break
	return n


func reply_value(opp: int, me: int) -> float:
	var ms := e.all_moves(opp)
	if ms.is_empty():
		return -1e6
	for m: Dictionary in ms:
		e.place(m["s"], m["o"], m["a"], m["r"], opp)
		var won := not e.check_wins(opp).is_empty()
		if won:
			e.unplace(m["s"], m["o"], m["a"], m["r"], opp)
			return 1e6
		m["g"] = eval_for(opp) - eval_for(me) * 0.9 + rng.randf() * 0.5
		e.unplace(m["s"], m["o"], m["a"], m["r"], opp)
	ms.sort_custom(func(x: Dictionary, y: Dictionary) -> bool: return x["g"] > y["g"])
	var best := -1e6
	var n := mini(ms.size(), 5)
	for i in range(n):
		var m: Dictionary = ms[i]
		e.place(m["s"], m["o"], m["a"], m["r"], opp)
		var v := threat(me) - threat(opp)
		e.unplace(m["s"], m["o"], m["a"], m["r"], opp)
		if v > best:
			best = v
	return best


func ai_pick(who: int) -> Dictionary:
	var opp := 3 - who
	var mine := e.winning_moves(who)
	if not mine.is_empty():
		return mine[0]

	var theirs := e.winning_moves(opp)
	var ms := e.all_moves(who)
	if ms.is_empty():
		return {}

	var cand: Array = []
	var seen := {}
	for m: Dictionary in ms:
		var cells: Array = LinkxEngine.ors[m["s"]][m["o"]]
		var keys: Array = []
		for c: Vector2i in cells:
			keys.append((int(m["a"]) + c.x) * 10 + (int(m["r"]) + c.y))
		keys.sort()
		var kk := ""
		for k in keys:
			kk += "%d," % k
		if seen.has(kk):
			continue
		seen[kk] = true
		e.place(m["s"], m["o"], m["a"], m["r"], who)
		m["g"] = eval_for(who) - eval_for(opp) * 0.9 + rng.randf() * 0.6
		e.unplace(m["s"], m["o"], m["a"], m["r"], who)
		m["blk"] = _blocks(keys, theirs)
		cand.append(m)

	if not theirs.is_empty():
		cand.sort_custom(func(x: Dictionary, y: Dictionary) -> bool:
			if int(y["blk"]) != int(x["blk"]):
				return int(y["blk"]) > int(x["blk"])
			return x["g"] > y["g"])
	else:
		cand.sort_custom(func(x: Dictionary, y: Dictionary) -> bool: return x["g"] > y["g"])

	var best: Dictionary = {}
	var bv := -1e9
	var n := mini(cand.size(), 8)
	for i in range(n):
		var m: Dictionary = cand[i]
		e.place(m["s"], m["o"], m["a"], m["r"], who)
		var v: float
		if not e.check_wins(who).is_empty():
			v = 1e9
		else:
			v = -reply_value(opp, who) + (threat(opp) - threat(who)) * 0.5
		e.unplace(m["s"], m["o"], m["a"], m["r"], who)
		if v > bv:
			bv = v
			best = m
	return best
