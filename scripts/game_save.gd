class_name GameSave
extends RefCounted
## Penyimpanan offline (JSON di user://) + semua transaksi toko/progres.

const PATH := "user://nitrorush.json"
static var d: Dictionary = {}

static func default_data() -> Dictionary:
	var stars: Array = []
	stars.resize(Catalog.TOTAL_LEVELS)
	stars.fill(0)
	var best: Array = []
	best.resize(Catalog.TOTAL_LEVELS)
	best.fill(0.0)
	return {
		"coins": 5000, "diamonds": 20, "cars": ["kancil"], "engines": ["i4_13"], "paints": [0],
		"garage": [Catalog.stock_setup("kancil")], "selected": "kancil", "stars": stars, "best": best,
		"music": 0.6, "sfx": 0.9, "quality": 1, "fps": 30, "res": 0, "tilt": false, "tilt_inv": false,
		"auto_nitro": false, "speed_fx": true, "scenery": true, "vibrate": true, "last_daily": 0, "streak": 0,
	}

static func load_data() -> void:
	d = default_data()
	if FileAccess.file_exists(PATH):
		var f := FileAccess.open(PATH, FileAccess.READ)
		if f:
			var parsed: Variant = JSON.parse_string(f.get_as_text())
			if parsed is Dictionary:
				for k in parsed:
					d[k] = parsed[k]
	# JSON mengembalikan angka sebagai float -> normalkan
	for k in ["coins", "diamonds", "quality", "fps", "res", "last_daily", "streak"]:
		d[k] = int(d[k])
	d.stars = (d.stars as Array).map(func(x): return int(x))
	if d.stars.size() != Catalog.TOTAL_LEVELS:
		d.stars = default_data().stars
	if (d.best as Array).size() != Catalog.TOTAL_LEVELS:
		d.best = default_data().best
	for s in d.garage:
		s.tiers = (s.tiers as Array).map(func(x): return int(x))
		s.oil = int(s.oil)
		s.paint = int(s.paint)
	d.paints = (d.paints as Array).map(func(x): return int(x))
	if d.garage.is_empty():
		d.garage = [Catalog.stock_setup("kancil")]
		d.selected = "kancil"

static func flush() -> void:
	var f := FileAccess.open(PATH, FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify(d))

static func reset() -> void:
	d = default_data()
	flush()

static func setup(id: String) -> Dictionary:
	for s in d.garage:
		if s.car == id:
			return s
	var n := Catalog.stock_setup(id)
	d.garage.append(n)
	return n

static func current() -> Dictionary:
	return setup(d.selected)

static func spend(coins: int, dia: int) -> bool:
	if d.coins < coins or d.diamonds < dia:
		return false
	d.coins -= coins
	d.diamonds -= dia
	flush()
	return true

static func buy_car(c: Dictionary) -> bool:
	if d.cars.has(c.id) or not spend(c.coins, c.dia):
		return false
	d.cars.append(c.id)
	d.garage.append(Catalog.stock_setup(c.id))
	d.selected = c.id
	if not d.engines.has(c.engine):
		d.engines.append(c.engine)
	flush()
	return true

static func buy_part(s: Dictionary, slot: int) -> bool:
	var nxt: int = int(s.tiers[slot]) + 1
	if nxt > 4 or not spend(Catalog.part_coins(slot, nxt), Catalog.part_dia(slot, nxt)):
		return false
	s.tiers[slot] = nxt
	flush()
	return true

static func buy_engine(e: Dictionary) -> bool:
	if d.engines.has(e.id) or not spend(e.coins, e.dia):
		return false
	d.engines.append(e.id)
	flush()
	return true

static func upgrade_oil(s: Dictionary) -> bool:
	if s.oil >= Catalog.OILS.size() - 1:
		return false
	var o: Dictionary = Catalog.OILS[s.oil + 1]
	if not spend(o.up, 0):
		return false
	s.oil += 1
	s.oil_life = 100.0
	flush()
	return true

static func service_oil(s: Dictionary) -> bool:
	if s.oil_life > 99.0 or not spend(Catalog.OILS[s.oil].svc, 0):
		return false
	s.oil_life = 100.0
	flush()
	return true

static func buy_paint(i: int) -> bool:
	if d.paints.has(i):
		return true
	if not spend(250, 0):
		return false
	d.paints.append(i)
	flush()
	return true

static func exchange(dia: int) -> bool:
	if not spend(0, dia):
		return false
	d.coins += dia * 1000
	flush()
	return true

static func area_unlocked(a: int) -> bool:
	if a <= 0:
		return true
	for l in Catalog.LEVELS_PER_AREA:
		if d.stars[(a - 1) * Catalog.LEVELS_PER_AREA + l] <= 0:
			return false
	return true

static func level_unlocked(a: int, l: int) -> bool:
	if not area_unlocked(a):
		return false
	return l == 0 or d.stars[a * Catalog.LEVELS_PER_AREA + l - 1] > 0

static func area_done(a: int) -> int:
	if a < 0:
		return 0
	var n := 0
	for l in Catalog.LEVELS_PER_AREA:
		if d.stars[a * Catalog.LEVELS_PER_AREA + l] > 0:
			n += 1
	return n

## true jika ini pertama kali level diselesaikan
static func record(spec: Dictionary, stars: int, time: float) -> bool:
	var g: int = spec.global
	var first: bool = d.stars[g] <= 0 and stars > 0
	if stars > d.stars[g]:
		d.stars[g] = stars
	if stars > 0 and (d.best[g] <= 0.0 or time < d.best[g]):
		d.best[g] = time
	flush()
	return first

static func _today() -> int:
	return int(Time.get_unix_time_from_system() / 86400.0)

static func daily_ready() -> bool:
	return _today() != d.last_daily

static func claim_daily() -> Array:
	var today := _today()
	d.streak = mini(d.streak + 1, 7) if d.last_daily == today - 1 else 1
	d.last_daily = today
	var coins: int = 500 * d.streak
	var dia: int = 10 if d.streak == 7 else (2 if d.streak % 3 == 0 else 0)
	d.coins += coins
	d.diamonds += dia
	flush()
	return [coins, dia]
