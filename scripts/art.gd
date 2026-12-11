class_name Art
extends RefCounted

## Procedural art: the glass-gradient tiles, glows and font handles.
## Everything is baked into ImageTextures.  Both textures are power-of-two
## (128 / 256) on purpose: a few handheld GL stacks render NPOT textures badly,
## and the tile used to be generated lazily inside BoardView._draw(), which could
## stall (and flash) the very frame a piece appeared.  Art.prebake() now builds
## every texture once at boot, before the first frame is drawn.

const TEX := 128          # tile texture resolution (power of two)
const U := float(TEX) / 44.0   # the reference drew a 44px tile
const GPAD := 64          # glow padding in texture pixels -> 128 + 2*64 = 256
const BLUR := 23.0

static var _tiles := {}
static var _glows := {}
static var _blobs := {}
static var _font_reg: Font = null
static var _font_bold: Font = null
static var _font_logo: Font = null


## Build every texture the game can ask for.  Call this once from _ready().
static func prebake() -> void:
	for who in [1, 2]:
		for win in [false, true]:
			tile(who, win)
		glow(who)
	glowc(Color(1, 1, 1, 1.0))


static func _sdf(p: Vector2, half: Vector2, r: float) -> float:
	var q := Vector2(absf(p.x) - (half.x - r), absf(p.y) - (half.y - r))
	return Vector2(maxf(q.x, 0.0), maxf(q.y, 0.0)).length() + minf(maxf(q.x, q.y), 0.0) - r


static func _blend_rgb(dst: Color, src: Color, w: float) -> Color:
	return Color(
		dst.r + (src.r - dst.r) * w,
		dst.g + (src.g - dst.g) * w,
		dst.b + (src.b - dst.b) * w,
		dst.a)


static func tile_base(who: int) -> Color:
	return LK.C_P1_BASE if who == 1 else LK.C_P2_BASE


static func tile(who: int, win: bool) -> Texture2D:
	var key := "%d_%s" % [who, str(win)]
	if _tiles.has(key):
		return _tiles[key]
	var top := LK.C_P1_TOP if who == 1 else LK.C_P2_TOP
	var base := LK.C_P1_BASE if who == 1 else LK.C_P2_BASE
	var dark := LK.C_P1_DARK if who == 1 else LK.C_P2_DARK
	var stroke_w := (5.45 if win else 2.6) * (U / (96.0 / 44.0))
	var stroke := Color(1, 1, 1, 1.0 if win else 0.45)

	var img := Image.create(TEX, TEX, false, Image.FORMAT_RGBA8)
	var half := TEX * 0.5
	var radius := 9.0 * U
	var pad := 5.0 * U
	var band_h := 4.6 * U
	var band_r := 2.4 * U
	var band_c := Vector2(0.0, -half + pad + band_h * 0.5)   # centred coords
	var band_half := Vector2(half - pad, band_h * 0.5)
	var denom := 2.0 * float(TEX - 1)

	for y in TEX:
		for x in TEX:
			var p := Vector2(x + 0.5 - half, y + 0.5 - half)
			var d := _sdf(p, Vector2(half, half), radius)
			var cov := clampf(0.5 - d, 0.0, 1.0)
			if cov <= 0.0:
				continue
			var t := float(x + y) / denom
			var col: Color
			if t < 0.45:
				col = top.lerp(base, t / 0.45)
			else:
				col = base.lerp(dark, (t - 0.45) / 0.55)
			# inner glass stroke
			var inner := clampf(0.5 - (d + stroke_w), 0.0, 1.0)
			col = _blend_rgb(col, stroke, (1.0 - inner) * stroke.a)
			# soft top highlight band
			var d2 := _sdf(p - band_c, band_half, band_r)
			var cov2 := clampf(0.5 - d2, 0.0, 1.0)
			if cov2 > 0.0:
				col = _blend_rgb(col, Color(1, 1, 1), cov2 * 0.22)
			img.set_pixel(x, y, Color(col.r, col.g, col.b, cov))
	var tex := ImageTexture.create_from_image(img)
	_tiles[key] = tex
	return tex


static func glow(who: int) -> Texture2D:
	return glowc(LK.player_glow(who))


## Soft rounded-square glow in an arbitrary colour (cached per colour).
static func glowc(c: Color) -> Texture2D:
	var key := c.to_html(true)
	if _glows.has(key):
		return _glows[key]
	var size := TEX + GPAD * 2
	var img := Image.create(size, size, false, Image.FORMAT_RGBA8)
	var half := TEX * 0.5
	var radius := 9.0 * U
	var mid := size * 0.5
	for y in size:
		for x in size:
			var p := Vector2(x + 0.5 - mid, y + 0.5 - mid)
			var d := _sdf(p, Vector2(half, half), radius)
			var a := pow(clampf(1.0 - maxf(d, 0.0) / BLUR, 0.0, 1.0), 2.2) * c.a
			if a <= 0.002:
				continue
			img.set_pixel(x, y, Color(c.r, c.g, c.b, a))
	var tex := ImageTexture.create_from_image(img)
	_glows[key] = tex
	return tex


## Soft round(ish) glow blob used behind buttons.
static func blob(col: Color) -> Texture2D:
	var key := col.to_html()
	if _blobs.has(key):
		return _blobs[key]
	var size := 64
	var img := Image.create(size, size, false, Image.FORMAT_RGBA8)
	var mid := size * 0.5
	for y in size:
		for x in size:
			var d := Vector2(x + 0.5 - mid, y + 0.5 - mid).length() / mid
			var a := pow(clampf(1.0 - d, 0.0, 1.0), 2.0) * col.a
			if a <= 0.002:
				continue
			img.set_pixel(x, y, Color(col.r, col.g, col.b, a))
	var tex := ImageTexture.create_from_image(img)
	_blobs[key] = tex
	return tex


# ------------------------------------------------------------------- fonts
static func regular() -> Font:
	if _font_reg == null:
		_font_reg = _load_font("res://fonts/Linkx-Regular.ttf")
	return _font_reg


static func bold() -> Font:
	if _font_bold == null:
		_font_bold = _load_font("res://fonts/Linkx-Bold.ttf")
	return _font_bold


static func logo_font() -> Font:
	if _font_logo == null:
		var fv := FontVariation.new()
		fv.base_font = bold()
		fv.spacing_glyph = 16
		_font_logo = fv
	return _font_logo


static func _load_font(path: String) -> Font:
	if ResourceLoader.exists(path):
		var f := load(path)
		if f is Font:
			return f
	push_warning("font missing: %s (fallback)" % path)
	return ThemeDB.fallback_font
