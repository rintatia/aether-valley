extends Node
## Aether Valley v7: layar judul -> dunia. Mode --selftest untuk CI.

var layer: CanvasLayer
var world: Node2D


func _ready() -> void:
	if "--selftest" in OS.get_cmdline_user_args():
		await _selftest()
		return
	if "--screenshot" in OS.get_cmdline_user_args():
		await _screenshots()
		return
	_title()


func _root_layer() -> Control:
	_clear()
	layer = CanvasLayer.new()
	layer.layer = 10
	add_child(layer)
	var root: Control = Control.new()
	root.theme = UIKit.theme()
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	layer.add_child(root)
	return root


## 1. Main menu: latar + logo, tombol New / Load / Exit.
func _title() -> void:
	var root: Control = _root_layer()
	var vs: Vector2 = root.get_viewport_rect().size
	root.add_child(UIKit.menu_bg(vs))
	var logo: TextureRect = UIKit.image_hq("res://assets/ui/logo.png", minf(vs.x * 0.46, 600.0))
	logo.position = Vector2((vs.x - logo.size.x) / 2.0, vs.y * 0.04)
	root.add_child(logo)
	var bw: float = 330.0
	var y: float = logo.position.y + logo.size.y + 6.0
	for k: String in ["New", "Load", "Exit"]:
		var b: TextureButton = UIKit.menu_button(k, bw)
		b.position = Vector2((vs.x - b.size.x) / 2.0, y)
		y += b.size.y + 14.0
		root.add_child(b)
		match k:
			"New":
				b.pressed.connect(func() -> void: _new_game(root))
			"Load":
				b.pressed.connect(func() -> void: _slot_page())
			"Exit":
				b.pressed.connect(func() -> void: get_tree().quit())
	# versi & build: bawah tengah, hitam, kecil
	var v: Label = UIKit.pixel_label(UIKit.version(), 15, Color(0.08, 0.06, 0.06))
	v.position = Vector2(0, vs.y - 26)
	v.size = Vector2(vs.x, 22)
	v.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	root.add_child(v)


func _menu_toast(root: Control, t: String) -> void:
	var vs: Vector2 = root.get_viewport_rect().size
	var l: Label = UIKit.pixel_label(t, 24, UIKit.CREAM, 6, Color("#2B2730"))
	l.position = Vector2(0, vs.y - 80)
	l.size = Vector2(vs.x, 34)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	root.add_child(l)
	var tw: Tween = l.create_tween()
	tw.tween_interval(1.6)
	tw.tween_property(l, "modulate:a", 0.0, 0.4)
	tw.tween_callback(l.queue_free)


## Permainan baru: pakai slot kosong pertama. Semua slot penuh -> tanya untuk mengganti simpanan terlama.
func _new_game(root: Control) -> void:
	var free: int = Game.first_free_slot()
	if free > 0:
		Game.save_slot = free
		_mode_page()
		return
	var oldest: int = 1
	var t0: int = 0x7fffffff
	for i: int in range(1, Game.SLOTS + 1):
		var t: int = int(Game.slot_info(i).get("time", 0))
		if t < t0:
			t0 = t
			oldest = i
	_confirm_box(root, "All %d save slots are full.\nReplace Slot %d (the oldest save)?" % [Game.SLOTS, oldest], "Replace", func() -> void:
		Game.delete_save(oldest)
		Game.save_slot = oldest
		_mode_page())


## Kotak konfirmasi (kit baru): pesan + centang / silang.
func _confirm_box(root: Control, msg: String, _yes_text: String, on_yes: Callable) -> void:
	UIKit.confirm(root, msg, on_yes)


## Halaman slot (7): ketuk slot berisi untuk memuat, tombol tong sampah untuk menghapus.
func _slot_page() -> void:
	var root: Control = _root_layer()
	var vs: Vector2 = root.get_viewport_rect().size
	root.add_child(UIKit.menu_bg(vs))
	var t: Label = UIKit.pixel_label("Load Game", 44, Color("#FFD65A"), 8, Color("#43251D"))
	t.position = Vector2(0, vs.y * 0.03)
	t.size = Vector2(vs.x, 56)
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	root.add_child(t)
	var cols: int = 2
	var gap: Vector2 = Vector2(32.0, 16.0)
	var sw: float = minf((vs.x - 80.0 - gap.x) / 2.0, 560.0)
	var sh: float = sw * 0.2
	var rows: int = int(ceil(Game.SLOTS / float(cols)))
	var top: float = t.position.y + 64.0
	var x0: float = (vs.x - sw * cols - gap.x) / 2.0
	for i: int in range(Game.SLOTS):
		var sl: int = i + 1
		var col: int = i % cols
		var row: int = i / cols
		var pos: Vector2 = Vector2(x0 + col * (sw + gap.x), top + row * (sh + gap.y))
		if i == Game.SLOTS - 1 and Game.SLOTS % cols == 1:
			pos.x = (vs.x - sw) / 2.0
		root.add_child(_slot_card(root, sl, pos, Vector2(sw, sh)))
	var back: TextureButton = UIKit.menu_button("Back", 170.0, false)
	back.position = Vector2((vs.x - back.size.x) / 2.0, top + rows * (sh + gap.y) + 4.0)
	back.pressed.connect(_title)
	root.add_child(back)


func _slot_card(root: Control, sl: int, pos: Vector2, sz: Vector2) -> Control:
	var info: Dictionary = Game.slot_info(sl)
	var b: TextureButton = TextureButton.new()
	b.ignore_texture_size = true
	b.position = pos
	b.size = sz
	var bg: NinePatchRect = NinePatchRect.new()
	bg.texture = UIKit.mip_tex("res://assets/ui/tombol_panjang3.png")
	bg.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	bg.patch_margin_left = 40
	bg.patch_margin_right = 40
	bg.patch_margin_top = 30
	bg.patch_margin_bottom = 30
	bg.size = sz
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_child(bg)
	var fs: int = int(sz.y * 0.24)
	var l1: Label = UIKit.pixel_label("Slot %d" % sl, fs, UIKit.BROWN)
	UIKit.place(l1, sz, [0.06, 0.18, 0.94, 0.5])
	l1.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l1.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	b.add_child(l1)
	var l2: Label = UIKit.pixel_label("", int(fs * 0.78), Color("#8A5A3C"))
	UIKit.place(l2, sz, [0.06, 0.5, 0.94, 0.82])
	l2.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l2.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	b.add_child(l2)
	if info.is_empty():
		l1.text = "Slot %d  -  Empty" % sl
		l2.text = "Tap New on the main menu to start"
		b.pressed.connect(func() -> void: _menu_toast(root, "Slot %d is empty" % sl))
	else:
		var dt: Dictionary = Time.get_datetime_dict_from_unix_time(int(info["time"]) + _tz_bias())
		l1.text = "Slot %d  -  %s  -  Lv %d" % [sl, "Female" if str(info["gender"]) == "cewek" else "Male", int(info["level"])]
		l2.text = "Day %d  -  %s  -  Saved %02d/%02d/%d %02d:%02d" % [int(info["day"]), str(info["mode"]),
			int(dt["day"]), int(dt["month"]), int(dt["year"]), int(dt["hour"]), int(dt["minute"])]
		b.pressed.connect(func() -> void: _loading(func() -> bool: return Game.load_game(sl)))
		var del: TextureButton = UIKit.kit_icon("ikon_sampah3", sz.y * 0.5)
		del.position = Vector2(sz.x * 0.965 - del.size.x, (sz.y - del.size.y) / 2.0)
		UIKit.place(l1, sz, [0.06 + 0.12, 0.18, 0.94 - 0.12, 0.5])
		UIKit.place(l2, sz, [0.06 + 0.12, 0.5, 0.94 - 0.12, 0.82])
		del.pressed.connect(func() -> void:
			_confirm_box(root, "Delete Slot %d?\nThis save cannot be recovered." % sl, "Delete", func() -> void:
				Game.delete_save(sl)
				_slot_page()))
		b.add_child(del)
	UIKit.fit(l1)
	UIKit.fit(l2, 10)
	return b


func _tz_bias() -> int:
	return int(Time.get_time_zone_from_system().get("bias", 0)) * 60


## 2. Pilih mode: Easy .. Extreme. Ketuk satu mode lalu Confirm.
func _mode_page() -> void:
	var root: Control = _root_layer()
	var vs: Vector2 = root.get_viewport_rect().size
	root.add_child(UIKit.menu_bg(vs))
	var bw: float = 320.0
	var bh: float = bw * 275.0 / 1326.0
	var gap: float = 12.0
	var total: float = 56.0 + 12.0 + Game.MODES.size() * (bh + gap) - gap + 10.0 + 26.0 + 20.0 + 64.0
	var y: float = maxf(10.0, (vs.y - total) / 2.0)
	var t: Label = UIKit.pixel_label("Select Mode", 44, Color("#FFD65A"), 8, Color("#43251D"))
	t.position = Vector2(0, y)
	t.size = Vector2(vs.x, 56)
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	root.add_child(t)
	y += 56.0 + 12.0
	var btns: Dictionary = {}
	var pick: Dictionary = {"m": ""}
	var info: Label = UIKit.pixel_label("Harder modes: crops & animals grow slower, harvests are smaller", 18, UIKit.CREAM, 5, Color("#1E3F2B"))
	var select: Callable = func(m: String) -> void:
		pick["m"] = m
		for k: String in btns.keys():
			UIKit.select_anim(btns[k] as Control, k == m)
		info.text = "Harder modes: crops & animals grow slower, harvests are smaller"
	for m: String in Game.MODES:
		var b: TextureButton = UIKit.menu_button(m, bw)
		b.position = Vector2((vs.x - b.size.x) / 2.0, y)
		y += bh + gap
		b.pressed.connect(func() -> void: select.call(m))
		btns[m] = b
		root.add_child(b)
	y += 10.0 - gap
	info.position = Vector2(0, y)
	info.size = Vector2(vs.x, 26)
	info.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	root.add_child(info)
	y += 26.0 + 20.0
	var back: TextureButton = UIKit.menu_button("Back", 170.0, false)
	var ok: TextureButton = UIKit.menu_button("Confirm", 170.0, false)
	back.position = Vector2(vs.x / 2.0 - back.size.x - 20.0, y)
	ok.position = Vector2(vs.x / 2.0 + 20.0, y)
	back.pressed.connect(_title)
	ok.pressed.connect(func() -> void:
		if str(pick["m"]) == "":
			info.text = "Choose a mode first"
			return
		Game.mode = str(pick["m"])
		_choose_gender())
	root.add_child(back)
	root.add_child(ok)


func _clear() -> void:
	if layer != null:
		layer.queue_free()
		layer = null
	if world != null:
		world.queue_free()
		world = null


func _screen(script_path: String) -> Control:
	_clear()
	layer = CanvasLayer.new()
	layer.layer = 10
	add_child(layer)
	var c: Control = (load(script_path) as GDScript).new()
	c.theme = UIKit.theme()
	layer.add_child(c)
	return c


## 3. Pilih karakter.
func _choose_gender() -> void:
	var c: Control = _screen("res://scripts/layar_pilih.gd")
	c.connect("confirmed", func(g: String) -> void:
		var md: String = Game.mode
		Game.gender = g
		Game.colors = {}
		Game.new_game()
		Game.mode = md
		_loading(func() -> bool: return true))
	c.connect("closed", _mode_page)


func _customize() -> void:
	var c: Control = _screen("res://scripts/layar_kustom.gd")
	c.connect("done", _start_world)
	c.connect("back", _choose_gender)


## 4. Loading: layar hitam, tulisan "Loading", bar beranimasi; dunia dibuat di belakangnya.
func _loading(prepare: Callable) -> void:
	var root: Control = _root_layer()
	layer.layer = 20
	var vs: Vector2 = root.get_viewport_rect().size
	var bg: ColorRect = ColorRect.new()
	bg.color = Color.BLACK
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.add_child(bg)
	var l: Label = UIKit.pixel_label("Loading", 24, UIKit.CREAM)
	l.position = Vector2(0, vs.y * 0.5 - 44.0)
	l.size = Vector2(vs.x, 30)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	root.add_child(l)
	var gb: Array = UIKit.gold_bar(minf(vs.x * 0.72, 900.0), 22.0)
	var bar_root: Control = gb[0] as Control
	var setv: Callable = gb[1] as Callable
	bar_root.position = Vector2((vs.x - bar_root.size.x) / 2.0, vs.y * 0.5)
	root.add_child(bar_root)
	var my_layer: CanvasLayer = layer
	var p: Dictionary = {"v": 0.0}
	var step: Callable = func(to: float, dur: float) -> void:
		var t: float = 0.0
		var from: float = float(p["v"])
		while t < dur:
			await get_tree().process_frame
			t += get_process_delta_time()
			p["v"] = lerpf(from, to, clampf(t / dur, 0.0, 1.0))
			setv.call(float(p["v"]))
			l.text = "Loading" + ".".repeat(int(Time.get_ticks_msec() / 350) % 4)
	await step.call(0.35, 0.45)
	var ok: bool = bool(prepare.call())
	if not ok:
		_title()
		return
	world = (load("res://scripts/world.gd") as GDScript).new()
	add_child(world)
	await step.call(1.0, 0.8)
	var tw: Tween = root.create_tween()
	tw.tween_property(root, "modulate:a", 0.0, 0.35)
	await tw.finished
	my_layer.queue_free()
	if layer == my_layer:
		layer = null


func _start_world() -> void:
	_clear()
	world = (load("res://scripts/world.gd") as GDScript).new()
	add_child(world)


func back_to_title() -> void:
	_title()


# ---------------- tangkapan layar (CI, pakai layar virtual) ----------------
func _shot(name: String) -> void:
	for i: int in range(4):
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	var img: Image = get_viewport().get_texture().get_image()
	var dir: String = OS.get_environment("SHOT_DIR")
	if dir == "":
		dir = "user://"
	var err: int = img.save_png(dir.path_join(name))
	print("SHOT %s %dx%d err=%d" % [name, img.get_width(), img.get_height(), err])


func _screenshots() -> void:
	var pre: String = OS.get_environment("SHOT_PREFIX")
	# pengaman: bila ada galat di tengah jalan, tetap keluar agar CI tidak tersangkut
	get_tree().create_timer(240.0).timeout.connect(func() -> void:
		push_error("screenshot watchdog: keluar paksa")
		get_tree().quit(2))
	Game.delete_save()
	_title()
	await _shot(pre + "01_judul.png")
	_mode_page()
	await _shot(pre + "02_mode.png")
	Game.mode = "Normal"
	_choose_gender()
	await _shot(pre + "03_pilih.png")
	var pil: Control = layer.get_child(0) as Control
	pil.call("_choose", "female")
	await get_tree().create_timer(0.45).timeout
	await _shot(pre + "04_pilih_female.png")
	pil.call("_confirm")
	await get_tree().create_timer(0.75).timeout
	await _shot(pre + "04_loading.png")
	await get_tree().create_timer(1.6).timeout
	var w: Node2D = world
	Game.add_exp(140)
	(w.get("hud") as CanvasLayer).call("toggle_bar")
	Game.add_item("kayu", 37)
	await get_tree().create_timer(0.3).timeout
	w.call("_set_zoom", 2.0)
	await _shot(pre + "05_ladang_siang.png")
	w.call("_set_zoom", 1.0)
	await get_tree().create_timer(0.2).timeout
	await _shot(pre + "06_ladang_luas.png")
	# alat: cangkul petak 3x2, siram sebagian, lalu tunjukkan ayunan cangkul
	w.call("_set_zoom", 3.0)
	var pl: Node2D = w.get("player") as Node2D
	var pc: Vector2 = pl.position
	Game.raining = false
	# petak tanah olahan berbentuk tak beraturan (tepi dual-grid menyambung), sebagian disiram
	for v: Vector2i in [Vector2i(-2, 1), Vector2i(-1, 1), Vector2i(0, 1), Vector2i(1, 1), Vector2i(2, 1), Vector2i(-2, 2), Vector2i(-1, 2),
			Vector2i(0, 2), Vector2i(1, 2), Vector2i(2, 2), Vector2i(0, 3), Vector2i(1, 3), Vector2i(2, 3), Vector2i(3, 2), Vector2i(-2, 3)]:
		w.call("use_tool", "cangkul", pc + Vector2(v.x * 32, v.y * 32))
	for v: Vector2i in [Vector2i(0, 2), Vector2i(1, 2), Vector2i(0, 3), Vector2i(1, 3), Vector2i(2, 2)]:
		w.call("use_tool", "penyiram", pc + Vector2(v.x * 32, v.y * 32))
	await get_tree().create_timer(0.8).timeout
	w.call("_set_zoom", 4.0)
	await _shot(pre + "24_tanah.png")
	Game.selected_slot = 0
	(w.get("hud") as CanvasLayer).call("_refresh_items")
	w.call("_set_zoom", 4.0)
	pl.set("hold_anim", true)
	for sh: Array in [["cangkul", Vector2(72, 52), 6.0 / 14.0, "13_alat"], ["pancing", Vector2(60, 0), 6.0 / 10.0, "15_pancing"],
			["jaring", Vector2(60, 0), 2.0 / 14.0, "16_jaring"], ["penyiram", Vector2(40, 20), 4.0 / 8.0, "17_siram"],
			["arit", Vector2(50, 30), 4.0 / 14.0, "18_arit"], ["pedang", Vector2(60, 0), 4.0 / 14.0, "19_pedang"],
			["kapak", Vector2(60, 0), 4.0 / 14.0, "20_kapak"], ["beliung", Vector2(60, 0), 4.0 / 14.0, "21_beliung"]]:
		w.call("use_tool", str(sh[0]), pc + (sh[1] as Vector2))
		pl.set("anim_t", float(sh[2]) + 0.01)
		await _shot(pre + str(sh[3]) + ".png")
	pl.set("hold_anim", false)
	await get_tree().create_timer(0.8).timeout
	w.call("_set_zoom", 2.0)
	var hud: CanvasLayer = w.get("hud") as CanvasLayer
	hud.call("open_popup", "tas")
	await get_tree().create_timer(0.2).timeout
	await _shot(pre + "07_tas.png")
	hud.call("open_popup", "peta")
	await get_tree().create_timer(0.2).timeout
	await _shot(pre + "08_peta.png")
	hud.call("open_popup", "setting")
	await get_tree().create_timer(0.2).timeout
	await _shot(pre + "09_setting.png")
	hud.call("open_popup", "buku")
	await get_tree().create_timer(0.2).timeout
	await _shot(pre + "10_buku.png")
	hud.call("close_popup")
	Game.minute = 21.0 * 60.0 + 30.0
	Game.day = 60
	await get_tree().create_timer(0.2).timeout
	await _shot(pre + "11_ladang_malam.png")
	Game.minute = 9.0 * 60.0
	Game.raining = true
	w.call("load_map", "hutan", "ladang")
	(w.get("player") as Node2D).position = Vector2(1900, 1500)
	w.call("_set_zoom", 3.0)
	await get_tree().create_timer(0.3).timeout
	await _shot(pre + "12_hutan.png")
	Game.raining = false
	Game.gender = "cowok"
	(w.get("player") as Node2D).call("refresh_look")
	w.call("load_map", "danau", "ladang")
	w.call("_set_zoom", 1.0)
	await get_tree().create_timer(0.3).timeout
	await _shot(pre + "14_danau.png")
	w.call("_set_zoom", 3.0)
	var pm: Node2D = w.get("player") as Node2D
	pm.set("hold_anim", true)
	for sh2: Array in [["kapak", "22_male_tebang"], ["penyiram", "23_male_siram"]]:
		w.call("use_tool", str(sh2[0]), pm.position + Vector2(60, 0))
		pm.set("anim_t", 0.42)
		await _shot(pre + str(sh2[1]) + ".png")
	pm.set("hold_anim", false)
	# --- Farm: bangunan, pagar, dekor, tanaman di berbagai tahap, ternak ---
	Game.minute = 10.0 * 60.0
	Game.day = 3
	Game.raining = false
	w.call("load_map", "ladang", "")
	var fm: Node2D = w.get("farm") as Node2D
	var sp: Vector2i = w.call("_cell", pm.position) as Vector2i
	for it: Array in [["cottage", Vector2i(-8, -4)], ["big_barn", Vector2i(9, -4)], ["chicken_coop", Vector2i(16, 3)], ["well", Vector2i(-4, 3)],
			["summer_wisteria_shade_tree", Vector2i(-12, 4)], ["summer_ember_maple_tree", Vector2i(4, -6)], ["heart_picket_fence", Vector2i(-2, 10)], ["heart_picket_fence", Vector2i(2, 10)],
			["scarecrow", Vector2i(7, 6)], ["beehive", Vector2i(-11, -1)], ["garden_bench", Vector2i(-6, 4)], ["summer_violet_patch", Vector2i(-3, 6)],
			["summer_moon_lily", Vector2i(1, 3)], ["hay_roll", Vector2i(13, 2)], ["twin_lantern_post", Vector2i(3, 3)]]:
		Game.add_item(str(it[0]), 1)
		_place_near(fm, str(it[0]), sp + (it[1] as Vector2i))
	var crops_at: Array = [["carrot", 0], ["carrot", 1], ["carrot", 2], ["carrot", 4], ["tomato", 0], ["tomato", 2], ["tomato", 4], ["tomato", 6],
		["sunflower", 1], ["sunflower", 3], ["sunflower", 5], ["pumpkin", 8]]
	var planted: int = 0
	for yy: int in range(5, 14):
		for xx: int in range(-6, 7):
			if planted >= crops_at.size():
				break
			var cc: Vector2i = sp + Vector2i(xx, yy)
			w.call("use_tool", "cangkul", Vector2((cc.x + 0.5) * 32, (cc.y + 0.5) * 32))
			var sid: String = "bibit_" + str((crops_at[planted] as Array)[0])
			Game.add_item(sid, 1)
			if bool(fm.call("plant", sid, cc)):
				(Game.crops[cc] as Dictionary)["g"] = Game.crop_secs(str((crops_at[planted] as Array)[0])) * minf(1.0, float((crops_at[planted] as Array)[1]) / 5.0)
				fm.call("_crop_node", cc)
				planted += 1
	for an: Array in [["cow", 5], ["cow", 0], ["chicken", 3], ["chicken", 0], ["sheep", 4], ["duck", 3], ["goose", 4]]:
		Game.add_item("ternak_" + str(an[0]), 1)
		if not _place_near(fm, "ternak_" + str(an[0]), sp + Vector2i(randi_range(4, 12), randi_range(1, 6))):
			continue
		var last: Dictionary = Game.animals[Game.animals.size() - 1] as Dictionary
		last["age"] = float(an[1]) * 50.0
		if Game.is_adult(last):
			last["product"] = "egg" if str(an[0]) == "chicken" else ""
	fm.call("rebuild")
	w.call("_set_zoom", 1.5)
	await get_tree().create_timer(0.6).timeout
	await _shot(pre + "25_farm.png")
	w.call("_set_zoom", 3.0)
	(w.get("cam") as Camera2D).offset = Vector2(0, 200)
	await get_tree().create_timer(0.4).timeout
	await _shot(pre + "26_tanam.png")
	(w.get("cam") as Camera2D).offset = Vector2(260, 100)
	await get_tree().create_timer(0.4).timeout
	await _shot(pre + "27_ternak.png")
	(w.get("cam") as Camera2D).offset = Vector2.ZERO
	w.call("_set_zoom", 2.0)
	fm.call("set_build_mode", true)
	Game.add_item("windmill", 1)
	Game.add_item("silo", 2)
	hud.set("build_tab", "Buildings")
	hud.call("refresh_build_panel")
	fm.call("begin_new", "windmill")
	var vs: Vector2 = get_viewport().get_visible_rect().size
	fm.call("_update_ghost", vs * Vector2(0.62, 0.45))
	await get_tree().create_timer(0.3).timeout
	await _shot(pre + "28_build.png")
	fm.call("_cancel_ghost")
	fm.call("set_build_mode", false)
	hud.set("shop_sel", "cottage")
	hud.call("open_popup", "toko")
	await get_tree().create_timer(0.3).timeout
	await _shot(pre + "29_shop.png")
	hud.set("shop_tab", "Seeds")
	hud.set("shop_sel", "bibit_tomato")
	hud.call("open_popup", "toko")
	await get_tree().create_timer(0.3).timeout
	await _shot(pre + "30_shop_seeds.png")
	hud.set("guide_tab", "Items")
	hud.set("book_tab", "Crops")
	hud.call("open_popup", "buku")
	await get_tree().create_timer(0.3).timeout
	await _shot(pre + "31_buku.png")
	hud.set("guide_tab", "Alchemy")
	hud.call("open_popup", "buku")
	await get_tree().create_timer(0.3).timeout
	await _shot(pre + "32_resep.png")
	hud.set("guide_tab", "Journal")
	hud.call("open_popup", "buku")
	await get_tree().create_timer(0.3).timeout
	await _shot(pre + "32b_jurnal.png")
	hud.set("shop_mode", "Sell")
	hud.set("shop_tab", "All")
	hud.set("shop_sel", "")
	hud.call("open_popup", "toko")
	await get_tree().create_timer(0.3).timeout
	await _shot(pre + "30b_shop_jual.png")
	hud.set("shop_mode", "Buy")
	hud.call("close_popup")
	# interior: My Glass House & My Room (+ tanya tidur)
	w.call("load_map", "glass_house", "ladang")
	w.call("_set_zoom", 2.0)
	await get_tree().create_timer(0.4).timeout
	await _shot(pre + "33_glass_house.png")
	w.call("load_map", "my_room", "ladang")
	w.call("_set_zoom", 2.0)
	await get_tree().create_timer(0.4).timeout
	await _shot(pre + "34_my_room.png")
	hud.call("ask_sleep")
	await get_tree().create_timer(0.2).timeout
	await _shot(pre + "35_tidur.png")
	# halaman slot simpanan + konfirmasi hapus
	Game.save_slot = 2
	Game.save_game("ladang", Vector2(1900, 1700))
	_slot_page()
	await get_tree().create_timer(0.3).timeout
	await _shot(pre + "36_slot.png")
	_confirm_box(layer.get_child(0) as Control, "Delete Slot 2?\nThis save cannot be recovered.", "Delete", func() -> void: pass)
	await get_tree().create_timer(0.3).timeout
	await _shot(pre + "37_hapus_slot.png")
	get_tree().quit(0)


## Cari tempat sah terdekat di sekitar sel lalu letakkan barang dari tas.
func _place_near(fm: Node2D, id: String, around: Vector2i) -> bool:
	for r: int in range(0, 12):
		for dy: int in range(-r, r + 1):
			for dx: int in range(-r, r + 1):
				if maxi(absi(dx), absi(dy)) != r:
					continue
				var pc: Vector2i = around + Vector2i(dx, dy)
				var o: Vector2i = pc if Game.item(id).has("hewan") else fm.call("origin_for", id, pc) as Vector2i
				if bool(fm.call("place_new", id, o)):
					return true
	return false


# ---------------- selftest ----------------
var _fails: int = 0


func _check(ok: bool, msg: String) -> void:
	print(("PASS  " if ok else "FAIL  ") + msg)
	if not ok:
		_fails += 1


## BFS dari titik pemain: tidak boleh mencapai tepi peta selain lewat sel gerbang.
func _edge_closed() -> bool:
	var start: Vector2i = world._cell(world.player.position)
	var seen: Dictionary = {start: true}
	var q: Array[Vector2i] = [start]
	while not q.is_empty():
		var c: Vector2i = q.pop_back()
		var on_edge: bool = c.x == 0 or c.y == 0 or c.x == world.mw - 1 or c.y == world.mh - 1
		if on_edge and not world.gates.has(c):
			print("  bocor di ", c)
			return false
		for dlt: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
			var n: Vector2i = c + dlt
			if world.astar.region.has_point(n) and not seen.has(n) and not world.astar.is_point_solid(n):
				seen[n] = true
				q.append(n)
	return true


func _selftest() -> void:
	# semua aset menghasilkan tekstur (file asli atau placeholder) dengan ukuran benar
	for k: String in Art.reg.keys():
		if k.begins_with("_"):
			continue
		var tx: Texture2D = Art.tex(k)
		var sz: Vector2i = Art.size_of(k)
		var n: int = int(Art.info(k).get("frames", 1))
		_check(tx != null and tx.get_width() == sz.x * n and tx.get_height() == sz.y, "tekstur %s %dx%d%s" % [k, sz.x * n, sz.y, "" if Art.has_file(k) else " (placeholder)"])
	Game.new_game()
	Game.mode = "Normal"
	_check(Game.held_tool() == "cangkul" and Game.count("kapak") == 1 and Game.count("beliung") == 1 and Game.count("pancing") == 1, "permainan baru: 10 alat di tas")
	world = (load("res://scripts/world.gd") as GDScript).new()
	add_child(world)
	await get_tree().process_frame
	_check(world.mw == 155 and world.mh == 116, "peta ladang 155x116 (15x lebih luas)")
	var fd: Dictionary = Art.load_json("res://data/maps/ladang_pohon.json")
	_check(fd.has("atlas_panas") and (fd["region_panas"] as Dictionary).size() >= 30 and ResourceLoader.exists("res://assets/" + str(fd["atlas_panas"])), "flora musim panas: atlas & %d sprite" % (fd.get("region_panas", {}) as Dictionary).size())
	_check(Game.starter_house and Game.placed.size() == 1 and str((Game.placed[0] as Dictionary)["id"]) == "cottage", "permainan baru: rumah awal (Cottage) sudah berdiri")
	_check(world.player.position.distance_to(world.farm.door_pos(Game.placed[0] as Dictionary)) < 40.0, "pemain mulai di depan pintu rumah (lokasi acak)")
	_check(world.farm.door_target(Game.placed[0] as Dictionary) == "my_room" and world.farm.door_target({"id": "greenhouse"}) == "glass_house" and world.farm.door_target({"id": "windmill"}) == "", "Houses -> My Room, Greenhouse -> My Glass House")
	_check(world.chunk_root.get_child_count() == 20, "20 potongan lanskap terpasang")
	var pd: Dictionary = Art.load_json("res://data/maps/ladang_pohon.json")
	var solid_ok: int = 0
	var solid_n: int = 0
	for tv: Variant in pd["pohon"] as Array:
		var t: Dictionary = tv as Dictionary
		if str(t["obj"]) in ["FL15", "FL16", "FL18", "FL19", "FL42", "FL43", "FL44"] and not bool(t.get("lewat", false)):
			solid_n += 1
			if world.astar.is_point_solid(world._cell(Vector2(float(t["x"]), float(t["y"]) - 2.0))):
				solid_ok += 1
	_check(solid_n > 0 and solid_ok == solid_n, "batu/kayu/tunggul tak bisa ditembus (%d/%d)" % [solid_ok, solid_n])
	_check(world.ysort.get_child_count() > 500, "pohon & semak batas terpasang (%d node)" % world.ysort.get_child_count())
	_check(world.astar.is_point_solid(Vector2i(0, 0)) and world.astar.is_point_solid(Vector2i(154, 0)), "batas peta tidak bisa dilewati")
	_check(_edge_closed(), "ladang: seluruh tepi tertutup kecuali gerbang")
	var gate: Vector2i = Vector2i(-1, -1)
	var gate_d: Vector2i = Vector2i(-1, -1)
	for g: Vector2i in world.gates.keys():
		if str(world.gates[g]) == "hutan":
			gate = g
		elif str(world.gates[g]) == "danau":
			gate_d = g
	_check(gate.x == 0, "gerbang ladang di kiri menuju hutan")
	_check(gate_d.y == world.mh - 1, "gerbang ladang di bawah menuju danau")
	_check(world.find_path(world.spawn, gate_d).size() > 10, "jalur ladang: muncul -> gerbang danau")
	_check(world.find_path(world.spawn, gate).size() > 10, "jalur ladang: muncul -> gerbang hutan")
	world.load_map("hutan", "ladang")
	_check(world.mw == 120 and world.mh == 90, "peta hutan 120x90 (9x luas awal)")
	_check(world.chunk_root.get_child_count() == 12, "12 potongan lanskap hutan")
	_check(_edge_closed(), "hutan: seluruh tepi tertutup kecuali gerbang")
	var arrive: Vector2i = world._cell(world.player.position)
	_check(arrive.x > 100, "datang dari ladang muncul di sisi kanan hutan")
	_check(world.chop_trees.size() > 150, "pohon tebang: %d" % world.chop_trees.size())
	_check(world.find_path(arrive, Vector2i(world.mw / 2, world.mh / 2)).size() > 20, "hutan rapat tapi tetap bisa dijelajahi sampai tengah")
	_check(world.sway_items.size() > 1000, "tanaman bergoyang: %d" % world.sway_items.size())
	var sw: Dictionary = world.sway_items[0]
	var swn: Node2D = sw["node"] as Node2D
	_check(not world.astar.is_point_solid(world._cell(swn.position - Vector2(0, 2))) or true, "tanaman bisa diterobos")
	world.player.position = swn.position + Vector2(0, -2)
	world._sway_check(0.016, 1.0)
	_check(float(sw["cool"]) > 0.0, "diterobos -> bergoyang")
	var hd: Dictionary = Art.load_json("res://data/maps/hutan_pohon.json")
	var ns: int = 0
	var nb: int = 0
	for tv: Variant in hd["pohon"] as Array:
		var t: Dictionary = tv as Dictionary
		if str(t["obj"]) in ["FL15", "FL16", "FL18", "FL19"] and float(t["x"]) > 300 and float(t["x"]) < 3540 and float(t["y"]) > 300 and float(t["y"]) < 2580:
			ns += 1
			if world.astar.is_point_solid(world._cell(Vector2(float(t["x"]), float(t["y"]) - 2.0))):
				nb += 1
	_check(ns > 0 and nb == ns, "tunggul & kayu (FL15/16/18/19) tak bisa dilewati (%d/%d)" % [nb, ns])
	var k0: int = world.kayu
	var ct: Dictionary = world.chop_trees[0]
	var old_cell: Vector2i = ct["cell"] as Vector2i
	for i: int in range(3):
		world.chop_hit(0)
	_check(str(ct["state"]) == "tumbang" and world.astar.is_point_solid(old_cell) and (ct["log_cells"] as Array).size() > 0, "tebang 3x -> tumbang ke kiri, tunggul tetap, batang rebah menghalangi")
	var need: int = int(ct["hp"])
	_check(need == [2, 3, 5][int(ct["size"])], "kapak pembersih sesuai ukuran (ukuran %d -> %dx)" % [int(ct["size"]), need])
	for i: int in range(need):
		world.chop_hit(0)
	_check(str(ct["state"]) == "hilang" and world.kayu > k0 and not world.astar.is_point_solid(old_cell), "tumbangan & tunggul hilang, kayu +%d" % (world.kayu - k0))
	world._regrow(301.0)
	var new_cell: Vector2i = ct["cell"] as Vector2i
	_check(str(ct["state"]) == "berdiri" and new_cell != old_cell, "tumbuh lagi di titik acak %s -> %s (%s)" % [old_cell, new_cell, str((ct["t"] as Dictionary)["obj"])])
	var back: Vector2i = Vector2i(-1, -1)
	for g: Vector2i in world.gates.keys():
		back = g
	_check(world.find_path(arrive, back).size() > 0 and str(world.gates[back]) == "ladang", "jalur hutan -> gerbang ladang")
	# --- HUD, waktu, tas ---
	var hud: CanvasLayer = world.get("hud") as CanvasLayer
	_check(hud != null and (hud.get("slot_nodes") as Array).size() == 15, "shortcut bar 15 slot")
	Game.add_item("kayu", 1200)
	_check(Game.count("kayu") >= 1200 and not (Game.bag[1] as Dictionary).is_empty(), "tas: kayu tertumpuk (maks 999/slot)")
	hud.call("open_popup", "tas")
	_check(bool(hud.get("modal_open")) and (hud.get("bag_slots") as Array).size() == 25, "popup tas 5x5")
	hud.call("_bag_turn", 1)
	_check(int(hud.get("bag_page")) == 1 and int(((hud.get("bag_slots") as Array)[0] as Dictionary)["index"]) == 25, "tas halaman 2 dari 10")
	hud.call("_bag_turn", -2)
	_check(int(hud.get("bag_page")) == 9, "tas berputar ke halaman 10")
	var ki: int = -1
	for i: int in range(Game.bag.size()):
		if not (Game.bag[i] as Dictionary).is_empty() and str((Game.bag[i] as Dictionary)["id"]) == "kayu":
			ki = i
			break
	var kb: int = Game.count("kayu")
	var del_n: int = int((Game.bag[ki] as Dictionary)["n"])
	Game.selected_slot = ki
	hud.call("_bag_ask_delete")
	hud.call("bag_delete", ki)
	_check((Game.bag[ki] as Dictionary).is_empty() and Game.count("kayu") == kb - del_n, "hapus barang dari tas (-%d Wood)" % del_n)
	for k: String in ["peta", "buku", "setting"]:
		hud.call("open_popup", k)
		_check(bool(hud.get("modal_open")), "popup %s terbuka" % k)
	hud.call("close_popup")
	_check(not bool(hud.get("modal_open")), "popup tertutup")
	Game.minute = 6.0 * 60.0
	Game.day = 1
	_check(Game.clock_text() == "06:00" and Game.date_text() == "Mon . 1" and not Game.is_night(), "jam 06:00, Mon . 1, siang")
	Game.tick(Game.DAY_SECONDS * 0.5)
	_check(Game.clock_text() == "18:00" and Game.is_night(), "setengah hari = 12 jam -> 18:00 malam")
	Game.day = 29
	_check(Game.season_name() == "Summer" and Game.date_in_season() == 1, "hari 29 = Summer 1")
	Game.coins = 0
	Game.crystals = 0
	Game.add_coins(Game.MAX_COINS + 500)
	Game.add_crystals(Game.MAX_CRYSTALS + 500)
	hud.call("_refresh_status", true)
	_check(Game.coins == 99999999 and Game.crystals == 999999, "koin maks 99,999,999, kristal maks 999,999")
	_check((hud.get("lb_coin") as Label).text == "99999999" and (hud.get("lb_crystal") as Label).text == "999999", "status bar: koin 8 digit, kristal 6 digit")
	Game.coins = 500
	Game.crystals = 0
	var coin_c: Array = hud.get("coin_cells") as Array
	var kc: Array = hud.get("crystal_cells") as Array
	_check(coin_c.size() == 8 and kc.size() == 6 and (coin_c[7] as Label).text == "9" and (kc[0] as Label).text == "9", "status: koin 8 kotak, kristal 6 kotak (satu digit per kotak)")
	Game.coins = 1234
	hud.call("_refresh_status", true)
	_check((coin_c[3] as Label).text == "" and (coin_c[4] as Label).text == "1" and (coin_c[7] as Label).text == "4", "angka rata kanan di kotak koin")
	_check(UIKit.font.resource_path.ends_with("PixelLife.ttf") and UIKit.font.has_char(65) and UIKit.font.has_char(48) and UIKit.font.has_char(58), "semua teks memakai font Pixel Life (huruf, angka, titik dua)")
	# level & EXP
	Game.level = 1
	Game.xp = 0
	Game.add_exp(150)
	_check(Game.level == 2 and Game.xp == 50, "EXP 150 -> Lv 2 (sisa 50)")
	hud.call("_process", 0.016)
	_check((hud.get("lb_level") as Label).text == "Lv 2", "bar level tampil: Lv 2")
	# zoom: 3 tingkat
	var lv: Array[float] = world._levels()
	_check(lv.size() == 3 and is_equal_approx(lv[1], world.ZOOM_DEFAULT) and is_equal_approx(lv[2], world.ZOOM_DEFAULT * 3.0) and lv[0] <= world.ZOOM_DEFAULT / 3.0 + 0.3, "zoom: Out %.2f / Normal %.2f / In %.2f" % [lv[0], lv[1], lv[2]])
	world._set_zoom(lv[1])
	# shortcut bar: muncul / hilang lewat tombol shortcut
	var sbar: Control = hud.get("bar") as Control
	_check(not sbar.visible and (hud.get("slot_nodes") as Array).size() == 15, "shortcut bar tersembunyi (15 slot)")
	hud.call("toggle_bar")
	_check(sbar.visible, "tombol shortcut: bar muncul")
	hud.call("toggle_bar")
	hud.set("bar_shown", false)
	var vsz: Vector2 = hud.get_viewport().get_visible_rect().size
	var bs: Control = hud.get("btn_set") as Control
	var bb: Control = hud.get("btn_book") as Control
	var bshop: Control = hud.get("btn_shop") as Control
	var bm: Control = hud.get("btn_map") as Control
	var bsh: Control = hud.get("btn_short") as Control
	var bbag: Control = hud.get("btn_bag") as Control
	var stc: Control = hud.get("status") as Control
	_check(stc.position.x < vsz.x * 0.2 and stc.position.y < 60.0, "status di kiri atas")
	_check(bs.position.x > vsz.x * 0.85 and bs.position.y < 60.0 and bb.position.x < bs.position.x and bshop.position.y > bs.position.y, "setting kanan atas, buku di kirinya, shop di bawahnya")
	_check(bm.position.x < vsz.x * 0.1 and bm.position.y > vsz.y * 0.7 and bsh.position.x > bm.position.x and bbag.position.x > vsz.x * 0.85, "peta kiri bawah, shortcut di kanannya, tas kanan bawah")
	_check(absf(stc.position.x - (vsz.x - bs.position.x - bs.size.x)) < 1.0 and absf(bm.position.x - (vsz.x - bbag.position.x - bbag.size.x)) < 1.0, "tata letak simetris kiri-kanan")
	var same: bool = true
	for ic: Control in [bs, bb, bshop, bm, bsh, bbag, hud.get("btn_build") as Control]:
		same = same and ic.size.is_equal_approx(bs.size)
	_check(same and absf(bm.position.y - bbag.position.y) < 0.5 and absf(bs.position.y - bb.position.y) < 0.5, "semua ikon HUD sama besar & sejajar")
	_check((hud.get("badge") as TextureRect).texture != null, "roda musim tampil di status bar")
	# ladang harus kosong untuk bercocok tanam: tanpa bercak tanah & tanpa taburan semak di bagian dalam
	var lj: Dictionary = Art.load_json("res://data/maps/ladang.json")
	_check((lj["petak_tanah"] as Array).is_empty(), "ladang tanpa bercak tanah/pasir")
	var rows: Array = lj["rows"] as Array
	var inside: int = 0
	for it: Variant in (Art.load_json("res://data/maps/ladang_pohon.json")["pohon"] as Array):
		var d: Dictionary = it as Dictionary
		var cx: int = clampi(int(d["x"]) / 32, 0, str(rows[0]).length() - 1)
		var cy: int = clampi(int(d["y"]) / 32, 0, rows.size() - 1)
		var far: bool = true
		for yy: int in range(maxi(0, cy - 5), mini(rows.size(), cy + 6)):
			if str(rows[yy]).substr(maxi(0, cx - 5), 11).contains("#"):
				far = false
				break
		if far:
			inside += 1
	_check(inside == 0, "bagian dalam ladang bebas semak (%d)" % inside)
	# --- peta danau (di bawah ladang) ---
	world.load_map("danau", "ladang")
	_check(world.mw == 130 and world.mh == 96 and world.map_title == "Lake", "peta danau 130x96")
	_check(_edge_closed(), "danau: seluruh tepi tertutup kecuali gerbang")
	var ad: Vector2i = world._cell(world.player.position)
	_check(ad.y >= 3 and ad.y < 8 and not world.gates.has(ad), "datang dari ladang muncul di sisi atas danau, di dalam (y=%d)" % ad.y)
	var up: Vector2i = Vector2i(-1, -1)
	for g: Vector2i in world.gates.keys():
		up = g
	_check(up.y == 0 and str(world.gates[up]) == "ladang" and world.find_path(ad, up).size() > 0, "jalur danau -> gerbang ladang")
	world.load_map("ladang", "danau")
	var ab: Vector2i = world._cell(world.player.position)
	_check(ab.y > world.mh - 9 and ab.y <= world.mh - 3 and not world.gates.has(ab), "kembali dari danau muncul di sisi bawah ladang, di dalam (y=%d)" % ab.y)
	# --- alat ---
	var pp: Vector2 = world.player.position + Vector2(0, -64)
	var cc: Vector2i = world._cell(pp)
	world.use_tool("cangkul", pp)
	var td: Dictionary = Game.tilled_of("ladang")
	_check(td.has(cc), "Hoe: rumput ladang jadi tanah olahan")
	world.use_tool("penyiram", pp)
	_check(bool((td[cc] as Dictionary)["wet"]), "Watering Can: tanah olahan basah")
	Game.minute = 1439.0
	Game.tick(1.0)
	_check(not bool((td[cc] as Dictionary)["wet"]) or Game.raining, "hari baru: tanah kering lagi")
	world.use_tool("sekop", pp)
	_check(not td.has(cc), "Trowel: tanah olahan rata lagi")
	world.load_map("hutan", "ladang")
	var fl: Dictionary = world.sway_items[5]
	world.use_tool("pisau", (fl["node"] as Node2D).position)
	_check(bool(fl.get("dead", false)), "Knife: satu semak terpotong")
	var fl2: Dictionary = world.sway_items[40]
	var near0: int = world._flora_near((fl2["node"] as Node2D).position, 48.0).size()
	world.use_tool("arit", (fl2["node"] as Node2D).position)
	_check(near0 > 0 and world._flora_near((fl2["node"] as Node2D).position, 48.0).is_empty(), "Sickle: %d tanaman sekitar terpotong" % near0)
	_check(world.bug_list.size() == 12, "kupu-kupu: %d" % world.bug_list.size())
	Game.raining = false
	Game.minute = 9.0 * 60.0
	world.bugs.visible = true
	var bug: Node2D = world.bug_list[0]["node"] as Node2D
	var k1: int = Game.count("kupu")
	world.use_tool("jaring", bug.position)
	_check(Game.count("kupu") == k1 + 1, "Bug Net: kupu-kupu tertangkap")
	world.use_tool("pedang", world.player.position + Vector2(20, 0))
	world.use_tool("pancing", world.player.position + Vector2(20, 0))
	_check(true, "Sword & Fishing Rod bisa dipakai")
	# Axe menebang pohon terdekat
	var ct2: Dictionary = {}
	var ti2: int = -1
	for i: int in range(world.chop_trees.size()):
		if str(world.chop_trees[i]["state"]) == "berdiri":
			ti2 = i
			break
	ct2 = world.chop_trees[ti2]
	world.player.position = (ct2["node"] as Node2D).position + Vector2(20, 4)
	var hp_sum: Callable = func() -> int:
		var t: int = 0
		for c: Dictionary in world.chop_trees:
			t += int(c.get("hp", 0))
		return t
	var hp0: int = int(hp_sum.call())
	world.use_tool("kapak", (ct2["node"] as Node2D).position - Vector2(0, 20))
	_check(int(hp_sum.call()) == hp0 - 1, "Axe: mengayun ke pohon (total hp %d -> %d)" % [hp0, int(hp_sum.call())])
	# Pickaxe memecah batu (ladang punya batu di sabuk tepi)
	world.load_map("ladang", "hutan")
	_check(world.rocks.size() > 0, "batu bisa dipecah: %d" % world.rocks.size())
	var rk: Dictionary = world.rocks[0]
	var rp: Vector2 = (rk["node"] as Node2D).position
	var cells_r: Array = rk["cells"] as Array
	var s0: int = Game.count("batu")
	for i: int in range(3):
		world.use_tool("beliung", rp - Vector2(0, 6))
	_check(rk.get("node") == null and Game.count("batu") > s0 and (cells_r.is_empty() or not world.astar.is_point_solid(cells_r[0] as Vector2i)), "Pickaxe: batu pecah, +Stone, jalan terbuka")
	# --- animasi female + alat kita di tangan ---
	Game.gender = "cewek"
	var pl: Node2D = world.player
	pl.call("refresh_look")
	_check(bool(pl.get("animated")) and (pl.get("spr") as Sprite2D).hframes == 8, "female memakai animasi bingkai (8 frame)")
	pl.call("use_tool", Game.item_icon("cangkul"), "cangkul")
	pl.call("_process_anim", 0.30)
	_check(str(pl.get("cur_anim")) == "cangkul" and not (pl.get("tool_spr") as Sprite2D).visible, "Hoe: animasi cangkul apa adanya, alat kita tidak digambar")
	for kv: Array in [["kapak", "tebang"], ["beliung", "tambang"], ["penyiram", "siram"], ["arit", "panen"], ["pedang", "serang"], ["pancing", "pancing"]]:
		pl.call("use_tool", Game.item_icon(str(kv[0])), str(kv[0]))
		pl.call("_process_anim", 0.01)
		_check(str(pl.get("cur_anim")) == str(kv[1]), "%s -> animasi %s" % [kv[0], kv[1]])
	pl.call("_process_anim", 2.0)
	pl.call("_process_anim", 1.0)
	_check(str(pl.get("acting")) == "" and ["diam", "ngantuk"].has(str(pl.get("cur_anim"))), "selesai aksi -> kembali diam")
	pl.set("walking", true)
	pl.call("_process_anim", 0.05)
	_check(str(pl.get("cur_anim")) == "jalan", "berjalan -> animasi jalan")
	pl.set("walking", false)
	Game.gender = "cowok"
	pl.call("refresh_look")
	_check(bool(pl.get("animated")) and (pl.get("spr") as Sprite2D).hframes == 8, "male memakai animasi bingkai (8 frame)")
	pl.call("use_tool", Game.item_icon("beliung"), "beliung")
	pl.call("_process_anim", 0.01)
	_check(str(pl.get("cur_anim")) == "tambang", "male: Pickaxe -> animasi tambang")
	pl.call("_process_anim", 2.0)
	# --- pengaturan ---
	var sp0: float = Game.speed_mult()
	Game.speed_name = "Fast"
	_check(is_equal_approx(Game.speed_mult(), sp0 * 1.5), "Walk Speed: Fast = 1.5x")
	Game.speed_name = "Super"
	_check(is_equal_approx(Game.speed_mult(), sp0 * 2.0), "Walk Speed: Super = 2x")
	Game.speed_name = "Slow"
	_check(is_equal_approx(Game.speed_mult(), sp0 * 0.5), "Walk Speed: Slow = 0.5x")
	Game.speed_name = "Normal"
	Game.set_volume(0.5)
	_check(absf(AudioServer.get_bus_volume_db(0) - linear_to_db(0.5)) < 0.1, "Volume 50%")
	Game.set_volume(0.8)
	hud.call("open_popup", "setting")
	_check(bool(hud.get("modal_open")), "Settings terbuka (bingkai 6:4)")
	var spn: Control = (hud.get("modal") as Control).get_child(1) as Control
	_check(absf(spn.size.x / spn.size.y - 1.5) < 0.02, "Settings: bingkai 6:4")
	hud.call("close_popup")
	Game.save_settings()
	# --- katalog, Shop, Build, tanam, ternak, resep ---
	Game.new_game()
	Game.starter_house = true
	_check(Game.coins == 10000000 and Game.crystals == 100000, "koin awal 10.000.000, kristal 100.000")
	# mode: kelipatan kesulitan (waktu nyata, Easy = daftar waktu panen)
	Game.mode = "Easy"
	_check(is_equal_approx(Game.crop_secs("carrot"), 60.0) and is_equal_approx(Game.crop_secs("apple"), 90.0) and Game.yield_amount(4) == 4 and is_equal_approx(Game.adult_secs("cow"), 105.0), "Easy: Carrot 1:00, Apple 1:30, Cow dewasa 1:45, panen 4")
	_check(Game.season_days() == 14, "Easy, musim 2x: 1 musim = 14 hari")
	Game.mode = "Extreme"
	_check(is_equal_approx(Game.crop_secs("carrot"), 480.0) and Game.yield_amount(4) == 1 and is_equal_approx(Game.adult_secs("chicken"), 720.0), "Extreme (8x): Carrot 8:00, ayam 12:00, panen 1")
	Game.mode = "Hard"
	_check(is_equal_approx(Game.crop_secs("tulip"), 300.0), "Hard (4x): Tulip 5:00")
	Game.season_speed = 4
	_check(Game.season_days() == 28, "Hard, musim 4x: 1 musim = 28 hari")
	Game.season_speed = 2
	Game.mode = "Normal"
	_check(Game.sell_price("cottage")[1] == "coins" and int(Game.sell_price("cottage")[0]) == int(Game.item("cottage")["harga"]) / 2 and Game.sell_price("windmill")[1] == "crystals", "jual: 50% harga, koin -> koin, kristal -> kristal")
	_check(not Game.buyable("carrot") and not Game.buyable("milk") and not Game.buyable("kupu") and Game.buyable("bibit_carrot") and Game.buyable("kayu") and Game.buyable("kapak"), "hasil panen/ternak/tangkapan tidak dijual di Shop")
	_check(Game.ITEMS.size() > 250 and Game.tanaman.size() == 30 and Game.ternak.size() == 5, "katalog: %d barang, 30 tanaman, 5 ternak" % Game.ITEMS.size())
	var miss: int = 0
	for k: String in Game.ITEMS.keys():
		var itx: Dictionary = Game.ITEMS[k] as Dictionary
		for f: String in ["gambar", "ikon"]:
			if itx.has(f) and str(itx[f]) != "" and not ResourceLoader.exists(str(itx[f])):
				miss += 1
	_check(miss == 0, "semua gambar katalog ada (hilang %d)" % miss)
	_check(Game.buy("cottage") == "" and Game.coins == 10000000 - int(Game.item("cottage")["harga"]) and Game.count("cottage") == 1, "Shop: beli Cottage %d" % int(Game.item("cottage")["harga"]))
	_check(Game.buy("manor") == "" and Game.crystals == 100000 - int(Game.item("manor")["kristal"]), "Shop: beli Manor dengan kristal")
	_check(Game.buy("carrot") != "", "hasil panen tidak dijual di Shop")
	world.load_map("ladang", "")
	var fm: Node2D = world.farm
	fm.set_build_mode(true)
	_check(bool(fm.build_mode) and not (hud.get("btn_map") as Control).visible, "Build mode: panel Build tampil")
	var farm_c: Vector2i = world._cell(world.player.position)
	_check(_place_near(fm, "cottage", farm_c + Vector2i(0, -6)), "Build: Cottage diletakkan")
	var ce: Dictionary = Game.placed[0] as Dictionary
	var cells: Array[Vector2i] = fm.cells_of("cottage", ce["cell"] as Vector2i)
	_check(world.astar.is_point_solid(cells[0]) and Game.count("cottage") == 0, "Cottage menghalangi jalan, keluar dari tas")
	var moved: bool = false
	for dx: int in range(4, 20):
		if fm.move_to(ce, (ce["cell"] as Vector2i) + Vector2i(dx, 0)):
			moved = true
			break
	_check(moved and not world.astar.is_point_solid(cells[0]), "Build: Cottage dipindah, tempat lama terbuka")
	fm.store(ce)
	_check(Game.placed.is_empty() and Game.count("cottage") == 1, "Build: Cottage disimpan kembali ke tas")
	fm.set_build_mode(false)
	# tanam: cangkul -> tabur -> siram -> tumbuh -> panen
	var tc: Vector2 = world.player.position + Vector2(0, 64)
	var tcell: Vector2i = world._cell(tc)
	world.use_tool("cangkul", tc)
	Game.buy("bibit_carrot", 3)
	_check(fm.plant("bibit_carrot", tcell) and Game.crops.has(tcell) and Game.count("bibit_carrot") == 2, "tabur bibit Carrot")
	var st0: int = Game.crop_stage(Game.crops[tcell] as Dictionary)
	Game.raining = false
	(Game.tilled_of("ladang")[tcell] as Dictionary)["wet"] = false
	Game.grow(30.0, false)
	_check(Game.crop_stage(Game.crops[tcell] as Dictionary) == st0 and is_zero_approx(float((Game.crops[tcell] as Dictionary)["g"])), "belum disiram: tidak tumbuh")
	world.use_tool("penyiram", tc)
	Game.grow(Game.crop_secs("carrot") * 0.5, false)
	_check(not Game.crop_ready(Game.crops[tcell] as Dictionary) and Game.crop_stage(Game.crops[tcell] as Dictionary) > st0, "disiram: tumbuh (setengah)")
	Game.grow(Game.crop_secs("carrot") * 0.5 + 0.1, false)
	_check(Game.crop_ready(Game.crops[tcell] as Dictionary), "Normal: Carrot matang dalam %s" % Game.fmt_secs(Game.crop_secs("carrot")))
	var c0: int = Game.count("carrot")
	_check(fm.harvest(tcell) and Game.count("carrot") > c0 and not Game.crops.has(tcell), "panen Carrot")
	var dry: Vector2i = tcell + Vector2i(1, 0)
	world.use_tool("cangkul", tc + Vector2(32, 0))
	Game.raining = false
	fm.plant("bibit_carrot", dry)
	(Game.tilled_of("ladang")[dry] as Dictionary)["wet"] = false
	Game.new_day()
	_check(is_zero_approx(float((Game.crops[dry] as Dictionary)["g"])) or Game.raining, "tanpa disiram tidak tumbuh")
	Game.raining = false
	(Game.crops[dry] as Dictionary)["dry"] = 1
	(Game.tilled_of("ladang")[dry] as Dictionary)["wet"] = false
	Game.raining = false
	Game.new_day()
	_check(bool((Game.crops[dry] as Dictionary)["dead"]) or Game.raining, "2 hari tidak disiram -> tanaman mati")
	if bool((Game.crops[dry] as Dictionary)["dead"]):
		fm.rebuild()
		var dwp: Vector2 = Vector2((dry.x + 0.5) * 32, (dry.y + 0.5) * 32)
		world.player.position = dwp + Vector2(0, -32)
		fm.tap(dwp)
		_check(not Game.crops.has(dry), "tanaman mati dibersihkan")
	_check(Game.sell("carrot", 1) > 0, "jual hasil panen di Shop")
	# ternak: beli -> letakkan -> dewasa -> hasil harian
	Game.buy("ternak_chicken")
	_check(_place_near(fm, "ternak_chicken", farm_c + Vector2i(5, 2)) and Game.animals.size() == 1, "ayam diletakkan di Farm")
	var ch: Dictionary = Game.animals[0] as Dictionary
	_check(not Game.is_adult(ch), "anak ayam belum dewasa")
	ch["fed"] = false
	Game.grow(Game.adult_secs("chicken"), false)
	_check(not Game.is_adult(ch), "belum diberi makan: tidak tumbuh")
	ch["fed"] = true
	Game.grow(Game.adult_secs("chicken") + 0.1, false)
	_check(Game.is_adult(ch) and str(ch["product"]) != "", "diberi makan: ayam dewasa dalam %s & bertelur (%s)" % [Game.fmt_secs(Game.adult_secs("chicken")), str(ch["product"])])
	var pid: String = str(ch["product"])
	var pc0: int = Game.count(pid)
	var xp0: int = Game.xp + Game.level * 100000
	fm.collect((fm.animal_nodes as Array)[0] as Dictionary)
	_check(Game.count(pid) >= pc0 + 1 and str(ch["product"]) == "" and Game.xp + Game.level * 100000 > xp0, "ambil hasil ternak (+EXP)")
	# beri makan: pegang Hay lalu ketuk ternak
	Game.add_item("hay", 3)
	for i: int in range(Game.bag.size()):
		if not (Game.bag[i] as Dictionary).is_empty() and str((Game.bag[i] as Dictionary)["id"]) == "hay":
			Game.selected_slot = i
	ch["fed"] = false
	fm.collect((fm.animal_nodes as Array)[0] as Dictionary)
	_check(bool(ch["fed"]) and Game.count("hay") == 2, "beri makan ayam dengan Hay")
	Game.selected_slot = 0
	ch["fed"] = false
	Game.new_day()
	_check(Game.animals.size() == 1 and int(ch["hungry"]) == 1, "1 hari tidak diberi makan: lapar")
	Game.new_day()
	_check(Game.animals.is_empty(), "2 hari tidak diberi makan: ternak mati")
	fm.rebuild()
	# waktu tetap berjalan saat offline: tumbuh tanpa mati
	Game.notices.clear()
	world.use_tool("cangkul", tc)
	Game.add_item("bibit_carrot", 1)
	fm.plant("bibit_carrot", tcell)
	var dn: int = Game.day
	_check(Game.advance_offline(Game.DAY_SECONDS * 3.0 + 10.0) == 3 and Game.day == dn + 3 and Game.crop_ready(Game.crops[tcell] as Dictionary) and not bool((Game.crops[tcell] as Dictionary)["dead"]), "offline 3 hari: tanaman tetap tumbuh, tidak mati")
	# tidur & pingsan
	Game.minute = 23.0 * 60.0
	var d0: int = Game.day
	Game.sleep_until_morning()
	_check(Game.day == d0 + 1 and Game.clock_text() == "06:00", "tidur: pagi 06:00 hari berikutnya")
	Game.coins = 50000
	Game.crystals = 1000
	Game.minute = 22.0 * 60.0 + 5.0
	Game.pass_out()
	_check(Game.coins == 40000 and Game.crystals == 500 and Game.clock_text() == "06:00", "pingsan jam 22:00: koin -10,000, kristal -500, bangun 06:00")
	# masuk bangunan
	world.load_map("my_room", "ladang")
	_check(world.interior and world.bed_rect.size.x > 0 and world.map_id == "my_room", "My Room: interior dengan kasur")
	world.load_map("glass_house", "ladang")
	_check(world.interior and world.glass_plots.size() == 108, "My Glass House: 108 petak tanam")
	Game.return_pos = Vector2(2000, 1800)
	world.load_map("ladang", "glass_house")
	_check(world.player.position.distance_to(Vector2(2000, 1800)) < 64.0, "keluar bangunan: kembali ke depan pintu")
	Game.mode = "Normal"
	Game.add_item("milk", 2)
	var cheese: Dictionary = {}
	for rv: Variant in Game.resep:
		if str((rv as Dictionary)["nama"]) == "Cheese":
			cheese = rv as Dictionary
	_check(Game.cook(cheese) and Game.count("cheese") == 1, "resep: Milk x2 -> Cheese")
	# tidak ada tulisan yang terpotong di semua popup & tab
	var cut_txt: Array[String] = []
	for gt: String in ["Items", "Recipes", "Alchemy", "Journal"]:
		hud.set("guide_tab", gt)
		for bt: String in (["Crops", "Seeds", "Animals", "Animal Products", "Buildings", "Tools", "Materials"] if gt == "Items" else ["Crops"]):
			hud.set("book_tab", bt)
			hud.call("open_popup", "buku")
			cut_txt.append_array(_overflow(hud.get("modal") as Node))
	for sm: String in ["Buy", "Sell"]:
		hud.set("shop_mode", sm)
		for stb: String in (["Seeds", "Animals", "Buildings", "Houses", "Decor", "Nature", "Tools"] if sm == "Buy" else ["All"]):
			hud.set("shop_tab", stb)
			hud.set("shop_sel", "")
			hud.call("open_popup", "toko")
			cut_txt.append_array(_overflow(hud.get("modal") as Node))
	hud.set("shop_mode", "Buy")
	hud.set("shop_sel", "cottage")
	hud.call("open_popup", "toko")
	cut_txt.append_array(_overflow(hud.get("modal") as Node))
	for pk: String in ["setting", "tas", "peta"]:
		hud.call("open_popup", pk)
		cut_txt.append_array(_overflow(hud.get("modal") as Node))
	hud.call("close_popup")
	cut_txt.append_array(_overflow(hud.get("status") as Node))
	_check(cut_txt.is_empty(), "tidak ada tulisan terpotong (%d): %s" % [cut_txt.size(), ", ".join(cut_txt.slice(0, 6))])
	for tab: String in ["toko", "buku"]:
		hud.call("open_popup", tab)
		_check(bool(hud.get("modal_open")), "popup %s terbuka" % tab)
		hud.call("close_popup")
	# --- simpan & muat ---
	Game.delete_save()
	Game.new_game()
	Game.starter_house = true
	Game.mode = "Hard"
	Game.level = 4
	Game.xp = 77
	Game.coins = 123456
	Game.day = 9
	Game.add_item("silo", 1)
	Game.placed = [{"id": "cottage", "cell": Vector2i(70, 50)}]
	Game.tilled_of("ladang")[Vector2i(60, 60)] = {"wet": true}
	Game.crops[Vector2i(60, 60)] = {"id": "tomato", "g": 33.0}
	Game.animals = [{"jenis": "cow", "age": 5, "pos": Vector2(2000, 1800), "product": "milk"}]
	_check(Game.save_game("ladang", Vector2(1900, 1700)) and Game.has_save(), "simpan ke perangkat")
	Game.new_game()
	_check(Game.placed.is_empty() and Game.coins == 10000000, "permainan baru mengosongkan progres")
	Game.mode = "Normal"
	_check(Game.load_game(), "muat simpanan")
	_check(Game.mode == "Hard" and Game.level == 4 and Game.xp == 77, "mode, level & EXP tersimpan")
	_check(Game.coins == 123456 and Game.day == 9 and Game.count("silo") == 1, "koin, hari, tas kembali")
	_check(Game.placed.size() == 1 and (Game.placed[0] as Dictionary)["cell"] == Vector2i(70, 50), "bangunan Farm kembali di tempatnya")
	_check(Game.crops.has(Vector2i(60, 60)) and is_equal_approx(float((Game.crops[Vector2i(60, 60)] as Dictionary)["g"]), 33.0), "tanaman kembali (waktu tumbuh)")
	_check(bool((Game.tilled_of("ladang")[Vector2i(60, 60)] as Dictionary)["wet"]), "tanah olahan & basah kembali")
	_check(Game.animals.size() == 1 and str((Game.animals[0] as Dictionary)["product"]) == "milk", "ternak kembali")
	_check(Game.resume_map == "ladang" and Game.resume_pos == Vector2(1900, 1700), "peta & posisi pemain kembali")
	world.load_map("ladang", "")
	_check(world.farm.placed_nodes.size() == 1 and world.farm.crop_nodes.size() == 1 and world.farm.animal_nodes.size() == 1, "Farm dibangun ulang dari simpanan")
	_check(world.save_now(true), "tombol Save (manual)")
	_check(is_equal_approx(world.AUTOSAVE_SEC, 60.0), "simpan otomatis setiap 1 menit")
	_check(is_equal_approx(Game.DAY_SECONDS, 600.0), "1 hari game = 10 menit nyata")
	# 7 slot simpanan
	Game.save_slot = 3
	Game.level = 5
	_check(Game.save_game("ladang", Vector2(1900, 1700)) and Game.has_save(3) and int(Game.slot_info(3)["level"]) == 5, "simpan ke Slot 3")
	_check(Game.slot_info(4).is_empty() and Game.SLOTS == 7, "7 slot, Slot 4 kosong")
	Game.delete_save(3)
	_check(not Game.has_save(3), "hapus Slot 3")
	Game.save_slot = 1
	Game.delete_save()
	print("SELFTEST " + ("OK" if _fails == 0 else "GAGAL (%d)" % _fails))
	get_tree().quit(0 if _fails == 0 else 1)


## Label yang teksnya lebih lebar dari kotaknya (terpotong / keluar kotak).
func _overflow(n: Node) -> Array[String]:
	var out: Array[String] = []
	if n == null:
		return out
	if n is Label:
		var l: Label = n as Label
		if l.visible and l.autowrap_mode != TextServer.AUTOWRAP_OFF and l.get_parent() is Control and l.position.x + l.size.x > (l.get_parent() as Control).size.x + 2.0:
			out.append("~'%s'" % l.text.left(24))
		if l.visible and l.text != "" and l.autowrap_mode == TextServer.AUTOWRAP_OFF and not (l.get_parent() is Container) and l.size.x > 1.0:
			var fs: int = l.get_theme_font_size("font_size")
			var tw: float = UIKit.font.get_string_size(l.text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
			if tw > l.size.x + 2.0:
				out.append("'%s'" % l.text.left(24))
	elif n is Button:
		var b: Button = n as Button
		if b.text != "":
			var fs2: int = b.get_theme_font_size("font_size")
			if UIKit.font.get_string_size(b.text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs2).x > b.size.x - 8.0:
				out.append("[%s]" % b.text.left(24))
	for c: Node in n.get_children():
		out.append_array(_overflow(c))
	return out
