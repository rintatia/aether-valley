extends Control
## Halaman pilih karakter: latar menu, dua kartu (bingkai kartu + gambar starter), Confirm & Back.

signal confirmed(gender: String)
signal closed

var cards: Dictionary = {}
var chosen: String = ""
var hint: Label


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var vs: Vector2 = get_viewport_rect().size
	add_child(UIKit.menu_bg(vs))
	var t: Label = UIKit.pixel_label("Choose Your Character", 44, Color("#FFD65A"), 8, Color("#43251D"))
	t.position = Vector2(0, vs.y * 0.035)
	t.size = Vector2(vs.x, 56)
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	add_child(t)
	var btn_h: float = 64.0
	var top: float = t.position.y + 66.0
	var card_h: float = minf(vs.y - top - btn_h - 52.0, 520.0)
	var card_w: float = card_h * 880.0 / 1329.0
	var gap: float = card_w * 0.22
	var x0: float = (vs.x - card_w * 2.0 - gap) / 2.0
	var i: int = 0
	for g: String in ["male", "female"]:
		var b: TextureButton = TextureButton.new()
		b.texture_normal = UIKit.mip_tex("res://assets/ui/kartu_bingkai.png")
		b.ignore_texture_size = true
		b.stretch_mode = TextureButton.STRETCH_SCALE
		b.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		b.position = Vector2(x0 + i * (card_w + gap), top)
		b.size = Vector2(card_w, card_h)
		b.pivot_offset = b.size / 2.0
		b.pressed.connect(func() -> void:
			UIKit.sfx("klik")
			_choose(g))
		var fig: TextureRect = TextureRect.new()
		fig.texture = UIKit.mip_tex("res://assets/ui/starter_%s.png" % g)
		fig.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		fig.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		fig.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		fig.mouse_filter = Control.MOUSE_FILTER_IGNORE
		UIKit.place(fig, b.size, [0.13, 0.15, 0.87, 0.83])
		b.add_child(fig)
		var nm: Label = UIKit.pixel_label("Male" if g == "male" else "Female", int(card_h * 0.07), UIKit.BROWN)
		UIKit.place(nm, b.size, [0.1, 0.835, 0.9, 0.935])
		nm.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		nm.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		b.add_child(nm)
		add_child(b)
		cards[g] = b
		i += 1
	var y_btn: float = top + card_h + 26.0
	var back: TextureButton = UIKit.menu_button("Back", 170.0, false)
	var ok: TextureButton = UIKit.menu_button("Confirm", 170.0, false)
	back.position = Vector2(vs.x / 2.0 - back.size.x - 20.0, y_btn)
	ok.position = Vector2(vs.x / 2.0 + 20.0, y_btn)
	back.pressed.connect(func() -> void: closed.emit())
	ok.pressed.connect(_confirm)
	add_child(back)
	add_child(ok)
	hint = UIKit.pixel_label("", 22, UIKit.CREAM, 5, Color("#1E3F2B"))
	hint.position = Vector2(0, top - 30.0)
	hint.size = Vector2(vs.x, 28)
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	add_child(hint)


## Kartu terpilih sedikit terangkat + garis kuning tipis; kartu lain sedikit meredup.
func _choose(g: String) -> void:
	chosen = g
	for k: String in cards.keys():
		UIKit.select_anim(cards[k] as Control, k == g)
	hint.text = ""


func _confirm() -> void:
	if chosen == "":
		hint.text = "Choose Male or Female first"
		var tw: Tween = create_tween()
		tw.tween_property(hint, "position:x", 8.0, 0.05)
		tw.tween_property(hint, "position:x", -8.0, 0.08)
		tw.tween_property(hint, "position:x", 0.0, 0.05)
		return
	confirmed.emit("cowok" if chosen == "male" else "cewek")
