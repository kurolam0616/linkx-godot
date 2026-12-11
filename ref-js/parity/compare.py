"""Compare the Node reference dump with the Godot dump (bit-for-bit on the rules)."""
import json
import sys

a = json.load(open(sys.argv[1]))
b = json.load(open(sys.argv[2]))
norm = lambda v: -1 if v is None else v

bad = []
for i, (ga, gb) in enumerate(zip(a["games"], b["games"])):
    for k in ["fits", "states", "bd", "h", "inv", "g1", "g2", "w1", "w2"]:
        va, vb = ga[k], gb[k]
        if k == "fits":
            va = [norm(x) for x in va]
        if k == "states":
            va = [[norm(x) for x in st] for st in va]
        if va != vb:
            bad.append((i, k))
            break

legal = sum(1 for g in a["games"] for f in g["fits"] if f is not None)
print(f"orientation tables identical : {a['ors'] == b['ors']}")
print(f"games compared               : {len(a['games'])}")
print(f"legal placements exercised   : {legal}")
print(f"mismatched games             : {len(bad)} {bad[:5]}")
sys.exit(1 if (bad or a["ors"] != b["ors"]) else 0)
