extends SceneTree

## Dump the procedurally baked art so it can be inspected as PNG.
## godot --headless --script tests/dump_art.gd -- /out/dir

func _initialize() -> void:
	var dir := "/workspace/.ekko-tmp/art"
	var args := OS.get_cmdline_user_args()
	if args.size() > 0:
		dir = args[0]
	DirAccess.make_dir_recursive_absolute(dir)
	for who in [1, 2]:
		for win in [false, true]:
			var img: Image = Art.tile(who, win).get_image()
			img.resize(img.get_width() * 4, img.get_height() * 4, Image.INTERPOLATE_NEAREST)
			img.save_png("%s/tile_%d_%s.png" % [dir, who, str(win)])
		var g: Image = Art.glow(who).get_image()
		g.save_png("%s/glow_%d.png" % [dir, who])
	# composite a pretend board cell: board bg + glow + tile
	var canvas := Image.create(260, 260, false, Image.FORMAT_RGBA8)
	canvas.fill(Color("0f1626"))
	var tile: Image = Art.tile(1, false).get_image()
	var glow: Image = Art.glow(1).get_image()
	var scaled := 66
	var t2: Image = tile.duplicate()
	t2.resize(scaled, scaled, Image.INTERPOLATE_BILINEAR)
	var infl := int(scaled * float(Art.GPAD) / float(Art.TEX))
	var g2: Image = glow.duplicate()
	g2.resize(scaled + infl * 2, scaled + infl * 2, Image.INTERPOLATE_BILINEAR)
	canvas.blend_rect(g2, Rect2i(Vector2i.ZERO, g2.get_size()), Vector2i(97 - infl, 97 - infl))
	canvas.blend_rect(t2, Rect2i(Vector2i.ZERO, t2.get_size()), Vector2i(97, 97))
	canvas.resize(520, 520, Image.INTERPOLATE_NEAREST)
	canvas.save_png(dir + "/cell_sim.png")
	print("dumped to ", dir)
	quit()
