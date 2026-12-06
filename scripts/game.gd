extends Node
## Autoload "Game": karakter pilihan, waktu & musim, koin, kristal, isi tas.

const DAY_SECONDS: float = 600.0          # 1 hari permainan = 10 menit nyata
const START_MINUTE: float = 6.0 * 60.0    # mulai jam 06:00
const SEASON_DAYS: int = 28
const SEASONS: Array[String] = ["Spring", "Summer", "Autumn", "Winter"]
const WEEKDAYS: Array[String] = ["Mon", "Tue", "Wed", "Thu", "Fri", "Sat", "Sun"]
const BAG_PAGES: int = 10
const BAG_PER_PAGE: int = 25
const BASE_INFO: Dictionary = {
	"kayu": {"kategori": "Materials", "harga": 8, "desk": "Chop trees with the Axe in the Farm and the Forest. Also sold at the Shop."},
	"batu": {"kategori": "Materials", "harga": 10, "desk": "Break rocks with the Pickaxe in the Forest and by the Lake. Also sold at the Shop."},
	"kupu": {"kategori": "Bugs", "harga": 0, "jual": 45, "desk": "Catch butterflies with the Bug Net on sunny days in the Farm and the Forest."},
	"cangkul": {"kategori": "Tools", "harga": 800, "desk": "Till grass into farm soil. Tap a plot while holding it."},
	"penyiram": {"kategori": "Tools", "harga": 800, "desk": "Water tilled soil so crops can grow."},
	"sekop": {"kategori": "Tools", "harga": 600, "desk": "Flatten tilled soil back into grass."},
	"arit": {"kategori": "Tools", "harga": 700, "desk": "Cut grass and wild plants around a spot."},
	"pisau": {"kategori": "Tools", "harga": 500, "desk": "Cut one wild plant."},
	"kapak": {"kategori": "Tools", "harga": 1200, "desk": "Chop trees for Wood."},
	"beliung": {"kategori": "Tools", "harga": 1200, "desk": "Break rocks for Stone."},
	"pedang": {"kategori": "Tools", "harga": 2000, "desk": "For hunting monsters (coming soon)."},
	"jaring": {"kategori": "Tools", "harga": 600, "desk": "Catch butterflies and bugs."},
	"pancing": {"kategori": "Tools", "harga": 1000, "desk": "Fishing (coming soon)."},
}
var ITEMS: Dictionary = {
	"kayu": {"nama": "Wood", "ikon": "res://assets/ui/item_kayu.png", "tumpuk": 999},
	"kupu": {"nama": "Butterfly", "ikon": "res://assets/ui/item_kupu.png", "tumpuk": 99},
	"batu": {"nama": "Stone", "ikon": "res://assets/ui/item_batu.png", "tumpuk": 999},
	"cangkul": {"nama": "Hoe", "ikon": "res://assets/ui/alat_cangkul.png", "tumpuk": 1, "alat": true},
	"penyiram": {"nama": "Watering Can", "ikon": "res://assets/ui/alat_penyiram.png", "tumpuk": 1, "alat": true},
	"sekop": {"nama": "Trowel", "ikon": "res://assets/ui/alat_sekop.png", "tumpuk": 1, "alat": true},
	"arit": {"nama": "Sickle", "ikon": "res://assets/ui/alat_arit.png", "tumpuk": 1, "alat": true},
	"pisau": {"nama": "Knife", "ikon": "res://assets/ui/alat_pisau.png", "tumpuk": 1, "alat": true},
	"kapak": {"nama": "Axe", "ikon": "res://assets/ui/alat_kapak.png", "tumpuk": 1, "alat": true},
	"beliung": {"nama": "Pickaxe", "ikon": "res://assets/ui/alat_beliung.png", "tumpuk": 1, "alat": true},
	"pedang": {"nama": "Sword", "ikon": "res://assets/ui/alat_pedang.png", "tumpuk": 1, "alat": true},
	"jaring": {"nama": "Bug Net", "ikon": "res://assets/ui/alat_jaring.png", "tumpuk": 1, "alat": true},
	"pancing": {"nama": "Fishing Rod", "ikon": "res://assets/ui/alat_pancing.png", "tumpuk": 1, "alat": true},
}
const START_TOOLS: Array[String] = ["cangkul", "penyiram", "sekop", "arit", "pisau", "kapak", "beliung", "pedang", "jaring", "pancing"]
## tema warna isi bingkai/panel (nama -> warna). "Peach" = warna dasar kotak day.date
const THEMES: Dictionary = {
	"Peach": Color("#FADCBD"), "Cream": Color("#FBEEE3"), "Mint": Color("#D8EDCF"),
	"Sky": Color("#D3E6F3"), "Lavender": Color("#E4DAF3"), "Rose": Color("#F7D6DC"),
}
const SPEEDS: Dictionary = {"Slow": 0.5, "Normal": 1.0, "Fast": 1.5, "Super": 2.0}
const SETTINGS_PATH: String = "user://settings.cfg"
const SAVE_PATH: String = "user://save.json"   # simpanan lama (sebelum ada slot) -> dipindah ke slot 1
const SLOTS: int = 7
const SAVE_VERSION: int = 1

# karakter
var gender: String = "cowok"
var player_name: String = "Farmer"
var colors: Dictionary = {}               # part -> Color (kosong = warna asli)

# waktu
var day: int = 1                          # hari ke- sejak awal (1..)
var minute: float = START_MINUTE          # menit dalam hari (0..1440)
var raining: bool = false

# uang & tas
const START_COINS: int = 10000000
const START_CRYSTALS: int = 100000
const MAX_COINS: int = 99999999
const MAX_CRYSTALS: int = 999999
## Waktu tumbuh di mode Easy (detik nyata). Mode lain dikali MODE_MULT.
const GROW_SEC: Dictionary = {
	"wheat": 60, "carrot": 60, "turnip": 60, "bellflower": 60, "potato": 60, "strawberry": 60, "cabbage": 60, "radish": 60,
	"peas": 60, "tulip": 75, "tomato": 60, "corn": 60, "melon": 60, "blueberry": 60, "sunflower": 75, "pumpkin": 60,
	"eggplant": 60, "sweet_potato": 60, "grape": 75, "cranberry": 75, "garlic": 75, "onion": 75, "daikon": 75, "snowdrop": 75,
	"rose": 75, "lavender": 75, "apple": 90, "cherry": 90, "herbs": 75, "wildflowers": 75,
}
## Waktu ternak dewasa di mode Easy (detik nyata).
const ADULT_SEC: Dictionary = {"cow": 105, "chicken": 90, "duck": 90, "sheep": 105, "goose": 90}
const SEASON_SPEEDS: Array[int] = [2, 3, 4]
## Mode kesulitan: waktu tumbuh/dewasa dikali, jumlah hasil dibagi dengan angka ini.
const MODES: Array[String] = ["Easy", "Normal", "Hard", "Very Hard", "Extreme"]
const MODE_MULT: Dictionary = {"Easy": 1, "Normal": 2, "Hard": 4, "Very Hard": 6, "Extreme": 8}
var mode: String = "Normal"
# level pemain: EXP dari semua aktivitas kecuali berjalan & tidur
var level: int = 1
var xp: int = 0
signal leveled(lv: int)
# pesan yang menunggu ditampilkan HUD (tanaman mati, ternak mati, pingsan ...)
var notices: Array[String] = []
var starter_house: bool = false
var return_pos: Vector2 = Vector2(-1, -1)   # posisi pintu bangunan di Farm saat masuk interior
var coins: int = START_COINS
var crystals: int = START_CRYSTALS
var bag: Array = []                       # BAG_PAGES * BAG_PER_PAGE slot: {} atau {"id":..,"n":..}
var selected_slot: int = 0               # -1 = tangan kosong

# pengaturan (tersimpan di user://settings.cfg)
var volume: float = 0.8
var speed_name: String = "Normal"
var season_speed: int = 2           # 2x / 3x / 4x (disimpan per permainan)
var sow_all: bool = false           # tabur benih: satu per satu / sekaligus
var water_all: bool = false         # siram: per petak / semua petak
var harvest_all: bool = false       # panen: satu per satu / sekaligus
var theme_name: String = "Peach"

# tanah olahan per peta: map_id -> {Vector2i: {"wet": bool}}
var tilled: Dictionary = {}

# katalog (data/katalog.json): items (bangunan, pagar, dekor, alam, bibit, hasil, ternak), tanaman, ternak, resep
var katalog: Dictionary = {}
var tanaman: Dictionary = {}
var ternak: Dictionary = {}
var resep: Array = []
# objek yang dipasang di Farm (Build mode): [{"id", "cell": Vector2i}]
var placed: Array = []
# tanaman di tanah olahan Farm: Vector2i -> {"id": jenis, "days": hari tumbuh}
var crops: Dictionary = {}
# ternak di Farm: [{"jenis", "age", "pos": Vector2, "product": "" / id hasil}]
var animals: Array = []

signal day_changed
signal bag_changed


func _ready() -> void:
	bag.resize(BAG_PAGES * BAG_PER_PAGE)
	for i: int in range(bag.size()):
		bag[i] = {}
	_roll_weather()
	load_settings()
	_load_katalog()


func _load_katalog() -> void:
	var j: JSON = load("res://data/katalog.json") as JSON
	if j == null:
		return
	katalog = j.data as Dictionary
	tanaman = katalog["tanaman"] as Dictionary
	ternak = katalog["ternak"] as Dictionary
	resep = katalog["resep"] as Array
	for k: String in (katalog["items"] as Dictionary).keys():
		ITEMS[k] = (katalog["items"] as Dictionary)[k]
	# pakan ternak
	ITEMS["hay"] = {"nama": "Hay", "kategori": "Animals", "ikon": "res://assets/bahan/hay.png", "harga": 30, "kristal": 0,
		"tumpuk": 999, "desk": "Animal feed. Hold it and tap an animal once a day (Wheat works too). Buy at the Shop."}
	# alat & bahan dasar: harga + kategori + keterangan (dari mana & di mana)
	for k: String in BASE_INFO.keys():
		(ITEMS[k] as Dictionary).merge(BASE_INFO[k] as Dictionary, true)


func new_game() -> void:
	season_speed = 2
	for i: int in range(bag.size()):
		bag[i] = {}
	for i: int in range(START_TOOLS.size()):
		bag[i] = {"id": START_TOOLS[i], "n": 1}
	selected_slot = 0
	tilled = {}
	resume_map = ""
	resume_pos = Vector2(-1, -1)
	placed = []
	crops = {}
	animals = []
	day = 1
	minute = START_MINUTE
	coins = START_COINS
	crystals = START_CRYSTALS
	level = 1
	xp = 0
	notices = []
	starter_house = false
	return_pos = Vector2(-1, -1)
	_roll_weather()
	bag_changed.emit()


# ---------------- mode, uang, EXP ----------------
func mult() -> int:
	return int(MODE_MULT.get(mode, 2))


## Jumlah hasil sesuai mode: dasar (Easy) dibagi pengali, sisa pecahan jadi peluang; minimal 1.
func yield_amount(base_easy: int) -> int:
	var e: float = float(base_easy) / float(mult())
	var n: int = int(floor(e))
	if randf() < e - float(n):
		n += 1
	return maxi(1, n)


func add_coins(n: int) -> void:
	coins = clampi(coins + n, 0, MAX_COINS)


func add_crystals(n: int) -> void:
	crystals = clampi(crystals + n, 0, MAX_CRYSTALS)


func exp_need(lv: int) -> int:
	return 100 * lv


func add_exp(n: int) -> void:
	xp += n
	while xp >= exp_need(level):
		xp -= exp_need(level)
		level += 1
		leveled.emit(level)
		notices.append("Level up! You are now Lv %d" % level)


## Detik nyata sampai tanaman matang (sudah dikali mode).
func crop_secs(id: String) -> float:
	return float(GROW_SEC.get(id, 60)) * mult()


## Detik nyata sampai ternak dewasa (sudah dikali mode).
func adult_secs(jenis: String) -> float:
	return float(ADULT_SEC.get(jenis, 90)) * mult()


## Panjang satu musim (hari game): 28 hari x mode, dibagi kecepatan musim (2x/3x/4x).
func season_days() -> int:
	return maxi(1, int(round(28.0 * mult() / float(maxi(1, season_speed)))))


func fmt_secs(t: float) -> String:
	var n: int = int(ceil(maxf(t, 0.0)))
	return "%d:%02d" % [n / 60, n % 60]


# ---------------- simpan / muat (lokal di perangkat) ----------------
## Dipakai world saat memuat permainan tersimpan: peta & posisi pemain terakhir.
var resume_map: String = ""
var resume_pos: Vector2 = Vector2(-1, -1)
var last_saved_unix: int = 0
var save_slot: int = 1


func slot_path(sl: int) -> String:
	return "user://save_%d.json" % sl


## Simpanan dari versi lama (satu berkas) dipindah ke slot 1.
func _migrate_old_save() -> void:
	if FileAccess.file_exists(SAVE_PATH) and not FileAccess.file_exists(slot_path(1)):
		var dir: DirAccess = DirAccess.open("user://")
		if dir != null:
			dir.rename(SAVE_PATH.get_file(), slot_path(1).get_file())


## Slot sekarang (sl < 1) atau slot tertentu sudah berisi simpanan?
func has_save(sl: int = 0) -> bool:
	_migrate_old_save()
	return FileAccess.file_exists(slot_path(save_slot if sl < 1 else sl))


func any_save() -> bool:
	for i: int in range(1, SLOTS + 1):
		if has_save(i):
			return true
	return false


func first_free_slot() -> int:
	for i: int in range(1, SLOTS + 1):
		if not has_save(i):
			return i
	return 0


## Ringkasan isi slot untuk halaman Load (kosong = {}).
func slot_info(sl: int) -> Dictionary:
	if not has_save(sl):
		return {}
	var f: FileAccess = FileAccess.open(slot_path(sl), FileAccess.READ)
	if f == null:
		return {}
	var parsed: Variant = JSON.parse_string(f.get_as_text())
	f.close()
	if not parsed is Dictionary:
		return {}
	var d: Dictionary = parsed as Dictionary
	return {"day": int(d.get("day", 1)), "mode": str(d.get("mode", "Normal")), "gender": str(d.get("gender", "cewek")),
		"level": int(d.get("level", 1)), "coins": int(d.get("coins", 0)), "time": int(d.get("time", 0))}


func _cell_key(c: Vector2i) -> String:
	return "%d,%d" % [c.x, c.y]


func _key_cell(k: String) -> Vector2i:
	var p: PackedStringArray = k.split(",")
	return Vector2i(int(p[0]), int(p[1]))


## Simpan seluruh progres. map_id & pos = peta dan posisi pemain sekarang.
func save_game(map_id: String, pos: Vector2) -> bool:
	var td: Dictionary = {}
	for mid: Variant in tilled.keys():
		var m: Dictionary = {}
		for cv: Variant in (tilled[mid] as Dictionary).keys():
			m[_cell_key(cv as Vector2i)] = bool(((tilled[mid] as Dictionary)[cv] as Dictionary).get("wet", false))
		td[str(mid)] = m
	var pl: Array = []
	for ev: Variant in placed:
		var e: Dictionary = ev as Dictionary
		pl.append({"id": str(e["id"]), "c": _cell_key(e["cell"] as Vector2i)})
	var cr: Dictionary = {}
	for cv: Variant in crops.keys():
		var c: Dictionary = crops[cv] as Dictionary
		cr[_cell_key(cv as Vector2i)] = {"id": str(c["id"]), "g": float(c.get("g", 0.0)), "dry": int(c.get("dry", 0)), "dead": bool(c.get("dead", false))}
	var an: Array = []
	for av: Variant in animals:
		var a: Dictionary = av as Dictionary
		var ap: Vector2 = a["pos"] as Vector2
		an.append({"jenis": str(a["jenis"]), "age": float(a.get("age", 0.0)), "made": bool(a.get("made", false)), "x": ap.x, "y": ap.y, "product": str(a.get("product", "")),
			"n": int(a.get("n", 1)), "fed": bool(a.get("fed", false)), "hungry": int(a.get("hungry", 0))})
	var data: Dictionary = {
		"v": SAVE_VERSION, "time": int(Time.get_unix_time_from_system()),
		"gender": gender, "name": player_name, "day": day, "minute": minute, "raining": raining,
		"coins": coins, "crystals": crystals, "bag": bag, "slot": selected_slot,
		"tilled": td, "placed": pl, "crops": cr, "animals": an,
		"map": map_id, "px": pos.x, "py": pos.y,
		"mode": mode, "season_speed": season_speed, "level": level, "xp": xp, "starter_house": starter_house,
		"rx": return_pos.x, "ry": return_pos.y,
	}
	var tmp: String = slot_path(save_slot) + ".tmp"
	var f: FileAccess = FileAccess.open(tmp, FileAccess.WRITE)
	if f == null:
		return false
	f.store_string(JSON.stringify(data))
	f.close()
	# tulis ke berkas sementara dulu lalu ganti nama -> berkas simpan tidak rusak bila aplikasi tertutup di tengah jalan
	var dir: DirAccess = DirAccess.open("user://")
	if dir == null or dir.rename(tmp.get_file(), slot_path(save_slot).get_file()) != OK:
		return false
	last_saved_unix = int(data["time"])
	return true


## Muat progres tersimpan. Hasil: berhasil?
func load_game(sl: int = 0) -> bool:
	if sl >= 1:
		save_slot = sl
	if not has_save():
		return false
	var f: FileAccess = FileAccess.open(slot_path(save_slot), FileAccess.READ)
	if f == null:
		return false
	var parsed: Variant = JSON.parse_string(f.get_as_text())
	f.close()
	if not parsed is Dictionary:
		return false
	var d: Dictionary = parsed as Dictionary
	new_game()
	gender = str(d.get("gender", gender))
	player_name = str(d.get("name", player_name))
	day = int(d.get("day", 1))
	minute = float(d.get("minute", START_MINUTE))
	raining = bool(d.get("raining", false))
	coins = int(d.get("coins", START_COINS))
	crystals = int(d.get("crystals", START_CRYSTALS))
	var b: Array = d.get("bag", []) as Array
	for i: int in range(bag.size()):
		bag[i] = {}
		if i < b.size() and b[i] is Dictionary and not (b[i] as Dictionary).is_empty():
			var it: Dictionary = b[i] as Dictionary
			if ITEMS.has(str(it.get("id", ""))):
				bag[i] = {"id": str(it["id"]), "n": int(it.get("n", 1))}
	selected_slot = int(d.get("slot", 0))
	tilled = {}
	var td: Dictionary = d.get("tilled", {}) as Dictionary
	for mid: String in td.keys():
		var m: Dictionary = {}
		for k: String in (td[mid] as Dictionary).keys():
			m[_key_cell(k)] = {"wet": bool((td[mid] as Dictionary)[k])}
		tilled[mid] = m
	placed = []
	for ev: Variant in d.get("placed", []) as Array:
		var e: Dictionary = ev as Dictionary
		if ITEMS.has(str(e.get("id", ""))):
			placed.append({"id": str(e["id"]), "cell": _key_cell(str(e["c"]))})
	crops = {}
	var cr: Dictionary = d.get("crops", {}) as Dictionary
	for k2: String in cr.keys():
		var c: Dictionary = cr[k2] as Dictionary
		if tanaman.has(str(c.get("id", ""))):
			crops[_key_cell(k2)] = {"id": str(c["id"]), "g": float(c.get("g", float(c.get("days", 0)) * 60.0)), "dry": int(c.get("dry", 0)), "dead": bool(c.get("dead", false))}
	animals = []
	for av: Variant in d.get("animals", []) as Array:
		var a: Dictionary = av as Dictionary
		if ternak.has(str(a.get("jenis", ""))):
			animals.append({"jenis": str(a["jenis"]), "age": float(a.get("age", 0)), "made": bool(a.get("made", false)), "pos": Vector2(float(a.get("x", 0)), float(a.get("y", 0))),
				"product": str(a.get("product", "")), "n": int(a.get("n", 1)), "fed": bool(a.get("fed", false)), "hungry": int(a.get("hungry", 0))})
	mode = str(d.get("mode", "Normal"))
	season_speed = int(d.get("season_speed", 2))
	if not SEASON_SPEEDS.has(season_speed):
		season_speed = 2
	level = int(d.get("level", 1))
	xp = int(d.get("xp", 0))
	starter_house = bool(d.get("starter_house", false))
	return_pos = Vector2(float(d.get("rx", -1)), float(d.get("ry", -1)))
	coins = clampi(coins, 0, MAX_COINS)
	crystals = clampi(crystals, 0, MAX_CRYSTALS)
	resume_map = str(d.get("map", "ladang"))
	resume_pos = Vector2(float(d.get("px", -1)), float(d.get("py", -1)))
	last_saved_unix = int(d.get("time", 0))
	# waktu berjalan saat tidak bermain
	var away: float = float(int(Time.get_unix_time_from_system()) - last_saved_unix)
	var passed: int = advance_offline(away) if last_saved_unix > 0 else 0
	if passed > 0:
		notices.append("While you were away, %d day%s passed" % [passed, "" if passed == 1 else "s"])
	# malam hari (22:00-06:00): bangun di My Room
	if minute >= 22.0 * 60.0 or minute < START_MINUTE:
		if minute >= 22.0 * 60.0:
			day += 1
			new_day(true)
		minute = START_MINUTE
		resume_map = "my_room"
		resume_pos = Vector2(-1, -1)
	bag_changed.emit()
	return true


func delete_save(sl: int = 0) -> void:
	var p: String = slot_path(save_slot if sl < 1 else sl)
	if FileAccess.file_exists(p):
		DirAccess.remove_absolute(p)


# ---------------- pengaturan ----------------
func load_settings() -> void:
	var cf: ConfigFile = ConfigFile.new()
	if cf.load(SETTINGS_PATH) == OK:
		volume = clampf(float(cf.get_value("game", "volume", volume)), 0.0, 1.0)
		speed_name = str(cf.get_value("game", "speed", speed_name))
		sow_all = bool(cf.get_value("game", "sow_all", sow_all))
		water_all = bool(cf.get_value("game", "water_all", water_all))
		harvest_all = bool(cf.get_value("game", "harvest_all", harvest_all))
		theme_name = str(cf.get_value("game", "theme", theme_name))
	if not SPEEDS.has(speed_name):
		speed_name = "Normal"
	if not THEMES.has(theme_name):
		theme_name = "Peach"
	apply_volume()


func save_settings() -> void:
	var cf: ConfigFile = ConfigFile.new()
	cf.set_value("game", "volume", volume)
	cf.set_value("game", "speed", speed_name)
	cf.set_value("game", "sow_all", sow_all)
	cf.set_value("game", "water_all", water_all)
	cf.set_value("game", "harvest_all", harvest_all)
	cf.set_value("game", "theme", theme_name)
	cf.save(SETTINGS_PATH)


func apply_volume() -> void:
	AudioServer.set_bus_mute(0, volume <= 0.001)
	AudioServer.set_bus_volume_db(0, linear_to_db(maxf(volume, 0.001)))


func set_volume(v: float) -> void:
	volume = clampf(snappedf(v, 0.1), 0.0, 1.0)
	apply_volume()
	save_settings()


func speed_mult() -> float:
	return float(SPEEDS[speed_name])


func theme_color() -> Color:
	return THEMES[theme_name] as Color


# ---------------- waktu ----------------
func tick(delta: float) -> void:
	grow(delta, false)
	minute += delta * 1440.0 / DAY_SECONDS
	if minute >= 1440.0:
		minute -= 1440.0
		day += 1
		new_day()
		day_changed.emit()


## Pertumbuhan waktu nyata: tanaman tumbuh selama tanahnya basah (disiram/hujan), ternak tumbuh selama sudah diberi makan.
## offline = waktu saat tidak bermain: semua tetap tumbuh (dianggap disiram & diberi makan).
func grow(sec: float, offline: bool) -> void:
	var farm: Dictionary = tilled_of("ladang")
	for cv: Variant in crops.keys():
		var cr: Dictionary = crops[cv] as Dictionary
		if bool(cr.get("dead", false)):
			continue
		if offline or raining or bool((farm.get(cv, {}) as Dictionary).get("wet", false)):
			cr["g"] = minf(float(cr.get("g", 0.0)) + sec, crop_secs(str(cr["id"])) * 4.0)
	for av: Variant in animals:
		var a: Dictionary = av as Dictionary
		if offline or bool(a.get("fed", false)):
			a["age"] = float(a.get("age", 0.0)) + sec
			if is_adult(a) and str(a.get("product", "")) == "" and not bool(a.get("made", false)):
				# produk pertama langsung keluar saat dewasa; berikutnya sekali sehari
				a["product"] = _roll_product(str(a["jenis"]), RandomNumberGenerator.new())
				a["n"] = yield_amount(2)
				a["made"] = true


## Hari baru. Tanaman: disiram/hujan -> tumbuh 1 hari; tidak disiram 1 hari -> layu, 2 hari berturut-turut -> mati.
## Ternak: diberi makan -> bertambah umur & menghasilkan; tidak diberi makan 2 hari berturut-turut -> mati.
## offline = hari yang lewat saat pemain tidak bermain: tanaman & ternak tetap tumbuh/menghasilkan, tidak mati.
func new_day(offline: bool = false) -> void:
	var farm: Dictionary = tilled_of("ladang")
	for cv: Variant in crops.keys():
		var cr: Dictionary = crops[cv] as Dictionary
		if bool(cr.get("dead", false)) or crop_ready(cr):
			continue
		if offline or raining or bool((farm.get(cv, {}) as Dictionary).get("wet", false)):
			cr["dry"] = 0
		else:
			cr["dry"] = int(cr.get("dry", 0)) + 1
			if int(cr["dry"]) >= 2:
				cr["dead"] = true
				notices.append("Your %s died - it was not watered" % str((tanaman[str(cr["id"])] as Dictionary)["nama"]))
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = day * 31337
	for av: Variant in animals.duplicate():
		var a: Dictionary = av as Dictionary
		var nm: String = str((ternak[str(a["jenis"])] as Dictionary)["nama"])
		if offline or bool(a.get("fed", false)):
			a["hungry"] = 0
			if is_adult(a) and str(a.get("product", "")) == "":
				a["product"] = _roll_product(str(a["jenis"]), rng)
				a["n"] = yield_amount(2)
		else:
			a["hungry"] = int(a.get("hungry", 0)) + 1
			if int(a["hungry"]) >= 2:
				animals.erase(a)
				notices.append("Your %s died of hunger" % nm)
				continue
			notices.append("Your %s is hungry! Feed it Hay or Wheat" % nm)
		a["fed"] = false
	_roll_weather()
	# tanah yang disiram kering lagi di hari baru
	for mp: Variant in tilled.values():
		for cv: Variant in (mp as Dictionary).values():
			(cv as Dictionary)["wet"] = raining


## Tidur sampai jam 06:00 (hari berikutnya bila sudah lewat jam 06:00).
func sleep_until_morning() -> void:
	if minute >= START_MINUTE:
		day += 1
		new_day()
		day_changed.emit()
	minute = START_MINUTE


## Pingsan (di luar rumah jam 22:00-06:00): denda koin & kristal lalu tidur.
func pass_out() -> void:
	add_coins(-10000)
	add_crystals(-500)
	notices.append("You passed out! -10,000 coins  -500 crystals")
	sleep_until_morning()


## Waktu tetap berjalan saat tidak bermain: 1 hari = 5 menit nyata. Dipanggil sesudah memuat simpanan.
func advance_offline(seconds: float) -> int:
	if seconds <= 1.0:
		return 0
	var total: float = minute + seconds * 1440.0 / DAY_SECONDS
	var days: int = int(total / 1440.0)
	grow(seconds, true)
	for i: int in range(mini(days, 3650)):
		day += 1
		new_day(true)
	minute = fmod(total, 1440.0)
	return days


func hour() -> int:
	return int(minute / 60.0) % 24


func clock_text() -> String:
	return "%02d:%02d" % [hour(), int(minute) % 60]


func season_index() -> int:
	return int((day - 1) / season_days()) % 4


func season_name() -> String:
	return SEASONS[season_index()]


func date_in_season() -> int:
	return (day - 1) % season_days() + 1


func date_text() -> String:
	return "%s . %d" % [WEEKDAYS[(day - 1) % 7], date_in_season()]


func status_text() -> String:
	## isi kotak status: Spring / Summer / Autumn / Winter / Rainy
	return "Rainy" if raining else season_name()


func is_night() -> bool:
	return minute >= 18.0 * 60.0 or minute < 6.0 * 60.0


## warna suasana untuk CanvasModulate (lembut, tidak muram)
func ambient() -> Color:
	var h: float = minute / 60.0
	# v8 tema gelap: siang pun sedikit redup & sejuk, senja jingga tua, malam biru pekat
	var dayc: Color = Color(0.84, 0.86, 0.93)
	var dusk: Color = Color(0.84, 0.64, 0.56)
	var night: Color = Color(0.30, 0.34, 0.58)
	var c: Color
	if h >= 6.0 and h < 17.0:
		c = dayc
	elif h >= 17.0 and h < 19.0:
		c = dayc.lerp(dusk, (h - 17.0) / 2.0)
	elif h >= 19.0 and h < 21.0:
		c = dusk.lerp(night, (h - 19.0) / 2.0)
	elif h >= 21.0 or h < 4.5:
		c = night
	else:
		c = night.lerp(dayc, (h - 4.5) / 1.5)
	if raining:
		c = c * Color(0.9, 0.92, 0.98)
	return c


func _roll_weather() -> void:
	var r: RandomNumberGenerator = RandomNumberGenerator.new()
	r.seed = day * 7919 + 13
	raining = season_index() != 3 and r.randf() < 0.2


# ---------------- tas ----------------
func add_item(id: String, n: int) -> int:
	var left: int = n
	var stack: int = int((ITEMS[id] as Dictionary).get("tumpuk", 99))
	for i: int in range(bag.size()):
		var s: Dictionary = bag[i] as Dictionary
		if not s.is_empty() and str(s["id"]) == id and int(s["n"]) < stack:
			var put: int = mini(left, stack - int(s["n"]))
			s["n"] = int(s["n"]) + put
			left -= put
			if left == 0:
				break
	if left > 0:
		for i: int in range(bag.size()):
			if (bag[i] as Dictionary).is_empty():
				var put2: int = mini(left, stack)
				bag[i] = {"id": id, "n": put2}
				left -= put2
				if left == 0:
					break
	bag_changed.emit()
	return n - left


func count(id: String) -> int:
	var total: int = 0
	for s: Variant in bag:
		var d: Dictionary = s as Dictionary
		if not d.is_empty() and str(d["id"]) == id:
			total += int(d["n"])
	return total


func is_tool(id: String) -> bool:
	return ITEMS.has(id) and bool((ITEMS[id] as Dictionary).get("alat", false))


## Alat yang sedang dipegang (slot terpilih), "" bila tangan kosong / bukan alat.
func held_tool() -> String:
	if selected_slot < 0 or selected_slot >= bag.size():
		return ""
	var s: Dictionary = bag[selected_slot] as Dictionary
	if s.is_empty() or not is_tool(str(s["id"])):
		return ""
	return str(s["id"])


func tilled_of(map_id: String) -> Dictionary:
	if not tilled.has(map_id):
		tilled[map_id] = {}
	return tilled[map_id] as Dictionary


# ---------------- katalog, tanam, ternak ----------------
func item(id: String) -> Dictionary:
	return ITEMS.get(id, {}) as Dictionary


func is_placeable(id: String) -> bool:
	return item(id).has("gambar") or item(id).has("hewan")


func is_seed(id: String) -> bool:
	return id.begins_with("bibit_")


## Barang yang sedang dipegang (slot terpilih), "" bila kosong.
func held_item() -> String:
	if selected_slot < 0 or selected_slot >= bag.size():
		return ""
	var s: Dictionary = bag[selected_slot] as Dictionary
	return "" if s.is_empty() else str(s["id"])


func remove_item(id: String, n: int = 1) -> bool:
	if count(id) < n:
		return false
	var left: int = n
	for i: int in range(bag.size() - 1, -1, -1):
		var s: Dictionary = bag[i] as Dictionary
		if not s.is_empty() and str(s["id"]) == id:
			var take: int = mini(left, int(s["n"]))
			s["n"] = int(s["n"]) - take
			left -= take
			if int(s["n"]) <= 0:
				bag[i] = {}
			if left == 0:
				break
	bag_changed.emit()
	return true


## Beli dari Shop: bayar koin atau kristal. Hasil: "" (berhasil) atau alasan gagal.
func buy(id: String, n: int = 1) -> String:
	var it: Dictionary = item(id)
	var kr: int = int(it.get("kristal", 0)) * n
	var co: int = int(it.get("harga", 0)) * n
	if kr <= 0 and co <= 0:
		return "Not for sale"
	if kr > crystals or co > coins:
		return "Not enough " + ("crystals" if kr > crystals else "coins")
	var got: int = add_item(id, n)
	if got < n:
		remove_item(id, got)
		return "Bag is full"
	add_crystals(-kr)
	add_coins(-co)
	return ""


## Harga jual satuan: [jumlah, "coins"/"crystals"]. Semua barang bisa dijual: hasil panen/ternak/tangkapan memakai
## nilai jualnya; barang yang dibeli dijual 50% dengan mata uang yang sama.
func sell_price(id: String) -> Array:
	var it: Dictionary = item(id)
	if int(it.get("jual", 0)) > 0:
		return [int(it["jual"]), "coins"]
	if int(it.get("kristal", 0)) > 0:
		return [maxi(1, int(it["kristal"]) / 2), "crystals"]
	if int(it.get("harga", 0)) > 0:
		return [maxi(1, int(it["harga"]) / 2), "coins"]
	return [10, "coins"]


## Dapat dibeli di Shop? (hasil panen, hasil ternak, tangkapan & drop berburu tidak dijual)
func buyable(id: String) -> bool:
	var it: Dictionary = item(id)
	return int(it.get("harga", 0)) > 0 or int(it.get("kristal", 0)) > 0


func sell(id: String, n: int = 1) -> int:
	var sp: Array = sell_price(id)
	if n <= 0 or not remove_item(id, n):
		return 0
	var total: int = int(sp[0]) * n
	if str(sp[1]) == "crystals":
		add_crystals(total)
	else:
		add_coins(total)
	return total


func crop_stage(cr: Dictionary) -> int:
	var t: Dictionary = tanaman[str(cr["id"])] as Dictionary
	var n: int = (t["tahap"] as Array).size()
	var need: float = crop_secs(str(cr["id"]))
	var g: float = float(cr.get("g", 0.0))
	if g >= need:
		return n - 1
	return clampi(int(g / need * float(n - 1)), 0, n - 2)


func crop_ready(cr: Dictionary) -> bool:
	return not bool(cr.get("dead", false)) and float(cr.get("g", 0.0)) >= crop_secs(str(cr["id"]))


func crop_left(cr: Dictionary) -> float:
	return maxf(0.0, crop_secs(str(cr["id"])) - float(cr.get("g", 0.0)))


func is_adult(a: Dictionary) -> bool:
	return float(a.get("age", 0.0)) >= adult_secs(str(a["jenis"]))


func _roll_product(jenis: String, rng: RandomNumberGenerator) -> String:
	var r: float = rng.randf()
	match jenis:
		"cow":
			return "milk_pail" if r < 0.1 else "milk"
		"chicken":
			return "golden_egg" if r < 0.03 else ("large_egg" if r < 0.13 else ("brown_egg" if r < 0.55 else "egg"))
		"duck":
			return "feather" if r < 0.2 else "duck_egg"
		"goose":
			return "down" if r < 0.1 else ("goose_feather" if r < 0.25 else ("quail_egg" if r < 0.35 else "goose_egg"))
		"sheep":
			return "fine_wool" if r < 0.15 else "wool"
	return ""


func can_cook(r: Dictionary) -> bool:
	for k: String in (r["bahan"] as Dictionary).keys():
		if count(k) < int((r["bahan"] as Dictionary)[k]):
			return false
	return r.has("hasil")


func cook(r: Dictionary) -> bool:
	if not can_cook(r):
		return false
	for k: String in (r["bahan"] as Dictionary).keys():
		remove_item(k, int((r["bahan"] as Dictionary)[k]))
	add_item(str(r["hasil"]), 1)
	return true


func item_icon(id: String) -> Texture2D:
	var it: Dictionary = item(id)
	return UIKit.mip_tex(str(it.get("ikon", it.get("gambar", ""))))


# ---------------- karakter ----------------
func char_meta() -> Dictionary:
	var j: JSON = load("res://assets/karakter_v7/karakter.json") as JSON
	return (j.data as Dictionary)[gender] as Dictionary


## ShaderMaterial pewarna ulang karakter (ukuran: "besar" / "kecil")
func char_material(size: String) -> ShaderMaterial:
	var m: ShaderMaterial = ShaderMaterial.new()
	m.shader = load("res://scripts/char_recolor.gdshader") as Shader
	apply_colors(m, size)
	return m


func apply_colors(m: ShaderMaterial, size: String) -> void:
	var meta: Dictionary = char_meta()
	var asli: Dictionary = meta["warna_asli"] as Dictionary
	var mean: Dictionary = meta["mean"] as Dictionary
	m.set_shader_parameter("maskA", load("res://assets/karakter_v7/%s_%s_maskA.png" % [gender, size]))
	m.set_shader_parameter("maskB", load("res://assets/karakter_v7/%s_%s_maskB.png" % [gender, size]))
	for part: String in ["hair", "shirt", "pants", "boots", "skin"]:
		var c: Color = colors.get(part, Color(str(asli[part]))) as Color
		m.set_shader_parameter("c_" + part, c)
		m.set_shader_parameter("mean_" + part, float(mean[part]))
		m.set_shader_parameter("ref_" + part, Color(str(asli[part])))


func char_texture(size: String) -> Texture2D:
	return load("res://assets/karakter_v7/%s_%s.png" % [gender, size]) as Texture2D
