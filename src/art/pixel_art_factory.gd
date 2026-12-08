class_name PixelArtFactory
extends RefCounted

# Paleta oficial Eastward x Signalis x Santa Áurea
const BG_ABYSS := Color("#07090e")
const TILE_DARK := Color("#1b2232")
const TILE_LIGHT := Color("#263044")
const TILE_LINE := Color("#121722")
const TILE_FLOOR_OUTER := Color("#12151f")
const WALL_TOP := Color("#343b4f")
const WALL_LEFT := Color("#1e202b")
const WALL_RIGHT := Color("#141720")
const WALL_MORTAR := Color("#272d3d")
const CARPET := Color("#5a1f28")
const CARPET_HI := Color("#7d2d38")
const CARPET_GOLD := Color("#8a683a")
const WOOD_TOP := Color("#734f3d")
const WOOD_LEFT := Color("#4a3228")
const WOOD_RIGHT := Color("#2e1e18")
const TUNGSTEN := Color("#ffaa52")
const MIRIAM_COAT := Color("#3e4c5e")
const MIRIAM_COAT_DARK := Color("#283240")
const MIRIAM_SCARF := Color("#b84a39")
const MIRIAM_SCARF_HI := Color("#d46652")
const MIRIAM_HAIR := Color("#1b171c")
const MIRIAM_SKIN := Color("#e0b89c")
const MIRIAM_BOOTS := Color("#141821")
const ANOMALY_CORE := Color("#8f2433")
const ANOMALY_DARK := Color("#241118")
const ANOMALY_EYE := Color("#ff4d4d")
const UI_CYAN := Color("#66d9b8")
const UI_AMBER := Color("#e8a838")
const UI_CRIMSON := Color("#d93848")


static func _new_img(w: int, h: int) -> Image:
	var img := Image.create(w, h, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	return img


static func _px(img: Image, x: int, y: int, col: Color) -> void:
	if x >= 0 and y >= 0 and x < img.get_width() and y < img.get_height():
		img.set_pixel(x, y, col)


static func _rect(img: Image, x: int, y: int, w: int, h: int, col: Color) -> void:
	for py in range(y, y + h):
		for px in range(x, x + w):
			_px(img, px, py, col)


static func _tex(img: Image) -> ImageTexture:
	return ImageTexture.create_from_image(img)


static func _point_in_iso_diamond(dx: int, dy: int) -> bool:
	# Losango 32x16 centrado em (16, 8)
	return absf(float(dx) - 15.5) / 16.0 + absf(float(dy) - 7.5) / 8.0 <= 1.0


static func make_iso_tile(variant: String, gx: int, gy: int) -> ImageTexture:
	var img := _new_img(32, 16)
	var checker: bool = (gx + gy) % 2 == 0
	var hash_v: int = abs((gx * 73856093) ^ (gy * 19349663))

	var base_col: Color
	if variant == "carpet":
		base_col = CARPET if checker else CARPET_HI
	elif variant == "wall_floor":
		base_col = TILE_FLOOR_OUTER
	else:
		base_col = TILE_DARK if checker else TILE_LIGHT

	for y in range(16):
		for x in range(32):
			if not _point_in_iso_diamond(x, y):
				continue
			var border: bool = not _point_in_iso_diamond(x - 1, y) or not _point_in_iso_diamond(x + 1, y) or not _point_in_iso_diamond(x, y - 1) or not _point_in_iso_diamond(x, y + 1)
			var col: Color = base_col
			if border:
				col = TILE_LINE
			elif variant == "carpet":
				# Fio dourado gasto nas bordas do tapete
				if y == 4 or y == 11:
					if (x + gx) % 3 == 0:
						col = CARPET_GOLD.darkened(0.25)
				elif ((x * 5 + y * 7 + hash_v) % 19) == 0:
					col = base_col.darkened(0.18)
			elif variant == "floor":
				# Dithering sutil + rachaduras de ladrilho antigo
				if ((x + y * 3 + hash_v) % 17) == 0:
					col = base_col.darkened(0.12)
				elif (hash_v % 5 == 0) and (x >= 12 and x <= 18 and y == 7 + (x % 2)):
					col = TILE_LINE.lightened(0.08)
				elif ((x + y) % 11 == 0) and (hash_v % 3 == 0):
					col = base_col.lightened(0.06)
			_px(img, x, y, col)

	return _tex(img)


static func make_iso_prism(height_px: int, top_col: Color, left_col: Color, right_col: Color, detail: String = "") -> ImageTexture:
	var h_total: int = 17 + height_px
	var img := _new_img(32, h_total)
	var base_y0: int = height_px

	# Sombra suave na base
	for y in range(16):
		for x in range(32):
			if _point_in_iso_diamond(x, y):
				_px(img, x, base_y0 + y, Color(0.02, 0.03, 0.05, 0.55))

	# Faces verticais (esquerda e direita)
	for x in range(32):
		var col_top_y: int = int(round(8.0 + absf(float(x) - 15.5) * 0.5))
		var is_left: bool = x < 16
		var face_col: Color = left_col if is_left else right_col
		for dh in range(height_px):
			var py: int = col_top_y + height_px - dh
			var c: Color = face_col
			# Bevel superior/rodapé inferior
			if dh == height_px - 1:
				c = face_col.lightened(0.18)
			elif dh == 0 or dh == 1:
				c = face_col.darkened(0.24)
			elif detail == "wall":
				if dh == 4 and (x % 4 != 0):
					c = WALL_MORTAR
				elif (dh == 10 or dh == 16) and ((x + dh) % 5 == 0):
					c = face_col.darkened(0.14)
			elif detail == "counter":
				if dh == height_px - 2:
					c = WOOD_TOP
				elif (x % 6 == 0) and dh > 2:
					c = face_col.darkened(0.16)
			elif detail == "door_locked":
				if dh >= 5 and dh <= 14 and x >= 11 and x <= 14:
					c = Color("#241712")
				if dh == 9 and x == 14:
					c = UI_CRIMSON
			_px(img, x, py, c)

	# Topo isométrico
	for y in range(16):
		for x in range(32):
			if not _point_in_iso_diamond(x, y):
				continue
			var border: bool = not _point_in_iso_diamond(x - 1, y) or not _point_in_iso_diamond(x + 1, y) or not _point_in_iso_diamond(x, y - 1) or not _point_in_iso_diamond(x, y + 1)
			var c: Color = top_col
			if border:
				c = top_col.darkened(0.28) if y >= 8 else top_col.lightened(0.15)
			elif detail == "wall" and ((x + y) % 7 == 0):
				c = top_col.darkened(0.08)
			elif detail == "counter" and (y == 7 or y == 8):
				c = top_col.lightened(0.08)
			_px(img, x, y, c)

	# Indicador extra em objetos especiais
	if detail == "med_cabinet":
		_rect(img, 14, base_y0 - 4, 2, 5, UI_CYAN)
		_rect(img, 13, base_y0 - 2, 4, 1, UI_CYAN)
	elif detail == "key_desk":
		_rect(img, 14, 5, 4, 2, UI_AMBER)
	elif detail == "ammo_crate":
		_rect(img, 14, 5, 4, 2, TUNGSTEN)

	return _tex(img)


static func make_door_open_tile() -> ImageTexture:
	var img := _new_img(32, 16)
	for y in range(16):
		for x in range(32):
			if _point_in_iso_diamond(x, y):
				var border: bool = not _point_in_iso_diamond(x - 1, y) or not _point_in_iso_diamond(x + 1, y) or not _point_in_iso_diamond(x, y - 1) or not _point_in_iso_diamond(x, y + 1)
				_px(img, x, y, UI_CYAN if border else Color("#24423f"))
	return _tex(img)


static func make_tape_world_tex() -> ImageTexture:
	var img := _new_img(12, 8)
	_rect(img, 1, 1, 10, 6, Color("#181e29"))
	_rect(img, 2, 2, 8, 2, UI_AMBER)
	_px(img, 4, 5, Color("#0a0d12"))
	_px(img, 7, 5, Color("#0a0d12"))
	return _tex(img)


static func make_lamp_tex() -> ImageTexture:
	var img := _new_img(13, 34)
	# Fio do teto
	_rect(img, 6, 0, 1, 26, Color("#242c3d"))
	# Cúpula metálica
	_rect(img, 2, 26, 9, 2, Color("#485266"))
	_rect(img, 1, 28, 11, 2, Color("#343c4d"))
	# Lâmpada tungstênio
	_rect(img, 4, 30, 5, 3, TUNGSTEN)
	_rect(img, 5, 31, 3, 2, Color("#fff2cc"))
	return _tex(img)


static func make_miriam_frames() -> Dictionary:
	# Gera poses direcionais (down, up, left, right) x step (-1, 0, 1) x hit_flash
	var frames: Dictionary = {}
	for dir_name in ["down", "up", "left", "right"]:
		for step in [-1, 0, 1]:
			for flash in [false, true]:
				var key := "%s_%d_%s" % [dir_name, step, "f" if flash else "n"]
				frames[key] = _draw_miriam_frame(dir_name, step, flash)
	return frames


static func _draw_miriam_frame(dir_name: String, step: int, hit_flash: bool) -> ImageTexture:
	var img := _new_img(24, 32)
	var cx: int = 12
	var by: int = 29
	var bob: int = 1 if step != 0 else 0

	# Sombra de contato na base
	_rect(img, cx - 5, by - 1, 10, 3, Color(0.02, 0.03, 0.05, 0.72))

	# Botas com passada
	var l_dy: int = -1 if step > 0 else 0
	var r_dy: int = -1 if step < 0 else 0
	_rect(img, cx - 3, by - 5 + l_dy, 2, 5, MIRIAM_BOOTS)
	_rect(img, cx + 1, by - 5 + r_dy, 2, 5, MIRIAM_BOOTS)

	# Casaco longo (silhueta marcante Eastward/Signalis)
	var coat_dark: Color = UI_CRIMSON if hit_flash else MIRIAM_COAT_DARK
	var coat_main: Color = Color("#ff8d96") if hit_flash else MIRIAM_COAT
	_rect(img, cx - 5, by - 16 + bob, 10, 11, coat_dark)
	_rect(img, cx - 4, by - 17 + bob, 8, 9, coat_main)
	# Lapela / sombra lateral
	if dir_name == "left":
		_rect(img, cx - 5, by - 15 + bob, 2, 8, coat_dark)
	elif dir_name == "right":
		_rect(img, cx + 3, by - 15 + bob, 2, 8, coat_dark)

	# Cachecol carmesim-terracota (ponto focal quente)
	_rect(img, cx - 4, by - 18 + bob, 8, 3, MIRIAM_SCARF)
	_rect(img, cx - 3, by - 18 + bob, 4, 1, MIRIAM_SCARF_HI)
	if dir_name != "up":
		_rect(img, cx - 5, by - 16 + bob, 2, 4, MIRIAM_SCARF)

	# Cabeça & cabelo
	_rect(img, cx - 4, by - 25 + bob, 8, 7, MIRIAM_HAIR)
	if dir_name == "down":
		_rect(img, cx - 2, by - 22 + bob, 5, 4, MIRIAM_SKIN)
		_rect(img, cx - 3, by - 24 + bob, 6, 2, MIRIAM_HAIR)
		_px(img, cx - 1, by - 21 + bob, Color("#1b1f2a"))
		_px(img, cx + 1, by - 21 + bob, Color("#1b1f2a"))
	elif dir_name == "left":
		_rect(img, cx - 4, by - 22 + bob, 4, 4, MIRIAM_SKIN)
		_rect(img, cx - 4, by - 24 + bob, 6, 2, MIRIAM_HAIR)
		_px(img, cx - 3, by - 21 + bob, Color("#1b1f2a"))
	elif dir_name == "right":
		_rect(img, cx, by - 22 + bob, 4, 4, MIRIAM_SKIN)
		_rect(img, cx - 2, by - 24 + bob, 6, 2, MIRIAM_HAIR)
		_px(img, cx + 2, by - 21 + bob, Color("#1b1f2a"))
	else:
		# Costas (up)
		_rect(img, cx - 3, by - 24 + bob, 6, 6, MIRIAM_HAIR)
		_rect(img, cx - 2, by - 23 + bob, 4, 1, Color("#302833"))

	return _tex(img)


static func make_anomaly_frames() -> Dictionary:
	var body_normal := _draw_anomaly_body(false)
	var body_flash := _draw_anomaly_body(true)
	var eye := _new_img(26, 34)
	_rect(eye, 11, 10, 4, 2, ANOMALY_EYE)
	_rect(eye, 12, 10, 2, 1, Color("#ffd4d4"))
	return {
		"normal": body_normal,
		"flash": body_flash,
		"eye": _tex(eye),
	}


static func _draw_anomaly_body(hit_flash: bool) -> ImageTexture:
	var img := _new_img(26, 34)
	var cx: int = 13
	var by: int = 31

	_rect(img, cx - 7, by - 1, 14, 3, Color(0.04, 0.01, 0.03, 0.78))
	var dark_col: Color = Color.WHITE if hit_flash else ANOMALY_DARK
	var core_col: Color = UI_AMBER if hit_flash else ANOMALY_CORE

	# Silhueta clínica distorcida / alongada
	_rect(img, cx - 5, by - 24, 10, 22, dark_col)
	_rect(img, cx - 3, by - 22, 6, 15, core_col)
	# Braços pendentes assimétricos
	_rect(img, cx - 7, by - 18, 2, 11, dark_col)
	_rect(img, cx - 6, by - 17, 1, 8, core_col)
	_rect(img, cx + 5, by - 17, 2, 10, dark_col)
	_rect(img, cx + 4, by - 15, 1, 7, core_col)
	# Cabeça deslocada
	_rect(img, cx - 4, by - 28, 8, 5, dark_col)
	_rect(img, cx - 2, by - 26, 4, 3, core_col)
	return _tex(img)


static func make_item_icon(template_id: String, rotated: bool = false) -> ImageTexture:
	# Desenha em escala limpa (28px por célula) para o inventário 6x4 e ficha de exame
	var bw: int = 1
	var bh: int = 1
	match template_id:
		"revolver_38":
			bw = 2
			bh = 2
		"gravador_fita":
			bw = 2
			bh = 1
		"kit_medico":
			bw = 1
			bh = 2
		_:
			bw = 1
			bh = 1

	var w: int = (bh if rotated else bw) * 28
	var h: int = (bw if rotated else bh) * 28
	var img := _new_img(w, h)
	var cx: int = w / 2
	var cy: int = h / 2

	match template_id:
		"revolver_38":
			if not rotated:
				# Cano e tambor metálico
				_rect(img, cx - 16, cy - 10, 32, 6, Color("#7a869c"))
				_rect(img, cx - 16, cy - 10, 32, 2, Color("#a3b0c7"))
				_rect(img, cx - 7, cy - 4, 12, 10, Color("#566175"))
				_rect(img, cx - 4, cy - 2, 6, 6, Color("#3a4352"))
				# Cabo de madeira
				_rect(img, cx - 14, cy + 4, 8, 13, Color("#5c3b2c"))
				_rect(img, cx - 13, cy + 5, 4, 10, Color("#7a4f3b"))
			else:
				_rect(img, cx - 10, cy - 16, 6, 32, Color("#7a869c"))
				_rect(img, cx - 10, cy - 16, 2, 32, Color("#a3b0c7"))
				_rect(img, cx - 4, cy - 7, 10, 12, Color("#566175"))
				_rect(img, cx + 4, cy - 14, 13, 8, Color("#5c3b2c"))
		"gravador_fita":
			if not rotated:
				_rect(img, cx - 20, cy - 9, 40, 18, Color("#2b3547"))
				_rect(img, cx - 19, cy - 8, 38, 2, Color("#44526b"))
				_rect(img, cx - 6, cy - 4, 12, 8, UI_AMBER)
				_rect(img, cx - 3, cy - 2, 6, 4, Color("#111622"))
				_rect(img, cx + 10, cy - 4, 6, 6, Color("#1b2230"))
			else:
				_rect(img, cx - 9, cy - 20, 18, 40, Color("#2b3547"))
				_rect(img, cx - 8, cy - 19, 2, 38, Color("#44526b"))
				_rect(img, cx - 4, cy - 6, 8, 12, UI_AMBER)
				_rect(img, cx - 2, cy - 3, 4, 6, Color("#111622"))
		"lanterna":
			_rect(img, cx - 9, cy - 4, 12, 8, Color("#3e4a5e"))
			_rect(img, cx - 8, cy - 3, 10, 2, Color("#637491"))
			_rect(img, cx + 3, cy - 6, 5, 12, Color("#7a869c"))
			_rect(img, cx + 7, cy - 4, 2, 8, UI_AMBER)
		"kit_medico":
			if not rotated:
				_rect(img, cx - 8, cy - 18, 16, 36, Color("#cdd6e3"))
				_rect(img, cx - 7, cy - 17, 14, 2, Color("#ffffff"))
				_rect(img, cx - 5, cy - 1, 10, 2, UI_CRIMSON)
				_rect(img, cx - 1, cy - 5, 2, 10, UI_CRIMSON)
			else:
				_rect(img, cx - 18, cy - 8, 36, 16, Color("#cdd6e3"))
				_rect(img, cx - 17, cy - 7, 34, 2, Color("#ffffff"))
				_rect(img, cx - 5, cy - 1, 10, 2, UI_CRIMSON)
				_rect(img, cx - 1, cy - 5, 2, 10, UI_CRIMSON)
		"municao_38":
			_rect(img, cx - 9, cy - 9, 18, 18, Color("#3a4533"))
			_rect(img, cx - 8, cy - 8, 16, 2, Color("#57664c"))
			for ox in [-5, -1, 3]:
				_rect(img, cx + ox, cy - 4, 3, 9, UI_AMBER)
				_rect(img, cx + ox, cy - 6, 3, 2, Color("#997a54"))
		"fita_01":
			_rect(img, cx - 10, cy - 7, 20, 14, Color("#242c3d"))
			_rect(img, cx - 8, cy - 5, 16, 5, UI_AMBER)
			_rect(img, cx - 5, cy + 2, 3, 3, Color("#0b0e14"))
			_rect(img, cx + 2, cy + 2, 3, 3, Color("#0b0e14"))
		"chave_ala_oeste":
			_rect(img, cx - 9, cy - 5, 7, 7, UI_AMBER)
			_rect(img, cx - 7, cy - 3, 3, 3, Color("#182030"))
			_rect(img, cx - 2, cy - 2, 11, 2, UI_AMBER)
			_rect(img, cx + 5, cy, 2, 4, UI_AMBER)
			_rect(img, cx + 2, cy, 2, 3, UI_AMBER)

	return _tex(img)


static func make_radial_light_tex(size: int = 128) -> ImageTexture:
	var img := _new_img(size, size)
	var half: float = float(size) * 0.5
	for y in range(size):
		for x in range(size):
			var dx: float = (float(x) + 0.5 - half) / half
			var dy: float = (float(y) + 0.5 - half) / half
			var d: float = sqrt(dx * dx + dy * dy)
			var a: float = clampf(1.0 - d, 0.0, 1.0)
			a = pow(a, 1.8)
			_px(img, x, y, Color(1.0, 1.0, 1.0, a))
	return _tex(img)


static func make_flashlight_cone_tex(size: int = 384, half_angle_rad: float = 0.44) -> ImageTexture:
	# Cone direcionado para +X a partir do centro (size/2, size/2) para PointLight2D girar por rotation
	var img := _new_img(size, size)
	var half: float = float(size) * 0.5
	var max_r: float = half - 4.0
	for y in range(size):
		for x in range(size):
			var dx: float = float(x) + 0.5 - half
			var dy: float = float(y) + 0.5 - half
			var r: float = sqrt(dx * dx + dy * dy)
			if r > max_r:
				continue
			if r < 6.0:
				_px(img, x, y, Color(1.0, 1.0, 1.0, 0.92))
				continue
			var ang: float = absf(atan2(dy, dx))
			if ang > half_angle_rad + 0.08:
				continue
			var ang_falloff: float = clampf(1.0 - maxf(0.0, ang - half_angle_rad * 0.65) / (half_angle_rad * 0.35 + 0.08), 0.0, 1.0)
			var dist_falloff: float = clampf(1.0 - r / max_r, 0.0, 1.0)
			var alpha: float = pow(dist_falloff, 1.25) * pow(ang_falloff, 1.4)
			_px(img, x, y, Color(1.0, 1.0, 1.0, alpha))
	return _tex(img)
