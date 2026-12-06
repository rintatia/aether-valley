extends CanvasLayer
## HUD permainan: status bar (siang/malam), setting + buku (kiri atas), shortcut bar + peta + tas (bawah),
## popup tas (5x5, 10 halaman), peta, buku, setting. Semua tombol bisa ditekan.

const STATUS_W: float = 600.0   # v8: status bar ringkas
const BAR_W: float = 780.0     # shortcut 15 slot (+ tas & tong sampah)
const ICON_SET: float = 64.0   # semua ikon HUD muat dalam kotak yang sama
const ICON_BIG: float = 64.0
const GAP: float = 14.0
const LV_H: float = 6.0        # bar level merah tipis di bawah layar

var world: Node2D
var root: Control
var status: Control
var st_day: TextureRect
var st_night: TextureRect
var lb_date: Label
var lb_clock: Label
var lb_coin: Label
var lb_crystal: Label
var badge: TextureRect          # roda musim (diputar ke musim sekarang)
var badge_now: String = ""
var badge_q: Array[TextureRect] = []
var badge_tw: Tween
var coin_cells: Array[Label] = []
var crystal_cells: Array[Label] = []
var btn_short: TextureButton
var bar_shown: bool = false
var lv_fill: ColorRect
var lb_lv_num: Label
var btn_set: TextureButton
var btn_book: TextureButton
var bar: Control
var btn_map: TextureButton
var btn_bag: TextureButton
var slot_nodes: Array[Dictionary] = []
var toast: Label
var toast_tw: Tween
var fade: ColorRect
var modal: Control
var modal_open: bool = false
var bag_page: int = 0
var bag_slots: Array[Dictionary] = []
var bag_page_label: Label
var bag_dots: Control
var bag_title: Label             # nama + jumlah barang terpilih (pengganti tulisan "Bag")
var last_minute: int = -1
var lv_box: Control
var lb_level: Label
var lb_xp: Label
var lv_set: Callable
var last_xp: int = -1
var notice_wait: float = 0.0
var btn_shop: TextureButton
var btn_build: TextureButton
# Build mode
var build_panel: Control
var build_tab: String = "Buildings"
var build_page: int = 0
var build_hint: Label
var build_done: TextureButton
var sel_panel: Control
# Shop & Buku
var shop_tab: String = "Buildings"
var shop_page: int = 0
var shop_sel: String = ""
var book_tab: String = "Crops"
var book_page: int = 0
const BUILD_TABS: Array[String] = ["Buildings", "Houses", "Fences", "Decor", "Nature", "Animals"]
const SHOP_TABS: Array[String] = ["Buildings", "Houses", "Fences", "Decor", "Nature", "Seeds", "Animals", "Sell"]
const BOOK_TABS: Array[String] = ["Crops", "Seeds", "Animals", "Products", "Buildings", "Houses", "Fences", "Decor", "Nature", "Tools", "Recipes"]


func _ready() -> void:
	layer = 5
	root = Control.new()
	root.theme = UIKit.theme()
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root)
	_build_status()
	_build_level()
	_build_left()
	_build_bottom()
	_build_build_ui()
	toast = UIKit.pixel_label("", 24, UIKit.CREAM, 6, Color("#2B2730"))
	toast.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	toast.modulate.a = 0.0
	root.add_child(toast)
	fade = ColorRect.new()
	fade.color = Color("#2B2730")
	fade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	fade.modulate.a = 0.0
	root.add_child(fade)
	get_viewport().size_changed.connect(_layout)
	Game.bag_changed.connect(_refresh_items)
	_layout()
	_refresh_items()
	_refresh_status(true)


# ---------------- tata letak (ikut ukuran layar & jarak aman bingkai HP) ----------------
## Kiri atas: status. Kanan atas: setting, buku di kirinya, shop di bawah setting, build di bawah shop.
## Kiri bawah: peta, tombol shortcut di kanannya. Kanan bawah: tas. Shortcut bar muncul di tengah bawah.
func _layout() -> void:
	var vs: Vector2 = root.get_viewport_rect().size
	var m: Vector4 = UIKit.safe_margin(root)
	# jarak tepi kiri = kanan (simetris), ikut sisi yang punya poni/lengkung paling besar
	# v8: jarak dari tepi layar sama di keempat sisi (tidak mepet border)
	var side: float = maxf(32.0, maxf(m.x, m.z) + 12.0)
	var top: float = maxf(24.0, m.y + 12.0)
	var lx: float = side
	var rx: float = vs.x - side
	status.position = Vector2(lx, top)
	var row_y: float = top + (status.size.y - ICON_SET) / 2.0      # ikon atas sejajar tengah status bar
	btn_set.position = Vector2(rx - ICON_SET, row_y)
	btn_book.position = Vector2(btn_set.position.x - GAP - ICON_SET, row_y)
	btn_shop.position = Vector2(btn_set.position.x, row_y + ICON_SET + GAP)
	btn_build.position = Vector2(btn_set.position.x, btn_shop.position.y + ICON_SET + GAP)
	if build_panel != null:
		build_panel.position = Vector2((vs.x - build_panel.size.x) / 2.0, vs.y - m.w - build_panel.size.y)
		build_hint.position = Vector2(0, m.y + 6.0)
		build_hint.size = Vector2(vs.x, 30)
		build_done.position = Vector2(vs.x - side - build_done.size.x, build_panel.position.y - build_done.size.y - 8.0)
		sel_panel.position = Vector2((vs.x - sel_panel.size.x) / 2.0, m.y + 40.0)
	# baris bawah: semua ikon dasar sejajar, jarak bawah = jarak atas
	var by: float = vs.y - LV_H - maxf(top, m.w + 12.0)
	# ikon bawah sejajar tengah shortcut bar; bar tepat di tengah layar
	var bar_cy: float = by - bar.size.y / 2.0
	btn_map.position = Vector2(lx, bar_cy - ICON_BIG / 2.0)
	btn_short.position = Vector2(lx + ICON_BIG + GAP, bar_cy - ICON_BIG / 2.0)
	btn_bag.position = Vector2(rx - ICON_BIG, bar_cy - ICON_BIG / 2.0)
	bar.position = Vector2(round((vs.x - bar.size.x) / 2.0), by - bar.size.y)
	# sisi kanan cerminan sisi kiri: Book+Setting sejajar lebar Map+Shortcut
	lv_box.position = Vector2(0, vs.y - LV_H)
	lv_box.size = Vector2(vs.x, LV_H)
	lb_level.position = Vector2(lx + 4.0, top + status.size.y + 2.0)
	toast.position = Vector2(0, m.y + 150.0)
	toast.size = Vector2(vs.x, 40)
	fade.position = Vector2.ZERO
	fade.size = vs
	if modal != null:
		modal.size = vs


## Ikon HUD: semua muat di kotak yang sama (S x S), gambar di tengah.
func _icon(path: String, hq: bool, s: float) -> TextureButton:
	var b: TextureButton = UIKit.icon_button_hq(path, s) if hq else UIKit.icon_button(path, s)
	b.custom_minimum_size = Vector2(s, s)
	b.size = Vector2(s, s)
	b.pivot_offset = b.size / 2.0
	return b


# ---------------- status bar (kiri atas): roda musim, tanggal, jam, koin 7 kotak, kristal 5 kotak ----------------
func _build_status() -> void:
	status = Control.new()
	status.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(status)
	st_day = UIKit.image_hq("res://assets/ui/status3.png", STATUS_W)
	status.add_child(st_day)
	status.size = st_day.size
	var L: Dictionary = UIKit.layout["status3"] as Dictionary
	var sz: Vector2 = st_day.size
	badge = UIKit.image_hq("res://assets/ui/roda3.png", 10.0)
	badge.custom_minimum_size = Vector2.ZERO
	UIKit.place(badge, sz, L["roda"] as Array)
	badge.pivot_offset = badge.size / 2.0
	status.add_child(badge)
	# roda tidak berputar: kuadran musim sekarang menyala (berdenyut lembut), kuadran lain redup
	for i: int in range(4):
		var q: TextureRect = UIKit.image_hq("res://assets/ui/roda3_q%d.png" % i, 10.0)
		q.custom_minimum_size = Vector2.ZERO
		UIKit.place(q, sz, L["roda"] as Array)
		q.visible = false
		status.add_child(q)
		badge_q.append(q)
	var fl: TextureRect = UIKit.image_hq("res://assets/ui/status3_bunga.png", 10.0)
	fl.custom_minimum_size = Vector2.ZERO
	UIKit.place(fl, sz, L["bunga"] as Array)
	status.add_child(fl)
	lb_lv_num = _field_label(L["lv"] as Array, sz, 18, HORIZONTAL_ALIGNMENT_CENTER)
	lb_date = _field_label(L["tanggal"] as Array, sz, 18, HORIZONTAL_ALIGNMENT_CENTER)
	lb_clock = _field_label(L["jam"] as Array, sz, 20, HORIZONTAL_ALIGNMENT_CENTER)
	for r: Variant in L["koin"] as Array:
		coin_cells.append(_field_label(r as Array, sz, 17, HORIZONTAL_ALIGNMENT_CENTER))
	for r: Variant in L["kristal"] as Array:
		crystal_cells.append(_field_label(r as Array, sz, 17, HORIZONTAL_ALIGNMENT_CENTER))
	# teks lengkap (tidak tampil) untuk pemeriksaan
	lb_coin = UIKit.pixel_label("", 10, UIKit.BROWN)
	lb_coin.visible = false
	status.add_child(lb_coin)
	lb_crystal = UIKit.pixel_label("", 10, UIKit.BROWN)
	lb_crystal.visible = false
	status.add_child(lb_crystal)


func _field_label(r: Array, sz: Vector2, fs: int, align: HorizontalAlignment) -> Label:
	var l: Label = UIKit.pixel_label("", fs, UIKit.BROWN)
	UIKit.place(l, sz, r)
	l.set_meta("box", [l.position, l.size])
	l.add_theme_font_size_override("font_size", int(l.size.y * 0.72))
	UIKit.center_v(l, l.position, l.size)
	l.horizontal_alignment = align
	l.clip_text = false
	status.add_child(l)
	return l


## Angka diisi rata kanan, satu digit per kotak.
func _fill_cells(cells: Array[Label], v: int) -> void:
	var t: String = str(v)
	var n: int = cells.size()
	for i: int in range(n):
		var k: int = i - (n - t.length())
		cells[i].text = t[k] if k >= 0 and k < t.length() else ""


## Roda musim: kuadran musim sekarang menyala.


func _refresh_status(force: bool = false) -> void:
	var mi: int = int(Game.minute)
	if mi == last_minute and not force:
		return
	last_minute = mi
	lb_date.text = Game.date_text()
	lb_clock.text = Game.clock_text()
	for fl: Label in [lb_date, lb_clock]:
		var bx: Array = fl.get_meta("box") as Array
		fl.size = bx[1] as Vector2
		fl.position = bx[0] as Vector2
		fl.add_theme_font_size_override("font_size", int((bx[1] as Vector2).y * 0.72))
		UIKit.fit(fl, 9)
		UIKit.center_v(fl, bx[0] as Vector2, bx[1] as Vector2)
	var c: int = clampi(Game.coins, 0, Game.MAX_COINS)
	var k: int = clampi(Game.crystals, 0, Game.MAX_CRYSTALS)
	lb_coin.text = str(c)
	lb_crystal.text = str(k)
	_fill_cells(coin_cells, c)
	_fill_cells(crystal_cells, k)
	var sn: String = Game.season_name().to_lower()
	if sn != badge_now:
		var first: bool = badge_now == ""
		badge_now = sn
		var idx: int = Game.season_index()
		for i: int in range(badge_q.size()):
			badge_q[i].visible = i == idx
		if badge_tw != null and badge_tw.is_valid():
			badge_tw.kill()
		var q: TextureRect = badge_q[idx]
		q.modulate.a = 0.0 if not first else 1.0
		badge_tw = q.create_tween()
		if not first:
			badge_tw.tween_property(q, "modulate:a", 1.0, 0.6)
		badge_tw.tween_callback(func() -> void:
			var lp: Tween = q.create_tween().set_loops()
			lp.tween_property(q, "modulate:a", 0.7, 0.9).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
			lp.tween_property(q, "modulate:a", 1.0, 0.9).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
			badge_tw = lp)


# ---------------- level pemain: bar merah tipis di bawah layar ----------------
func _build_level() -> void:
	lv_box = ColorRect.new()
	(lv_box as ColorRect).color = Color(0.17, 0.08, 0.08, 0.75)
	lv_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(lv_box)
	lv_fill = ColorRect.new()
	lv_fill.color = Color("#E0393E")
	lv_fill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	lv_box.add_child(lv_fill)
	lv_set = func(v: float) -> void:
		lv_fill.position = Vector2(0, 1)
		lv_fill.size = Vector2(lv_box.size.x * clampf(v, 0.0, 1.0), LV_H - 1.0)
	lv_box.resized.connect(func() -> void: last_xp = -1)
	lb_level = UIKit.pixel_label("Lv 1", 15, UIKit.CREAM, 4, Color("#43251D"))
	lb_level.visible = false     # level tampil di kotak "Lv." pada status bar
	lb_level.size = Vector2(80, 18)
	root.add_child(lb_level)
	lb_xp = UIKit.pixel_label("", 13, UIKit.CREAM, 4, Color("#43251D"))
	lb_xp.visible = false
	root.add_child(lb_xp)


func _refresh_level() -> void:
	var key: int = Game.level * 100000 + Game.xp
	if key == last_xp:
		return
	last_xp = key
	lb_level.text = "Lv %d" % Game.level
	lb_lv_num.text = str(Game.level)
	var need: int = Game.exp_need(Game.level)
	lv_set.call(float(Game.xp) / float(need))
	lb_xp.text = "%d / %d EXP" % [Game.xp, need]


## Tempat tidur: tanya dulu sebelum tidur sampai pagi.
func ask_sleep() -> void:
	if modal_open:
		return
	modal_open = true
	UIKit.confirm(root, "Go to sleep until morning?", func() -> void:
		modal_open = false
		world.call("sleep"), func() -> void: modal_open = false)


# ---------------- kanan atas: setting, buku, shop, build ----------------
func _build_left() -> void:
	btn_set = _icon("res://assets/ui/ikon_setting3.png", true, ICON_SET)
	btn_set.pressed.connect(func() -> void: open_popup("setting"))
	root.add_child(btn_set)
	btn_book = _icon("res://assets/ui/ikon_buku3.png", true, ICON_SET)
	btn_book.pressed.connect(func() -> void: open_popup("buku"))
	root.add_child(btn_book)
	btn_shop = _icon("res://assets/ui/ikon_toko3.png", true, ICON_SET)
	btn_shop.pressed.connect(func() -> void: open_popup("toko"))
	root.add_child(btn_shop)
	btn_build = _icon("res://assets/ui/ikon_build3.png", true, ICON_SET)
	btn_build.pressed.connect(func() -> void: world.get("farm").call("set_build_mode", true))
	root.add_child(btn_build)


# ---------------- bawah: peta + tombol shortcut (kiri), tas (kanan), shortcut bar (tengah, buka/tutup) ----------------
func _build_bottom() -> void:
	bar = UIKit.image_hq("res://assets/ui/bar_shortcut3.png", BAR_W)
	bar.mouse_filter = Control.MOUSE_FILTER_PASS
	root.add_child(bar)
	var L: Dictionary = UIKit.layout["shortcut3"] as Dictionary
	var i: int = 0
	for rv: Variant in L["slot"] as Array:
		slot_nodes.append(_make_slot(bar, bar.size, rv as Array, i))
		i += 1
	var trash_hit: Button = _hit_button(bar, L["sampah"] as Array)
	trash_hit.pressed.connect(func() -> void:
		if Game.selected_slot < 0 or (Game.bag[Game.selected_slot] as Dictionary).is_empty():
			show_toast("Select an item first")
			return
		open_popup("tas")
		_bag_ask_delete())
	bar.visible = false
	btn_map = _icon("res://assets/ui/ikon_peta3.png", true, ICON_BIG)
	btn_map.pressed.connect(func() -> void: open_popup("peta"))
	root.add_child(btn_map)
	btn_short = _icon("res://assets/ui/ikon_shortcut3.png", true, ICON_BIG)
	btn_short.pressed.connect(toggle_bar)
	root.add_child(btn_short)
	btn_bag = _icon("res://assets/ui/ikon_tas3.png", true, ICON_BIG)
	btn_bag.pressed.connect(func() -> void: open_popup("tas"))
	root.add_child(btn_bag)


## Tombol shortcut: tampilkan / sembunyikan shortcut bar (muncul dari bawah).
func toggle_bar() -> void:
	bar_shown = not bar_shown
	var vs: Vector2 = root.get_viewport_rect().size
	_layout()
	var y1: float = bar.position.y
	if bar_shown:
		bar.visible = true
		bar.position.y = vs.y
		bar.modulate.a = 0.0
		var tw: Tween = bar.create_tween().set_parallel(true)
		tw.tween_property(bar, "position:y", y1, 0.2).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		tw.tween_property(bar, "modulate:a", 1.0, 0.15)
	else:
		var tw2: Tween = bar.create_tween().set_parallel(true)
		tw2.tween_property(bar, "position:y", vs.y, 0.16).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
		tw2.tween_property(bar, "modulate:a", 0.0, 0.16)
		tw2.chain().tween_callback(func() -> void:
			if not bar_shown:
				bar.visible = false
				bar.position.y = y1)


func _hit_button(parent: Control, r: Array) -> Button:
	var b: Button = Button.new()
	b.flat = true
	for st: String in ["normal", "hover", "pressed", "focus", "disabled"]:
		b.add_theme_stylebox_override(st, StyleBoxEmpty.new())
	UIKit.place(b, parent.size, r)
	parent.add_child(b)
	return b


## Satu kotak item (dipakai di shortcut & tas): ikon + jumlah + sorot pilihan. Bisa ditekan.
func _make_slot(parent: Control, psize: Vector2, r: Array, index: int) -> Dictionary:
	var b: Button = Button.new()
	b.flat = true
	for st: String in ["normal", "hover", "pressed", "focus", "disabled"]:
		b.add_theme_stylebox_override(st, StyleBoxEmpty.new())
	UIKit.place(b, psize, r)
	parent.add_child(b)
	var hl: Panel = Panel.new()
	hl.add_theme_stylebox_override("panel", UIKit.box(Color(1, 0.93, 0.6, 0.22), Color("#FFD65A"), 2))
	hl.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	hl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hl.visible = false
	b.add_child(hl)
	var ic: TextureRect = TextureRect.new()
	ic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	ic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	ic.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	ic.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	ic.offset_left = 4
	ic.offset_top = 4
	ic.offset_right = -4
	ic.offset_bottom = -4
	ic.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_child(ic)
	var n: Label = UIKit.pixel_label("", 16, UIKit.CREAM, 4, Color("#43251D"))
	n.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	n.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	n.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
	n.offset_right = -3
	n.offset_bottom = 1
	b.add_child(n)
	var slot: Dictionary = {"btn": b, "icon": ic, "count": n, "hl": hl, "index": index}
	b.pressed.connect(func() -> void: _slot_pressed(slot))
	return slot


func _slot_pressed(slot: Dictionary) -> void:
	var idx: int = int(slot["index"])
	UIKit.sfx("klik")
	# memilih barang tidak memunculkan nama di layar; nama + jumlah hanya tampil di judul Bag
	Game.selected_slot = -1 if Game.selected_slot == idx else idx
	_refresh_items()


## Judul popup Bag = nama barang terpilih (+ jumlah). Kosong bila belum ada yang dipilih.
func _bag_title_text() -> String:
	var idx: int = Game.selected_slot
	if idx < 0 or idx >= Game.bag.size() or (Game.bag[idx] as Dictionary).is_empty():
		return ""
	var it: Dictionary = Game.bag[idx] as Dictionary
	var nm: String = str((Game.ITEMS[str(it["id"])] as Dictionary)["nama"])
	return nm if int(it["n"]) <= 1 else "%s  x%d" % [nm, int(it["n"])]


func _fill_slot(slot: Dictionary) -> void:
	var idx: int = int(slot["index"])
	var s: Dictionary = Game.bag[idx] as Dictionary
	var ic: TextureRect = slot["icon"] as TextureRect
	var n: Label = slot["count"] as Label
	if s.is_empty():
		ic.texture = null
		n.text = ""
	else:
		ic.texture = Game.item_icon(str(s["id"]))
		n.text = str(int(s["n"])) if int(s["n"]) > 1 else ""
	UIKit.item_fx(slot["btn"] as Control, ic, idx == Game.selected_slot and not s.is_empty())


func _refresh_items() -> void:
	for s: Dictionary in slot_nodes:
		_fill_slot(s)
	for s: Dictionary in bag_slots:
		_fill_slot(s)
	if bag_title != null and is_instance_valid(bag_title):
		bag_title.text = _bag_title_text()


# ---------------- popup ----------------
func open_popup(kind: String) -> void:
	close_popup()
	modal_open = true
	modal = Control.new()
	modal.size = root.get_viewport_rect().size
	modal.mouse_filter = Control.MOUSE_FILTER_STOP
	root.add_child(modal)
	root.move_child(modal, fade.get_index())
	root.move_child(toast, fade.get_index())   # pesan singkat tetap terlihat di atas popup
	var dim: ColorRect = ColorRect.new()
	dim.color = Color(0.08, 0.06, 0.05, 0.55)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	modal.add_child(dim)
	dim.gui_input.connect(func(e: InputEvent) -> void:
		if e is InputEventMouseButton and (e as InputEventMouseButton).pressed:
			close_popup())
	match kind:
		"tas":
			_popup_bag()
		"peta":
			_popup_map()
		"buku":
			_popup_book()
		"setting":
			_popup_settings()
		"toko":
			_popup_shop()
	modal.modulate.a = 0.0
	var mtw: Tween = create_tween()
	mtw.tween_property(modal, "modulate:a", 1.0, 0.12)


func close_popup() -> void:
	if modal != null:
		modal.queue_free()
		modal = null
	bag_slots.clear()
	modal_open = false


## Bingkai popup di tengah layar + judul + tombol X. Hasil: [panel, area isi].
func _frame(name: String, h_max: float, title: String) -> Array:
	var vs: Vector2 = root.get_viewport_rect().size
	var fr: Array = UIKit.frame(name, minf(h_max, vs.y - 40.0), vs.x - 60.0)
	var p: Control = fr[0] as Control
	var inner: Control = fr[1] as Control
	p.position = ((vs - p.size) / 2.0).round()
	modal.add_child(p)
	UIKit.frame_title(inner, title, 32)
	UIKit.close_button(p, inner).pressed.connect(close_popup)
	return fr


func _blank_panel(title: String) -> Array:
	return _frame("bingkai_15", 600.0, title)


func _popup_bag() -> void:
	var fr: Array = _frame("bingkai_11", 640.0, "")
	var inner: Control = fr[1] as Control
	bag_title = inner.get_child(0) as Label
	var top: float = 60.0
	var nav_h: float = 40.0
	var dots_h: float = 16.0
	var side: float = 18.0
	var gap: float = 12.0
	# kotak mengisi seluruh area isi bingkai (lebar & tinggi), tanpa sisa ruang kosong
	var cw: float = (inner.size.x - side * 2.0 - gap * 4.0) / 5.0
	var chh: float = (inner.size.y - top - nav_h - dots_h - 22.0 - gap * 4.0) / 5.0
	var gx: float = side
	var slot_bg: StyleBox = UIKit.slot_style()
	for ri: int in range(5):
		for ci: int in range(5):
			var x: float = gx + ci * (cw + gap)
			var y: float = top + ri * (chh + gap)
			var bgp: Panel = Panel.new()
			bgp.add_theme_stylebox_override("panel", slot_bg)
			bgp.position = Vector2(x, y)
			bgp.size = Vector2(cw, chh)
			bgp.mouse_filter = Control.MOUSE_FILTER_IGNORE
			inner.add_child(bgp)
			var r: Array = [x / inner.size.x, y / inner.size.y, (x + cw) / inner.size.x, (y + chh) / inner.size.y]
			bag_slots.append(_make_slot(inner, inner.size, r, 0))
	var grid_end: float = top + chh * 5.0 + gap * 4.0
	bag_dots = Control.new()
	bag_dots.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bag_dots.position = Vector2(0, grid_end + 6.0)
	bag_dots.size = Vector2(inner.size.x, dots_h)
	bag_dots.draw.connect(func() -> void:
		var step: float = 20.0
		var x0: float = (inner.size.x - step * (Game.BAG_PAGES - 1)) / 2.0
		for k: int in range(Game.BAG_PAGES):
			var c: Vector2 = Vector2(x0 + step * k, dots_h / 2.0)
			bag_dots.draw_circle(c, 6.0, Color("#43251D"))
			bag_dots.draw_circle(c, 4.5, Color("#FFD65A") if k == bag_page else Color("#F8F1EA")))
	inner.add_child(bag_dots)
	var ny: float = grid_end + 6.0 + dots_h + 6.0
	# navigasi di tengah, simetris: <  Page 1 / 10  >
	var lw: float = 190.0
	bag_page_label = UIKit.pixel_label("", 22, UIKit.BROWN)
	bag_page_label.position = Vector2((inner.size.x - lw) / 2.0, ny)
	bag_page_label.size = Vector2(lw, nav_h)
	bag_page_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	bag_page_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	inner.add_child(bag_page_label)
	var lb: BaseButton = _nav_button("<", nav_h)
	lb.position = Vector2(bag_page_label.position.x - lb.size.x - 10.0, ny)
	lb.pressed.connect(func() -> void: _bag_turn(-1))
	inner.add_child(lb)
	var rb: BaseButton = _nav_button(">", nav_h)
	rb.position = Vector2(bag_page_label.position.x + lw + 10.0, ny)
	rb.pressed.connect(func() -> void: _bag_turn(1))
	inner.add_child(rb)
	# tombol hapus (tempat sampah) di kiri atas = cermin tombol X di kanan atas
	# tombol hapus (pixel art) di kiri atas, cermin tombol X; agak ke dalam agar tidak menutupi hiasan bingkai
	var tb: TextureButton = UIKit.kit_icon("ikon_sampah3", 44.0)
	tb.position = Vector2(4.0, 2.0)
	tb.pressed.connect(_bag_ask_delete)
	inner.add_child(tb)
	_bag_show()


## Hapus barang di slot terpilih: minta konfirmasi dulu.
func _bag_ask_delete() -> void:
	var idx: int = Game.selected_slot
	if idx < 0 or (Game.bag[idx] as Dictionary).is_empty():
		show_toast("Select an item first")
		return
	var it: Dictionary = Game.bag[idx] as Dictionary
	var nm: String = str((Game.ITEMS[str(it["id"])] as Dictionary)["nama"])
	UIKit.confirm(modal if modal != null else root, "Delete %s%s?" % [nm, (" x%d" % int(it["n"])) if int(it["n"]) > 1 else ""], func() -> void: bag_delete(idx))


func bag_delete(idx: int) -> void:
	var it: Dictionary = Game.bag[idx] as Dictionary
	if it.is_empty():
		return
	var nm: String = str((Game.ITEMS[str(it["id"])] as Dictionary)["nama"])
	Game.bag[idx] = {}
	Game.bag_changed.emit()
	show_toast("%s deleted" % nm)


func _bag_turn(d: int) -> void:
	bag_page = (bag_page + d + Game.BAG_PAGES) % Game.BAG_PAGES
	_bag_show()


func _bag_show() -> void:
	for i: int in range(bag_slots.size()):
		bag_slots[i]["index"] = bag_page * Game.BAG_PER_PAGE + i
	bag_page_label.text = "Page %d / %d" % [bag_page + 1, Game.BAG_PAGES]
	bag_dots.queue_redraw()
	_refresh_items()


func _popup_map() -> void:
	var pi: Array = _blank_panel(str(world.get("map_title")))
	var inner: Control = pi[1] as Control
	var mid: String = str(world.get("map_id"))
	var img: TextureRect = UIKit.image("res://assets/lanskap/%s/peta_kecil.png" % mid, inner.size.x - 60.0, inner.size.y - 100.0)
	img.position = Vector2(30, 56)
	inner.add_child(img)
	var marker: Control = Control.new()
	marker.mouse_filter = Control.MOUSE_FILTER_IGNORE
	marker.size = img.size
	img.add_child(marker)
	var ws: Vector2 = Vector2(float(int(world.get("mw")) * 32), float(int(world.get("mh")) * 32))
	marker.draw.connect(func() -> void:
		var ts: Vector2 = img.texture.get_size()
		var sc: float = minf(img.size.x / ts.x, img.size.y / ts.y)
		var off: Vector2 = (img.size - ts * sc) / 2.0
		var pp: Vector2 = (world.get("player") as Node2D).position / ws * ts * sc + off
		marker.draw_circle(pp, 9.0, Color("#F8F1EA"))
		marker.draw_circle(pp, 6.0, Color("#D8574F")))
	var hint: Label = UIKit.pixel_label("You are here", 20, UIKit.BROWN)
	hint.position = Vector2(0, inner.size.y - 38)
	hint.size = Vector2(inner.size.x, 30)
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	inner.add_child(hint)


# ---------------- lain-lain ----------------
func show_toast(t: String) -> void:
	toast.text = t
	if toast_tw != null:
		toast_tw.kill()
	toast.modulate.a = 1.0
	toast_tw = create_tween()
	toast_tw.tween_interval(1.5)
	toast_tw.tween_property(toast, "modulate:a", 0.0, 0.4)


func _process(delta: float) -> void:
	_refresh_status()
	_refresh_level()
	# pemberitahuan (naik level, tanaman mati, ternak lapar...) tampil bergiliran
	notice_wait -= delta
	if notice_wait <= 0.0 and not Game.notices.is_empty():
		show_toast(Game.notices.pop_front())
		notice_wait = 2.2


# ================= umum: angka, tombol tab, harga =================
func fmt(n: int) -> String:
	var s: String = str(absi(n))
	var out: String = ""
	while s.length() > 3:
		out = "," + s.substr(s.length() - 3) + out
		s = s.substr(0, s.length() - 3)
	return ("-" if n < 0 else "") + s + out


func _icon_rect(tex: Texture2D, sz: Vector2) -> TextureRect:
	var t: TextureRect = TextureRect.new()
	t.texture = tex
	t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	t.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	t.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	t.mouse_filter = Control.MOUSE_FILTER_IGNORE
	t.size = sz
	return t


func _ids_in(cat: String) -> Array[String]:
	var out: Array[String] = []
	for k: String in Game.ITEMS.keys():
		if str((Game.ITEMS[k] as Dictionary).get("kategori", "")) == cat:
			out.append(k)
	if cat == "Nature":
		var order: Dictionary = {"Spring": 0, "Summer": 1, "Autumn": 2, "Winter": 3}
		out.sort_custom(func(a: String, b: String) -> bool:
			return int(order.get(str(Game.item(a).get("musim", "")), 4)) < int(order.get(str(Game.item(b).get("musim", "")), 4)))
	return out


# ================= Build mode =================
func on_map_changed() -> void:
	if btn_build != null:
		btn_build.visible = str(world.get("map_id")) == "ladang"


func on_build_mode(on: bool) -> void:
	for c: Control in [btn_map, btn_bag, btn_set, btn_book, btn_shop, btn_build, btn_short]:
		c.visible = not on
	bar.visible = bar_shown and not on
	if not on:
		on_map_changed()
	build_panel.visible = on
	build_hint.visible = on
	build_done.visible = on
	sel_panel.visible = false
	if on:
		refresh_build_panel()
	_layout()


func over_build_panel(pos: Vector2) -> bool:
	return build_panel.visible and build_panel.get_global_rect().grow(6.0).has_point(pos)


## Barang yang bisa dipasang di tas untuk satu kategori: [[id, jumlah]].
func _owned(cat: String) -> Array:
	var out: Array = []
	var seen: Dictionary = {}
	for sv: Variant in Game.bag:
		var d: Dictionary = sv as Dictionary
		if d.is_empty():
			continue
		var id: String = str(d["id"])
		if not Game.is_placeable(id) or str(Game.item(id).get("kategori", "")) != cat or seen.has(id):
			continue
		seen[id] = true
		out.append([id, Game.count(id)])
	return out


# ================= Shop =================
# ================= Buku: ensiklopedia + resep =================


func _reopen(kind: String) -> void:
	open_popup(kind)
	modal.modulate.a = 1.0


# ================= simpan =================
func _last_saved_text() -> String:
	if Game.last_saved_unix <= 0:
		return "Not saved yet - auto-saves every minute"
	var dt: Dictionary = Time.get_datetime_dict_from_unix_time(Game.last_saved_unix + int(Time.get_time_zone_from_system().get("bias", 0)) * 60)
	return "Last saved %02d:%02d - auto-saves every minute" % [int(dt["hour"]), int(dt["minute"])]


## Penanda kecil "Saved" di bawah status bar setiap simpan otomatis.
var saved_mark: Label


func flash_saved(ok: bool) -> void:
	if saved_mark == null:
		saved_mark = UIKit.pixel_label("", 18, UIKit.CREAM, 5, Color("#2B2730"))
		saved_mark.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		root.add_child(saved_mark)
	saved_mark.text = "Saved" if ok else "Save failed"
	saved_mark.position = Vector2(status.position.x, status.position.y + status.size.y + 2.0)
	saved_mark.size = Vector2(status.size.x - 10.0, 24)
	saved_mark.modulate.a = 1.0
	var tw: Tween = create_tween()
	tw.tween_interval(1.4)
	tw.tween_property(saved_mark, "modulate:a", 0.0, 0.6)


func _nav_button(txt: String, d: float) -> BaseButton:
	if txt == "<" or txt == ">":
		var a: TextureButton = UIKit.kit_icon("ikon_kiri3" if txt == "<" else "ikon_kanan3", d)
		return a
	return UIKit.kit_button(txt, Vector2(d * 1.6, d), int(d * 0.5))


func _tab_button(txt: String, on: bool, h: float, fs: int = 18) -> Button:
	return UIKit.kit_button(txt, Vector2(h * 3.0, h), fs, on)


## Baris tab: semua tombol sama lebar, pas di baris & di tengah (simetris). Huruf mengecil bila teks panjang.
func _tab_row(parent: Control, tabs: Array, current: String, pos: Vector2, w: float, h: float, fs: int, on_pick: Callable) -> Control:
	var gap: float = 12.0
	var n: int = tabs.size()
	var tw: float = minf(150.0, (w - gap * (n - 1)) / n)
	var row: Control = Control.new()
	row.position = pos
	row.size = Vector2(w, h)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(row)
	var x0: float = (w - (tw * n + gap * (n - 1))) / 2.0
	var i: int = 0
	for t: Variant in tabs:
		var txt: String = str(t)
		var f: int = fs
		while f > 10 and UIKit.font.get_string_size(txt, HORIZONTAL_ALIGNMENT_LEFT, -1, f).x > tw - 18.0:
			f -= 1
		var b: Button = UIKit.kit_button(txt, Vector2(tw, h), f, txt == current)
		b.position = Vector2(x0 + i * (tw + gap), 0)
		b.pressed.connect(func() -> void: on_pick.call(txt))
		row.add_child(b)
		i += 1
	return row


# ================= Setting (bingkai 6:4) =================
func _popup_settings() -> void:
	var vs: Vector2 = root.get_viewport_rect().size
	var w: float = minf(vs.x - 60.0, minf(820.0, (vs.y - 24.0) * 1.5))
	var fr: Array = UIKit.panel(Vector2(w, w * 4.0 / 6.0))
	var p: NinePatchRect = fr[0] as NinePatchRect
	var inner: Control = fr[1] as Control
	p.position = ((vs - p.size) / 2.0).round()
	modal.add_child(p)
	UIKit.frame_title(inner, "Settings", 28)
	UIKit.close_button(p, inner, 44.0).pressed.connect(close_popup)
	var lx: float = 18.0
	var cx: float = inner.size.x * 0.30
	var cw: float = inner.size.x - cx - 14.0
	var bottom_h: float = 52.0
	var rows: int = 7
	var y: float = 44.0
	# baris dibagi rata di ruang yang ada (tanpa sisa kosong di bawah)
	var step: float = (inner.size.y - y - bottom_h - 30.0) / rows
	var rh: float = minf(40.0, step - 12.0)
	var fs: int = int(rh * 0.48)
	# 1. Volume
	_setting_label(inner, "Volume", lx, y, rh)
	var minus: BaseButton = _nav_button("<", rh)
	minus.position = Vector2(cx, y)
	inner.add_child(minus)
	var plus: BaseButton = _nav_button(">", rh)
	plus.position = Vector2(cx + cw - rh, y)
	inner.add_child(plus)
	var vol_bg: Panel = Panel.new()
	vol_bg.add_theme_stylebox_override("panel", UIKit.slot_style())
	vol_bg.position = Vector2(cx + rh + 10.0, y + 2.0)
	vol_bg.size = Vector2(cw - rh * 2.0 - 20.0, rh - 4.0)
	vol_bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	inner.add_child(vol_bg)
	var vol_fill: ColorRect = ColorRect.new()
	vol_fill.color = Color("#E9A23B")
	vol_fill.position = Vector2(7, 7)
	vol_fill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vol_bg.add_child(vol_fill)
	var pct: Label = UIKit.pixel_label("", fs, UIKit.BROWN)
	pct.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	pct.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	pct.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	vol_bg.add_child(pct)
	var show_vol: Callable = func() -> void:
		vol_fill.size = Vector2((vol_bg.size.x - 14.0) * Game.volume, vol_bg.size.y - 14.0)
		vol_fill.visible = Game.volume > 0.0
		pct.text = "%d%%" % roundi(Game.volume * 100.0)
	show_vol.call()
	minus.pressed.connect(func() -> void:
		Game.set_volume(Game.volume - 0.1)
		show_vol.call())
	plus.pressed.connect(func() -> void:
		Game.set_volume(Game.volume + 0.1)
		show_vol.call())
	y += step
	# 2. Walk speed
	_choice_row(inner, "Walk Speed", ["Slow", "Normal", "Fast", "Super"], Game.speed_name, lx, cx, cw, y, rh, fs, func(v: String) -> void:
		Game.speed_name = v
		Game.save_settings())
	y += step
	# 3-5. tabur / siram / panen
	_choice_row(inner, "Sow Seeds", ["One by one", "All at once"], "All at once" if Game.sow_all else "One by one", lx, cx, cw, y, rh, fs, func(v: String) -> void:
		Game.sow_all = v == "All at once"
		Game.save_settings())
	y += step
	_choice_row(inner, "Watering", ["Per plot", "All plots"], "All plots" if Game.water_all else "Per plot", lx, cx, cw, y, rh, fs, func(v: String) -> void:
		Game.water_all = v == "All plots"
		Game.save_settings())
	y += step
	_choice_row(inner, "Harvest", ["One by one", "All at once"], "All at once" if Game.harvest_all else "One by one", lx, cx, cw, y, rh, fs, func(v: String) -> void:
		Game.harvest_all = v == "All at once"
		Game.save_settings())
	y += step
	# 6. mode (waktu tumbuh & hasil ikut berubah)
	_choice_row(inner, "Mode", Game.MODES, Game.mode, lx, cx, cw, y, rh, int(fs * 0.85), func(v: String) -> void:
		Game.mode = v
		show_toast("Mode: %s - growing times and harvests adjusted" % v))
	y += step
	# 7. kecepatan musim
	var spd: Array[String] = []
	for k: int in Game.SEASON_SPEEDS:
		spd.append("%dx" % k)
	_choice_row(inner, "Season Speed", spd, "%dx" % Game.season_speed, lx, cx, cw, y, rh, fs, func(v: String) -> void:
		Game.season_speed = int(v.trim_suffix("x"))
		show_toast("Each season now lasts %d days" % Game.season_days()))
	y += step + 4.0
	# keterangan simpan + tombol Resume / Save / Main Menu
	var ls: Label = UIKit.pixel_label(_last_saved_text() + "   -   " + UIKit.version(), 15, Color("#7F442C"))
	ls.position = Vector2(0, y)
	ls.size = Vector2(inner.size.x, 20)
	ls.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	inner.add_child(ls)
	var bw: float = minf(200.0, (inner.size.x - 40.0) / 3.0)
	var bx: float = (inner.size.x - bw * 3.0 - 40.0) / 2.0
	var by: float = inner.size.y - bottom_h
	var i: int = 0
	for nm: String in ["Resume", "Save", "Main Menu"]:
		var b: Button = UIKit.kit_button(nm, Vector2(bw, bottom_h - 4.0), int(fs * 1.1))
		b.position = Vector2(bx + i * (bw + 20.0), by)
		inner.add_child(b)
		match nm:
			"Resume":
				b.pressed.connect(close_popup)
			"Save":
				b.pressed.connect(func() -> void:
					world.call("save_now", true)
					_reopen("setting"))
			"Main Menu":
				b.pressed.connect(func() -> void:
					world.call("save_now", false)
					close_popup()
					world.get_parent().call("back_to_title"))
		i += 1


## Satu baris pilihan: label + tombol-tombol pilihan (yang aktif berwarna emas).
func _choice_row(inner: Control, label: String, opts: Array, cur: String, lx: float, cx: float, cw: float, y: float, rh: float, fs: int, on_pick: Callable) -> void:
	_setting_label(inner, label, lx, y, rh)
	var gap: float = 10.0
	var bw: float = (cw - gap * (opts.size() - 1)) / opts.size()
	var i: int = 0
	for o: Variant in opts:
		var v: String = str(o)
		var b: Button = UIKit.kit_button(v, Vector2(bw, rh), fs, v == cur)
		b.position = Vector2(cx + i * (bw + gap), y)
		b.pressed.connect(func() -> void:
			on_pick.call(v)
			_reopen("setting"))
		inner.add_child(b)
		i += 1


func _setting_label(inner: Control, text: String, x: float, y: float, h: float) -> void:
	var l: Label = UIKit.pixel_label(text, int(h * 0.55), UIKit.BROWN)
	l.position = Vector2(x, y)
	l.size = Vector2(inner.size.x * 0.30 - x - 4.0, h)
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	UIKit.fit(l)
	inner.add_child(l)


# ================= Shop: Buy / Sell + kategori (tab bertingkat), beli/jual banyak sekaligus =================
const SHOP_BUY: Array[String] = ["Seeds", "Animals", "Buildings", "Houses", "Fences", "Decor", "Nature", "Tools", "Materials"]
const SHOP_SELL: Array[String] = ["All", "Crops", "Animal Products", "Fish", "Seeds", "Materials", "Farm Items", "Tools"]
const FARM_KATS: Array[String] = ["Buildings", "Houses", "Fences", "Decor", "Nature", "Animals"]
var shop_mode: String = "Buy"
var shop_qty: int = 1


func _shop_ids() -> Array[String]:
	var ids: Array[String] = []
	if shop_mode == "Buy":
		for k: String in _ids_in(shop_tab):
			if Game.buyable(k):
				ids.append(k)
		return ids
	for sv: Variant in Game.bag:
		var d: Dictionary = sv as Dictionary
		if d.is_empty() or ids.has(str(d["id"])):
			continue
		var id: String = str(d["id"])
		var kat: String = str(Game.item(id).get("kategori", ""))
		var ok: bool = shop_tab == "All" or kat == shop_tab or (shop_tab == "Farm Items" and FARM_KATS.has(kat)) \
			or (shop_tab == "Fish" and ["Legendary Fish", "Sea Finds"].has(kat)) or (shop_tab == "Materials" and kat == "Bugs")
		if ok:
			ids.append(id)
	return ids


func _shop_max(id: String) -> int:
	if shop_mode == "Sell":
		return Game.count(id)
	var it: Dictionary = Game.item(id)
	var kr: int = int(it.get("kristal", 0))
	var co: int = int(it.get("harga", 0))
	var afford: int = (Game.crystals / kr) if kr > 0 else (Game.coins / maxi(co, 1))
	return clampi(afford, 0, 999)


func _popup_shop() -> void:
	var vs: Vector2 = root.get_viewport_rect().size
	var fr: Array = UIKit.panel(Vector2(minf(vs.x - 40.0, 1120.0), minf(vs.y - 16.0, 690.0)))
	var p: NinePatchRect = fr[0] as NinePatchRect
	var inner: Control = fr[1] as Control
	p.position = ((vs - p.size) / 2.0).round()
	modal.add_child(p)
	UIKit.frame_title(inner, "Shop", 28)
	UIKit.close_button(p, inner, 44.0).pressed.connect(close_popup)
	var tabs: Array[String] = SHOP_BUY if shop_mode == "Buy" else SHOP_SELL
	if not tabs.has(shop_tab):
		shop_tab = tabs[0]
	# tingkat 1: Buy / Sell (tengah)
	_tab_row(inner, ["Buy", "Sell"], shop_mode, Vector2((inner.size.x - 260.0) / 2.0, 44), 260.0, 38.0, 19, func(m: String) -> void:
		shop_mode = m
		shop_page = 0
		shop_sel = ""
		shop_qty = 1
		_reopen("toko"))
	# tingkat 2: kategori (sama lebar, di tengah)
	_tab_row(inner, tabs, shop_tab, Vector2(12, 92), inner.size.x - 24.0, 34.0, 16, func(t: String) -> void:
		shop_tab = t
		shop_page = 0
		shop_sel = ""
		shop_qty = 1
		_reopen("toko"))
	var ids: Array[String] = _shop_ids()
	var cols: int = 6
	var rows: int = 2
	var per: int = cols * rows
	var pages: int = maxi(1, int(ceil(ids.size() / float(per))))
	shop_page = clampi(shop_page, 0, pages - 1)
	var detail_h: float = 124.0
	var gy: float = 140.0
	var gap: float = 16.0
	var nav_w: float = 44.0
	var gx: float = nav_w + 20.0
	var cw: float = (inner.size.x - gx * 2.0 - gap * (cols - 1)) / cols
	var ch: float = (inner.size.y - gy - detail_h - 26.0 - gap) / rows
	if ids.is_empty():
		var el: Label = UIKit.pixel_label("Nothing here yet" if shop_mode == "Buy" else "Nothing to sell in this tab", 22, UIKit.BROWN)
		el.position = Vector2(0, gy + ch * 0.8)
		el.size = Vector2(inner.size.x, 30)
		el.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		inner.add_child(el)
	for i: int in range(per):
		var k: int = shop_page * per + i
		if k >= ids.size():
			break
		var id: String = ids[k]
		var it: Dictionary = Game.item(id)
		var b: Button = Button.new()
		var on: bool = id == shop_sel
		for st: String in ["normal", "hover", "pressed", "hover_pressed"]:
			b.add_theme_stylebox_override(st, UIKit.slot_style(on))
		b.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
		b.position = Vector2(gx + (i % cols) * (cw + gap), gy + (i / cols) * (ch + gap))
		b.size = Vector2(cw, ch)
		var ic: TextureRect = _icon_rect(Game.item_icon(id), Vector2(cw - 26.0, ch - 64.0))
		ic.position = Vector2(13, 10)
		b.add_child(ic)
		UIKit.item_fx(b, ic, on)
		var nl: Label = UIKit.pixel_label(str(it["nama"]), 15, UIKit.BROWN)
		nl.position = Vector2(8, ch - 52.0)
		nl.size = Vector2(cw - 16.0, 20)
		nl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		UIKit.fit(nl)
		b.add_child(nl)
		var pr: HBoxContainer = _price_row(id, 15, cw)
		pr.position = Vector2(0, ch - 32.0)
		b.add_child(pr)
		if shop_mode == "Sell":
			var cnt: Label = UIKit.pixel_label("x%d" % Game.count(id), 15, UIKit.CREAM, 4, Color("#43251D"))
			cnt.position = Vector2(cw - 58.0, 8)
			cnt.size = Vector2(48, 20)
			cnt.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
			b.add_child(cnt)
		elif str(it.get("musim", "")) != "":
			var sl: Label = UIKit.pixel_label(str(it["musim"]), 13, UIKit.CREAM, 4, Color("#43251D"))
			sl.position = Vector2(10, 8)
			sl.size = Vector2(cw, 18)
			b.add_child(sl)
		b.pressed.connect(func() -> void:
			UIKit.sfx("klik")
			if shop_sel != id:
				shop_qty = 1
			shop_sel = id
			_reopen("toko"))
		inner.add_child(b)
	# panah halaman di kiri & kanan grid
	if pages > 1:
		var ay: float = gy + (ch * rows + gap) / 2.0 - nav_w / 2.0
		var lb: BaseButton = _nav_button("<", nav_w)
		lb.position = Vector2(0, ay)
		lb.pressed.connect(func() -> void:
			shop_page = (shop_page - 1 + pages) % pages
			_reopen("toko"))
		inner.add_child(lb)
		var rb: BaseButton = _nav_button(">", nav_w)
		rb.position = Vector2(inner.size.x - nav_w, ay)
		rb.pressed.connect(func() -> void:
			shop_page = (shop_page + 1) % pages
			_reopen("toko"))
		inner.add_child(rb)
		var pl: Label = UIKit.pixel_label("%d / %d" % [shop_page + 1, pages], 15, Color("#7F442C"))
		pl.position = Vector2(0, gy + ch * rows + gap + 2.0)
		pl.size = Vector2(inner.size.x, 18)
		pl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		inner.add_child(pl)
	_shop_detail(inner, Vector2(gx, inner.size.y - detail_h), Vector2(inner.size.x - gx * 2.0, detail_h))


## Bagian bawah Shop: rincian barang terpilih + jumlah (1 .. Max) + total + tombol Buy / Sell.
func _shop_detail(inner: Control, pos: Vector2, sz: Vector2) -> void:
	var box: Panel = Panel.new()
	box.add_theme_stylebox_override("panel", UIKit.slot_style())
	box.position = pos
	box.size = sz
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	inner.add_child(box)
	if shop_sel == "" or not Game.ITEMS.has(shop_sel):
		var hl: Label = UIKit.pixel_label("Tap an item to see it. You can %s many at once." % shop_mode.to_lower(), 19, Color("#7F442C"))
		hl.position = pos
		hl.size = sz
		hl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		hl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		inner.add_child(hl)
		return
	var id: String = shop_sel
	var it: Dictionary = Game.item(id)
	var ic: TextureRect = _icon_rect(Game.item_icon(id), Vector2(sz.y - 30.0, sz.y - 30.0))
	ic.position = pos + Vector2(14, 15)
	inner.add_child(ic)
	var tx: float = pos.x + sz.y
	var right_w: float = 400.0
	var nm: Label = UIKit.pixel_label(str(it["nama"]), 22, UIKit.BROWN)
	nm.position = Vector2(tx, pos.y + 14.0)
	nm.size = Vector2(sz.x - sz.y - right_w - 10.0, 26)
	nm.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	UIKit.fit(nm)
	inner.add_child(nm)
	var dl: Label = UIKit.pixel_label(str(it.get("desk", "")), 16, Color("#6B4A2E"))
	dl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART     # dulu, sebelum ukuran (agar lebar tidak ikut panjang teks)
	dl.position = Vector2(tx, pos.y + 44.0)
	dl.size = Vector2(sz.x - sz.y - right_w - 10.0, sz.y - 56.0)
	dl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	dl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	UIKit.fit(dl)
	inner.add_child(dl)
	# jumlah: [<] n [>] [+10] [Max]
	var mx: int = maxi(_shop_max(id), 0)
	shop_qty = clampi(shop_qty, 1, maxi(mx, 1))
	var rx: float = pos.x + sz.x - right_w + 6.0
	var ry: float = pos.y + 14.0
	var d: float = 38.0
	var minus: BaseButton = _nav_button("<", d)
	minus.position = Vector2(rx, ry)
	inner.add_child(minus)
	var ql: Label = UIKit.pixel_label(str(shop_qty), 22, UIKit.BROWN)
	ql.position = Vector2(rx + d, ry)
	ql.size = Vector2(70, d)
	ql.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	ql.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	inner.add_child(ql)
	var plus: BaseButton = _nav_button(">", d)
	plus.position = Vector2(rx + d + 70.0, ry)
	inner.add_child(plus)
	var p10: Button = UIKit.kit_button("+10", Vector2(70, d), 17)
	p10.position = Vector2(rx + d * 2.0 + 80.0, ry)
	inner.add_child(p10)
	var pmax: Button = UIKit.kit_button("Max", Vector2(78, d), 17)
	pmax.position = Vector2(rx + d * 2.0 + 156.0, ry)
	inner.add_child(pmax)
	for pair: Array in [[minus, -1], [plus, 1], [p10, 10], [pmax, 100000]]:
		var dq: int = int(pair[1])
		(pair[0] as BaseButton).pressed.connect(func() -> void:
			shop_qty = clampi(shop_qty + dq if dq != 100000 else mx, 1, maxi(mx, 1))
			_reopen("toko"))
	# total + tombol
	var unit: Array = [int(it.get("kristal", 0)) if int(it.get("kristal", 0)) > 0 else int(it.get("harga", 0)), "crystals" if int(it.get("kristal", 0)) > 0 else "coins"]
	if shop_mode == "Sell":
		unit = Game.sell_price(id)
	var total: int = int(unit[0]) * shop_qty
	var tl: Label = UIKit.pixel_label("Total %s %s" % [fmt(total), str(unit[1])], 18, UIKit.BROWN)
	tl.position = Vector2(rx, ry + d + 12.0)
	tl.size = Vector2(right_w - 160.0, 40)
	tl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	inner.add_child(tl)
	var act: Button = UIKit.kit_button(shop_mode, Vector2(140, 46), 21, true)
	act.position = Vector2(pos.x + sz.x - 150.0, ry + d + 8.0)
	act.disabled = mx <= 0
	act.pressed.connect(func() -> void:
		var nm2: String = str(it["nama"])
		if shop_mode == "Sell":
			var n: int = mini(shop_qty, Game.count(id))
			var got: int = Game.sell(id, n)
			show_toast("Sold %s x%d  +%s %s" % [nm2, n, fmt(got), str(unit[1])] if got > 0 else "Nothing to sell")
			if Game.count(id) <= 0:
				shop_sel = ""
		else:
			var err: String = Game.buy(id, shop_qty)
			show_toast(err if err != "" else "Bought %s x%d (you have %d)" % [nm2, shop_qty, Game.count(id)])
		shop_qty = 1
		_refresh_status(true)
		_reopen("toko"))
	inner.add_child(act)


## Ikon koin/kristal + harga (Sell: harga jual).
func _price_row(id: String, fs: int, w: float) -> HBoxContainer:
	var row: HBoxContainer = HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 4)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.size = Vector2(w, fs + 4)
	var it: Dictionary = Game.item(id)
	var amt: int = int(it.get("harga", 0))
	var cur: String = "coins"
	if int(it.get("kristal", 0)) > 0:
		amt = int(it["kristal"])
		cur = "crystals"
	if shop_mode == "Sell":
		var sp: Array = Game.sell_price(id)
		amt = int(sp[0])
		cur = str(sp[1])
	var ic: TextureRect = UIKit.image("res://assets/ui/%s.png" % ("ikon_kristal" if cur == "crystals" else "ikon_koin"), fs * 0.9, fs * 0.9)
	row.add_child(ic)
	row.add_child(UIKit.pixel_label(fmt(amt), fs, UIKit.BROWN))
	return row


# ================= Guide (buku terbuka): Items / Recipes / Alchemy / Journal =================
const GUIDE_TABS: Array[String] = ["Items", "Recipes", "Alchemy", "Journal"]
const GUIDE_CATS: Array[String] = ["Crops", "Seeds", "Animals", "Animal Products", "Buildings", "Houses", "Fences", "Decor", "Nature", "Tools", "Materials", "Fish", "Legendary Fish", "Sea Finds", "Bugs"]
var guide_tab: String = "Items"


func _price_text(id: String) -> String:
	var it: Dictionary = Game.item(id)
	if int(it.get("kristal", 0)) > 0:
		return "%s crystals" % fmt(int(it["kristal"]))
	return "%s coins" % fmt(int(it.get("harga", 0)))


## Isi panduan: [ikon, nama, keterangan, cara mendapatkan, di mana, resep?]
func _guide_entries() -> Array:
	var out: Array = []
	match guide_tab:
		"Recipes", "Alchemy":
			for rv: Variant in Game.resep:
				var r: Dictionary = rv as Dictionary
				var mix: bool = r.has("hasil")
				if mix != (guide_tab == "Alchemy"):
					continue
				var parts: PackedStringArray = PackedStringArray()
				for b: String in (r["bahan"] as Dictionary).keys():
					parts.append("%s x%d" % [str(Game.item(b).get("nama", b)), int((r["bahan"] as Dictionary)[b])])
				var ic: Texture2D = Game.item_icon(str(r["hasil"])) if mix else Game.item_icon(str((r["bahan"] as Dictionary).keys()[0]))
				out.append([ic, str(r["nama"]), str(r["desk"]), ("Mix: " if mix else "Ingredients: ") + ", ".join(parts),
					("Where: anywhere - tap Mix. Sells for %s coins." % fmt(int(Game.item(str(r["hasil"])).get("jual", 0)))) if mix else "Where: Kitchen (cooking coming soon). Worth about %s coins." % fmt(int(r.get("nilai", 0))), r])
			return out
		"Journal":
			return out
	var cat: String = book_tab if GUIDE_CATS.has(book_tab) else "Crops"
	for k: String in _ids_in(cat):
		var it: Dictionary = Game.item(k)
		var nm: String = str(it["nama"])
		var get_t: String = ""
		var where_t: String = ""
		match cat:
			"Crops":
				var crop: String = k
				get_t = "Get: grow %s Seeds on tilled soil and keep them watered (ready in %s)." % [nm, Game.fmt_secs(Game.crop_secs(crop))]
				where_t = "Where: your Farm. Sells for %s coins." % fmt(int(it.get("jual", 0)))
			"Seeds":
				get_t = "Get: buy at the Shop (%s)." % _price_text(k)
				where_t = "Where: sow on tilled soil on your Farm, then water it."
			"Animals":
				var jn: String = str(it.get("hewan", ""))
				get_t = "Get: buy at the Shop (%s)." % _price_text(k)
				where_t = ("Where: place on your Farm in Build mode. Feed Hay or Wheat daily - adult in %s." % Game.fmt_secs(Game.adult_secs(jn))) if jn != "" else "Where: hold it and tap an animal to feed it."
			"Animal Products":
				get_t = "Get: collect from adult animals that were fed today."
				where_t = "Where: your Farm animals. Sells for %s coins." % fmt(int(it.get("jual", 0)))
			"Tools":
				get_t = "Get: starter tool, or buy at the Shop (%s)." % _price_text(k)
				where_t = "Where: your Bag - hold it in the shortcut bar."
			"Fish", "Legendary Fish", "Sea Finds":
				get_t = "Get: " + str(it.get("desk", ""))
				where_t = "Where: the Lake and the sea. Sells for %s coins." % fmt(int(Game.sell_price(k)[0]))
			"Materials", "Bugs":
				get_t = "Get: " + str(it.get("desk", "")).get_slice(".", 0) + "."
				where_t = "Sells for %s %s." % [fmt(int(Game.sell_price(k)[0])), str(Game.sell_price(k)[1])]
			_:
				get_t = "Get: buy at the Shop (%s)." % _price_text(k)
				where_t = "Where: place it on your Farm in Build mode."
		out.append([Game.item_icon(k), nm, str(it.get("desk", "")), get_t, where_t])
	return out


func _popup_book() -> void:
	var vs: Vector2 = root.get_viewport_rect().size
	var fr: Array = UIKit.panel(Vector2(minf(vs.x - 40.0, 1120.0), minf(vs.y - 16.0, 690.0)))
	var p: NinePatchRect = fr[0] as NinePatchRect
	var inner: Control = fr[1] as Control
	p.position = ((vs - p.size) / 2.0).round()
	modal.add_child(p)
	UIKit.frame_title(inner, "Guide", 28)
	UIKit.close_button(p, inner, 44.0).pressed.connect(close_popup)
	# tingkat 1 (tengah)
	_tab_row(inner, GUIDE_TABS, guide_tab, Vector2((inner.size.x - 560.0) / 2.0, 44), 560.0, 38.0, 19, func(t: String) -> void:
		guide_tab = t
		book_page = 0
		_reopen("buku"))
	var top: float = 98.0
	if guide_tab == "Items":
		# tingkat 2: kategori barang, 2 baris x 6 (sama lebar, di tengah)
		var cur: String = book_tab if GUIDE_CATS.has(book_tab) else "Crops"
		var pick: Callable = func(c: String) -> void:
			book_tab = c
			book_page = 0
			_reopen("buku")
		var half: int = int(ceil(GUIDE_CATS.size() / 2.0))
		_tab_row(inner, GUIDE_CATS.slice(0, half), cur, Vector2(12, 92), inner.size.x - 24.0, 32.0, 15, pick)
		_tab_row(inner, GUIDE_CATS.slice(half), cur, Vector2(12, 130), inner.size.x - 24.0, 32.0, 15, pick)
		top = 176.0
	if guide_tab == "Journal":
		_journal(inner, top)
		return
	var ents: Array = _guide_entries()
	var per: int = 3
	var pages: int = maxi(1, int(ceil(ents.size() / float(per))))
	book_page = clampi(book_page, 0, pages - 1)
	var nav_w: float = 44.0
	var lx: float = nav_w + 20.0
	var lw: float = inner.size.x - lx * 2.0
	var rh: float = (inner.size.y - top - 30.0) / per
	for i: int in range(per):
		var k: int = book_page * per + i
		if k >= ents.size():
			break
		var e: Array = ents[k] as Array
		var y: float = top + i * rh
		var bg: Panel = Panel.new()
		bg.add_theme_stylebox_override("panel", UIKit.slot_style())
		bg.position = Vector2(lx, y)
		bg.size = Vector2(lw, rh - 12.0)
		bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
		inner.add_child(bg)
		var ic: TextureRect = _icon_rect(e[0] as Texture2D, Vector2(rh - 26.0, rh - 26.0))
		ic.position = Vector2(lx + 12.0, y + 10.0)
		inner.add_child(ic)
		var x2: float = lx + rh
		var tw: float = lw - rh - (120.0 if e.size() > 5 else 16.0)
		var nl: Label = UIKit.pixel_label(str(e[1]), 19, UIKit.BROWN)
		var line_h: float = minf(22.0, (rh - 40.0) / 4.0)
		var block: float = 26.0 + line_h * 4.0
		var y0: float = y + (rh - 6.0 - block) / 2.0       # teks di tengah kotak (atas-bawah)
		nl.position = Vector2(x2, y0)
		nl.size = Vector2(tw, 26)
		nl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		UIKit.fit(nl)
		inner.add_child(nl)
		var ly: float = y0 + 26.0
		for j: int in range(3):
			var dl: Label = UIKit.pixel_label(str(e[2 + j]), 16, Color("#6B4A2E") if j == 0 else Color("#8A5A3C"))
			if j == 0:
				dl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			dl.position = Vector2(x2, ly)
			dl.size = Vector2(tw, line_h * (2.0 if j == 0 else 1.0))
			dl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			dl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
			UIKit.fit(dl, 10)
			inner.add_child(dl)
			ly += dl.size.y
		if e.size() > 5:
			var r: Dictionary = e[5] as Dictionary
			var cb: Button = UIKit.kit_button("Mix", Vector2(100, 40), 18, Game.can_cook(r))
			cb.position = Vector2(lx + lw - 112.0, y + (rh - 46.0) / 2.0)
			cb.pressed.connect(func() -> void:
				if Game.cook(r):
					show_toast("Made %s!" % str(r["nama"]))
					_reopen("buku")
				else:
					show_toast("Not enough ingredients"))
			inner.add_child(cb)
	if ents.is_empty():
		var el: Label = UIKit.pixel_label("Nothing here yet", 22, UIKit.BROWN)
		el.position = Vector2(0, top + 60.0)
		el.size = Vector2(inner.size.x, 30)
		el.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		inner.add_child(el)
	if pages > 1:
		var ay: float = top + (inner.size.y - top - 26.0) / 2.0 - nav_w / 2.0
		var lb: BaseButton = _nav_button("<", nav_w)
		lb.position = Vector2(0, ay)
		lb.pressed.connect(func() -> void:
			book_page = (book_page - 1 + pages) % pages
			_reopen("buku"))
		inner.add_child(lb)
		var rb: BaseButton = _nav_button(">", nav_w)
		rb.position = Vector2(inner.size.x - nav_w, ay)
		rb.pressed.connect(func() -> void:
			book_page = (book_page + 1) % pages
			_reopen("buku"))
		inner.add_child(rb)
	var pl: Label = UIKit.pixel_label("%d / %d" % [book_page + 1, pages], 15, Color("#7F442C"))
	pl.position = Vector2(0, inner.size.y - 22.0)
	pl.size = Vector2(inner.size.x, 20)
	pl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	inner.add_child(pl)


## Jurnal pemain: ringkasan perjalanan.
func _journal(inner: Control, top: float) -> void:
	var ripe: int = 0
	for cv: Variant in Game.crops.values():
		if Game.crop_ready(cv as Dictionary):
			ripe += 1
	var adults: int = 0
	for av: Variant in Game.animals:
		if Game.is_adult(av as Dictionary):
			adults += 1
	var lines: Array = [
		["Farmer", "%s (%s)" % [Game.player_name, "Female" if Game.gender == "cewek" else "Male"]],
		["Mode", "%s  (growing x%d, harvest /%d)" % [Game.mode, Game.mult(), Game.mult()]],
		["Level", "Lv %d  -  %d / %d EXP" % [Game.level, Game.xp, Game.exp_need(Game.level)]],
		["Date", "%s %d, Day %d  -  %s" % [Game.season_name(), Game.date_in_season(), Game.day, Game.clock_text()]],
		["Season", "%d days each (speed %dx)" % [Game.season_days(), Game.season_speed]],
		["Coins", "%s  /  Crystals %s" % [fmt(Game.coins), fmt(Game.crystals)]],
		["Crops", "%d growing, %d ready to harvest" % [Game.crops.size(), ripe]],
		["Animals", "%d on the farm, %d adults" % [Game.animals.size(), adults]],
		["Buildings", "%d placed" % Game.placed.size()],
	]
	var rh: float = minf(44.0, (inner.size.y - top - 10.0) / lines.size())
	var i: int = 0
	for ln: Variant in lines:
		var a: Array = ln as Array
		var bx: Panel = Panel.new()
		bx.add_theme_stylebox_override("panel", UIKit.slot_style())
		bx.position = Vector2(60, top + i * rh)
		bx.size = Vector2(inner.size.x - 120.0, rh - 4.0)
		bx.mouse_filter = Control.MOUSE_FILTER_IGNORE
		inner.add_child(bx)
		var mid: float = inner.size.x * 0.36
		var k: Label = UIKit.pixel_label(str(a[0]), 19, UIKit.BROWN)
		k.position = Vector2(70, top + i * rh)
		k.size = Vector2(mid - 80.0, rh - 4.0)
		k.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		k.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		inner.add_child(k)
		var v: Label = UIKit.pixel_label(str(a[1]), 19, Color("#6B4A2E"))
		v.position = Vector2(mid + 10.0, top + i * rh)
		v.size = Vector2(inner.size.x - mid - 80.0, rh - 4.0)
		v.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		inner.add_child(v)
		i += 1


# ================= Build mode: panel bawah, tab geser =================
var build_swipe_x: float = -1.0


func _build_build_ui() -> void:
	build_panel = Control.new()
	build_panel.size = Vector2(1000, 196)
	build_panel.visible = false
	root.add_child(build_panel)
	var fr: Array = UIKit.panel(build_panel.size, true)
	var bg: NinePatchRect = fr[0] as NinePatchRect
	build_panel.add_child(bg)
	# geser ke kiri/kanan di panel = pindah tab
	bg.gui_input.connect(func(e: InputEvent) -> void:
		if e is InputEventMouseButton and (e as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT:
			var mb: InputEventMouseButton = e as InputEventMouseButton
			if mb.pressed:
				build_swipe_x = mb.position.x
			elif build_swipe_x >= 0.0:
				var dx: float = mb.position.x - build_swipe_x
				build_swipe_x = -1.0
				if absf(dx) > 70.0:
					_build_tab_step(-1 if dx > 0.0 else 1))
	build_hint = UIKit.pixel_label("Drag items onto your farm - drag placed items to move - tap one to store it", 22, UIKit.CREAM, 6, Color("#2B2730"))
	build_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	build_hint.visible = false
	root.add_child(build_hint)
	build_done = UIKit.pill_button("Done", 150.0)
	build_done.visible = false
	build_done.pressed.connect(func() -> void:
		world.get("farm").call("set_build_mode", false)
		world.call("save_now", false))
	root.add_child(build_done)
	sel_panel = Control.new()
	sel_panel.size = Vector2(480, 80)
	sel_panel.visible = false
	root.add_child(sel_panel)


func _build_tab_step(d: int) -> void:
	var k: int = BUILD_TABS.find(build_tab)
	build_tab = BUILD_TABS[(k + d + BUILD_TABS.size()) % BUILD_TABS.size()]
	build_page = 0
	refresh_build_panel()
	var area: Control = build_panel.get_node_or_null("Items") as Control
	if area != null:
		area.position.x = 60.0 * d
		area.modulate.a = 0.0
		var tw: Tween = area.create_tween().set_parallel(true)
		tw.tween_property(area, "position:x", 0.0, 0.18).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
		tw.tween_property(area, "modulate:a", 1.0, 0.15)


func refresh_build_panel() -> void:
	for c: Node in build_panel.get_children():
		if c.get_index() > 0:
			c.queue_free()
	var W: float = build_panel.size.x
	_tab_row(build_panel, BUILD_TABS, build_tab, Vector2(40, 22), W - 80.0, 34.0, 16, func(t: String) -> void:
		build_tab = t
		build_page = 0
		refresh_build_panel())
	var area: Control = Control.new()
	area.name = "Items"
	area.size = build_panel.size
	area.mouse_filter = Control.MOUSE_FILTER_IGNORE
	build_panel.add_child(area)
	var items: Array = _owned(build_tab)
	var per: int = 8
	var pages: int = maxi(1, int(ceil(items.size() / float(per))))
	build_page = clampi(build_page, 0, pages - 1)
	var y: float = 66.0
	var cs: float = 86.0
	var nav: float = 40.0
	var shown: int = clampi(items.size() - build_page * per, 1, per)
	var x0: float = (W - (cs * shown + 14.0 * (shown - 1))) / 2.0
	if items.is_empty():
		var l: Label = UIKit.pixel_label("Nothing to place here - buy %s at the Shop  (swipe to change tabs)" % build_tab.to_lower(), 20, UIKit.BROWN)
		l.position = Vector2(0, y + 30)
		l.size = Vector2(W, 30)
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		area.add_child(l)
	for i: int in range(per):
		var k: int = build_page * per + i
		if k >= items.size():
			break
		var id: String = str((items[k] as Array)[0])
		var n: int = int((items[k] as Array)[1])
		var b: Button = Button.new()
		for st: String in ["normal", "hover", "pressed", "hover_pressed"]:
			b.add_theme_stylebox_override(st, UIKit.slot_style(st.begins_with("pressed") or st == "hover_pressed"))
		b.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
		b.position = Vector2(x0 + i * (cs + 14.0), y)
		b.size = Vector2(cs, cs + 8.0)
		var ic: TextureRect = _icon_rect(Game.item_icon(id), Vector2(cs - 24.0, cs - 30.0))
		ic.position = Vector2(12, 10)
		b.add_child(ic)
		var nl: Label = UIKit.pixel_label("x%d" % n, 16, UIKit.CREAM, 4, Color("#43251D"))
		nl.position = Vector2(0, cs - 20.0)
		nl.size = Vector2(cs - 10.0, 22)
		nl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		b.add_child(nl)
		b.button_down.connect(func() -> void:
			UIKit.sfx("klik")
			world.get("farm").call("begin_new", id))
		area.add_child(b)
	if pages > 1:
		var lb: BaseButton = _nav_button("<", nav)
		lb.position = Vector2(60.0, y + (cs - nav) / 2.0)
		lb.pressed.connect(func() -> void:
			build_page = (build_page - 1 + pages) % pages
			refresh_build_panel())
		area.add_child(lb)
		var rb: BaseButton = _nav_button(">", nav)
		rb.position = Vector2(W - 60.0 - nav, y + (cs - nav) / 2.0)
		rb.pressed.connect(func() -> void:
			build_page = (build_page + 1) % pages
			refresh_build_panel())
		area.add_child(rb)


## Objek terpilih di Build mode: nama + Store (kembali ke tas).
func show_selected(e: Dictionary) -> void:
	for c: Node in sel_panel.get_children():
		c.queue_free()
	sel_panel.visible = not e.is_empty()
	if e.is_empty():
		return
	var fr: Array = UIKit.panel(sel_panel.size, true)
	sel_panel.add_child(fr[0] as Control)
	var l: Label = UIKit.pixel_label(str(Game.item(str(e["id"]))["nama"]), 22, UIKit.BROWN)
	l.position = Vector2(34, 12)
	l.size = Vector2(230, 60)
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	UIKit.fit(l)
	sel_panel.add_child(l)
	var st: Button = UIKit.kit_button("Store", Vector2(120, 44), 19)
	st.position = Vector2(272, 20)
	st.pressed.connect(func() -> void:
		world.get("farm").call("store", e)
		show_selected({})
		refresh_build_panel())
	sel_panel.add_child(st)
	var x: TextureButton = UIKit.kit_icon("ikon_tutup3", 44.0)
	x.position = Vector2(404, 20)
	x.pressed.connect(func() -> void: show_selected({}))
	sel_panel.add_child(x)
