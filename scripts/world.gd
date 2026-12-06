extends Node2D
## Dunia v7: peta petak 32 px dari data/maps/*.json, ketuk-untuk-jalan.
## Zoom = jarak KAMERA. Peta & detailnya tetap; karakter ikut membesar/mengecil di layar.
## Terjauh: seluruh peta memenuhi layar. Terdekat: x6. Di >= x1.5 zoom menempel ke angka bulat (piksel tajam).

const T: int = 32
const SPEED: float = 128.0  # piksel seni per detik (4 petak/detik)
## Zoom 3 tingkat: Zoom Out (normal / 3), Normal, Zoom In (normal x 3)
const ZOOM_DEFAULT: float = 2.0
const ZOOM_OUT: float = ZOOM_DEFAULT / 3.0
const ZOOM_MAX: float = ZOOM_DEFAULT * 3.0
const ZOOM_STEPS: Array[float] = [ZOOM_OUT, ZOOM_DEFAULT, ZOOM_MAX]
const ZOOM_NAMES: Array[String] = ["Zoom Out", "Normal", "Zoom In"]
const TAP_DIST: float = 24.0
const TAP_TIME: float = 0.45

const GATE_ZONE: int = 4
var gate_zone: Dictionary = {}
var legend: Dictionary = {}
var map_id: String = ""
var grid: PackedStringArray = PackedStringArray()
var mw: int = 0
var mh: int = 0
var astar: AStarGrid2D
var spawn: Vector2i = Vector2i.ZERO
var gates: Dictionary = {}       # Vector2i -> map tujuan
var buildings: Array[Dictionary] = []

var ground: Node2D
var ysort: Node2D
var player: Node2D
var cam: Camera2D
var path: PackedVector2Array = PackedVector2Array()
var pending: Dictionary = {}
var zoom_min: float = 1.0   # dihitung dari ukuran peta & layar (seluruh peta memenuhi layar)
var zoom_now: float = ZOOM_DEFAULT
var busy: bool = false
var chunk_root: Node2D
const FELL_HITS: int = 3                 # ayunan untuk menumbangkan pohon berdiri
const CLEAR_HITS: Array[int] = [2, 3, 5]  # ayunan membersihkan tumbangan + tunggul: kecil, sedang, besar
const REGROW_SECONDS: float = 300.0   # 1 hari permainan = 5 menit
var chop_trees: Array[Dictionary] = []
var tall_nodes: Array[Dictionary] = []   # pohon & bangunan tinggi: transparan saat pemain di belakangnya
var tree_faktor: Dictionary = {}
var chop_kinds: Array[String] = []   # jenis pohon tebang di peta ini (untuk tumbuh acak)
var chop_spots: Array[Vector2i] = []
var chop_atlas: Texture2D
var flora_season: String = ""
var flora_nodes: Array = []      # [holder, kode, skala, cermin] untuk ganti flora saat musim berganti
var flora_map: String = ""
var chop_regions: Dictionary = {}
var cut_tex: Dictionary = {}   # jenis -> {stump, top, cut}
var sway_items: Array[Dictionary] = []   # tanaman yang bergoyang saat diterobos
var sway_grid: Dictionary = {}
var rocks: Array[Dictionary] = []          # batu yang bisa dipecah dengan Pickaxe
const ROCK_CODES: Array[String] = ["FL42", "FL43", "FL44"]           # sel -> daftar indeks sway_items
var kayu: int = 0
var lbl_kayu: Label
var pinch_zoom0: float = 2.0
var zoom_target: float = 2.0
var pinching: bool = false
var snap_tw: Tween

var touches: Dictionary = {}
var pinch_ref: float = 0.0
var pinch_done: bool = false
var multi: bool = false
var pressing: bool = false
var press_pos: Vector2 = Vector2.ZERO
var press_t: float = 0.0

var hud: CanvasLayer
var farm: Node2D
var map_title: String = ""
var soil: Node2D                          # tanah olahan (digambar di atas lanskap)
var bugs: Node2D                          # kupu-kupu
var bug_list: Array[Dictionary] = []
const REACH: float = 1.6                  # jangkauan alat (petak) dari kaki pemain
const BUG_COUNT: int = 12
var tint: CanvasModulate
var toast: Label
var toast_tw: Tween
var fade: ColorRect
var interior: bool = false
var bed_rect: Rect2i = Rect2i()
var glass_plots: Dictionary = {}
var marker: Node2D
var marker_t: float = 0.0
var passing_out: bool = false
const AUTOSAVE_SEC: float = 60.0           # simpan otomatis setiap 1 menit
var autosave_t: float = 0.0


func _ready() -> void:
	legend = Art.load_json("res://data/legend.json")
	ground = Node2D.new()
	ground.draw.connect(_draw_ground)
	add_child(ground)
	chunk_root = Node2D.new()
	ground.add_child(chunk_root)
	soil = Node2D.new()
	soil.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS   # tileset 128 px/petak -> halus & tajam di semua zoom
	soil.draw.connect(_draw_soil)
	add_child(soil)
	ysort = Node2D.new()
	ysort.y_sort_enabled = true
	add_child(ysort)
	player = Node2D.new()
	player.set_script(load("res://scripts/player.gd"))
	ysort.add_child(player)
	cam = Camera2D.new()
	player.add_child(cam)
	bugs = Node2D.new()
	bugs.z_index = 5
	add_child(bugs)
	farm = Node2D.new()
	farm.set_script(load("res://scripts/farm.gd"))
	farm.set("world", self)
	add_child(farm)
	Game.day_changed.connect(func() -> void: soil.queue_redraw())
	_build_hud()
	get_viewport().size_changed.connect(func() -> void:
		_fit_zoom()
		_set_zoom(zoom_now))
	_ensure_marker()
	if Game.resume_map != "":
		load_map(Game.resume_map, "")
		if Game.resume_pos.x < 0.0 and bed_rect.size.x > 0:
			player.position = _center(_nearest_free(Vector2i(bed_rect.end.x, bed_rect.position.y + 1)))
		if Game.resume_pos.x >= 0.0:
			var rc: Vector2i = _nearest_free(_cell(Game.resume_pos))
			player.position = _center(rc)
		Game.resume_map = ""
	else:
		load_map("ladang", "")


# ---------------- peta ----------------
func load_map(id: String, from_gate: String) -> void:
	map_id = id
	var m: Dictionary = Art.load_json("res://data/maps/%s.json" % id)
	_load_chunks(str(m.get("chunks", "")))
	grid = PackedStringArray()
	for line: Variant in m.get("rows", []) as Array:
		grid.append(str(line))
	mh = grid.size()
	mw = grid[0].length() if mh > 0 else 0
	for c: Node in ysort.get_children():
		if c != player:
			ysort.remove_child(c)
			c.queue_free()
	gates.clear()
	buildings.clear()
	chop_trees.clear()
	tall_nodes.clear()
	sway_items.clear()
	sway_grid.clear()
	rocks.clear()
	astar = AStarGrid2D.new()
	astar.region = Rect2i(0, 0, mw, mh)
	astar.cell_size = Vector2(T, T)
	astar.offset = Vector2(T / 2.0, T / 2.0)
	astar.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
	astar.update()
	var arrive: Vector2i = Vector2i(-1, -1)
	for y: int in range(mh):
		for x: int in range(mw):
			var ch: String = grid[y][x]
			var L: Dictionary = legend.get(ch, {}) as Dictionary
			if bool(L.get("block", false)):
				astar.set_point_solid(Vector2i(x, y), true)
			if L.has("gate"):
				gates[Vector2i(x, y)] = str((m.get("gerbang", {}) as Dictionary).get(str(L["gate"]), ""))
			if bool(L.get("spawn", false)):
				spawn = Vector2i(x, y)
			if L.has("obj"):
				_place_object(str(L["obj"]), Vector2i(x, y), str(L.get("id", "")))
	if m.has("pohon"):
		_place_trees(str(m["pohon"]))
	# v8: zona gerbang - cukup masuk beberapa petak ke lorong gerbang untuk pindah peta (tidak perlu ke pinggir sekali)
	gate_zone.clear()
	if not bool(m.get("interior", false)):
		for g: Vector2i in gates.keys():
			var d: Vector2i = Vector2i(0, 0)
			if g.x == 0: d = Vector2i(1, 0)
			elif g.x == mw - 1: d = Vector2i(-1, 0)
			elif g.y == 0: d = Vector2i(0, 1)
			elif g.y == mh - 1: d = Vector2i(0, -1)
			if d == Vector2i.ZERO: continue
			for k: int in range(1, GATE_ZONE + 1):
				var zc: Vector2i = g + d * k
				if not astar.region.has_point(zc) or astar.is_point_solid(zc): break
				gate_zone[zc] = gates[g]
	# datang dari gerbang: muncul di samping gerbang yang menuju peta asal
	if from_gate != "":
		for g: Vector2i in gates.keys():
			if str(gates[g]) == from_gate:
				arrive = g
		if arrive.x >= 0:
			# masuk ke dalam peta, menjauh dari tepi gerbang (atas: lebih jauh, karena karakter tinggi)
			var st: Vector2i = Vector2i(0, -(GATE_ZONE + 2))
			if arrive.x == 0:
				st = Vector2i(GATE_ZONE + 2, 0)
			elif arrive.x == mw - 1:
				st = Vector2i(-(GATE_ZONE + 2), 0)
			elif arrive.y == 0:
				st = Vector2i(0, GATE_ZONE + 3)
			spawn = _nearest_free(arrive + st)
	player.position = _center(spawn)
	if id == "ladang" and (from_gate == "my_room" or from_gate == "glass_house") and Game.return_pos.x >= 0.0:
		player.position = _center(_nearest_free(_cell(Game.return_pos)))
	interior = bool(m.get("interior", false))
	bed_rect = Rect2i()
	if m.has("kasur"):
		var kr: Array = m["kasur"] as Array
		bed_rect = Rect2i(int(kr[0]), int(kr[1]), int(kr[2]) - int(kr[0]) + 1, int(kr[3]) - int(kr[1]) + 1)
	glass_plots = {}
	for pv: Variant in m.get("plot", []) as Array:
		glass_plots[Vector2i(int((pv as Array)[0]), int((pv as Array)[1]))] = true
	cam.limit_left = 0
	cam.limit_top = 0
	cam.limit_right = mw * T
	cam.limit_bottom = mh * T
	cam.reset_smoothing()
	path = PackedVector2Array()
	pending = {}
	map_title = str(m.get("nama", id))
	ground.queue_redraw()
	soil.queue_redraw()
	_spawn_bugs()
	farm.call("rebuild")
	_fit_zoom()
	_set_zoom(zoom_now)
	if hud != null:
		hud.call("on_map_changed")


func _place_object(key: String, cell: Vector2i, id: String) -> void:
	var info: Dictionary = Art.info(key)
	var foot: Array = info.get("foot", [1, 1]) as Array
	var fw: int = int(foot[0])
	var fh: int = int(foot[1])
	var kind: String = str(info.get("kind", "object"))
	var sz: Vector2i = Art.size_of(key)
	var spr: Sprite2D = Sprite2D.new()
	spr.texture = Art.tex(key)
	spr.centered = false
	var base: Vector2
	if kind == "building":
		# jangkar = kiri atas tapak; gambar berdiri di tepi bawah tapak
		for yy: int in range(cell.y, cell.y + fh):
			for xx: int in range(cell.x, cell.x + fw):
				if astar.region.has_point(Vector2i(xx, yy)):
					astar.set_point_solid(Vector2i(xx, yy), true)
		base = Vector2((cell.x + fw / 2.0) * T, (cell.y + fh) * T)
		buildings.append({"id": id, "key": key, "rect": Rect2i(cell.x, cell.y, fw, fh),
			"door": Vector2i(cell.x + fw / 2, cell.y + fh), "label": str(info.get("label", key))})
	else:
		astar.set_point_solid(cell, true)
		base = Vector2((cell.x + 0.5) * T, (cell.y + 1) * T)
	spr.position = Vector2(-sz.x / 2.0, -sz.y)
	var holder: Node2D = Node2D.new()
	holder.position = base
	holder.add_child(spr)
	ysort.add_child(holder)


## Lanskap dipanggang dipasang per potongan 1024 px (aman untuk batas tekstur GPU HP).
## Mipmap dibuat agar saat kamera jauh rumput tidak berkedip.
func _load_chunks(dir: String) -> void:
	for c: Node in chunk_root.get_children():
		chunk_root.remove_child(c)
		c.queue_free()
	if dir == "":
		return
	var info: Dictionary = Art.load_json("res://assets/lanskap/%s/info.json" % dir)
	var cs: int = int(info["chunk"])
	var sk: float = float(info.get("skala", 1))
	for cy: int in range(int(info["ny"])):
		for cx: int in range(int(info["nx"])):
			var src: Texture2D = load("res://assets/lanskap/%s/c_%d_%d.png" % [dir, cx, cy]) as Texture2D
			var sp: Sprite2D = Sprite2D.new()
			if sk > 1.0:
				# v8: lanskap resolusi 2x, terkompresi VRAM (ETC2) + mipmap dari impor -> tajam & hemat memori
				sp.texture = src
				sp.scale = Vector2(1.0 / sk, 1.0 / sk)
				sp.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST_WITH_MIPMAPS
			else:
				var img: Image = src.get_image()
				img.convert(Image.FORMAT_RGB8)
				img.generate_mipmaps()
				sp.texture = ImageTexture.create_from_image(img)
			sp.centered = false
			sp.position = Vector2(cx * cs, cy * cs)
			chunk_root.add_child(sp)


## Hutan batas (Flora musim semi FL..): satu atlas resolusi tinggi untuk semua; skala per pohon pecahan
## (gambar asli besar diperkecil -> tetap tajam, tidak pecah). Urutan-Y: karakter bisa di depan/belakang.
func _place_trees(id: String) -> void:
	var d: Dictionary = Art.load_json("res://data/maps/%s.json" % id)
	# v8: musim panas memakai flora gelap bercahaya (atlas & region panas); tunggul/kayu/batu tetap
	var summer: bool = Game.season_name() == "Summer" and d.has("atlas_panas")
	flora_season = Game.season_name()
	flora_map = id
	flora_nodes.clear()
	var src: Texture2D = load("res://assets/" + str(d["atlas_panas"] if summer else d["atlas"])) as Texture2D
	var img: Image = src.get_image()
	img.generate_mipmaps()
	var atlas: ImageTexture = ImageTexture.create_from_image(img)
	var regions: Dictionary = (d["region"] as Dictionary).duplicate()
	if summer:
		regions.merge(d["region_panas"] as Dictionary, true)
	var blocks: Dictionary = d.get("menghalangi", {}) as Dictionary
	var tapak: Dictionary = d.get("tapak", {}) as Dictionary
	tree_faktor = d.get("faktor_skala", {}) as Dictionary
	for tv: Variant in d["pohon"] as Array:
		var t: Dictionary = tv as Dictionary
		var holder: Node2D = _sprite_from(atlas, regions, t)
		var code: String = str(t["obj"])
		flora_nodes.append([holder, code, float(t["skala"]), bool(t["cermin"])])
		if tree_faktor.has(code):
			add_tall(holder, float((regions[code] as Array)[2]) * float(t["skala"]), float((regions[code] as Array)[3]) * float(t["skala"]))
		if bool(t.get("goyang", false)):
			_register_sway(holder, float((regions[code] as Array)[2]) * float(t["skala"]), float((regions[code] as Array)[3]) * float(t["skala"]))
		var cells: Array = []
		if bool(blocks.get(code, true)) and not bool(t.get("goyang", false)) and not bool(t.get("lewat", false)):
			cells = _block_base(holder.position, float((regions[code] as Array)[2]) * float(t["skala"]), float(tapak.get(code, 0.4)))
		if ROCK_CODES.has(code):
			rocks.append({"node": holder, "cells": cells, "hp": 3, "w": float((regions[code] as Array)[2]) * float(t["skala"]),
				"h": float((regions[code] as Array)[3]) * float(t["skala"])})
	# pohon tebang: 3 ayunan -> tumbang ke kiri & hilang -> tumbuh lagi di titik ACAK (1 hari = 5 menit)
	chop_kinds.clear()
	chop_atlas = atlas
	chop_regions = regions
	chop_kinds.clear()
	for tv: Variant in d.get("tebang", []) as Array:
		var kd: String = str((tv as Dictionary)["obj"])
		if not chop_kinds.has(kd):
			chop_kinds.append(kd)
	_build_cut_textures(img, regions)
	for tv: Variant in d.get("tebang", []) as Array:
		var t: Dictionary = tv as Dictionary
		if not chop_kinds.has(str(t["obj"])):
			chop_kinds.append(str(t["obj"]))
		_spawn_chop_tree(t)
	_find_chop_spots()


## Untuk tiap jenis pohon tebang: dua gambar dari gambar aslinya, dibelah garis BERGERIGI
## (zigzag tak beraturan seperti bekas kapak). Permukaan tunggul diberi warna kayu terang.
func _build_cut_textures(img: Image, regions: Dictionary) -> void:
	cut_tex.clear()
	for code: String in chop_kinds:
		var r: Array = regions[code] as Array
		var w: int = int(r[2])
		var h: int = int(r[3])
		var src: Image = img.get_region(Rect2i(int(r[0]), int(r[1]), w, h))
		src.convert(Image.FORMAT_RGBA8)
		var cut: int = clampi(int(roundf(h * 0.11)), 10, 22)
		var rng: RandomNumberGenerator = RandomNumberGenerator.new()
		rng.seed = hash(code)
		var line: PackedInt32Array = PackedInt32Array()
		var off: int = 0
		for x: int in range(w):
			if x % 2 == 0:
				off = clampi(off + rng.randi_range(-2, 2), -4, 3)
			line.append(h - cut + off + (2 if x % 4 < 2 else 0))
		var stump: Image = Image.create(w, h, false, Image.FORMAT_RGBA8)
		var top: Image = Image.create(w, h, false, Image.FORMAT_RGBA8)
		for x: int in range(w):
			for y: int in range(h):
				var c: Color = src.get_pixel(x, y)
				if c.a == 0.0:
					continue
				if y < line[x]:
					top.set_pixel(x, y, c)
				else:
					stump.set_pixel(x, y, c)
		# versi "sudah dipotong": permukaan kayu terang di sepanjang garis gerigi (tunggul & ujung batang)
		var stump_cut: Image = stump.duplicate() as Image
		var top_cut: Image = top.duplicate() as Image
		var wood_a: Color = Color("#E8B28A")
		var wood_b: Color = Color("#C68672")
		for x: int in range(w):
			var ys: int = line[x]
			if ys < h and stump.get_pixel(x, ys).a > 0.0:
				stump_cut.set_pixel(x, ys, wood_a if x % 3 != 0 else wood_b)
				if ys + 1 < h and stump.get_pixel(x, ys + 1).a > 0.0 and x % 2 == 0:
					stump_cut.set_pixel(x, ys + 1, wood_b)
			if ys - 1 >= 0 and top.get_pixel(x, ys - 1).a > 0.0:
				top_cut.set_pixel(x, ys - 1, wood_a if x % 3 != 1 else wood_b)
		cut_tex[code] = {"stump": ImageTexture.create_from_image(stump), "top": ImageTexture.create_from_image(top),
			"stump_cut": ImageTexture.create_from_image(stump_cut), "top_cut": ImageTexture.create_from_image(top_cut), "cut": cut}


func _spawn_chop_tree(t: Dictionary) -> Dictionary:
	var ct: Dictionary = {"t": t}
	chop_trees.append(ct)
	_raise_tree(ct, t)
	return ct


## Pohon berdiri = 2 bagian dari satu gambar: TUNGGUL (bawah) + BATANG ATAS (berputar di titik potong).
func _raise_tree(ct: Dictionary, t: Dictionary) -> void:
	var holder: Node2D = Node2D.new()
	holder.position = Vector2(float(t["x"]), float(t["y"]))
	ysort.add_child(holder)
	var r: Array = chop_regions[str(t["obj"])] as Array
	var sc: float = float(t["skala"])
	var w: float = float(r[2])
	var h: float = float(r[3])
	var ctx: Dictionary = cut_tex[str(t["obj"])] as Dictionary
	var cut: float = float(ctx["cut"])
	var mirror: bool = bool(t["cermin"])
	var stump: Sprite2D = _tex_sprite(ctx["stump"] as Texture2D, sc, mirror)
	stump.position = Vector2(-w * sc / 2.0, -h * sc)
	holder.add_child(stump)
	var pivot: Node2D = Node2D.new()
	pivot.position = Vector2(0, -cut * sc)
	holder.add_child(pivot)
	var top: Sprite2D = _tex_sprite(ctx["top"] as Texture2D, sc, mirror)
	top.position = Vector2(-w * sc / 2.0, -h * sc + cut * sc)
	pivot.add_child(top)
	ct["stump_spr"] = stump
	ct["top_spr"] = top
	var hh: float = h * sc
	var h0: float = h * float(t.get("s0", sc))      # ukuran sebelum skala nyata -> kelas kayu tetap sama
	var size: int = 2 if h0 >= 160.0 else (1 if h0 >= 110.0 else 0)   # 0 kecil, 1 sedang, 2 besar
	add_tall(holder, w * sc, hh)
	ct["t"] = t
	ct["node"] = holder
	ct["pivot"] = pivot
	ct["w"] = w * sc
	ct["h"] = hh
	ct["len"] = (h - cut) * sc
	ct["size"] = size
	ct["state"] = "berdiri"
	ct["hp"] = FELL_HITS
	ct["regrow"] = 0.0
	ct["cell"] = _cell(holder.position - Vector2(0, 2))
	ct["log_cells"] = []
	astar.set_point_solid(ct["cell"] as Vector2i, true)


func _tex_sprite(tex: Texture2D, sc: float, mirror: bool) -> Sprite2D:
	var spr: Sprite2D = Sprite2D.new()
	spr.texture = tex
	spr.centered = false
	spr.flip_h = mirror
	spr.scale = Vector2(sc, sc)
	_big_filter(spr, sc)
	return spr


func _region_sprite(rect: Rect2, sc: float, mirror: bool) -> Sprite2D:
	var spr: Sprite2D = Sprite2D.new()
	spr.texture = chop_atlas
	spr.region_enabled = true
	spr.region_rect = rect
	spr.centered = false
	spr.flip_h = mirror
	spr.scale = Vector2(sc, sc)
	return spr


## Titik-titik calon tumbuh: petak bebas di bagian dalam hutan, jauh dari sabuk & gerbang.
func _find_chop_spots() -> void:
	chop_spots.clear()
	if chop_kinds.is_empty():
		return
	for y: int in range(2, mh - 2):
		for x: int in range(2, mw - 2):
			var ok: bool = true
			for yy: int in range(y - 1, y + 2):
				for xx: int in range(x - 1, x + 2):
					var ch: String = grid[yy][xx]
					if ch == "#" or ch == "<" or ch == ">":
						ok = false
			if ok:
				chop_spots.append(Vector2i(x, y))


## Musim berganti saat berada di peta: flora diganti di tempat (posisi, tapak & penghalang tetap).
func _check_flora_season() -> void:
	if flora_map == "" or Game.season_name() == flora_season:
		return
	var d: Dictionary = Art.load_json("res://data/maps/%s.json" % flora_map)
	var summer: bool = Game.season_name() == "Summer" and d.has("atlas_panas")
	var was_summer: bool = flora_season == "Summer"
	flora_season = Game.season_name()
	if summer == was_summer:
		return
	var src: Texture2D = load("res://assets/" + str(d["atlas_panas"] if summer else d["atlas"])) as Texture2D
	var img: Image = src.get_image()
	img.generate_mipmaps()
	var atlas: ImageTexture = ImageTexture.create_from_image(img)
	var regions: Dictionary = (d["region"] as Dictionary).duplicate()
	if summer:
		regions.merge(d["region_panas"] as Dictionary, true)
	for e: Variant in flora_nodes:
		var a: Array = e as Array
		if is_instance_valid(a[0]):
			_set_tree_sprite(a[0] as Node2D, atlas, regions, str(a[1]), float(a[2]), bool(a[3]))
	chop_atlas = atlas
	chop_regions = regions
	_build_cut_textures(img, regions)


func _sprite_from(atlas: Texture2D, regions: Dictionary, t: Dictionary) -> Node2D:
	var holder: Node2D = Node2D.new()
	holder.position = Vector2(float(t["x"]), float(t["y"]))
	_set_tree_sprite(holder, atlas, regions, str(t["obj"]), float(t["skala"]), bool(t["cermin"]))
	ysort.add_child(holder)
	return holder


func _set_tree_sprite(holder: Node2D, atlas: Texture2D, regions: Dictionary, code: String, sc: float, mirror: bool) -> void:
	for c: Node in holder.get_children():
		c.queue_free()
	var r: Array = regions[code] as Array
	var w: float = float(r[2])
	var h: float = float(r[3])
	var spr: Sprite2D = Sprite2D.new()
	spr.texture = atlas
	spr.region_enabled = true
	spr.region_rect = Rect2(float(r[0]), float(r[1]), w, h)
	spr.centered = false
	spr.flip_h = mirror
	spr.scale = Vector2(sc, sc)
	spr.position = Vector2(-w * sc / 2.0, -h * sc)
	_big_filter(spr, sc)
	holder.add_child(spr)


## tapak penghalang selebar dasar objek (batang pohon sempit, kayu/batu lebih lebar)
func _block_base(pos: Vector2, width: float, frac: float) -> Array:
	var half: float = maxf(width * frac / 2.0, 4.0)
	var c0: Vector2i = _cell(pos + Vector2(-half, -2))
	var c1: Vector2i = _cell(pos + Vector2(half, -2))
	var out: Array = []
	for cx: int in range(c0.x, c1.x + 1):
		var c: Vector2i = Vector2i(cx, c0.y)
		if astar.region.has_point(c) and not astar.is_point_solid(c):
			astar.set_point_solid(c, true)
			out.append(c)
	return out


# ---------------- tanaman bergoyang ----------------
func _register_sway(holder: Node2D, w: float, h: float) -> void:
	var i: int = sway_items.size()
	sway_items.append({"node": holder, "w": w, "h": h, "cool": 0.0})
	var c: Vector2i = _cell(holder.position - Vector2(0, 2))
	if not sway_grid.has(c):
		sway_grid[c] = []
	(sway_grid[c] as Array).append(i)


## Pemain menerobos tanaman -> tanaman bergoyang (ujung atas melambai, pangkal diam).
## Karena urutan-Y, pemain tampak di belakang tanaman saat kakinya di atas pangkal tanaman.
func _sway_check(delta: float, vel_x: float) -> void:
	var pp: Vector2 = player.position
	var pc: Vector2i = _cell(pp)
	for dy: int in range(-1, 3):
		for dx: int in range(-2, 3):
			var c: Vector2i = pc + Vector2i(dx, dy)
			if not sway_grid.has(c):
				continue
			for iv: Variant in sway_grid[c] as Array:
				var it: Dictionary = sway_items[int(iv)]
				it["cool"] = maxf(float(it["cool"]) - delta, 0.0)
				var node: Node2D = it["node"] as Node2D
				var p: Vector2 = node.position
				var w: float = float(it["w"])
				if absf(pp.x - p.x) < w * 0.45 and pp.y > p.y - float(it["h"]) * 0.55 and pp.y < p.y + 6.0 and float(it["cool"]) <= 0.0:
					var dir: float = signf(vel_x) if absf(vel_x) > 0.01 else (1.0 if pp.x < p.x else -1.0)
					_rustle(it, dir, 1.0, 0.0)
					# tetangga dalam satu rumpun ikut berdesir pelan, sedikit terlambat
					for dy2: int in range(-1, 2):
						for dx2: int in range(-1, 2):
							var c2: Vector2i = c + Vector2i(dx2, dy2)
							if not sway_grid.has(c2):
								continue
							for jv: Variant in sway_grid[c2] as Array:
								var nb: Dictionary = sway_items[int(jv)]
								if bool(nb.get("dead", false)):
									continue
								var d2: float = ((nb["node"] as Node2D).position - p).length()
								if nb != it and d2 < 46.0 and float(nb["cool"]) <= 0.0:
									_rustle(nb, dir, 0.45, 0.06 + d2 / 400.0)


## Desir semak: condong lembut searah langkah lalu berayun mereda (sinus, amplitudo kecil).
func _rustle(it: Dictionary, dir: float, power: float, delay: float) -> void:
	it["cool"] = 0.9
	var node: Node2D = it["node"] as Node2D
	if it.has("tw") and it["tw"] != null and (it["tw"] as Tween).is_valid():
		(it["tw"] as Tween).kill()
	var a: float = 0.13 * power * dir
	var tw: Tween = create_tween()
	it["tw"] = tw
	if delay > 0.0:
		tw.tween_interval(delay)
	tw.tween_property(node, "skew", a, 0.20).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	tw.tween_property(node, "skew", -a * 0.55, 0.32).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	tw.tween_property(node, "skew", a * 0.28, 0.30).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	tw.tween_property(node, "skew", -a * 0.12, 0.28).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	tw.tween_property(node, "skew", 0.0, 0.26).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)


# ---------------- menebang ----------------
## Pohon/batang yang diketuk: pohon berdiri (kotak tubuhnya) atau pohon tumbang (batang rebah + tunggul).
func _tree_at(wp: Vector2) -> int:
	var best: int = -1
	var best_y: float = -1.0
	for i: int in range(chop_trees.size()):
		var ct: Dictionary = chop_trees[i]
		if str(ct.get("state", "")) == "hilang" or ct.get("node") == null:
			continue
		var p: Vector2 = (ct["node"] as Node2D).position
		var w: float = float(ct["w"])
		var hit: Rect2
		if str(ct["state"]) == "berdiri":
			hit = Rect2(p.x - w * 0.4, p.y - float(ct["h"]), w * 0.8, float(ct["h"]) + 4.0)
		else:
			var ln: float = float(ct["len"])
			hit = Rect2(p.x - ln - 8.0, p.y - w * 0.55, ln + w * 0.25 + 8.0, w * 0.6)
		if hit.has_point(wp) and p.y > best_y:
			best = i
			best_y = p.y
	return best


func _near_tree(ct: Dictionary) -> bool:
	var pc: Vector2i = _cell(player.position)
	if pc.distance_to(ct["cell"] as Vector2i) <= 1.5:
		return true
	for lc: Variant in ct["log_cells"] as Array:
		if pc.distance_to(lc as Vector2i) <= 1.5:
			return true
	return false


func chop_hit(i: int) -> void:
	var ct: Dictionary = chop_trees[i]
	var node: Node2D = ct.get("node") as Node2D
	if node == null or str(ct["state"]) == "hilang":
		return
	ct["hp"] = int(ct["hp"]) - 1
	Game.add_exp(2)
	UIKit.sfx("tok", 1.0 if str(ct["state"]) == "berdiri" else 1.2)
	player.call("face", (ct["node"] as Node2D).position - player.position)
	player.call("use_tool", Game.item_icon("kapak"), "kapak")
	if str(ct["state"]) == "berdiri":
		if int(ct["hp"]) > 0:
			var tw: Tween = create_tween()
			tw.tween_property(ct["pivot"], "rotation", 0.05, 0.05)
			tw.tween_property(ct["pivot"], "rotation", -0.03, 0.07)
			tw.tween_property(ct["pivot"], "rotation", 0.0, 0.06)
			show_toast("Tok! (%d lagi)" % int(ct["hp"]))
			return
		_fell(ct)
		return
	# membersihkan pohon tumbang + tunggul
	var sh: Tween = create_tween()
	sh.tween_property(node, "position:x", node.position.x + 2.0, 0.04)
	sh.tween_property(node, "position:x", node.position.x, 0.06)
	if int(ct["hp"]) > 0:
		show_toast("Kapak! (%d lagi)" % int(ct["hp"]))
		return
	_clear_fallen(ct)


## Batang atas tumbang SELALU ke kiri, tunggul tetap berdiri. Batang rebah menghalangi jalan.
func _fell(ct: Dictionary) -> void:
	ct["state"] = "tumbang"
	var ctx: Dictionary = cut_tex[str((ct["t"] as Dictionary)["obj"])] as Dictionary
	(ct["stump_spr"] as Sprite2D).texture = ctx["stump_cut"] as Texture2D
	(ct["top_spr"] as Sprite2D).texture = ctx["top_cut"] as Texture2D
	ct["hp"] = CLEAR_HITS[int(ct["size"])]
	var pivot: Node2D = ct["pivot"] as Node2D
	var fall: Tween = create_tween()
	fall.tween_property(pivot, "rotation", 0.06, 0.12).set_trans(Tween.TRANS_SINE)          # sedikit condong balik
	fall.tween_property(pivot, "rotation", -0.25, 0.35).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)   # mulai miring pelan
	fall.tween_property(pivot, "rotation", -PI / 2.0, 0.32).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)  # jatuh makin cepat
	# saat menghantam tanah batang terlempar sedikit ke kiri -> ada jarak dengan tunggul
	var gap: float = 10.0 + float(ct["w"]) * 0.07
	fall.parallel().tween_property(pivot, "position:x", -gap, 0.12).set_ease(Tween.EASE_OUT).set_delay(0.22)
	fall.tween_property(pivot, "rotation", -PI / 2.0 + 0.09, 0.07).set_ease(Tween.EASE_OUT)  # memantul
	fall.tween_property(pivot, "rotation", -PI / 2.0, 0.10).set_ease(Tween.EASE_IN)
	fall.tween_property(pivot, "rotation", -PI / 2.0 + 0.025, 0.05)
	fall.tween_property(pivot, "rotation", -PI / 2.0, 0.06)
	var base: Vector2 = (ct["node"] as Node2D).position
	var cells: Array = []
	var x: float = base.x - 6.0 - (10.0 + float(ct["w"]) * 0.07)
	while x > base.x - float(ct["len"]) * 0.9 - (10.0 + float(ct["w"]) * 0.07):
		var c: Vector2i = _cell(Vector2(x, base.y - 2.0))
		if astar.region.has_point(c) and not astar.is_point_solid(c) and not cells.has(c):
			astar.set_point_solid(c, true)
			cells.append(c)
		x -= float(T) / 2.0
	ct["log_cells"] = cells
	show_toast("Pohon tumbang! Kapak %dx untuk membersihkan" % int(ct["hp"]))


func _clear_fallen(ct: Dictionary) -> void:
	var node: Node2D = ct["node"] as Node2D
	astar.set_point_solid(ct["cell"] as Vector2i, false)
	for lc: Variant in ct["log_cells"] as Array:
		astar.set_point_solid(lc as Vector2i, false)
	ct["log_cells"] = []
	var got: int = Game.yield_amount([4, 8, 12][int(ct["size"])])
	kayu += got
	Game.add_item("kayu", got)
	# hasil tambahan dari pohon: ranting, buah pinus, kayu keras (pohon besar)
	var extra: PackedStringArray = PackedStringArray(["+%d Wood" % got])
	for drop: Array in [["ranting", 0.4, "Twig"], ["pinus", 0.2, "Pinecone"], ["kayu_keras", 0.1 if int(ct.get("size", 0)) >= 2 else 0.0, "Hardwood"]]:
		if randf() < float(drop[1]):
			Game.add_item(str(drop[0]), 1)
			extra.append("+1 %s" % str(drop[2]))
	show_toast("  ".join(extra))
	ct["state"] = "hilang"
	ct["node"] = null
	ct["regrow"] = REGROW_SECONDS
	var tw: Tween = create_tween()
	tw.tween_property(node, "modulate:a", 0.0, 0.35)
	tw.tween_callback(node.queue_free)


func _regrow(delta: float) -> void:
	for ct: Dictionary in chop_trees:
		if str(ct.get("state", "")) != "hilang":
			continue
		ct["regrow"] = float(ct["regrow"]) - delta
		if float(ct["regrow"]) <= 0.0:
			_grow_random(ct)


## Tumbuh lagi di titik ACAK yang lapang (bukan di bekasnya), jenis/ukuran/arah acak.
func _grow_random(ct: Dictionary) -> void:
	var pc: Vector2i = _cell(player.position)
	for attempt: int in range(80):
		if chop_spots.is_empty():
			break
		var c: Vector2i = chop_spots[randi() % chop_spots.size()]
		if c.distance_to(pc) < 4.0 or astar.is_point_solid(c):
			continue
		var crowded: bool = false
		for o: Dictionary in chop_trees:
			if str(o.get("state", "")) != "hilang" and (o["cell"] as Vector2i).distance_to(c) < 2.2:
				crowded = true
				break
		if crowded:
			continue
		var kind: String = chop_kinds[randi() % chop_kinds.size()]
		var s0: float = randf_range(0.78, 1.0)
		var t: Dictionary = {"obj": kind, "skala": s0 * float(tree_faktor.get(kind, 1.0)), "s0": s0, "cermin": randf() < 0.5,
			"x": (c.x + randf_range(0.25, 0.75)) * T, "y": (c.y + 1) * T - 2.0}
		_raise_tree(ct, t)
		var holder: Node2D = ct["node"] as Node2D
		holder.scale = Vector2(0.2, 0.2)
		create_tween().tween_property(holder, "scale", Vector2.ONE, 0.6).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		return
	ct["regrow"] = 10.0   # belum ada tempat lapang (mis. pemain terlalu dekat) -> coba lagi nanti


func _refresh_kayu() -> void:
	if lbl_kayu != null:
		lbl_kayu.text = "Kayu: %d" % kayu


func _draw_ground() -> void:
	if chunk_root.get_child_count() > 0:
		return
	for y: int in range(mh):
		for x: int in range(mw):
			var L: Dictionary = legend.get(grid[y][x], {}) as Dictionary
			var key: String = str(L.get("tile", "tile_rumput"))
			ground.draw_texture_rect(Art.tex(key), Rect2(x * T, y * T, T, T), false)


func _center(c: Vector2i) -> Vector2:
	return Vector2((c.x + 0.5) * T, (c.y + 0.5) * T)


func _cell(p: Vector2) -> Vector2i:
	return Vector2i(clampi(floori(p.x / T), 0, mw - 1), clampi(floori(p.y / T), 0, mh - 1))


func _nearest_free(c: Vector2i) -> Vector2i:
	if astar.region.has_point(c) and not astar.is_point_solid(c):
		return c
	for r: int in range(1, 12):
		for dy: int in range(-r, r + 1):
			for dx: int in range(-r, r + 1):
				if absi(dx) != r and absi(dy) != r:
					continue
				var n: Vector2i = c + Vector2i(dx, dy)
				if astar.region.has_point(n) and not astar.is_point_solid(n):
					return n
	return c


func find_path(from: Vector2i, to: Vector2i) -> PackedVector2Array:
	return astar.get_point_path(_nearest_free(from), _nearest_free(to))


# ---------------- HUD ----------------
func _build_hud() -> void:
	hud = (load("res://scripts/hud.gd") as GDScript).new()
	hud.set("world", self)
	add_child(hud)
	fade = hud.get("fade") as ColorRect
	tint = CanvasModulate.new()
	add_child(tint)


func show_toast(t: String) -> void:
	hud.call("show_toast", t)


func _fit_zoom() -> void:
	var vs: Vector2 = get_viewport_rect().size
	if mw == 0 or mh == 0:
		return
	# peta kecil (interior): kamera tidak boleh lebih jauh dari seluruh peta
	zoom_min = maxf(ZOOM_OUT, maxf(vs.x / float(mw * T), vs.y / float(mh * T)))


## Zoom langsung (target ikut). Pinch & roda mouse memakai zoom_target + penghalusan di _smooth_zoom.
func _set_zoom(z: float) -> void:
	zoom_target = clampf(z, zoom_min, ZOOM_MAX)
	_zoom_raw(zoom_target)


func _smooth_zoom(delta: float) -> void:
	if snap_tw != null and snap_tw.is_running():
		return
	var a: float = log(zoom_now)
	var b: float = log(clampf(zoom_target, zoom_min, ZOOM_MAX))
	if absf(a - b) < 0.0005:
		return
	_zoom_raw(exp(lerpf(a, b, 1.0 - exp(-12.0 * delta))))


func _zoom_raw(z: float) -> void:
	zoom_now = clampf(z, zoom_min, ZOOM_MAX)
	cam.zoom = Vector2(zoom_now, zoom_now)
	# kamera jauh (< x1): beberapa piksel peta jadi satu piksel layar -> pakai mipmap agar tidak berkedip
	ground.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS if zoom_now < 1.0 else CanvasItem.TEXTURE_FILTER_NEAREST
	ysort.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	# karakter pixel art: tajam (NEAREST) di zoom >= x2 (1 piksel seni = 1 piksel layar atau lebih), halus bila lebih jauh
	if player != null:
		player.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST if zoom_now >= 1.95 else CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS


func _apply_zoom() -> void:
	_set_zoom(zoom_now)


func _tween_zoom(target: float) -> void:
	if snap_tw != null:
		snap_tw.kill()
	snap_tw = create_tween()
	zoom_target = clampf(target, zoom_min, ZOOM_MAX)
	snap_tw.tween_method(_zoom_raw, cam.zoom.x, zoom_target, 0.25).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)


func _levels() -> Array[float]:
	var out: Array[float] = []
	for z: float in ZOOM_STEPS:
		out.append(maxf(z, zoom_min))
	return out


## Jari dilepas: zoom tetap di posisi terakhir (bebas antara Zoom Out dan Zoom In, tanpa melompat).
func _pinch_end() -> void:
	pinching = false


## Tombol zoom HUD: berputar Normal -> Zoom In -> Zoom Out -> Normal. Hasil: nama tingkat.
func cycle_zoom() -> String:
	var lv: Array[float] = _levels()
	var cur: int = 0
	for i: int in range(lv.size()):
		if absf(lv[i] - zoom_now) < absf(lv[cur] - zoom_now):
			cur = i
	var nxt: int = [1, 2, 0][cur]   # Out->Normal, Normal->In, In->Out
	_tween_zoom(lv[nxt])
	return ZOOM_NAMES[nxt]


func change_zoom(d: int) -> void:
	var lv: Array[float] = _levels()
	var best: int = 0
	for i: int in range(lv.size()):
		if absf(lv[i] - zoom_now) < absf(lv[best] - zoom_now):
			best = i
	_tween_zoom(lv[clampi(best + d, 0, lv.size() - 1)])


# ---------------- input ----------------
func _unhandled_input(e: InputEvent) -> void:
	if busy or bool(hud.get("modal_open")):
		return
	if bool(farm.get("build_mode")) and (e is InputEventMouseButton and (e as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT or e is InputEventMouseMotion):
		if not pinching:
			farm.call("build_input", e)
		return
	if e is InputEventScreenTouch:
		var t: InputEventScreenTouch = e as InputEventScreenTouch
		if t.pressed:
			touches[t.index] = t.position
			if touches.size() == 2:
				var v: Array = touches.values()
				pinch_ref = maxf((v[0] as Vector2).distance_to(v[1] as Vector2), 1.0)
				pinch_zoom0 = zoom_target
				pinching = true
				multi = true
				if snap_tw != null:
					snap_tw.kill()
		else:
			touches.erase(t.index)
			if pinching and touches.size() < 2:
				_pinch_end()
	elif e is InputEventScreenDrag:
		var dr: InputEventScreenDrag = e as InputEventScreenDrag
		touches[dr.index] = dr.position
		if touches.size() >= 2 and pinching:
			# zoom halus mengikuti jari (seperti Stardew Valley)
			var v2: Array = touches.values()
			zoom_target = clampf(pinch_zoom0 * (v2[0] as Vector2).distance_to(v2[1] as Vector2) / pinch_ref, zoom_min, ZOOM_MAX)
	elif e is InputEventMouseButton and (e as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT:
		var mb: InputEventMouseButton = e as InputEventMouseButton
		var now: float = Time.get_ticks_msec() / 1000.0
		if mb.pressed:
			pressing = true
			press_pos = mb.position
			press_t = now
			multi = touches.size() >= 2
		else:
			if pressing and not multi and mb.position.distance_to(press_pos) <= TAP_DIST and now - press_t <= TAP_TIME:
				tap_world(get_canvas_transform().affine_inverse() * mb.position)
			pressing = false
	elif e is InputEventMouseButton and (e as InputEventMouseButton).pressed and ((e as InputEventMouseButton).button_index == MOUSE_BUTTON_WHEEL_UP or (e as InputEventMouseButton).button_index == MOUSE_BUTTON_WHEEL_DOWN):
		zoom_target = clampf(zoom_target * (1.15 if (e as InputEventMouseButton).button_index == MOUSE_BUTTON_WHEEL_UP else 1.0 / 1.15), zoom_min, ZOOM_MAX)
	elif e is InputEventKey and (e as InputEventKey).pressed and not (e as InputEventKey).echo:
		var k: Key = (e as InputEventKey).keycode
		if k == KEY_EQUAL or k == KEY_KP_ADD:
			change_zoom(1)
		elif k == KEY_MINUS or k == KEY_KP_SUBTRACT:
			change_zoom(-1)


func tap_world(wp: Vector2) -> void:
	var c: Vector2i = _cell(wp)
	for b: Dictionary in buildings:
		var r: Rect2i = b["rect"] as Rect2i
		var hit: Rect2i = Rect2i(r.position.x, r.position.y - 1, r.size.x, r.size.y + 2)
		if hit.has_point(c):
			walk_to(b["door"] as Vector2i, {"type": "door", "b": b})
			return
	if bed_rect.size.x > 0 and bed_rect.grow(1).has_point(c):
		if bed_rect.grow(2).has_point(_cell(player.position)):
			hud.call("ask_sleep")
		else:
			walk_to(Vector2i(bed_rect.end.x, bed_rect.end.y), {"type": "bed"})
		return
	if glass_plots.has(c):
		if Game.is_seed(Game.held_item()):
			show_toast("Only rare seeds from Monster Plants grow here (coming soon)")
		else:
			show_toast("Glass House beds - for rare seeds from Monster Plant hunting")
		return
	if bool(farm.call("tap", wp)):
		return
	var ti: int = _tree_at(wp) if Game.held_tool() == "kapak" else -1
	if ti < 0 and Game.held_tool() == "" and _tree_at(wp) >= 0:
		show_toast("Hold the Axe to chop trees")
	if ti >= 0:
		var tc: Vector2i = chop_trees[ti]["cell"] as Vector2i
		if _near_tree(chop_trees[ti]):
			chop_hit(ti)
		else:
			walk_to(tc, {"type": "chop", "i": ti})
		return
	var tool: String = Game.held_tool()
	if tool != "" and _tool_tap(tool, wp):
		return
	if gates.has(c) or gate_zone.has(c):
		walk_to(c, {"type": "gate"})
		return
	walk_to(c, {})


func walk_to(c: Vector2i, act: Dictionary) -> void:
	pending = act
	path = find_path(_cell(player.position), c)
	_show_marker(_center(c) if path.size() > 1 else Vector2(-1, -1))
	if path.size() > 0 and path[0].distance_to(player.position) < 2.0:
		path.remove_at(0)
	if path.is_empty():
		_arrived()


func _arrived() -> void:
	player.set("walking", false)
	_show_marker(Vector2(-1, -1))
	var a: Dictionary = pending
	pending = {}
	if a.is_empty():
		return
	if str(a["type"]) == "door":
		var b: Dictionary = a["b"] as Dictionary
		show_toast("%s - coming soon" % str(b["label"]))
	elif str(a["type"]) == "chop":
		chop_hit(int(a["i"]))
	elif str(a["type"]) == "farm":
		farm.call("arrived", a["wp"] as Vector2)
	elif str(a["type"]) == "enter":
		enter_building(str(a["map"]), a["door"] as Vector2)
	elif str(a["type"]) == "bed":
		hud.call("ask_sleep")
	elif str(a["type"]) == "gate":
		var to: String = str(gates.get(_cell(player.position), ""))
		if to != "":
			_go(to)


func _go(to: String) -> void:
	busy = true
	var tw: Tween = create_tween()
	tw.tween_property(fade, "modulate:a", 1.0, 0.25)
	await tw.finished
	var from: String = map_id
	load_map(to, from)
	show_toast(map_title)
	var tw2: Tween = create_tween()
	tw2.tween_property(fade, "modulate:a", 0.0, 0.3)
	await tw2.finished
	busy = false


# ---------------- gerak ----------------
func _process(delta: float) -> void:
	autosave_t += delta
	if autosave_t >= AUTOSAVE_SEC and not busy:
		autosave_t = 0.0
		save_now(false)
	_anim_marker(delta)
	_smooth_zoom(delta)
	_fade_tall(delta)
	_check_flora_season()
	if bool(hud.get("modal_open")):
		return
	Game.tick(delta)
	# jam 22:00-06:00 belum di rumah -> pingsan, bangun di My Room
	if not passing_out and not busy and map_id != "my_room" and (Game.minute >= 22.0 * 60.0 or Game.minute < Game.START_MINUTE):
		pass_out()
	tint.color = Game.ambient()
	_regrow(delta)
	_move_bugs(delta)
	if busy:
		return
	var before: Vector2 = player.position
	_move(delta)
	var moved: Vector2 = player.position - before
	if moved.length() > 0.01 and not sway_grid.is_empty():
		_sway_check(delta, moved.x)


func _move(delta: float) -> void:
	var d: Vector2 = Vector2.ZERO
	if Input.is_key_pressed(KEY_D) or Input.is_key_pressed(KEY_RIGHT):
		d.x += 1.0
	if Input.is_key_pressed(KEY_A) or Input.is_key_pressed(KEY_LEFT):
		d.x -= 1.0
	if Input.is_key_pressed(KEY_S) or Input.is_key_pressed(KEY_DOWN):
		d.y += 1.0
	if Input.is_key_pressed(KEY_W) or Input.is_key_pressed(KEY_UP):
		d.y -= 1.0
	var step: float = SPEED * Game.speed_mult() * delta
	if d != Vector2.ZERO:
		path = PackedVector2Array()
		pending = {}
		var np: Vector2 = player.position + d.normalized() * step
		if not astar.is_point_solid(_cell(np)):
			player.position = np
		player.call("face", d)
		player.set("walking", true)
		_check_gate()
		return
	if path.is_empty():
		player.set("walking", false)
		return
	var tgt: Vector2 = path[0]
	var to: Vector2 = tgt - player.position
	player.call("face", to)
	player.set("walking", true)
	if to.length() <= step:
		player.position = tgt
		path.remove_at(0)
		if path.is_empty():
			_arrived()
	else:
		player.position += to.normalized() * step


func _check_gate() -> void:
	var c: Vector2i = _cell(player.position)
	if gates.has(c):
		_go(str(gates[c]))
	elif gate_zone.has(c):
		_go(str(gate_zone[c]))


# ---------------- alat ----------------
## Ketuk dengan alat di tangan. Dekat (<= REACH petak) -> langsung dipakai.
## Jauh -> berjalan dulu lalu dipakai, HANYA bila sasarannya cocok untuk alat itu; selain itu cukup berjalan.
func _tool_tap(tool: String, wp: Vector2) -> bool:
	var c: Vector2i = _cell(wp)
	var near: bool = _cell(player.position).distance_to(c) <= REACH or player.position.distance_to(wp) <= REACH * T
	if tool == "jaring":
		var bi: int = _bug_at(wp, 30.0)
		if bi >= 0 and player.position.distance_to(wp) <= 2.6 * T:
			use_tool(tool, (bug_list[bi]["node"] as Node2D).position)
			return true
		if bi < 0 and not near:
			return false
	if near:
		use_tool(tool, wp)
		return true
	if _tool_target_ok(tool, wp):
		walk_to(c, {"type": "tool", "tool": tool, "wp": wp})
		return true
	return false


func _tool_target_ok(tool: String, wp: Vector2) -> bool:
	var c: Vector2i = _cell(wp)
	match tool:
		"cangkul":
			return _can_till(c)
		"penyiram", "sekop":
			return Game.tilled_of(map_id).has(c)
		"pisau", "arit":
			return not _flora_near(wp, 26.0 if tool == "pisau" else 48.0).is_empty()
		"beliung":
			return _rock_at(wp) >= 0
		"kapak":
			return _tree_at(wp) >= 0
		"jaring":
			return _bug_at(wp, 30.0) >= 0
	return false


func _can_till(c: Vector2i) -> bool:
	if map_id != "ladang" or not astar.region.has_point(c) or astar.is_point_solid(c):
		return false
	if gates.has(c) or Game.tilled_of(map_id).has(c):
		return false
	if (farm.get("occ") as Dictionary).has(c):
		return false
	var ch: String = grid[c.y][c.x]
	return ch != "#" and not "<>^v".contains(ch)


## Pakai alat ke titik dunia wp: animasi di tangan, bunyi, lalu efeknya.
func use_tool(tool: String, wp: Vector2) -> void:
	player.call("face", wp - player.position)
	if tool != "kapak":
		player.call("use_tool", Game.item_icon(tool), tool)
	var c: Vector2i = _cell(wp)
	var td: Dictionary = Game.tilled_of(map_id)
	match tool:
		"cangkul":
			if _can_till(c):
				Game.add_exp(2)
				td[c] = {"wet": Game.raining}
				soil.queue_redraw()
				UIKit.sfx("gali")
				_dust(_center(c), Color("#8A5A3C"))
			else:
				UIKit.sfx("ayun")
				show_toast("Only farm grass can be tilled" if map_id != "ladang" else "Can't till here")
		"sekop":
			if Game.crops.has(c):
				UIKit.sfx("ayun")
				show_toast("A crop is growing here")
			elif td.has(c):
				Game.add_exp(1)
				td.erase(c)
				soil.queue_redraw()
				UIKit.sfx("gali", 1.2)
				_dust(_center(c), Color("#6EA427"))
			else:
				UIKit.sfx("ayun")
				show_toast("Use the Trowel to flatten tilled soil")
		"penyiram":
			UIKit.sfx("air")
			_splash(_center(c))
			if td.has(c):
				var cells: Array = td.keys() if Game.water_all else [c]
				var n: int = 0
				for cv: Variant in cells:
					var tc: Dictionary = td[cv] as Dictionary
					if not bool(tc["wet"]):
						n += 1
					tc["wet"] = true
				Game.add_exp(mini(n, 20))
				if Game.water_all and n > 1:
					show_toast("Watered %d plots" % n)
				soil.queue_redraw()
			else:
				show_toast("Water the tilled soil")
		"pisau", "arit":
			# Knife: satu tanaman; Sickle: semua tanaman di sekitar sasaran
			UIKit.sfx("ayun", 1.2 if tool == "pisau" else 0.9)
			var cut: Array[Dictionary] = _flora_near(wp, 26.0 if tool == "pisau" else 48.0)
			if tool == "pisau" and cut.size() > 1:
				cut.resize(1)
			for it: Dictionary in cut:
				_cut_flora(it)
				Game.add_exp(1)
			if cut.is_empty():
				show_toast("Nothing to cut here")
		"jaring":
			UIKit.sfx("ayun", 1.3)
			var bi: int = _bug_at(wp, 34.0)
			if bi >= 0:
				_catch_bug(bi)
		"pancing":
			UIKit.sfx("ayun", 0.9)
			show_toast("No water here - the Lake is coming soon")
		"pedang":
			UIKit.sfx("ayun", 1.2)
			for it: Dictionary in _flora_near(wp, 34.0):
				_rustle(it, signf(wp.x - player.position.x) if wp.x != player.position.x else 1.0, 1.0, 0.0)
		"kapak":
			var ti: int = _tree_at(wp)
			if ti < 0:
				ti = _nearest_tree(wp)
			if ti >= 0:
				chop_hit(ti)
			else:
				player.call("use_tool", Game.item_icon(tool), tool)
				UIKit.sfx("ayun", 0.8)
		"beliung":
			var ri: int = _rock_at(wp)
			if ri >= 0:
				rock_hit(ri)
			else:
				UIKit.sfx("ayun", 0.8)
				show_toast("Use the Pickaxe on rocks")


## Pohon tebang terdekat dalam jangkauan (untuk Axe bila ketukan tidak tepat di pohon).
func _nearest_tree(wp: Vector2) -> int:
	var best: int = -1
	var bd: float = REACH * T + 20.0
	for i: int in range(chop_trees.size()):
		var ct: Dictionary = chop_trees[i]
		if str(ct.get("state", "")) == "hilang" or ct.get("node") == null:
			continue
		var d: float = (ct["node"] as Node2D).position.distance_to(wp)
		if d < bd and _near_tree(ct):
			bd = d
			best = i
	return best


# ---------------- batu (Pickaxe) ----------------
func _rock_at(wp: Vector2) -> int:
	var best: int = -1
	var bd: float = 1e9
	for i: int in range(rocks.size()):
		var r: Dictionary = rocks[i]
		if r.get("node") == null:
			continue
		var p: Vector2 = (r["node"] as Node2D).position
		var hit: Rect2 = Rect2(p.x - float(r["w"]) * 0.5 - 6.0, p.y - float(r["h"]) - 4.0, float(r["w"]) + 12.0, float(r["h"]) + 14.0)
		var d: float = p.distance_to(wp)
		if hit.has_point(wp) and d < bd:
			bd = d
			best = i
	return best


## Pickaxe: 3 pukulan -> batu pecah, jalan terbuka, dapat Stone.
func rock_hit(i: int) -> void:
	var r: Dictionary = rocks[i]
	var node: Node2D = r.get("node") as Node2D
	if node == null:
		return
	player.call("face", node.position - player.position)
	player.call("use_tool", Game.item_icon("beliung"), "beliung")
	UIKit.sfx("tok", 1.7)
	_dust(node.position - Vector2(0, 8), Color("#B5B0A6"))
	r["hp"] = int(r["hp"]) - 1
	var x0: float = node.position.x
	var sh: Tween = create_tween()
	sh.tween_property(node, "position:x", x0 + 2.0, 0.04)
	sh.tween_property(node, "position:x", x0 - 2.0, 0.05)
	sh.tween_property(node, "position:x", x0, 0.04)
	if int(r["hp"]) > 0:
		return
	r["node"] = null
	for cv: Variant in r["cells"] as Array:
		astar.set_point_solid(cv as Vector2i, false)
	var got: int = Game.yield_amount(4)
	Game.add_item("batu", got)
	Game.add_exp(5)
	show_toast("+%d Stone" % got)
	var tw: Tween = create_tween().set_parallel(true)
	tw.tween_property(node, "scale", Vector2(1.2, 0.3), 0.2)
	tw.tween_property(node, "modulate:a", 0.0, 0.22)
	tw.chain().tween_callback(node.queue_free)


## Semak/bunga/rumput yang bergoyang di dekat titik (terdekat dulu).
func _flora_near(wp: Vector2, r: float) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var c: Vector2i = _cell(wp)
	for dy: int in range(-2, 3):
		for dx: int in range(-2, 3):
			var cc: Vector2i = c + Vector2i(dx, dy)
			if not sway_grid.has(cc):
				continue
			for iv: Variant in sway_grid[cc] as Array:
				var it: Dictionary = sway_items[int(iv)]
				if bool(it.get("dead", false)):
					continue
				var p: Vector2 = (it["node"] as Node2D).position
				if p.distance_to(wp) <= r or Vector2(p.x, p.y - float(it["h"]) * 0.4).distance_to(wp) <= r:
					out.append(it)
	out.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return (a["node"] as Node2D).position.distance_to(wp) < (b["node"] as Node2D).position.distance_to(wp))
	return out


func _cut_flora(it: Dictionary) -> void:
	it["dead"] = true
	# hasil memotong tanaman liar: rumput / serat / semanggi / bunga liar
	var r: float = randf()
	var drop: String = "rumput" if r < 0.45 else ("serat" if r < 0.65 else ("semanggi" if r < 0.75 else ("bunga_liar" if r < 0.83 else "")))
	if drop != "":
		Game.add_item(drop, 1)
	var node: Node2D = it["node"] as Node2D
	if it.has("tw") and it["tw"] != null and (it["tw"] as Tween).is_valid():
		(it["tw"] as Tween).kill()
	_dust(node.position - Vector2(0, 6), Color("#6EA427"))
	var tw: Tween = create_tween().set_parallel(true)
	tw.tween_property(node, "scale", Vector2(1.15, 0.2), 0.18).set_ease(Tween.EASE_IN)
	tw.tween_property(node, "modulate:a", 0.0, 0.2)
	tw.chain().tween_callback(node.queue_free)


func _dust(p: Vector2, col: Color) -> void:
	for i: int in range(6):
		var d: Node2D = Node2D.new()
		var sz: float = randf_range(2.0, 3.5)
		d.draw.connect(func() -> void: d.draw_rect(Rect2(-sz / 2.0, -sz / 2.0, sz, sz), col))
		d.position = p + Vector2(randf_range(-6, 6), randf_range(-4, 2))
		d.z_index = 4
		add_child(d)
		var tw: Tween = create_tween().set_parallel(true)
		tw.tween_property(d, "position", d.position + Vector2(randf_range(-14, 14), randf_range(-16, -6)), 0.35).set_ease(Tween.EASE_OUT)
		tw.tween_property(d, "modulate:a", 0.0, 0.35)
		tw.chain().tween_callback(d.queue_free)


func _splash(p: Vector2) -> void:
	for i: int in range(8):
		var d: Node2D = Node2D.new()
		d.draw.connect(func() -> void: d.draw_circle(Vector2.ZERO, 1.8, Color("#7EC8F0")))
		d.position = p + Vector2(randf_range(-10, 10), -18.0)
		d.z_index = 4
		add_child(d)
		var tw: Tween = create_tween()
		tw.tween_interval(i * 0.03)
		tw.tween_property(d, "position:y", p.y + randf_range(-4, 6), 0.25).set_ease(Tween.EASE_IN)
		tw.tween_property(d, "modulate:a", 0.0, 0.15)
		tw.tween_callback(d.queue_free)


## Tanah olahan: tileset dual-grid 15 bagian (4x4 petak; tiap petak 128 px = resolusi tinggi untuk 32 px dunia).
## Petak yang digambar berada di antara sel logika; pilihannya dari 4 sel di sekitarnya, jadi tepi menyambung alami.
## Lapisan kering untuk semua tanah olahan, lalu lapisan basah (lebih gelap) hanya untuk sel yang disiram.
const DUAL_FRAME: Array[int] = [-1, 15, 8, 9, 0, 11, 14, 7, 13, 4, 1, 10, 3, 2, 5, 6]
var soil_tex: Dictionary = {}


func _soil_texture(name: String) -> Texture2D:
	if not soil_tex.has(name):
		var img: Image = (load("res://assets/lanskap/%s.png" % name) as Texture2D).get_image()
		img.generate_mipmaps()
		soil_tex[name] = ImageTexture.create_from_image(img)
	return soil_tex[name] as Texture2D


func _draw_soil() -> void:
	var td: Dictionary = Game.tilled_of(map_id)
	if td.is_empty():
		return
	var wet: Dictionary = {}
	for cv: Variant in td.keys():
		if bool((td[cv] as Dictionary).get("wet", false)):
			wet[cv] = true
	_draw_dual(td, _soil_texture("tanah_olah"))
	if not wet.is_empty():
		_draw_dual(wet, _soil_texture("tanah_basah"))
	# garis kotak samar antar-petak (memudahkan menanam), tipis & transparan agar tidak mengganggu
	var line: Color = Color(0.16, 0.08, 0.04, 0.22)
	var hi: Color = Color(1.0, 0.85, 0.6, 0.08)
	for cv: Variant in td.keys():
		var c: Vector2i = cv as Vector2i
		if td.has(c + Vector2i(1, 0)):
			var x: float = (c.x + 1) * T
			soil.draw_line(Vector2(x, c.y * T + 2), Vector2(x, (c.y + 1) * T - 2), line, 1.0)
			soil.draw_line(Vector2(x + 1, c.y * T + 2), Vector2(x + 1, (c.y + 1) * T - 2), hi, 1.0)
		if td.has(c + Vector2i(0, 1)):
			var y: float = (c.y + 1) * T
			soil.draw_line(Vector2(c.x * T + 2, y), Vector2((c.x + 1) * T - 2, y), line, 1.0)
			soil.draw_line(Vector2(c.x * T + 2, y + 1), Vector2((c.x + 1) * T - 2, y + 1), hi, 1.0)


func _draw_dual(cells: Dictionary, tex: Texture2D) -> void:
	var ts: float = tex.get_width() / 4.0
	var done: Dictionary = {}
	for cv: Variant in cells.keys():
		var c: Vector2i = cv as Vector2i
		for d: Vector2i in [Vector2i(0, 0), Vector2i(1, 0), Vector2i(0, 1), Vector2i(1, 1)]:
			var p: Vector2i = c + d
			if done.has(p):
				continue
			done[p] = true
			var mask: int = 0
			if cells.has(p + Vector2i(-1, -1)):
				mask |= 1
			if cells.has(p + Vector2i(0, -1)):
				mask |= 2
			if cells.has(p + Vector2i(-1, 0)):
				mask |= 4
			if cells.has(p):
				mask |= 8
			var fr: int = DUAL_FRAME[mask]
			if fr < 0:
				continue
			soil.draw_texture_rect_region(tex, Rect2((p.x - 0.5) * T, (p.y - 0.5) * T, T, T),
				Rect2((fr % 4) * ts, (fr / 4) * ts, ts, ts))


# ---------------- kupu-kupu ----------------
const BUG_COLORS: Array = [[Color("#FFD65A"), Color("#E87C34")], [Color("#F7C6E0"), Color("#D8574F")], [Color("#BFE3F7"), Color("#2480BE")], [Color("#F8F1EA"), Color("#9C8CF0")]]


func _spawn_bugs() -> void:
	for b: Dictionary in bug_list:
		(b["node"] as Node2D).queue_free()
	bug_list.clear()
	if interior:
		return
	for i: int in range(BUG_COUNT):
		_add_bug()


func _free_spot() -> Vector2:
	for k: int in range(60):
		var c: Vector2i = Vector2i(randi_range(4, mw - 5), randi_range(4, mh - 5))
		if not astar.is_point_solid(c) and grid[c.y][c.x] != "#":
			return _center(c)
	return player.position


func _add_bug() -> void:
	var col: Array = BUG_COLORS[randi() % BUG_COLORS.size()]
	var n: Node2D = Node2D.new()
	var b: Dictionary = {"node": n, "home": _free_spot(), "t": randf() * 10.0, "spd": randf_range(0.6, 1.0)}
	n.position = b["home"] as Vector2
	n.draw.connect(func() -> void:
		var f: float = absf(sin(float(b["t"]) * 14.0))
		var w: float = 3.0 + 3.0 * f
		var c1: Color = col[0] as Color
		var c2: Color = col[1] as Color
		n.draw_circle(Vector2(0, 14), 3.0, Color(0, 0, 0, 0.18))
		for sx: float in [-1.0, 1.0]:
			n.draw_rect(Rect2(Vector2(minf(0.0, sx * w), -4.0), Vector2(w, 4.5)), c2)
			n.draw_rect(Rect2(Vector2(minf(0.0, sx * w * 0.75), 0.0), Vector2(w * 0.75, 3.5)), c1)
		n.draw_rect(Rect2(-0.75, -4.5, 1.5, 8.0), Color("#43251D")))
	bugs.add_child(n)
	bug_list.append(b)


func _move_bugs(delta: float) -> void:
	var day: bool = not Game.is_night() and not Game.raining and not interior
	bugs.visible = day
	for b: Dictionary in bug_list:
		b["t"] = float(b["t"]) + delta * float(b["spd"])
		var t: float = float(b["t"])
		var home: Vector2 = b["home"] as Vector2
		var n: Node2D = b["node"] as Node2D
		n.position = home + Vector2(sin(t * 0.7) * 46.0 + sin(t * 1.9) * 12.0, cos(t * 0.53) * 30.0 + sin(t * 2.7) * 6.0 - 18.0)
		n.queue_redraw()
		if day and n.position.distance_to(player.position) < 40.0 and float(b.get("flee", 0.0)) <= 0.0:
			b["home"] = home + (home - player.position).normalized() * 60.0
			b["flee"] = 1.5
		b["flee"] = maxf(float(b.get("flee", 0.0)) - delta, 0.0)


func _bug_at(wp: Vector2, r: float) -> int:
	if not bugs.visible:
		return -1
	var best: int = -1
	var bd: float = r
	for i: int in range(bug_list.size()):
		var d: float = (bug_list[i]["node"] as Node2D).position.distance_to(wp)
		if d <= bd:
			bd = d
			best = i
	return best


func _catch_bug(i: int) -> void:
	var b: Dictionary = bug_list[i]
	bug_list.remove_at(i)
	var n: Node2D = b["node"] as Node2D
	UIKit.sfx("tangkap")
	Game.add_item("kupu", 1)
	Game.add_exp(4)
	show_toast("+1 Butterfly")
	var tw: Tween = create_tween().set_parallel(true)
	tw.tween_property(n, "scale", Vector2(0.2, 0.2), 0.25)
	tw.tween_property(n, "position", player.position - Vector2(0, 20), 0.25)
	tw.chain().tween_callback(n.queue_free)
	# kupu-kupu baru muncul lagi di tempat lain sebentar kemudian
	get_tree().create_timer(30.0).timeout.connect(func() -> void:
		if is_inside_tree():
			_add_bug())


# ---------------- simpan ----------------
## Simpan progres ke perangkat. manual = dari tombol Save (pesan jelas); otomatis = penanda kecil saja.
func save_now(manual: bool) -> bool:
	var ok: bool = Game.save_game(map_id, player.position)
	if manual:
		show_toast("Game saved" if ok else "Save failed")
	elif hud != null:
		hud.call("flash_saved", ok)
	return ok


func _notification(what: int) -> void:
	# aplikasi ditutup / dipindah ke latar belakang (Android) -> simpan dulu
	if what == NOTIFICATION_APPLICATION_PAUSED or what == NOTIFICATION_WM_CLOSE_REQUEST or what == NOTIFICATION_APPLICATION_FOCUS_OUT:
		if is_inside_tree() and player != null and map_id != "":
			Game.save_game(map_id, player.position)


# ---------------- penanda tujuan jalan ----------------
const MARKER_ARROW: Array[String] = ["KKKKKKKKK", "KYYYYYYYK", "KYYWYYYYK", ".KYYYYYK.", "..KYYYK..", "...KYK...", "....K...."]


## Penanda tujuan bergaya pixel: panah kuning memantul + cincin pixel di tanah (berdenyut bertahap).
func _ensure_marker() -> void:
	marker = Node2D.new()
	marker.z_index = 4
	marker.visible = false
	marker.draw.connect(func() -> void:
		var px: float = 2.0
		var cols: Dictionary = {"K": Color("#43251D"), "Y": Color("#FFD65A"), "W": Color("#FFF6C8")}
		# cincin: elips pixel, 3 ukuran bergantian
		var st: int = int(marker_t * 6.0) % 3
		var a: float = 5.0 + st
		var bb: float = 2.5 + st * 0.5
		for yy: int in range(-6, 7):
			for xx: int in range(-10, 11):
				var d: float = pow(xx / a, 2.0) + pow(yy / bb, 2.0)
				if absf(d - 1.0) < 0.28:
					marker.draw_rect(Rect2(xx * px - px / 2.0, yy * px - px / 2.0, px, px), Color(1, 0.93, 0.55, 0.9))
		# panah
		var hop: float = round(absf(sin(marker_t * 4.0)) * 3.0) * px
		var y0: float = -14.0 * px / 2.0 - 8.0 - hop
		for r: int in range(MARKER_ARROW.size()):
			var row: String = MARKER_ARROW[r]
			for c: int in range(row.length()):
				var ch: String = row[c]
				if cols.has(ch):
					marker.draw_rect(Rect2((c - 4) * px - px / 2.0, y0 + r * px, px, px), cols[ch] as Color))
	add_child(marker)


func _show_marker(p: Vector2) -> void:
	if marker == null:
		return
	marker.visible = p.x >= 0.0
	if marker.visible:
		marker.position = p
		marker_t = 0.0


func _anim_marker(delta: float) -> void:
	if marker != null and marker.visible:
		marker_t += delta
		marker.queue_redraw()


# ---------------- bangunan, tidur, pingsan ----------------
## Masuk rumah (My Room) / rumah kaca (My Glass House). door = titik pintu di Farm untuk kembali.
func enter_building(to: String, door: Vector2) -> void:
	if busy:
		return
	Game.return_pos = door
	_go(to)


## Tidur di kasur: layar gelap, pagi jam 06:00, simpan otomatis.
func sleep() -> void:
	if busy:
		return
	busy = true
	var tw: Tween = create_tween()
	tw.tween_property(fade, "modulate:a", 1.0, 0.5)
	await tw.finished
	Game.sleep_until_morning()
	farm.call("rebuild")
	soil.queue_redraw()
	save_now(false)
	await get_tree().create_timer(0.5).timeout
	var tw2: Tween = create_tween()
	tw2.tween_property(fade, "modulate:a", 0.0, 0.6)
	await tw2.finished
	busy = false
	show_toast("Good morning! Day %d" % Game.day)


## Pingsan di luar rumah (22:00-06:00): denda, bangun di My Room pagi hari.
func pass_out() -> void:
	passing_out = true
	busy = true
	path = PackedVector2Array()
	pending = {}
	_show_marker(Vector2(-1, -1))
	var tw: Tween = create_tween()
	tw.tween_property(fade, "modulate:a", 1.0, 0.6)
	await tw.finished
	if map_id == "ladang":
		Game.return_pos = player.position
	Game.pass_out()
	load_map("my_room", "")
	if bed_rect.size.x > 0:
		player.position = _center(_nearest_free(Vector2i(bed_rect.end.x, bed_rect.position.y + 1)))
	save_now(false)
	await get_tree().create_timer(0.6).timeout
	var tw2: Tween = create_tween()
	tw2.tween_property(fade, "modulate:a", 0.0, 0.6)
	await tw2.finished
	busy = false
	passing_out = false


# ---------------- benda tinggi (skala nyata) ----------------
## Gambar yang diperbesar dari aslinya: piksel tetap tajam (tidak kabur).
func _big_filter(spr: CanvasItem, sc: float) -> void:
	if sc > 1.15:
		spr.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST_WITH_MIPMAPS


func add_tall(node: Node2D, w: float, h: float) -> void:
	tall_nodes.append({"n": node, "w": w, "h": h})


## Pemain berjalan di belakang pohon/bangunan tinggi -> benda itu jadi agak transparan.
func _fade_tall(delta: float) -> void:
	var pp: Vector2 = player.position
	for d: Dictionary in tall_nodes:
		var n: Node2D = d["n"] as Node2D
		if not is_instance_valid(n):
			continue
		var p: Vector2 = n.global_position
		var hide: bool = pp.y < p.y - 2.0 and pp.y > p.y - float(d["h"]) * 0.92 and absf(pp.x - p.x) < float(d["w"]) * 0.4
		var a: float = move_toward(n.modulate.a, 0.45 if hide else 1.0, delta * 3.0)
		if a != n.modulate.a:
			n.modulate.a = a
