class_name GameUI
extends CanvasLayer
## UI penuh dari kode (tanpa scene/aset biner). Koordinat referensi 1920x1080 (stretch canvas_items, aspect expand).

enum Screen { MAIN, LEVELS, GARAGE, SETTINGS, HUD, PAUSE, RESULT }

var game: Node
var current: int = Screen.MAIN
var touch := {"left": false, "right": false, "gas": false, "brake": false, "drift": false, "nitro": false}
var garage_tab := "STAT"
var sel_area := 0
var sel_level := 0

const COL_PANEL := Color(.06, .08, .13, .88)
const COL_ACC := Color(1, .55, .1)
const COL_CYAN := Color(.1, .8, 1)
const COL_GOOD := Color(.2, .8, .35)
const COL_BAD := Color(.85, .2, .2)
const COL_GRAY := Color(.22, .25, .32)

var _root: Control
var _screens := {}
var _top: Control
var _coin_l: Label
var _dia_l: Label
var _toast: Label
var _toast_box: Control
var _toast_t := 0.0
var _daily_btn: Button
var _main_info: Label
var _gar_list: VBoxContainer
var _setting_refresh: Array = []
# HUD
var _h := {}
var _map_scale := 1.0
var _map_origin := Vector2.ZERO

func _ready() -> void:
	layer = 10
	_root = Control.new()
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_root)
	_build_main()
	_build_settings()
	for sc in [Screen.LEVELS, Screen.GARAGE, Screen.HUD, Screen.PAUSE, Screen.RESULT]:
		_screens[sc] = _new_screen()
	_build_pause()
	_build_top()
	_toast_box = _rect(_root, Color(0, 0, 0, .75), 0.5, 0.18, 0, 0, 1100, 90)
	_toast = _label(_toast_box, "", 38, HORIZONTAL_ALIGNMENT_CENTER, VERTICAL_ALIGNMENT_CENTER, Color.WHITE)
	_toast_box.visible = false

# ================================================================ helper
func _place(c: Control, ax: float, ay: float, px: float, py: float, w: float, h: float) -> void:
	# ax,ay = anchor (y=1 atas) seperti Unity; py positif = ke atas.
	var gay: float = 1.0 - ay
	c.anchor_left = ax
	c.anchor_right = ax
	c.anchor_top = gay
	c.anchor_bottom = gay
	c.offset_left = px - ax * w
	c.offset_right = c.offset_left + w
	c.offset_top = -py - gay * h
	c.offset_bottom = c.offset_top + h

func _ctl(parent: Node, ax: float, ay: float, px: float, py: float, w: float, h: float) -> Control:
	var c := Control.new()
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(c)
	_place(c, ax, ay, px, py, w, h)
	return c

func _rect(parent: Node, col: Color, ax: float, ay: float, px: float, py: float, w: float, h: float) -> ColorRect:
	var r := ColorRect.new()
	r.color = col
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(r)
	_place(r, ax, ay, px, py, w, h)
	return r

func _full(parent: Node) -> Control:
	var c := Control.new()
	c.set_anchors_preset(Control.PRESET_FULL_RECT)
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(c)
	return c

func _label(parent: Control, text: String, size: int, ha: int, va: int, col: Color) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", col)
	l.horizontal_alignment = ha as HorizontalAlignment
	l.vertical_alignment = va as VerticalAlignment
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(l)
	l.set_anchors_preset(Control.PRESET_FULL_RECT)
	l.offset_left = 8
	l.offset_right = -8
	l.offset_top = 2
	l.offset_bottom = -2
	return l

func _style(col: Color) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = col
	s.set_corner_radius_all(10)
	return s

func _btn(parent: Node, text: String, ax: float, ay: float, px: float, py: float, w: float, h: float, col: Color, cb: Callable, fs: int = 38) -> Button:
	var b := Button.new()
	b.text = text
	b.add_theme_font_size_override("font_size", fs)
	b.add_theme_stylebox_override("normal", _style(col))
	b.add_theme_stylebox_override("hover", _style(col.lightened(0.12)))
	b.add_theme_stylebox_override("pressed", _style(col.darkened(0.25)))
	b.add_theme_stylebox_override("disabled", _style(Color(.3, .3, .33, .6)))
	b.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	b.add_theme_color_override("font_disabled_color", Color(1, 1, 1, .45))
	b.focus_mode = Control.FOCUS_NONE
	parent.add_child(b)
	_place(b, ax, ay, px, py, w, h)
	b.resized.connect(func(): b.pivot_offset = b.size * 0.5)
	b.button_down.connect(func():
		var tw := b.create_tween()
		tw.tween_property(b, "scale", Vector2(0.94, 0.94), 0.05))
	b.button_up.connect(func():
		var tw2 := b.create_tween()
		tw2.tween_property(b, "scale", Vector2.ONE, 0.09))
	if cb.is_valid():
		b.pressed.connect(func():
			game.play_sfx("S_UI_Click", 0.6)
			cb.call())
	return b

# Semua kontrol di dalam area scroll harus PASS supaya geseran jari tidak "dimakan" tombol/panel.
func _pass(n: Node) -> void:
	if n is Control and not (n is ScrollContainer):
		(n as Control).mouse_filter = Control.MOUSE_FILTER_PASS
	for c in n.get_children():
		_pass(c)

func _new_screen() -> Control:
	var c := _full(_root)
	c.visible = false
	return c

func _clear(n: Node) -> void:
	for ch in n.get_children():
		ch.queue_free()

func toast(msg: String) -> void:
	_toast.text = msg
	_toast_box.visible = true
	_toast_t = 2.2

func _num(v: int) -> String:
	var s := str(absi(v))
	var out := ""
	var cnt := 0
	for i in range(s.length() - 1, -1, -1):
		out = s[i] + out
		cnt += 1
		if cnt % 3 == 0 and i > 0:
			out = "." + out
	return ("-" if v < 0 else "") + out

# ================================================================ navigasi
func go(s: int) -> void:
	current = s
	_fingers.clear()
	touch = {"left": false, "right": false, "gas": false, "brake": false, "drift": false, "nitro": false}
	for k in _screens:
		_screens[k].visible = (k == s)
	var menu: bool = s == Screen.MAIN or s == Screen.LEVELS or s == Screen.GARAGE or s == Screen.SETTINGS
	_top.visible = menu
	game.garage_view = (s == Screen.GARAGE)
	match s:
		Screen.LEVELS: _build_levels()
		Screen.GARAGE: _build_garage()
		Screen.RESULT: _build_result()
		Screen.MAIN: _refresh_main()
		Screen.SETTINGS: _refresh_settings()
		Screen.HUD: _build_hud()
	if menu:
		_refresh_top()
	_top.move_to_front()
	_toast_box.move_to_front()

func _refresh_top() -> void:
	_coin_l.text = "KOIN  " + _num(GameSave.d.coins)
	_dia_l.text = "DIAMOND  " + _num(GameSave.d.diamonds)

func _build_top() -> void:
	_top = _rect(_root, COL_PANEL, 1, 1, -24, -20, 640, 76)
	var a := _ctl(_top, 0, 1, 0, 0, 320, 76)
	_coin_l = _label(a, "", 30, HORIZONTAL_ALIGNMENT_CENTER, VERTICAL_ALIGNMENT_CENTER, Color(1, .85, .2))
	var b := _ctl(_top, 1, 1, 0, 0, 320, 76)
	_dia_l = _label(b, "", 30, HORIZONTAL_ALIGNMENT_CENTER, VERTICAL_ALIGNMENT_CENTER, COL_CYAN)

func _process(dt: float) -> void:
	if _toast_t > 0.0:
		_toast_t -= dt
		if _toast_t <= 0.0:
			_toast_box.visible = false
	if current == Screen.HUD:
		_update_hud()
	if current == Screen.LEVELS and not _thumb_queue.is_empty():
		var it: Array = _thumb_queue.pop_front()
		if is_instance_valid(it[0]):
			(it[0] as TextureRect).texture = _thumb_for(it[1])

# ================================================================ MAIN
func _build_main() -> void:
	var g := _new_screen()
	_screens[Screen.MAIN] = g
	var t := _ctl(g, 0, 1, 70, -60, 1100, 150)
	_label(t, "NITRO RUSH", 120, HORIZONTAL_ALIGNMENT_LEFT, VERTICAL_ALIGNMENT_CENTER, COL_ACC)
	var sub := _ctl(g, 0, 1, 76, -200, 1100, 50)
	_label(sub, "300 LEVEL  -  6 AREA  -  OFFLINE & GRATIS", 30, HORIZONTAL_ALIGNMENT_LEFT, VERTICAL_ALIGNMENT_CENTER, COL_CYAN)
	_btn(g, "BALAP", 0, 0.5, 80, 120, 560, 120, COL_ACC, func(): go(Screen.LEVELS), 56)
	_btn(g, "GARASI & TOKO", 0, 0.5, 80, -20, 560, 110, COL_GRAY, func(): go(Screen.GARAGE), 44)
	_btn(g, "PENGATURAN", 0, 0.5, 80, -150, 560, 100, COL_GRAY, func(): go(Screen.SETTINGS), 40)
	_daily_btn = _btn(g, "HADIAH HARIAN", 0, 0.5, 80, -270, 560, 100, COL_GOOD, _claim_daily, 40)
	var info := _rect(g, Color(0, 0, 0, .35), 1, 0, -40, 40, 760, 220)
	_main_info = _label(info, "", 32, HORIZONTAL_ALIGNMENT_LEFT, VERTICAL_ALIGNMENT_CENTER, Color.WHITE)

func _claim_daily() -> void:
	if not GameSave.daily_ready():
		toast("Hadiah harian sudah diambil, kembali besok")
		return
	var r: Array = GameSave.claim_daily()
	game.play_sfx("S_Buy")
	toast("Hadiah: %s koin%s  (hari ke-%d)" % [_num(r[0]), (" + %d diamond" % r[1]) if r[1] > 0 else "", GameSave.d.streak])
	_refresh_top()
	_refresh_main()

func _refresh_main() -> void:
	var c: Dictionary = Catalog.find_car(GameSave.d.selected)
	var st: Dictionary = Catalog.compute(GameSave.current())
	var done := 0
	for s in GameSave.d.stars:
		if s > 0:
			done += 1
	_main_info.text = "Mobil: %s   (PI %d)\nMesin: %s\nLevel selesai: %d / 300" % [c.name, roundi(st.rating), Catalog.find_engine(GameSave.current().engine).name, done]
	_daily_btn.text = "HADIAH HARIAN (SIAP!)" if GameSave.daily_ready() else "HADIAH HARIAN"

# ================================================================ LEVELS
var _thumb_cache := {}
var _thumb_queue: Array = []
var _detail_cache := {}

func _thumb_for(g: int) -> ImageTexture:
	if not _thumb_cache.has(g):
		_thumb_cache[g] = TrackThumb.render(Catalog.make_level(g / 50, g % 50), 200, 2.4).tex
	return _thumb_cache[g]

func _detail_for(g: int) -> Dictionary:
	if not _detail_cache.has(g):
		_detail_cache[g] = TrackThumb.render(Catalog.make_level(g / 50, g % 50), 420, 3.2, true, 520, 76)
	return _detail_cache[g]

func _mode_info(sp: Dictionary) -> Array: # [teks, warna, penjelasan]
	if sp.boss:
		return ["BOSS", Color(.85, .2, .2), "Putaran panjang, lawan terkuat. Hadiah diamond!"]
	match sp.mode:
		Catalog.Mode.SPRINT: return ["SPRINT", Color(.2, .65, .35), "Titik ke titik, 1 putaran. Finis di posisi 1-3."]
		Catalog.Mode.TIME_ATTACK: return ["TIME ATTACK", Color(.6, .35, .85), "Lewati checkpoint untuk menambah waktu."]
	return ["BALAP", Color(.2, .5, .9), "Balapan beberapa putaran. Finis di posisi 1-3."]

func _first_open(a: int) -> int:
	for l in Catalog.LEVELS_PER_AREA:
		if GameSave.d.stars[a * 50 + l] <= 0:
			return l
	return Catalog.LEVELS_PER_AREA - 1

func _build_levels(keep_scroll: bool = false) -> void:
	var g: Control = _screens[Screen.LEVELS]
	var old_scroll := 0
	if keep_scroll and _lvl_scroll != null and is_instance_valid(_lvl_scroll):
		old_scroll = _lvl_scroll.scroll_horizontal
	_clear(g)
	_thumb_queue.clear()
	var bg := ColorRect.new()
	bg.color = Color(.03, .04, .08, .97)
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	g.add_child(bg)
	_btn(g, "< KEMBALI", 0, 1, 30, -20, 260, 70, COL_GRAY, func(): go(Screen.MAIN), 32)
	_label(_ctl(g, 0, 1, 310, -20, 500, 70), "PILIH LEVEL", 48, HORIZONTAL_ALIGNMENT_LEFT, VERTICAL_ALIGNMENT_CENTER, COL_ACC)
	# ---- kartu area (6) ----
	var aw := 292.0
	for a in Catalog.NUM_AREAS:
		var open: bool = GameSave.area_unlocked(a)
		var A: Dictionary = Catalog.AREAS[a]
		var done: int = GameSave.area_done(a)
		var sel: bool = a == sel_area
		var card := _rect(g, (A.acc as Color).darkened(0.55) if open else Color(.1, .11, .14), 0, 1, 30 + a * (aw + 8), -100, aw, 120)
		if sel:
			_rect(card, A.acc, 0, 0, 0, 0, aw, 6)
		var btn := Button.new()
		btn.flat = true
		btn.focus_mode = Control.FOCUS_NONE
		card.add_child(btn)
		btn.set_anchors_preset(Control.PRESET_FULL_RECT)
		btn.pressed.connect(func():
			game.play_sfx("S_UI_Click", 0.6)
			if not open:
				toast("Selesaikan 50 level area %d dulu (%d/50)" % [a, GameSave.area_done(a - 1)])
			else:
				sel_area = a
				sel_level = _first_open(a)
				_build_levels())
		_label_abs(card, "%d. %s" % [a + 1, A.name], (23 if A.name.length() < 18 else 19), Vector2(6, 6), Vector2(aw - 12, 36), HORIZONTAL_ALIGNMENT_LEFT, Color.WHITE if open else Color(.55, .57, .62))
		_label_abs(card, (("TERTUTUP" if A.enc else "TERBUKA") if open else "TERKUNCI") + "   -   %d / 50" % done, 22, Vector2(6, 44), Vector2(aw - 12, 30), HORIZONTAL_ALIGNMENT_LEFT, A.acc if open else Color(1, .5, .4))
		var bar := ColorRect.new()
		bar.color = Color(1, 1, 1, .15)
		bar.position = Vector2(10, 90)
		bar.size = Vector2(aw - 20, 14)
		card.add_child(bar)
		var fill := ColorRect.new()
		fill.color = COL_GOOD
		fill.size = Vector2((aw - 20) * float(done) / 50.0, 14)
		bar.add_child(fill)
	# ---- daftar level (scroll horizontal) dengan bentuk lintasan ----
	_label(_ctl(g, 0, 1, 30, -224, 1200, 32), "Geser untuk melihat level. Warna garis: biru = dataran rendah, oranye = tanjakan.", 22, HORIZONTAL_ALIGNMENT_LEFT, VERTICAL_ALIGNMENT_CENTER, Color(.6, .67, .78))
	var sc := ScrollContainer.new()
	sc.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	sc.scroll_deadzone = 14
	g.add_child(sc)
	call_deferred("_pass", sc)
	_place(sc, 0, 1, 0, -262, 1920, 306)
	sc.anchor_right = 1.0
	sc.offset_left = 20
	sc.offset_right = -20
	_lvl_scroll = sc
	var hb := HBoxContainer.new()
	hb.add_theme_constant_override("separation", 12)
	sc.add_child(hb)
	var cw := 212.0
	for l in Catalog.LEVELS_PER_AREA:
		var gi: int = sel_area * 50 + l
		var ok: bool = GameSave.level_unlocked(sel_area, l)
		var stars: int = GameSave.d.stars[gi]
		var sp: Dictionary = Catalog.make_level(sel_area, l)
		var mi: Array = _mode_info(sp)
		var holder := Control.new()
		holder.custom_minimum_size = Vector2(cw, 290)
		hb.add_child(holder)
		var bgc: Color = Color(.09, .11, .17) if ok else Color(.07, .08, .1)
		if l == sel_level:
			bgc = Color(.2, .2, .3)
		var card := ColorRect.new()
		card.color = bgc
		card.set_anchors_preset(Control.PRESET_FULL_RECT)
		card.offset_bottom = -4
		holder.add_child(card)
		if l == sel_level:
			var b1 := ColorRect.new()
			b1.color = COL_ACC
			b1.size = Vector2(cw, 6)
			holder.add_child(b1)
		var tr := TextureRect.new()
		tr.position = Vector2(8, 42)
		tr.size = Vector2(cw - 16, cw - 16)
		tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		tr.stretch_mode = TextureRect.STRETCH_SCALE
		tr.mouse_filter = Control.MOUSE_FILTER_IGNORE
		holder.add_child(tr)
		if ok:
			if _thumb_cache.has(gi):
				tr.texture = _thumb_cache[gi]
			else:
				_thumb_queue.append([tr, gi])
		_label_abs(holder, str(l + 1), 36, Vector2(10, 4), Vector2(80, 44), HORIZONTAL_ALIGNMENT_LEFT, Color.WHITE if ok else Color(.5, .5, .55))
		var pill := ColorRect.new()
		pill.color = mi[1] if ok else Color(.2, .2, .24)
		pill.position = Vector2(cw - 118, 10)
		pill.size = Vector2(110, 28)
		holder.add_child(pill)
		_label_abs(holder, mi[0], 17, Vector2(cw - 118, 10), Vector2(110, 28), HORIZONTAL_ALIGNMENT_CENTER, Color.WHITE)
		var st_txt := ""
		if ok:
			st_txt = "*".repeat(stars) + "-".repeat(3 - stars) if stars > 0 else "baru"
		_label_abs(holder, st_txt, 28, Vector2(0, 244), Vector2(cw, 38), HORIZONTAL_ALIGNMENT_CENTER, Color(1, .85, .2) if stars > 0 else Color(.6, .67, .78))
		if not ok:
			var lock := ColorRect.new()
			lock.color = Color(0, 0, 0, .55)
			lock.size = Vector2(cw, 286)
			holder.add_child(lock)
			_label_abs(holder, "TERKUNCI", 26, Vector2(0, 110), Vector2(cw, 50), HORIZONTAL_ALIGNMENT_CENTER, Color(.75, .6, .6))
		var click := Button.new()
		click.flat = true
		click.focus_mode = Control.FOCUS_NONE
		holder.add_child(click)
		click.set_anchors_preset(Control.PRESET_FULL_RECT)
		click.pressed.connect(func():
			game.play_sfx("S_UI_Click", 0.6)
			if ok:
				sel_level = l
				_build_levels(true)
			else:
				toast("Selesaikan level %d dulu" % l))
	# gulir otomatis ke level yang sedang dipilih
	var target: int = old_scroll if keep_scroll else maxi(0, int((sel_level) * (cw + 12) - 560))
	sc.set_deferred("scroll_horizontal", target)
	# ---- panel detail level terpilih ----
	var gi2: int = sel_area * 50 + sel_level
	var sp2: Dictionary = Catalog.make_level(sel_area, sel_level)
	var mi2: Array = _mode_info(sp2)
	var d := _rect(g, COL_PANEL, 0, 0, 20, 14, 1880, 492)
	d.anchor_right = 1.0
	d.offset_right = -20
	var okd: bool = GameSave.level_unlocked(sel_area, sel_level)
	var det: Dictionary = _detail_for(gi2)
	var big := TextureRect.new()
	big.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	big.texture = det.tex
	big.position = Vector2(20, 14)
	big.size = Vector2(340, 340)
	big.stretch_mode = TextureRect.STRETCH_SCALE
	big.mouse_filter = Control.MOUSE_FILTER_IGNORE
	d.add_child(big)
	var el := TextureRect.new()
	el.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	el.texture = det.elev
	el.position = Vector2(20, 366)
	el.custom_minimum_size = Vector2(340, 56)
	el.size = Vector2(340, 56)
	el.stretch_mode = TextureRect.STRETCH_SCALE
	el.mouse_filter = Control.MOUSE_FILTER_IGNORE
	d.add_child(el)
	_label_abs(d, "Profil tanjakan  (beda tinggi %d m)" % roundi(det.rise), 20, Vector2(20, 426), Vector2(340, 56), HORIZONTAL_ALIGNMENT_LEFT, Color(.62, .69, .78), VERTICAL_ALIGNMENT_TOP)
	var pill := ColorRect.new()
	pill.color = mi2[1]
	pill.position = Vector2(400, 18)
	pill.size = Vector2(220, 38)
	d.add_child(pill)
	_label_abs(d, mi2[0], 24, Vector2(400, 18), Vector2(220, 38), HORIZONTAL_ALIGNMENT_CENTER, Color.WHITE)
	_label_abs(d, "Level %d-%d" % [sel_area + 1, sel_level + 1], 54, Vector2(400, 60), Vector2(700, 70), HORIZONTAL_ALIGNMENT_LEFT, Color.WHITE)
	_label_abs(d, Catalog.AREAS[sel_area].name, 28, Vector2(400, 130), Vector2(700, 34), HORIZONTAL_ALIGNMENT_LEFT, Catalog.AREAS[sel_area].acc)
	var best: float = GameSave.d.best[gi2]
	var laps_txt: String = "" if sp2.mode == Catalog.Mode.SPRINT else "  x %d putaran" % sp2.laps
	var info := "%s\n\nPanjang: %d m%s\nLebar jalan: %.0f m\nLawan: %d bot (maks ~%d km/j)\n3 bintang: di bawah %d detik\nRekor: %s" % [mi2[2], roundi(det.length), laps_txt, sp2.width, sp2.num_ai, roundi(sp2.ai_top), roundi(sp2.par), ("%.1f dt" % best) if best > 0.0 else "-"]
	_label_abs(d, info, 26, Vector2(400, 172), Vector2(780, 310), HORIZONTAL_ALIGNMENT_LEFT, Color(.88, .9, .95), VERTICAL_ALIGNMENT_TOP)
	var rb := _ctl(d, 1, 1, -30, -16, 540, 300)
	_label_abs(rb, "HADIAH", 22, Vector2(0, 0), Vector2(540, 30), HORIZONTAL_ALIGNMENT_CENTER, Color(.62, .69, .78))
	_label_abs(rb, "%s koin" % _num(sp2.coins), 44, Vector2(0, 30), Vector2(540, 56), HORIZONTAL_ALIGNMENT_CENTER, Color(1, .85, .2))
	if sp2.dia > 0:
		_label_abs(rb, "+ %d diamond (pertama kali)" % sp2.dia, 28, Vector2(0, 90), Vector2(540, 40), HORIZONTAL_ALIGNMENT_CENTER, COL_CYAN)
	var gs: int = GameSave.d.stars[gi2]
	_label_abs(rb, ("Bintang: " + "*".repeat(gs) + "-".repeat(3 - gs)) if gs > 0 else "Belum diselesaikan", 28, Vector2(0, 140), Vector2(540, 40), HORIZONTAL_ALIGNMENT_CENTER, Color(1, .85, .2) if gs > 0 else Color(.62, .69, .78))
	var st := _btn(d, "MULAI" if okd else "TERKUNCI", 1, 0, -30, 24, 540, 130, COL_GOOD if okd else COL_GRAY, func():
		if okd:
			game.start_race(sel_area, sel_level), 60)
	st.disabled = not okd

var _lvl_scroll: ScrollContainer

func _label_abs(parent: Control, text: String, size: int, pos: Vector2, sz: Vector2, ha: int, col: Color, va: int = VERTICAL_ALIGNMENT_CENTER) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", col)
	l.horizontal_alignment = ha as HorizontalAlignment
	l.vertical_alignment = va as VerticalAlignment
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	l.position = pos
	l.size = sz
	parent.add_child(l)
	return l

# ================================================================ GARASI & TOKO
func _build_garage() -> void:
	var g: Control = _screens[Screen.GARAGE]
	_clear(g)
	_btn(g, "< KEMBALI", 0, 1, 30, -24, 300, 80, COL_GRAY, func():
		GameSave.flush()
		go(Screen.MAIN), 34)
	var c: Dictionary = Catalog.find_car(GameSave.d.selected)
	var title := _ctl(g, 0, 0, 40, 40, 900, 120)
	_label(title, "%s   (kelas %d)\n%s" % [c.name, c.cls, Catalog.find_engine(GameSave.current().engine).name], 40, HORIZONTAL_ALIGNMENT_LEFT, VERTICAL_ALIGNMENT_BOTTOM, Color.WHITE)
	var panel := _rect(g, COL_PANEL, 1, 0, -20, 20, 860, 940)
	panel.mouse_filter = Control.MOUSE_FILTER_STOP
	var tabs := ["STAT", "PART", "MESIN", "OLI", "CAT", "MOBIL", "TUKAR"]
	for i in tabs.size():
		var tn: String = tabs[i]
		_btn(panel, tn, 0, 1, 10 + i * 120, -10, 116, 70, COL_ACC if tn == garage_tab else COL_GRAY, func():
			garage_tab = tn
			_build_garage(), 24)
	var sc := ScrollContainer.new()
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	sc.scroll_deadzone = 14
	panel.add_child(sc)
	call_deferred("_pass", sc)
	sc.set_anchors_preset(Control.PRESET_FULL_RECT)
	sc.offset_left = 10
	sc.offset_right = -10
	sc.offset_top = 90
	sc.offset_bottom = -10
	_gar_list = VBoxContainer.new()
	_gar_list.add_theme_constant_override("separation", 8)
	_gar_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sc.add_child(_gar_list)
	match garage_tab:
		"STAT": _tab_stat()
		"PART": _tab_part()
		"MESIN": _tab_engine()
		"OLI": _tab_oil()
		"CAT": _tab_paint()
		"MOBIL": _tab_car()
		_: _tab_exchange()
	_refresh_top()

func _row(title: String, sub: String, btn: String, enabled: bool, cb: Callable, sw: Variant = null, btn_col: Variant = null) -> void:
	var r := Control.new()
	r.custom_minimum_size = Vector2(0, 118)
	r.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_gar_list.add_child(r)
	var bg := ColorRect.new()
	bg.color = Color(1, 1, 1, .06)
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	bg.mouse_filter = Control.MOUSE_FILTER_PASS
	r.add_child(bg)
	var x := 12.0
	if sw != null:
		var s := ColorRect.new()
		s.color = sw
		s.position = Vector2(12, 37)
		s.size = Vector2(44, 44)
		s.mouse_filter = Control.MOUSE_FILTER_IGNORE
		r.add_child(s)
		x = 66.0
	var tl := Label.new()
	tl.text = title
	tl.add_theme_font_size_override("font_size", 30)
	tl.position = Vector2(x, 10 if sub != "" else 38)
	tl.size = Vector2(520 - x, 40)
	tl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tl.clip_text = true
	r.add_child(tl)
	if sub != "":
		var sl := Label.new()
		sl.text = sub
		sl.add_theme_font_size_override("font_size", 22)
		sl.add_theme_color_override("font_color", Color(.62, .69, .78))
		sl.position = Vector2(x, 52)
		sl.size = Vector2(520 - x, 60)
		sl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		sl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		r.add_child(sl)
	if btn != "":
		var col: Color = btn_col if btn_col != null else (COL_GOOD if enabled else COL_GRAY)
		var b := _btn(r, btn, 1, 0.5, -10, 0, 270, 92, col, cb, 28)
		b.disabled = not enabled

func _after(ok: bool, ok_msg: String, fail_msg: String) -> void:
	if ok:
		game.play_sfx("S_Buy")
		toast(ok_msg)
		game.refresh_showroom()
	else:
		toast(fail_msg)
	_build_garage()

func _price(coins: int, dia: int) -> String:
	if dia > 0:
		return "%d DIAMOND" % dia
	return (_num(coins) + " KOIN") if coins > 0 else "GRATIS"

func _stat(nm: String, v: float, mx: float, txt: String) -> void:
	var r := Control.new()
	r.custom_minimum_size = Vector2(0, 70)
	_gar_list.add_child(r)
	var l := Label.new()
	l.text = nm
	l.add_theme_font_size_override("font_size", 30)
	l.position = Vector2(10, 14)
	r.add_child(l)
	var bg := ColorRect.new()
	bg.color = Color(1, 1, 1, .12)
	bg.position = Vector2(240, 22)
	bg.size = Vector2(360, 26)
	r.add_child(bg)
	var f := ColorRect.new()
	f.color = COL_ACC
	f.size = Vector2(360.0 * clampf(v / mx, 0.0, 1.0), 26)
	bg.add_child(f)
	var tv := Label.new()
	tv.text = txt
	tv.add_theme_font_size_override("font_size", 28)
	tv.position = Vector2(620, 14)
	r.add_child(tv)

func _tab_stat() -> void:
	var s: Dictionary = Catalog.compute(GameSave.current())
	_stat("PI", s.rating, 100, str(roundi(s.rating)))
	_stat("Kec. Maks", s.top, 460, "%d km/j" % roundi(s.top))
	_stat("Akselerasi", s.accel, 25, "%.1f" % s.accel)
	_stat("Grip", s.grip, 2, "%.2f" % s.grip)
	_stat("Handling", s.handling, 2, "%.2f" % s.handling)
	_stat("Rem", s.brake, 40, "%.1f" % s.brake)
	_stat("Nitro", s.nitro, 12, "%.1f dt" % s.nitro)
	_stat("Tenaga", s.hp, 900, "%d HP" % roundi(s.hp))
	_stat("Torsi", s.tq, 1200, "%d Nm" % roundi(s.tq))
	_stat("Berat", s.mass, 2000, "%d kg" % roundi(s.mass))
	_stat("Redline", s.redline, 17000, "%d rpm" % roundi(s.redline))
	_stat("Umur oli", GameSave.current().oil_life, 100, "%d%%" % roundi(GameSave.current().oil_life))

func _tab_part() -> void:
	var su: Dictionary = GameSave.current()
	for i in Catalog.NUM_SLOTS:
		var si: Dictionary = Catalog.SLOTS[i]
		var tier: int = int(su.tiers[i])
		var cur: String = Catalog.part_name(i, tier)
		if tier >= 4:
			_row(si.name, cur + "  [MAKS]", "MAKS", false, Callable())
		else:
			var nt: int = tier + 1
			var cc: int = Catalog.part_coins(i, nt)
			var dd: int = Catalog.part_dia(i, nt)
			var afford: bool = GameSave.d.coins >= cc and GameSave.d.diamonds >= dd
			_row(si.name, cur + "  >  " + Catalog.part_name(i, nt), _price(cc, dd), true, func():
				var ok := GameSave.buy_part(GameSave.current(), i)
				_after(ok, "Terpasang: " + Catalog.part_name(i, int(GameSave.current().tiers[i])), "Uang tidak cukup"), null, COL_GOOD if afford else COL_BAD)

func _tab_engine() -> void:
	var su: Dictionary = GameSave.current()
	for e in Catalog.ENGINES:
		var owned: bool = GameSave.d.engines.has(e.id)
		var sub := "%d HP / %d Nm / %d kg / %d rpm" % [e.hp, e.tq, e.w, e.red]
		if su.engine == e.id:
			_row(e.name, sub, "TERPASANG", false, Callable())
		elif owned:
			_row(e.name, sub, "PASANG", true, func():
				GameSave.current().engine = e.id
				GameSave.flush()
				_after(true, "Mesin dipasang: " + e.name, ""))
		else:
			var aff: bool = GameSave.d.coins >= e.coins and GameSave.d.diamonds >= e.dia
			_row(e.name, sub, "BELI " + _price(e.coins, e.dia), true, func():
				_after(GameSave.buy_engine(e), "Mesin dibeli. Tekan PASANG.", "Uang tidak cukup"), null, COL_GOOD if aff else COL_BAD)

func _tab_oil() -> void:
	var su: Dictionary = GameSave.current()
	var oil: Dictionary = Catalog.OILS[su.oil]
	_row(oil.name, "Umur %d%%  |  tenaga x%.2f  |  redline +%d" % [roundi(su.oil_life), oil.pm, oil.rev], "", false, Callable())
	_row("Servis / ganti oli", "Oli masih baru" if su.oil_life > 99.0 else "Kembalikan umur oli ke 100%", _price(oil.svc, 0), su.oil_life <= 99.0, func():
		_after(GameSave.service_oil(GameSave.current()), "Oli diganti", "Koin kurang"))
	if su.oil < Catalog.OILS.size() - 1:
		var nx: Dictionary = Catalog.OILS[su.oil + 1]
		_row("Upgrade: " + nx.name, "tenaga x%.2f, aus %d%%, redline +%d" % [nx.pm, roundi(nx.wear * 100), nx.rev], _price(nx.up, 0), true, func():
			_after(GameSave.upgrade_oil(GameSave.current()), "Oli di-upgrade", "Koin kurang"))
	else:
		_row("Oli sudah maksimal", "Racing Ester", "MAKS", false, Callable())
	_row("Info", "Oli aus tiap balapan. Di bawah 30% tenaga turun sampai 15%.", "", false, Callable())

func _tab_paint() -> void:
	for i in Catalog.PAINTS.size():
		var owned: bool = GameSave.d.paints.has(i)
		var on: bool = int(GameSave.current().paint) == i
		var col: Color = Catalog.find_car(GameSave.d.selected).col if i == 0 else Catalog.PAINTS[i]
		var nm: String = Catalog.PAINT_NAMES[i]
		if on:
			_row(nm, "Dipakai", "DIPAKAI", false, Callable(), col)
		elif owned:
			_row(nm, "", "PAKAI", true, func():
				GameSave.current().paint = i
				GameSave.flush()
				_after(true, "Cat diganti", ""), col)
		else:
			_row(nm, "", "BELI 250 KOIN", true, func():
				var ok := GameSave.buy_paint(i)
				if ok:
					GameSave.current().paint = i
					GameSave.flush()
				_after(ok, "Cat dibeli", "Koin kurang"), col)

func _tab_car() -> void:
	for c in Catalog.CARS:
		var owned: bool = GameSave.d.cars.has(c.id)
		var st: Dictionary = Catalog.compute(Catalog.stock_setup(c.id))
		var sub := "Kelas %d | %d km/j | %d HP" % [c.cls, roundi(st.top), roundi(st.hp)]
		if GameSave.d.selected == c.id:
			_row(c.name, sub, "DIPILIH", false, Callable(), c.col)
		elif owned:
			_row(c.name, sub, "PILIH", true, func():
				GameSave.d.selected = c.id
				GameSave.flush()
				_after(true, "Mobil dipilih: " + c.name, ""), c.col)
		else:
			var aff: bool = GameSave.d.coins >= c.coins and GameSave.d.diamonds >= c.dia
			_row(c.name, sub, "BELI " + _price(c.coins, c.dia), true, func():
				_after(GameSave.buy_car(c), "Mobil baru: " + c.name, "Uang tidak cukup"), c.col, COL_GOOD if aff else COL_BAD)

func _tab_exchange() -> void:
	_row("Tukar diamond ke koin", "1 diamond = 1.000 koin", "", false, Callable())
	for n in [1, 5, 20]:
		_row("%d diamond" % n, "jadi %s koin" % _num(n * 1000), "TUKAR", GameSave.d.diamonds >= n, func():
			_after(GameSave.exchange(n), "+%s koin" % _num(n * 1000), "Diamond kurang"))
	_row("Cara dapat diamond", "Bintang 3 pertama kali, level BOSS, dan hadiah harian. Tanpa pembelian uang asli.", "", false, Callable())

# ================================================================ PENGATURAN
func _build_settings() -> void:
	var g := _new_screen()
	_screens[Screen.SETTINGS] = g
	var bg := ColorRect.new()
	bg.color = Color(.03, .04, .08, .96)
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	g.add_child(bg)
	_btn(g, "< KEMBALI", 0, 1, 30, -24, 300, 80, COL_GRAY, func():
		GameSave.flush()
		go(Screen.MAIN), 34)
	var h := _ctl(g, 0, 1, 380, -24, 800, 80)
	_label(h, "PENGATURAN", 56, HORIZONTAL_ALIGNMENT_LEFT, VERTICAL_ALIGNMENT_CENTER, COL_ACC)
	var y := -130.0
	_slider(g, "Musik", y, func(): return GameSave.d.music, func(v): GameSave.d.music = v; game.apply_settings())
	y -= 85
	_slider(g, "Efek suara", y, func(): return GameSave.d.sfx, func(v): GameSave.d.sfx = v)
	y -= 95
	_choice(g, "Kualitas", y, ["RENDAH", "SEDANG", "TINGGI"], func(): return GameSave.d.quality, func(v): GameSave.d.quality = v)
	y -= 92
	_choice(g, "FPS", y, ["30", "60"], func(): return 1 if GameSave.d.fps == 60 else 0, func(v): GameSave.d.fps = 60 if v == 1 else 30; game.apply_settings())
	y -= 92
	_choice(g, "Resolusi 3D", y, ["NORMAL", "HEMAT (1/2)"], func(): return GameSave.d.res, func(v): GameSave.d.res = v; game.apply_settings())
	y -= 92
	_choice(g, "Kemudi", y, ["TOMBOL", "MIRING HP"], func(): return 1 if GameSave.d.tilt else 0, func(v): GameSave.d.tilt = (v == 1))
	y -= 92
	_choice(g, "Arah miring", y, ["NORMAL", "DIBALIK"], func(): return 1 if GameSave.d.tilt_inv else 0, func(v): GameSave.d.tilt_inv = (v == 1))
	y -= 92
	_choice(g, "Nitro otomatis", y, ["MATI", "HIDUP"], func(): return 1 if GameSave.d.auto_nitro else 0, func(v): GameSave.d.auto_nitro = (v == 1))
	y -= 92
	_choice(g, "Efek kecepatan", y, ["MATI", "HIDUP"], func(): return 1 if GameSave.d.speed_fx else 0, func(v): GameSave.d.speed_fx = (v == 1))
	y -= 92
	_choice(g, "Pohon & dekorasi", y, ["MATI", "HIDUP"], func(): return 1 if GameSave.d.scenery else 0, func(v): GameSave.d.scenery = (v == 1))
	y -= 92
	_choice(g, "Getar", y, ["MATI", "HIDUP"], func(): return 1 if GameSave.d.vibrate else 0, func(v): GameSave.d.vibrate = (v == 1))
	var confirm := [0]
	var rb: Button
	rb = _btn(g, "RESET PROGRES", 1, 0, -40, 40, 460, 90, COL_BAD, func():
		confirm[0] += 1
		if confirm[0] == 1:
			rb.text = "TEKAN LAGI = HAPUS SEMUA"
		else:
			GameSave.reset()
			game.apply_settings()
			game.refresh_showroom()
			toast("Progres direset")
			confirm[0] = 0
			rb.text = "RESET PROGRES"
			_refresh_settings(), 30)

func _refresh_settings() -> void:
	for f in _setting_refresh:
		f.call()

func _slider(parent: Control, label: String, y: float, getter: Callable, setter: Callable) -> void:
	var l := _ctl(parent, 0, 1, 60, y, 520, 70)
	_label(l, label, 38, HORIZONTAL_ALIGNMENT_LEFT, VERTICAL_ALIGNMENT_CENTER, Color.WHITE)
	var s := HSlider.new()
	s.min_value = 0.0
	s.max_value = 1.0
	s.step = 0.01
	s.custom_minimum_size = Vector2(700, 50)
	parent.add_child(s)
	_place(s, 0, 1, 620, y - 10, 700, 50)
	s.value_changed.connect(func(v: float): setter.call(v))
	_setting_refresh.append(func(): s.set_value_no_signal(getter.call()))

func _choice(parent: Control, label: String, y: float, opts: Array, getter: Callable, setter: Callable) -> void:
	var l := _ctl(parent, 0, 1, 60, y, 520, 70)
	_label(l, label, 38, HORIZONTAL_ALIGNMENT_LEFT, VERTICAL_ALIGNMENT_CENTER, Color.WHITE)
	var btns: Array = []
	for i in opts.size():
		var b := _btn(parent, opts[i], 0, 1, 620 + i * 250, y, 240, 70, COL_GRAY, func():
			setter.call(i)
			_refresh_settings(), 28)
		btns.append(b)
	_setting_refresh.append(func():
		var cur: int = getter.call()
		for i in btns.size():
			(btns[i] as Button).add_theme_stylebox_override("normal", _style(COL_ACC if i == cur else COL_GRAY)))

# ================================================================ HUD
var _zones: Array = []
var _fingers: Dictionary = {}

func _hold(parent: Node, label: String, ax_left: float, ay_top: float, w: float, h: float, key: String, col: Color) -> void:
	var r := Panel.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = col
	var rad: int = int(minf(w, h) * (0.5 if label.length() <= 2 else 0.28))
	sb.set_corner_radius_all(rad)
	sb.border_color = Color(1, 1, 1, 0.55)
	sb.set_border_width_all(5)
	sb.shadow_color = Color(0, 0, 0, 0.35)
	sb.shadow_size = 10
	r.add_theme_stylebox_override("panel", sb)
	r.position = Vector2(ax_left, ay_top)
	r.size = Vector2(w, h)
	r.pivot_offset = Vector2(w, h) * 0.5
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(r)
	var l := Label.new()
	l.text = label
	l.add_theme_font_size_override("font_size", 90 if label.length() <= 2 else 44)
	l.add_theme_color_override("font_color", Color(1, 1, 1, .95))
	_outline(l)
	l.size = Vector2(w, h)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	r.add_child(l)
	_zones.append({"key": key, "rect": Rect2(ax_left - 28, ay_top - 28, w + 56, h + 56), "ctl": r})

# Multi-touch buatan sendiri: tiap jari dilacak, jari boleh geser antar tombol.
func _input(ev: InputEvent) -> void:
	if current != Screen.HUD or _zones.is_empty():
		return
	var idx := -999
	var pos := Vector2.ZERO
	var down := false
	if ev is InputEventScreenTouch:
		idx = ev.index
		pos = ev.position
		down = ev.pressed
	elif ev is InputEventScreenDrag:
		idx = ev.index
		pos = ev.position
		down = true
	elif ev is InputEventMouseButton and ev.button_index == MOUSE_BUTTON_LEFT and not DisplayServer.is_touchscreen_available():
		idx = -1
		pos = ev.position
		down = ev.pressed
	elif ev is InputEventMouseMotion and (ev.button_mask & MOUSE_BUTTON_MASK_LEFT) != 0 and not DisplayServer.is_touchscreen_available():
		idx = -1
		pos = ev.position
		down = true
	else:
		return
	if down:
		_fingers[idx] = pos
	else:
		_fingers.erase(idx)
	_refresh_touch()

func _refresh_touch() -> void:
	for k in touch.keys():
		touch[k] = false
	var lit := {}
	for f in _fingers.values():
		var best = null
		var bd := 1e9
		for z in _zones:
			if (z.rect as Rect2).has_point(f):
				var d: float = ((z.rect as Rect2).get_center() - f).length()
				if d < bd:
					bd = d
					best = z
		if best != null:
			touch[best.key] = true
			lit[best.key] = true
	for z in _zones:
		var on: bool = lit.has(z.key)
		(z.ctl as Control).modulate = Color(1.35, 1.35, 1.35) if on else Color.WHITE
		(z.ctl as Control).scale = Vector2(0.95, 0.95) if on else Vector2.ONE

func _speed_tex() -> ImageTexture:
	var n := 128
	var img := Image.create(n, n, false, Image.FORMAT_RGBA8)
	for y in n:
		for x in n:
			var dx: float = (x - n * 0.5) / (n * 0.5)
			var dy: float = (y - n * 0.5) / (n * 0.5)
			var r: float = sqrt(dx * dx + dy * dy)
			var a: float = atan2(dy, dx)
			var b: int = floori((a + PI) / TAU * 90.0)
			var hsh: float = absf(fmod(sin(b * 12.9898) * 43758.5453, 1.0))
			var line: float = 1.0 if hsh > 0.62 else 0.0
			var edge: float = smoothstep(0.45, 1.05, r)
			img.set_pixel(x, y, Color(1, 1, 1, clampf(line * edge, 0.0, 1.0)))
	return ImageTexture.create_from_image(img)

func _pill(parent: Control, ax: float, ay: float, x: float, y: float, w: float, h: float, bg: Color, border: Color) -> Panel:
	var r := Panel.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.set_corner_radius_all(26)
	sb.border_color = border
	sb.set_border_width_all(3)
	sb.shadow_color = Color(0, 0, 0, 0.4)
	sb.shadow_size = 8
	r.add_theme_stylebox_override("panel", sb)
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(r)
	_place(r, ax, ay, x, y, w, h)
	return r

func _outline(l: Label) -> void:
	l.add_theme_constant_override("outline_size", 8)
	l.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.85))

func _build_hud() -> void:
	var g: Control = _screens[Screen.HUD]
	_clear(g)
	for ch in g.get_children():
		g.remove_child(ch)
	_h.clear()
	_zones.clear()
	_fingers.clear()
	var vp: Vector2 = get_viewport().get_visible_rect().size
	var W: float = vp.x
	var fx := TextureRect.new()
	fx.texture = _speed_tex()
	fx.set_anchors_preset(Control.PRESET_FULL_RECT)
	fx.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	fx.stretch_mode = TextureRect.STRETCH_SCALE
	fx.mouse_filter = Control.MOUSE_FILTER_IGNORE
	fx.modulate = Color(1, 1, 1, 0)
	g.add_child(fx)
	_h.fx = fx
	# minimap
	var mm := _rect(g, Color(0.03, 0.05, 0.1, .88), 0, 1, 24, -24, 270, 270)
	var mi := TextureRect.new()
	mi.position = Vector2(5, 5)
	mi.size = Vector2(260, 260)
	mi.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	mi.stretch_mode = TextureRect.STRETCH_SCALE
	mi.mouse_filter = Control.MOUSE_FILTER_IGNORE
	mm.add_child(mi)
	_h.map = mi
	_h.dots = []
	for i in 8:
		var d := ColorRect.new()
		d.color = Color(1, .9, .1) if i == 0 else Color(1, .3, .3)
		d.size = Vector2(16, 16) if i == 0 else Vector2(11, 11)
		d.mouse_filter = Control.MOUSE_FILTER_IGNORE
		mi.add_child(d)
		_h.dots.append(d)
	_build_map_tex(mi)
	# kartu posisi + lap (kiri, di bawah minimap)
	var pc := _pill(g, 0, 1, 24, -306, 270, 170, Color(0.04, 0.05, 0.1, 0.78), Color(1, 0.55, 0.1, 0.9))
	_label_abs(pc, "POSISI", 22, Vector2(14, 8), Vector2(120, 28), HORIZONTAL_ALIGNMENT_LEFT, Color(.7, .75, .85))
	_h.pos = _label_abs(pc, "1/4", 84, Vector2(10, 28), Vector2(250, 96), HORIZONTAL_ALIGNMENT_LEFT, COL_ACC)
	_h.lap = _label_abs(pc, "", 36, Vector2(14, 122), Vector2(250, 42), HORIZONTAL_ALIGNMENT_LEFT, Color.WHITE)
	# kartu level + waktu (tengah atas)
	var tc := _pill(g, 0.5, 1, 0, -14, 560, 132, Color(0.04, 0.05, 0.1, 0.78), Color(0.3, 0.8, 1, 0.9))
	var mi2: Array = _mode_info(game.spec)
	_label_abs(tc, "LEVEL %d-%d   |   %s" % [game.spec.area + 1, game.spec.level + 1, mi2[0]], 28, Vector2(0, 8), Vector2(560, 36), HORIZONTAL_ALIGNMENT_CENTER, Color(.75, .85, 1))
	_h.time = _label_abs(tc, "", 68, Vector2(0, 44), Vector2(560, 84), HORIZONTAL_ALIGNMENT_CENTER, Color.WHITE)
	_h.bonus = _label(_ctl(g, 0.5, 1, 0, -156, 420, 50), "", 36, HORIZONTAL_ALIGNMENT_CENTER, VERTICAL_ALIGNMENT_CENTER, COL_GOOD)
	_h.warn = _label(_ctl(g, 0.5, 0.75, 0, 0, 800, 90), "", 60, HORIZONTAL_ALIGNMENT_CENTER, VERTICAL_ALIGNMENT_CENTER, COL_BAD)
	_h.count = _label(_ctl(g, 0.5, 0.5, 0, 0, 700, 300), "", 220, HORIZONTAL_ALIGNMENT_CENTER, VERTICAL_ALIGNMENT_CENTER, Color.WHITE)
	_h.spd = _label(_ctl(g, 1, 1, -30, -24, 360, 110), "0", 100, HORIZONTAL_ALIGNMENT_RIGHT, VERTICAL_ALIGNMENT_CENTER, Color.WHITE)
	_label(_ctl(g, 1, 1, -30, -128, 360, 40), "km/j", 30, HORIZONTAL_ALIGNMENT_RIGHT, VERTICAL_ALIGNMENT_CENTER, COL_CYAN)
	_h.gear = _label(_ctl(g, 1, 1, -30, -170, 360, 60), "", 44, HORIZONTAL_ALIGNMENT_RIGHT, VERTICAL_ALIGNMENT_CENTER, COL_ACC)
	for lb in [_h.spd, _h.gear, _h.bonus, _h.warn, _h.count]:
		_outline(lb)
	var rb := _rect(g, Color(1, 1, 1, .15), 1, 1, -30, -226, 360, 18)
	_h.rpm = _rect(rb, COL_ACC, 0, 1, 0, 0, 0, 18)
	var nb := _rect(g, Color(1, 1, 1, .15), 1, 1, -30, -254, 360, 18)
	_h.nitro = _rect(nb, COL_CYAN, 0, 1, 0, 0, 0, 18)
	_btn(g, "II", 1, 1, -30, -290, 100, 80, Color(0, 0, 0, .5), func(): game.pause_game(true), 44)
	# tombol sentuh (koordinat y dari atas)
	var H := 1080.0
	if not GameSave.d.tilt:
		_hold(g, "<", 40, H - 40 - 230, 230, 230, "left", Color(1, 1, 1, .22))
		_hold(g, ">", 300, H - 40 - 230, 230, 230, "right", Color(1, 1, 1, .22))
	_hold(g, "GAS", W - 40 - 300, H - 40 - 260, 300, 260, "gas", Color(.15, .6, .25, .7))
	_hold(g, "REM", W - 580, H - 40 - 170, 220, 170, "brake", Color(.7, .2, .2, .7))
	_hold(g, "NITRO", W - 580, H - 230 - 150, 220, 150, "nitro", Color(.1, .5, .9, .75))
	_hold(g, "DRIFT", W - 800, H - 40 - 140, 200, 140, "drift", Color(.6, .4, .1, .7))
	_h.built = true

func _build_map_tex(mi: TextureRect) -> void:
	var tr: Track = game.trk
	if tr == null:
		return
	var n := 256
	var img := Image.create(n, n, false, Image.FORMAT_RGBA8)
	var size: Vector2 = tr.bmax - tr.bmin
	_map_scale = (n - 24.0) / maxf(size.x, size.y)
	_map_origin = (tr.bmin + tr.bmax) * 0.5
	for i in tr.n:
		if not tr.closed and i == tr.n - 1:
			break
		var a: Vector2 = (tr.P[i] - _map_origin) * _map_scale + Vector2(n * 0.5, n * 0.5)
		var b: Vector2 = (tr.P[(i + 1) % tr.n] - _map_origin) * _map_scale + Vector2(n * 0.5, n * 0.5)
		var steps: int = ceili(a.distance_to(b)) + 1
		for s in steps + 1:
			var p: Vector2 = a.lerp(b, float(s) / steps)
			for ox in range(-1, 2):
				for oy in range(-1, 2):
					var x: int = roundi(p.x) + ox
					var y: int = n - 1 - (roundi(p.y) + oy)
					if x >= 0 and y >= 0 and x < n and y < n:
						img.set_pixel(x, y, Color(.9, .9, .95, 1))
	mi.texture = ImageTexture.create_from_image(img)

func _update_hud() -> void:
	if not _h.has("built") or game.player == null or game.trk == null:
		return
	var p: Vehicle = game.player
	var kmh: float = absf(p.speed) * 3.6
	(_h.spd as Label).text = str(roundi(kmh))
	(_h.gear as Label).text = "G%d" % p.gear
	(_h.rpm as Control).offset_right = (_h.rpm as Control).offset_left + 360.0 * clampf(inverse_lerp(p.st.idle, p.st.redline, p.rpm), 0.0, 1.0)
	(_h.nitro as Control).offset_right = (_h.nitro as Control).offset_left + 360.0 * clampf(p.nitro_left / maxf(0.1, p.st.nitro), 0.0, 1.0)
	var G = game
	if G.trk.closed:
		(_h.lap as Label).text = "LAP %d/%d" % [G.lap, G.spec.laps]
	else:
		(_h.lap as Label).text = "SPRINT %d%%" % clampi(roundi(100.0 * maxf(0.0, p.progress) / G.finish_dist), 0, 100)
	(_h.pos as Label).text = "%d/%d" % [p.place, G.cars.size()]
	if G.spec.mode == Catalog.Mode.TIME_ATTACK:
		(_h.time as Label).text = "SISA %.1f" % maxf(0.0, G.time_left)
	else:
		(_h.time as Label).text = "%.1f" % G.race_time
	(_h.bonus as Label).text = "+ WAKTU!" if G.bonus_flash > 0.0 else ""
	(_h.warn as Label).text = "ARAH SALAH!" if G.wrong_way else ""
	var ct := ""
	if G.state == G.State.COUNTDOWN:
		if G.count_shown >= 1 and G.count_shown <= 3:
			ct = str(G.count_shown)
	elif G.state == G.State.RACING and G.race_time < 0.8:
		ct = "GO!"
	elif G.state == G.State.FINISHED:
		ct = "WAKTU HABIS" if (G.result.has("timeout") and G.result.timeout) else "FINISH!"
	(_h.count as Label).text = ct
	var fxa := 0.0
	if GameSave.d.speed_fx:
		fxa = clampf((kmh - 120.0) / 220.0, 0.0, 1.0) * 0.35 + (0.4 if p.nitroing else 0.0)
	(_h.fx as TextureRect).modulate = Color(0.6 if p.nitroing else 1.0, 0.85 if p.nitroing else 1.0, 1, fxa)
	var dots: Array = _h.dots
	for i in dots.size():
		var d: ColorRect = dots[i]
		if i >= G.cars.size():
			d.visible = false
			continue
		d.visible = true
		var v: Vehicle = G.cars[i]
		var pp: Vector2 = (Vector2(v.position.x, v.position.z) - _map_origin) * _map_scale * (260.0 / 256.0)
		d.position = Vector2(130 + pp.x, 130 - pp.y) - d.size * 0.5

# ================================================================ PAUSE & RESULT
func _build_pause() -> void:
	var g: Control = _screens[Screen.PAUSE]
	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, .6)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	g.add_child(dim)
	_label(_ctl(g, 0.5, 0.5, 0, 250, 700, 120), "PAUSE", 100, HORIZONTAL_ALIGNMENT_CENTER, VERTICAL_ALIGNMENT_CENTER, COL_ACC)
	_btn(g, "LANJUT", 0.5, 0.5, 0, 90, 520, 110, COL_GOOD, func(): game.pause_game(false), 50)
	_btn(g, "ULANGI", 0.5, 0.5, 0, -50, 520, 100, COL_GRAY, func(): game.restart(), 44)
	_btn(g, "KE MENU", 0.5, 0.5, 0, -180, 520, 100, COL_BAD, func(): game.enter_menu(), 44)

func _build_result() -> void:
	var g: Control = _screens[Screen.RESULT]
	_clear(g)
	var G = game
	var r: Dictionary = G.result
	if r.is_empty():
		return
	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, .72)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	g.add_child(dim)
	var p := _rect(g, COL_PANEL, 0.5, 0.5, 0, 0, 900, 820)
	var title: String = "LEVEL SELESAI!" if r.won else ("WAKTU HABIS" if r.timeout else "BELUM LULUS")
	_label(_ctl(p, 0.5, 1, 0, -20, 860, 120), title, 80, HORIZONTAL_ALIGNMENT_CENTER, VERTICAL_ALIGNMENT_CENTER, COL_GOOD if r.won else COL_BAD)
	var stx: String = ("*".repeat(r.stars) + "-".repeat(3 - r.stars)) if r.won else "Finis posisi 1-3 untuk lulus"
	_label(_ctl(p, 0.5, 1, 0, -150, 860, 110), stx, 80 if r.won else 40, HORIZONTAL_ALIGNMENT_CENTER, VERTICAL_ALIGNMENT_CENTER, Color(1, .85, .2))
	var oil: float = GameSave.current().oil_life
	var info := "Posisi: %d / %d\nWaktu: %.2f dt%s\n\n+ %s koin" % [r.place, G.cars.size(), r.time, "   (REKOR BARU!)" if (r.new_best and r.won) else "", _num(r.coins)]
	if r.dia > 0:
		info += "\n+ %d diamond%s" % [r.dia, " (bonus pertama kali)" if r.first else ""]
	info += "\n\nUmur oli: %d%%%s" % [roundi(oil), "  (SERVIS OLI!)" if oil < 30.0 else ""]
	_label(_ctl(p, 0.5, 1, 0, -270, 820, 360), info, 40, HORIZONTAL_ALIGNMENT_CENTER, VERTICAL_ALIGNMENT_TOP, Color.WHITE)
	var nxt: bool = r.won and (G.spec.level < 49 or G.spec.area < 5)
	if nxt:
		_btn(p, "LEVEL BERIKUTNYA", 0.5, 0, 0, 190, 640, 100, COL_GOOD, func():
			var a: int = G.spec.area
			var l: int = G.spec.level + 1
			if l >= 50:
				a += 1
				l = 0
			if GameSave.level_unlocked(a, l):
				G.start_race(a, l)
			else:
				sel_area = mini(a, 5)
				G.enter_menu()
				go(Screen.LEVELS), 40)
	_btn(p, "ULANGI", 0.5, 0, -220, 60, 340, 100, COL_GRAY, func(): G.restart(), 40)
	_btn(p, "MENU", 0.5, 0, 220, 60, 340, 100, COL_GRAY, func():
		sel_area = G.spec.area
		sel_level = G.spec.level
		G.enter_menu()
		go(Screen.LEVELS), 40)
