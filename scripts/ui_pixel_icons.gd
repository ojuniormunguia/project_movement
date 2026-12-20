class_name UIPixelIcons
extends RefCounted
## Generates and caches crisp pixel-art textures for overhead enemy markers,
## glowing action exclamation prompts, and the emergency alarm objective icon.

static var _tri_tex: ImageTexture = null
static var _excl_tex: ImageTexture = null
static var _alarm_tex: ImageTexture = null


static func get_enemy_triangle_texture() -> ImageTexture:
	if _tri_tex != null:
		return _tri_tex
	var w := 16
	var h := 16
	var img := Image.create(w, h, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	var outline := Color(0.05, 0.05, 0.08, 1.0)
	var fill := Color(1.0, 1.0, 1.0, 1.0)
	# Downward-pointing filled pixel triangle (y: 2..13, x centered around 7.5)
	for y in range(2, 14):
		var t: float = float(y - 2) / 11.0
		var half_w: int = int(round((1.0 - t) * 5.0))
		var x0: int = 7 - half_w
		var x1: int = 8 + half_w
		for x in range(x0, x1 + 1):
			var is_edge: bool = (y == 2 or y == 13 or x == x0 or x == x1)
			img.set_pixel(x, y, outline if is_edge else fill)
	# Sharp bottom tip pixel at y=13..14
	img.set_pixel(7, 14, outline)
	img.set_pixel(8, 14, outline)
	_tri_tex = ImageTexture.create_from_image(img)
	return _tri_tex


static func get_exclamation_texture() -> ImageTexture:
	if _excl_tex != null:
		return _excl_tex
	var w := 16
	var h := 22
	var img := Image.create(w, h, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))

	# First mark core shape mask (1 = core)
	var core: Array[int] = []
	core.resize(w * h)
	core.fill(0)

	# Upper exclamation stem: y 3..12 tapering slightly from width 4 (x 6..9) to 2 (x 7..8)
	for y in range(3, 13):
		var x_min: int = 6 if y <= 9 else 7
		var x_max: int = 9 if y <= 9 else 8
		for x in range(x_min, x_max + 1):
			core[y * w + x] = 1
	# Bottom dot: y 15..18, x 6..9
	for y in range(15, 19):
		for x in range(6, 10):
			core[y * w + x] = 1

	var outline := Color(0.06, 0.05, 0.08, 1.0)
	var white := Color(1.0, 1.0, 1.0, 1.0)

	for y in range(h):
		for x in range(w):
			if core[y * w + x] == 1:
				img.set_pixel(x, y, white)
				continue
			# Check 1px outline distance
			var adj_1: bool = false
			for dy in range(-1, 2):
				for dx in range(-1, 2):
					var nx: int = x + dx
					var ny: int = y + dy
					if nx >= 0 and nx < w and ny >= 0 and ny < h and core[ny * w + nx] == 1:
						adj_1 = true
						break
				if adj_1:
					break
			if adj_1:
				img.set_pixel(x, y, outline)
				continue
			# Soft radial glow halo around the outline (alpha 0.25..0.45)
			var min_d: float = 99.0
			for sy in range(h):
				for sx in range(w):
					if core[sy * w + sx] == 1:
						var d: float = Vector2(float(x - sx), float(y - sy)).length()
						if d < min_d:
							min_d = d
			if min_d <= 3.6:
				var a: float = clampf(lerpf(0.45, 0.25, (min_d - 1.4) / 2.2), 0.25, 0.45)
				img.set_pixel(x, y, Color(1.0, 1.0, 1.0, a))

	_excl_tex = ImageTexture.create_from_image(img)
	return _excl_tex


static func get_alarm_objective_texture() -> ImageTexture:
	if _alarm_tex != null:
		return _alarm_tex
	var w := 32
	var h := 32
	var img := Image.create(w, h, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))

	var dark := Color(0.08, 0.04, 0.06, 1.0)
	var crimson := Color(0.88, 0.14, 0.18, 1.0)
	var amber := Color(1.0, 0.68, 0.14, 1.0)
	var bright := Color(1.0, 0.96, 0.72, 1.0)

	# Diamond beacon frame centered at (15.5, 13.5), radius 11
	var cx := 15.5
	var cy := 13.5
	for y in range(1, 26):
		for x in range(3, 29):
			var manhattan: float = absf(float(x) - cx) + absf(float(y) - cy)
			if manhattan <= 11.2:
				if manhattan >= 9.7:
					img.set_pixel(x, y, dark)
				elif manhattan >= 7.7:
					img.set_pixel(x, y, crimson)
				elif manhattan >= 6.4:
					img.set_pixel(x, y, amber)
				else:
					img.set_pixel(x, y, Color(0.22, 0.05, 0.08, 0.94))

	# Inner glowing siren/bell silhouette at center
	for y in range(9, 17):
		var t: float = float(y - 9) / 7.0
		var hw: int = 2 if y <= 11 else (3 if y <= 14 else 4)
		for x in range(16 - hw, 16 + hw):
			img.set_pixel(x, y, bright if (y <= 13 and x >= 14 and x <= 17) else amber)
	# Siren base bar + clapper dot
	for x in range(11, 21):
		img.set_pixel(x, 17, dark)
	img.set_pixel(15, 18, bright)
	img.set_pixel(16, 18, bright)

	# Corner accent notches (diagonal corners around the diamond)
	for n_pt in [
		Vector2i(5, 4), Vector2i(6, 4), Vector2i(5, 5),
		Vector2i(26, 4), Vector2i(25, 4), Vector2i(26, 5),
		Vector2i(5, 22), Vector2i(6, 22), Vector2i(5, 21),
		Vector2i(26, 22), Vector2i(25, 22), Vector2i(26, 21),
	]:
		img.set_pixel(n_pt.x, n_pt.y, amber)

	# Downward-pointing chevron at the bottom pointing to the alarm console (y: 26..30)
	for row in range(4):
		var yy: int = 26 + row
		var span: int = 3 - row
		for dx in range(-span, span + 1):
			var px: int = 15 + dx if dx <= 0 else 16 + dx
			if px >= 0 and px < w and yy < h:
				var is_outer: bool = (row == 0 or abs(dx) == span)
				img.set_pixel(px, yy, dark if is_outer else amber)
	img.set_pixel(15, 30, dark)
	img.set_pixel(16, 30, dark)

	_alarm_tex = ImageTexture.create_from_image(img)
	return _alarm_tex
