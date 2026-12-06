extends Node
## Autoload "UIKit": tema, font pixel (Pixel Life), kotak/tombol bergaya piksel, tata letak aset UI.
## Semua gambar UI = pixel art asli (grid kecil) yang ditampilkan NEAREST -> tajam.

var font: Font
var font_file: FontFile
var layout: Dictionary = {}
var sfx_players: Array[AudioStreamPlayer] = []
var sfx_cache: Dictionary = {}
var sfx_next: int = 0
var box_cache: Dictionary = {}
var mip_cache: Dictionary = {}
const PX: int = 3   # satu "piksel" kotak UI = 3 piksel layar
const BROWN: Color = Color("#43251D")
const CREAM: Color = Color("#F8F1EA")


func _ready() -> void:
	# huruf: Pixel Life (v8) untuk semua teks, huruf & angka
	font_file = load("res://assets/font/PixelLife.ttf") as FontFile
	font_file.antialiasing = TextServer.FONT_ANTIALIASING_NONE
	font_file.hinting = TextServer.HINTING_NONE
	font_file.subpixel_positioning = TextServer.SUBPIXEL_POSITIONING_DISABLED
	# v8: huruf tebal (bold) untuk semua teks
	var fv: FontVariation = FontVariation.new()
	fv.base_font = font_file
	fv.variation_embolden = 0.9
	font = fv
	# semua tombol (di mana pun) memakai animasi tekan yang sama
	get_tree().node_added.connect(_on_node_added)
	var j: JSON = load("res://assets/ui/tata_letak.json") as JSON
	if j != null:
		layout = j.data as Dictionary
	for i: int in range(6):
		var ap: AudioStreamPlayer = AudioStreamPlayer.new()
		add_child(ap)
		sfx_players.append(ap)


## Bunyi pendek: klik, ayun, tok, air, gali, tangkap (assets/suara/*.wav). Volume ikut pengaturan (bus Master).
func sfx(name: String, pitch: float = 1.0) -> void:
	if not sfx_cache.has(name):
		var path: String = "res://assets/suara/%s.wav" % name
		sfx_cache[name] = load(path) if ResourceLoader.exists(path) else null
	var st: AudioStream = sfx_cache[name] as AudioStream
	if st == null or sfx_players.is_empty():
		return
	var ap: AudioStreamPlayer = sfx_players[sfx_next]
	sfx_next = (sfx_next + 1) % sfx_players.size()
	ap.stream = st
	ap.pitch_scale = pitch * randf_range(0.95, 1.05)
	ap.play()


## Material tema untuk bingkai/panel: isi krem diganti warna tema pilihan.
func theme_material() -> ShaderMaterial:
	var m: ShaderMaterial = ShaderMaterial.new()
	m.shader = load("res://scripts/tema.gdshader") as Shader
	m.set_shader_parameter("target_color", Game.theme_color())
	return m


## Jarak aman dari tepi layar (poni/kamera & lengkung bingkai HP), dalam koordinat viewport.
func safe_margin(root: Control) -> Vector4:
	var vs: Vector2 = root.get_viewport_rect().size
	var ss: Vector2 = Vector2(DisplayServer.screen_get_size())
	var sa: Rect2i = DisplayServer.get_display_safe_area()
	var l: float = 44.0
	var r: float = 44.0
	var t: float = 14.0
	var b: float = 12.0
	if ss.x > 0 and sa.size.x > 0:
		var k: float = vs.x / ss.x
		l = maxf(l, sa.position.x * k + 18.0)
		r = maxf(r, (ss.x - sa.end.x) * k + 18.0)
		t = maxf(t, sa.position.y * k + 8.0)
		b = maxf(b, (ss.y - sa.end.y) * k + 8.0)
	return Vector4(l, t, r, b)


## TextureRect gambar UI (halus saat diperkecil)
func image(path: String, w: float, h: float = -1.0) -> TextureRect:
	var tr: TextureRect = TextureRect.new()
	tr.texture = load(path) as Texture2D
	tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	tr.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	if h < 0.0:
		var ts: Vector2 = tr.texture.get_size()
		h = w * ts.y / ts.x
	tr.size = Vector2(w, h)
	tr.custom_minimum_size = Vector2(w, h)
	tr.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return tr


## Bingkai kosong (bingkai_15 = 1.5:1, bingkai_11 = 1:1, bingkai_21 = 2:1) setinggi h (dibatasi lebar w_max).
## Hasil: [panel TextureRect, area isi Control]. Isi = bagian krem di dalam garis bingkai.
func frame(name: String, h: float, w_max: float = 99999.0) -> Array:
	var tex: Texture2D = load("res://assets/ui/%s.png" % name) as Texture2D
	var ratio: float = tex.get_size().x / tex.get_size().y
	if h * ratio > w_max:
		h = w_max / ratio
	return panel(Vector2(h * ratio, h))


## Panel kertas (desain baru) ukuran bebas: 9-slice, pita di pojok tetap utuh. Hasil: [panel, area isi].
const PANEL_MARGIN: Vector4 = Vector4(52, 48, 52, 48)   # kiri, atas, kanan, bawah (piksel gambar)


func panel(sz: Vector2, small: bool = false) -> Array:
	var p: NinePatchRect = NinePatchRect.new()
	p.texture = mip_tex("res://assets/ui/%s.png" % ("panel_kecil3" if small else "panel_besar3"))
	p.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	var m: Vector4 = PANEL_MARGIN
	p.patch_margin_left = int(m.x)
	p.patch_margin_top = int(m.y)
	p.patch_margin_right = int(m.z)
	p.patch_margin_bottom = int(m.w)
	p.size = sz
	p.mouse_filter = Control.MOUSE_FILTER_STOP
	var inner: Control = Control.new()
	inner.mouse_filter = Control.MOUSE_FILTER_IGNORE
	# jarak isi dari tepi kertas (gulungan di pojok) sama di keempat sisi
	var pad: Vector2 = Vector2(m.x * 1.25, m.y * 1.1)   # v8: isi tidak mepet bingkai
	inner.position = pad
	inner.size = sz - pad * 2.0
	p.add_child(inner)
	return [p, inner]


## Gaya tombol kertas (9-slice) untuk tab / pilihan / tombol kecil. selected = berwarna emas.
func kit_style(selected: bool, pressed: bool = false) -> StyleBoxTexture:
	var sb: StyleBoxTexture = StyleBoxTexture.new()
	sb.texture = mip_tex("res://assets/ui/tombol_kecil3.png")
	sb.texture_margin_left = 14
	sb.texture_margin_right = 14
	sb.texture_margin_top = 14
	sb.texture_margin_bottom = 14
	sb.content_margin_left = 16
	sb.content_margin_right = 16
	var c: Color = Color(1.0, 0.86, 0.45) if selected else Color.WHITE
	sb.modulate_color = c.darkened(0.12) if pressed else c
	return sb


func kit_button(text: String, sz: Vector2, fs: int = 18, selected: bool = false) -> Button:
	var b: Button = Button.new()
	b.text = text
	b.add_theme_font_override("font", font)
	b.add_theme_font_size_override("font_size", fs)
	for c: String in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color", "font_hover_pressed_color"]:
		b.add_theme_color_override(c, BROWN)
	b.add_theme_stylebox_override("normal", kit_style(selected))
	b.add_theme_stylebox_override("hover", kit_style(selected))
	b.add_theme_stylebox_override("pressed", kit_style(selected, true))
	b.add_theme_stylebox_override("hover_pressed", kit_style(selected, true))
	b.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	b.size = sz
	b.custom_minimum_size = sz
	# teks tidak pernah terpotong: huruf mengecil sampai muat
	var f: int = fs
	while f > 10 and font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, f).x > sz.x - 20.0:
		f -= 1
	b.add_theme_font_size_override("font_size", f)
	b.button_down.connect(func() -> void: sfx("klik"))
	return b


## Kotak barang (dari shortcut bar baru), 9-slice.
func slot_style(selected: bool = false) -> StyleBoxTexture:
	var sb: StyleBoxTexture = StyleBoxTexture.new()
	sb.texture = mip_tex("res://assets/ui/kotak3.png")
	sb.texture_margin_left = 12
	sb.texture_margin_right = 12
	sb.texture_margin_top = 12
	sb.texture_margin_bottom = 12
	if selected:
		sb.modulate_color = Color(1.0, 0.88, 0.5)
	return sb


## Tombol ikon kit baru (panah kiri/kanan, X, tong sampah, centang) ukuran kotak d.
func kit_icon(name: String, d: float) -> TextureButton:
	var b: TextureButton = icon_button_hq("res://assets/ui/%s.png" % name, d)
	b.custom_minimum_size = Vector2(d, d)
	b.size = Vector2(d, d)
	b.pivot_offset = b.size / 2.0
	return b


## Judul bingkai, rata tengah di atas area isi.
func frame_title(inner: Control, text: String, fs: int = 32) -> Label:
	var t: Label = pixel_label(text, fs, BROWN)
	t.position = Vector2(0, 6)
	t.size = Vector2(inner.size.x, fs + 10)
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	inner.add_child(t)
	return t


## Tombol tutup (X) pixel art di pojok kanan atas area isi bingkai (agak ke dalam, tidak menutupi hiasan bingkai).
func close_button(panel: Control, inner: Control, d: float = 46.0) -> TextureButton:
	var b: TextureButton = icon_button_hq("res://assets/ui/ikon_tutup3.png", d)
	b.custom_minimum_size = Vector2(d, d)
	b.size = Vector2(d, d)
	b.pivot_offset = b.size / 2.0
	b.position = Vector2(inner.position.x + inner.size.x - d - 4.0, inner.position.y + 2.0)
	panel.add_child(b)
	return b


## Jarak tombol pojok dari tepi area isi, agar tidak menutupi hiasan bunga/daun di pojok bingkai.
func corner_inset(panel: Control) -> float:
	return maxf(14.0, panel.size.x * 0.075)


## Tombol bulat pixel art (gambar <nama>.png & <nama>_tekan.png).
func round_button(name: String, d: float) -> TextureButton:
	var b: TextureButton = TextureButton.new()
	b.texture_normal = load("res://assets/ui/%s.png" % name) as Texture2D
	b.texture_pressed = load("res://assets/ui/%s_tekan.png" % name) as Texture2D
	b.ignore_texture_size = true
	b.stretch_mode = TextureButton.STRETCH_SCALE
	b.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	b.size = Vector2(d, d)
	b.custom_minimum_size = b.size
	b.button_down.connect(func() -> void: sfx("klik"))
	return b


## Tekstur dengan mipmap (aset resolusi tinggi yang tampil kecil: tetap halus, tidak berkedip). Disimpan sekali.
func mip_tex(path: String) -> Texture2D:
	if path == "":
		return null
	if not mip_cache.has(path):
		var t: Texture2D = load(path) as Texture2D
		if t == null:
			return null
		var img: Image = t.get_image()
		if img.is_compressed():
			img.decompress()
		img.generate_mipmaps()
		mip_cache[path] = ImageTexture.create_from_image(img)
	return mip_cache[path] as Texture2D


## Gambar resolusi tinggi (latar, logo, karakter starter): mipmap + filter halus.
func image_hq(path: String, w: float, h: float = -1.0) -> TextureRect:
	var tr: TextureRect = TextureRect.new()
	tr.texture = mip_tex(path)
	tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	tr.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	if h < 0.0:
		var ts: Vector2 = tr.texture.get_size()
		h = w * ts.y / ts.x
	tr.size = Vector2(w, h)
	tr.custom_minimum_size = tr.size
	tr.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return tr


## Latar menu (gambar terlampir) menutupi seluruh layar.
func menu_bg(vs: Vector2) -> TextureRect:
	var bg: TextureRect = TextureRect.new()
	bg.texture = mip_tex("res://assets/ui/latar_menu.png")
	bg.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	bg.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	bg.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	bg.position = Vector2.ZERO
	bg.size = vs
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return bg


## Tombol menu (desain kristal): panjang untuk menu, pendek untuk Confirm/Back.
func menu_button(text: String, w: float, long: bool = true, fs: int = 0) -> TextureButton:
	var b: TextureButton = TextureButton.new()
	b.texture_normal = mip_tex("res://assets/ui/%s.png" % ("tombol_panjang3" if long else "tombol_pendek3"))
	b.ignore_texture_size = true
	b.stretch_mode = TextureButton.STRETCH_SCALE
	b.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	var ts: Vector2 = b.texture_normal.get_size()
	b.size = Vector2(w, w * ts.y / ts.x)
	b.custom_minimum_size = b.size
	b.pivot_offset = b.size / 2.0
	var f0: int = fs if fs > 0 else int(b.size.y * 0.36)
	while f0 > 10 and font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, f0).x > b.size.x - 28.0:
		f0 -= 1
	var l: Label = pixel_label(text, f0, BROWN)
	l.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	b.add_child(l)
	b.button_down.connect(func() -> void: sfx("klik"))
	return b


## Bar (desain bar emas): kosong + isi yang dipotong sesuai nilai 0..1. Hasil: [akar Control, Callable set(v)].
func gold_bar(w: float, h: float = 0.0) -> Array:
	var root: Control = Control.new()
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var bg: TextureRect = image_hq("res://assets/ui/bar_kosong.png", w, h if h > 0.0 else -1.0)
	if h > 0.0:
		bg.stretch_mode = TextureRect.STRETCH_SCALE
	root.size = bg.size
	root.add_child(bg)
	var r: Array = (layout["bar"] as Dictionary)["isi"] as Array
	var clip: Control = Control.new()
	clip.clip_contents = true
	clip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	place(clip, bg.size, r)
	var full_w: float = clip.size.x
	root.add_child(clip)
	var fill: TextureRect = TextureRect.new()
	fill.texture = mip_tex("res://assets/ui/bar_isi.png")
	fill.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	fill.stretch_mode = TextureRect.STRETCH_SCALE
	fill.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	fill.size = clip.size
	fill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	clip.add_child(fill)
	var setter: Callable = func(v: float) -> void:
		clip.size.x = full_w * clampf(v, 0.0, 1.0)
	setter.call(0.0)
	return [root, setter]


## Tombol bergambar yang membal sedikit saat ditekan.
func icon_button(path: String, w: float) -> TextureButton:
	var b: TextureButton = TextureButton.new()
	b.texture_normal = load(path) as Texture2D
	b.ignore_texture_size = true
	b.stretch_mode = TextureButton.STRETCH_KEEP_ASPECT_CENTERED
	b.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	var ts: Vector2 = b.texture_normal.get_size()
	b.size = Vector2(w, w * ts.y / ts.x)
	b.custom_minimum_size = b.size
	b.pivot_offset = b.size / 2.0
	b.button_down.connect(func() -> void: sfx("klik"))
	return b


## Seperti icon_button, untuk gambar ikon besar (diperkecil halus dengan mipmap).
func icon_button_hq(path: String, w: float) -> TextureButton:
	var b: TextureButton = icon_button(path, w)
	b.texture_normal = mip_tex(path)
	b.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	return b


## Tombol pil oranye dengan teks pixel.
func pill_button(text: String, w: float = 240.0) -> TextureButton:
	return menu_button(text, w, false)


func pixel_label(text: String, size: int, color: Color = BROWN, outline: int = 0, outline_color: Color = Color(0, 0, 0, 0)) -> Label:
	var l: Label = Label.new()
	l.text = text
	l.add_theme_font_override("font", font)
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	l.add_theme_constant_override("outline_size", outline)
	l.add_theme_color_override("font_outline_color", outline_color)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l


## Teks tepat di tengah kotaknya (vertikal): kalau tinggi baris font melebihi kotak, label diperbesar
## sama rata ke atas & bawah (bukan hanya ke bawah), lalu digeser sesuai metrik font agar huruf/angka pas di tengah.
func center_v(l: Label, box_pos: Vector2, box_size: Vector2) -> void:
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var fs: int = l.get_theme_font_size("font_size")
	var f: Font = l.get_theme_font("font")
	var lh: float = f.get_ascent(fs) + f.get_descent(fs)
	var h: float = maxf(box_size.y, lh + 2.0)
	# pusat visual huruf kapital/angka (tinggi 0.66 em) vs pusat baris
	var shift: float = (f.get_ascent(fs) - f.get_descent(fs) - 0.6875 * fs) / 2.0
	l.size = Vector2(box_size.x, h)
	l.position = Vector2(box_pos.x, box_pos.y + (box_size.y - h) / 2.0 - shift)


## Kotak relatif (pecahan 0..1 dari ukuran induk) -> posisi & ukuran
func place(c: Control, parent_size: Vector2, r: Array) -> void:
	c.position = Vector2(float(r[0]) * parent_size.x, float(r[1]) * parent_size.y)
	c.size = Vector2((float(r[2]) - float(r[0])) * parent_size.x, (float(r[3]) - float(r[1])) * parent_size.y)


## Kotak/tombol bergaya piksel: garis tepi 1 piksel, sudut terpotong, sorot atas-kiri & bayang bawah-kanan.
## (r diabaikan; tetap ada agar pemanggil lama cocok). Dibuat sekali per warna lalu disimpan.
func box(bg: Color, border: Color, bw: int = 2, r: int = 8) -> StyleBox:
	var key: String = "%s|%s" % [bg.to_html(), border.to_html()]
	if box_cache.has(key):
		return box_cache[key] as StyleBox
	var n: int = 8
	var img: Image = Image.create(n * PX, n * PX, false, Image.FORMAT_RGBA8)
	for y: int in range(n):
		for x: int in range(n):
			var c: Color = bg
			var edge: bool = x == 0 or y == 0 or x == n - 1 or y == n - 1
			if (x == 0 or x == n - 1) and (y == 0 or y == n - 1):
				c = Color(0, 0, 0, 0)
			elif edge:
				c = border
			elif x == 1 and y == 1 or x == n - 2 and y == n - 2 or x == 1 and y == n - 2 or x == n - 2 and y == 1:
				c = border if bw > 2 else bg
			elif y == 1 or x == 1:
				c = Color(bg.lightened(0.22), bg.a)
			elif y == n - 2 or x == n - 2:
				c = Color(bg.darkened(0.14), bg.a)
			img.fill_rect(Rect2i(x * PX, y * PX, PX, PX), c)
	var sb: StyleBoxTexture = StyleBoxTexture.new()
	sb.texture = ImageTexture.create_from_image(img)
	sb.set_texture_margin_all(3 * PX)
	sb.set_content_margin_all(10)
	box_cache[key] = sb
	return sb


func theme() -> Theme:
	var t: Theme = Theme.new()
	t.default_font = font
	t.default_font_size = 26
	t.set_stylebox("normal", "Button", box(Color("#4A4650"), Color("#B5B0A6")))
	t.set_stylebox("hover", "Button", box(Color("#6B6670"), Color("#D8D3C4")))
	t.set_stylebox("pressed", "Button", box(Color("#2B2730"), Color("#D8D3C4")))
	t.set_stylebox("focus", "Button", StyleBoxEmpty.new())
	for c: String in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
		t.set_color(c, "Button", Color("#F8F1EA"))
	t.set_color("font_color", "Label", Color("#F8F1EA"))
	t.set_color("font_outline_color", "Label", Color("#2B2730"))
	t.set_constant("outline_size", "Label", 6)
	return t


func label(text: String, size: int = 24) -> Label:
	var l: Label = Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", size)
	return l


func button(text: String, w: float = 0.0, h: float = 60.0) -> Button:
	var b: Button = Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(w, h)
	return b


## Nama versi build, mis. "7.0.0.build.26" (diisi otomatis oleh GitHub Actions).
func version() -> String:
	var j: JSON = load("res://data/version.json") as JSON
	if j != null and j.data is Dictionary:
		return "Version " + str((j.data as Dictionary).get("versi", "?"))
	return "Version ?"


func version_label() -> Label:
	var l: Label = label(version(), 18)
	l.anchor_left = 1.0
	l.anchor_right = 1.0
	l.offset_left = -360
	l.offset_right = -14
	l.offset_top = 10
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	l.modulate.a = 0.8
	return l


# ---------------- animasi tekan yang seragam untuk semua tombol ----------------
func _on_node_added(n: Node) -> void:
	if n is BaseButton and not n.has_meta("press_anim"):
		var b: BaseButton = n as BaseButton
		b.set_meta("press_anim", true)
		b.button_down.connect(_press_down.bind(b))
		b.button_up.connect(_press_up.bind(b))


func _press_tween(b: BaseButton) -> Tween:
	if b.has_meta("press_tw"):
		var old: Tween = b.get_meta("press_tw") as Tween
		if old != null and old.is_valid():
			old.kill()
	b.pivot_offset = b.size / 2.0
	var tw: Tween = b.create_tween()
	b.set_meta("press_tw", tw)
	return tw


## Ditekan: mengecil sedikit.
func _press_down(b: BaseButton) -> void:
	if not is_instance_valid(b) or not b.is_inside_tree():
		return
	var tw: Tween = _press_tween(b)
	tw.tween_property(b, "scale", Vector2(0.9, 0.9), 0.06).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)


## Dilepas: memantul sedikit lalu kembali ke ukuran normal.
func _press_up(b: BaseButton) -> void:
	if not is_instance_valid(b) or not b.is_inside_tree():
		return
	var tw: Tween = _press_tween(b)
	tw.tween_property(b, "scale", Vector2(1.06, 1.06), 0.08).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	tw.tween_property(b, "scale", Vector2.ONE, 0.1).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)


## Pilihan aktif: naik-turun pelan terus-menerus (semua halaman pilihan sama). Yang tidak dipilih diam normal.
func select_anim(c: Control, on: bool) -> void:
	if not c.has_meta("base_y"):
		c.set_meta("base_y", c.position.y)
	var by: float = float(c.get_meta("base_y"))
	if c.has_meta("sel_tw"):
		var old: Tween = c.get_meta("sel_tw") as Tween
		if old != null and old.is_valid():
			old.kill()
		c.remove_meta("sel_tw")
	if not on:
		c.position.y = by
		return
	var tw: Tween = c.create_tween().set_loops()
	c.set_meta("sel_tw", tw)
	tw.tween_property(c, "position:y", by - 6.0, 0.45).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	tw.tween_property(c, "position:y", by, 0.45).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)


## Efek barang terpilih yang SAMA di semua kotak (shortcut, bag, shop, dll):
## bingkai emas bercahaya yang berdenyut lembut + ikon melompat kecil & sedikit membesar. Aman dipanggil berulang.
func item_fx(holder: Control, icon: Control, on: bool) -> void:
	if holder == null:
		return
	if bool(holder.get_meta("fx_on", false)) == on and (not on or holder.has_meta("fx_tw")):
		return
	holder.set_meta("fx_on", on)
	for k: String in ["fx_tw", "fx_tw2"]:
		if holder.has_meta(k):
			var old: Tween = holder.get_meta(k) as Tween
			if old != null and old.is_valid():
				old.kill()
			holder.remove_meta(k)
	var glow: Panel = holder.get_node_or_null("SelGlow") as Panel
	if glow == null:
		glow = Panel.new()
		glow.name = "SelGlow"
		glow.add_theme_stylebox_override("panel", box(Color(1.0, 0.85, 0.35, 0.18), Color("#FFD65A"), 3))
		glow.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		glow.offset_left = -2
		glow.offset_top = -2
		glow.offset_right = 2
		glow.offset_bottom = 2
		glow.mouse_filter = Control.MOUSE_FILTER_IGNORE
		holder.add_child(glow)
		holder.move_child(glow, 0)
	if icon != null and not icon.has_meta("fx_base"):
		icon.set_meta("fx_base", icon.position)
	if not on:
		glow.visible = false
		if icon != null:
			icon.position = icon.get_meta("fx_base") as Vector2
			icon.scale = Vector2.ONE
		return
	glow.visible = true
	glow.modulate.a = 1.0
	var tw: Tween = holder.create_tween().set_loops()
	tw.tween_property(glow, "modulate:a", 0.45, 0.5).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	tw.tween_property(glow, "modulate:a", 1.0, 0.5).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	holder.set_meta("fx_tw", tw)
	if icon != null:
		var base: Vector2 = icon.get_meta("fx_base") as Vector2
		icon.pivot_offset = icon.size / 2.0
		# lompatan kecil saat dipilih, lalu mengapung naik-turun pelan
		var t2: Tween = holder.create_tween()
		t2.tween_property(icon, "scale", Vector2(1.14, 1.14), 0.09).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		t2.tween_property(icon, "scale", Vector2(1.06, 1.06), 0.12)
		t2.tween_callback(func() -> void:
			if not is_instance_valid(icon):
				return
			var fl: Tween = holder.create_tween().set_loops()
			fl.tween_property(icon, "position:y", base.y - 3.0, 0.5).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
			fl.tween_property(icon, "position:y", base.y, 0.5).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
			holder.set_meta("fx_tw2", fl))


## Panel gambar (bingkai konfirmasi / papan slot) dengan area isi. Hasil: [panel, isi].
func art_panel(name: String, w: float, inner: Array) -> Array:
	var p: TextureRect = image_hq("res://assets/ui/%s.png" % name, w)
	p.mouse_filter = Control.MOUSE_FILTER_STOP
	var c: Control = Control.new()
	place(c, p.size, inner)
	p.add_child(c)
	return [p, c]


## Kotak konfirmasi (kit baru): pesan + tombol centang / silang. Hasil: lapisan penutup (hapus = tutup).
func confirm(parent: Control, msg: String, on_yes: Callable, on_no: Callable = Callable()) -> ColorRect:
	var vs: Vector2 = parent.get_viewport_rect().size
	var cover: ColorRect = ColorRect.new()
	cover.color = Color(0.05, 0.05, 0.08, 0.5)
	cover.position = Vector2.ZERO
	cover.size = vs
	cover.mouse_filter = Control.MOUSE_FILTER_STOP
	parent.add_child(cover)
	var w: float = minf(vs.x * 0.5, 560.0)
	var fr: Array = panel(Vector2(w, w * 301.0 / 479.0), true)
	var p: NinePatchRect = fr[0] as NinePatchRect
	var inner: Control = fr[1] as Control
	p.position = ((vs - p.size) / 2.0).round()
	cover.add_child(p)
	var bh: float = minf(54.0, inner.size.y * 0.3)
	var bw: float = bh * 157.0 / 59.0
	var q: Label = pixel_label(msg, 24, BROWN)
	q.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	q.position = Vector2(16, 0)
	q.size = Vector2(inner.size.x - 32.0, inner.size.y - bh - 6.0)
	q.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	q.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	inner.add_child(q)
	var yes: TextureButton = icon_button_hq("res://assets/ui/tombol_ya3.png", bw)
	var no: TextureButton = icon_button_hq("res://assets/ui/tombol_tidak3.png", bw)
	yes.position = Vector2(inner.size.x / 2.0 - bw - 20.0, inner.size.y - bh - 6.0)
	no.position = Vector2(inner.size.x / 2.0 + 20.0, inner.size.y - bh - 6.0)
	yes.name = "Yes"
	no.name = "No"
	for pair: Array in [[yes, "Yes"], [no, "No"]]:
		var bl: Label = pixel_label(str(pair[1]), int(bh * 0.42), CREAM, 4, Color("#43251D"))
		bl.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		bl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		bl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		(pair[0] as Control).add_child(bl)
	yes.pressed.connect(func() -> void:
		cover.queue_free()
		on_yes.call())
	no.pressed.connect(func() -> void:
		cover.queue_free()
		if on_no.is_valid():
			on_no.call())
	inner.add_child(yes)
	inner.add_child(no)
	return cover


## Huruf label mengecil sampai teks muat di ukurannya (tidak terpotong). Label autowrap: muat tinggi.
func fit(l: Label, min_size: int = 11) -> void:
	var f: int = l.get_theme_font_size("font_size")
	var w: float = maxf(l.size.x, 1.0)
	if l.autowrap_mode == TextServer.AUTOWRAP_OFF:
		while f > min_size and font.get_string_size(l.text, HORIZONTAL_ALIGNMENT_LEFT, -1, f).x > w:
			f -= 1
	else:
		while f > min_size and font.get_multiline_string_size(l.text, HORIZONTAL_ALIGNMENT_LEFT, w, f).y > l.size.y:
			f -= 1
	l.add_theme_font_size_override("font_size", f)
	l.clip_text = false
