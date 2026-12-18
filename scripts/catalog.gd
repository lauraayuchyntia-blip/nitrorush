class_name Catalog
extends RefCounted
## Katalog statis + generator spesifikasi level (port dari versi Unreal/Unity).

const NUM_AREAS := 6
const LEVELS_PER_AREA := 50
const TOTAL_LEVELS := 300
const NUM_SLOTS := 17
enum Body { HATCH, SEDAN, COUPE, MUSCLE, SUPER, SUV }
enum Mode { CIRCUIT, SPRINT, TIME_ATTACK }

static var CARS: Array = []
static var ENGINES: Array = []
static var OILS: Array = []
static var PAINTS: Array = []
static var PAINT_NAMES: Array = ["Bawaan", "Merah", "Biru", "Kuning", "Hijau", "Putih", "Hitam", "Oranye", "Ungu", "Cyan", "Pink", "Abu", "Lime"]
static var AREAS: Array = []
static var SLOTS: Array = []
const TIER_MUL := [0.0, 1.0, 2.2, 3.6, 5.5]
const PRICE_MUL := [0.0, 1.0, 2.8, 7.0, 0.0]

static func _car(id: String, nm: String, body: int, coins: int, dia: int, mass: float, top: float, grip: float, hand: float, brake: float, eng: String, col: Color, cls: int) -> Dictionary:
	return {"id": id, "name": nm, "body": body, "coins": coins, "dia": dia, "mass": mass, "top": top, "grip": grip, "hand": hand, "brake": brake, "engine": eng, "col": col, "cls": cls}

static func _eng(id: String, nm: String, coins: int, dia: int, hp: float, tq: float, w: float, red: float, idle: float, snd: int) -> Dictionary:
	return {"id": id, "name": nm, "coins": coins, "dia": dia, "hp": hp, "tq": tq, "w": w, "red": red, "idle": idle, "snd": snd}

static func _slot(nm: String, tiers: Array, m: Array, bp: int, d4: int) -> Dictionary:
	# m = [top, accel, grip, handling, brake, mass, nitro]
	return {"name": nm, "tiers": tiers, "m": m, "bp": bp, "d4": d4}

static func _area(nm: String, desc: String, enc: bool, sky: Color, acc: Color, rm: float) -> Dictionary:
	return {"name": nm, "desc": desc, "enc": enc, "sky": sky, "acc": acc, "rm": rm}

static func _static_init() -> void:
	var C := func(r: float, g: float, b: float) -> Color: return Color(r, g, b)
	CARS = [
		_car("kancil", "Kancil GT", Body.HATCH, 0, 0, 900, 150, 1.00, 1.00, 1.00, "i4_13", C.call(.90, .15, .12), 1),
		_car("rusa", "Rusa RS", Body.HATCH, 6000, 0, 980, 165, 1.04, 1.05, 1.02, "i4_15", C.call(.10, .45, .90), 1),
		_car("banteng", "Banteng Sedan", Body.SEDAN, 9000, 0, 1250, 175, 1.00, 0.95, 1.05, "i4_20", C.call(.85, .85, .88), 2),
		_car("elang", "Elang Coupe", Body.COUPE, 18000, 0, 1150, 200, 1.10, 1.10, 1.08, "i4_20t", C.call(.95, .70, .05), 2),
		_car("macan", "Macan Muscle", Body.MUSCLE, 32000, 0, 1500, 215, 0.95, 0.90, 1.05, "v8_57", C.call(.05, .05, .07), 3),
		_car("harimau", "Harimau SUV", Body.SUV, 28000, 0, 1700, 185, 1.05, 0.88, 1.00, "diesel_22", C.call(.15, .50, .20), 3),
		_car("badak", "Badak Rally", Body.SUV, 60000, 0, 1350, 205, 1.15, 1.00, 1.10, "i4_20t", C.call(.95, .45, .05), 3),
		_car("pari", "Pari Drift", Body.COUPE, 45000, 0, 1200, 225, 0.92, 1.20, 1.05, "rotary_13", C.call(.70, .15, .85), 3),
		_car("garuda", "Garuda S", Body.COUPE, 55000, 0, 1300, 245, 1.12, 1.10, 1.12, "v6_30", C.call(.95, .95, .10), 4),
		_car("komodo", "Komodo GT", Body.MUSCLE, 80000, 0, 1550, 265, 1.05, 0.95, 1.12, "v8_57", C.call(.20, .60, .25), 4),
		_car("naga", "Naga Turbo", Body.SUPER, 150000, 0, 1350, 300, 1.20, 1.15, 1.20, "v6_35tt", C.call(.85, .10, .10), 5),
		_car("cendrawasih", "Cendrawasih E", Body.COUPE, 0, 90, 1500, 280, 1.15, 1.10, 1.15, "ev_dual", C.call(.10, .85, .90), 4),
		_car("rajawali", "Rajawali R", Body.SUPER, 0, 120, 1250, 330, 1.25, 1.20, 1.25, "v8_40", C.call(.95, .95, .98), 5),
		_car("phoenix", "Phoenix X1", Body.SUPER, 0, 250, 1300, 360, 1.30, 1.25, 1.30, "ev_hyper", C.call(1.0, .30, .0), 5),
		_car("singa", "Singa Hyper", Body.SUPER, 0, 400, 1250, 390, 1.35, 1.30, 1.35, "v8_40", C.call(.98, .80, .15), 5),
	]
	ENGINES = [
		_eng("i4_13", "1.3L I4 Standar", 0, 0, 75, 110, 95, 6800, 900, 0),
		_eng("i4_15", "1.5L I4 VVT", 4000, 0, 110, 145, 105, 7200, 900, 0),
		_eng("i4_20", "2.0L I4 DOHC", 9000, 0, 160, 200, 120, 7400, 850, 0),
		_eng("i4_20t", "2.0L I4 Turbo", 22000, 0, 280, 380, 135, 7000, 850, 0),
		_eng("diesel_22", "2.2L Diesel Turbo", 16000, 0, 190, 450, 190, 5200, 800, 4),
		_eng("rotary_13", "1.3L Rotary Twin", 30000, 0, 260, 300, 95, 9000, 1000, 3),
		_eng("v6_30", "3.0L V6 NA", 35000, 0, 300, 330, 170, 7600, 850, 1),
		_eng("v6_35tt", "3.5L V6 Twin Turbo", 85000, 0, 520, 620, 190, 7400, 850, 1),
		_eng("v8_57", "5.7L V8 Muscle", 48000, 0, 420, 540, 230, 6600, 750, 2),
		_eng("v8_40", "4.0L V8 Flat-Plane", 140000, 0, 620, 560, 200, 8400, 800, 2),
		_eng("ev_dual", "Motor Listrik Dual", 0, 70, 450, 700, 160, 14000, 500, 5),
		_eng("ev_hyper", "Motor Listrik Hyper 4x", 0, 180, 800, 1100, 210, 16000, 500, 5),
	]
	OILS = [
		{"name": "Oli Mineral", "up": 0, "svc": 60, "pm": 0.96, "wear": 1.00, "rev": 0.0},
		{"name": "Oli Semi Sintetik", "up": 400, "svc": 120, "pm": 0.99, "wear": 0.70, "rev": 150.0},
		{"name": "Oli Full Sintetik", "up": 1600, "svc": 220, "pm": 1.02, "wear": 0.50, "rev": 300.0},
		{"name": "Oli Racing Ester", "up": 6000, "svc": 400, "pm": 1.05, "wear": 0.35, "rev": 500.0},
	]
	PAINTS = [Color(-1, -1, -1), C.call(.90, .10, .10), C.call(.10, .40, .95), C.call(.95, .75, .05), C.call(.10, .75, .30), C.call(.95, .95, .95), C.call(.04, .04, .05),
		C.call(.95, .35, .05), C.call(.65, .15, .85), C.call(.05, .85, .90), C.call(.98, .40, .65), C.call(.45, .47, .50), C.call(.55, .85, .10)]
	AREAS = [
		_area("Lembah Terbuka", "Area terbuka luas. Selesaikan 50 level untuk membuka area berikutnya.", false, C.call(.35, .62, .95), C.call(1, .6, .1), 1.0),
		_area("Terowongan Kota", "Terowongan beton sempit dengan lampu strip.", true, C.call(.02, .03, .06), C.call(.1, .85, 1), 1.3),
		_area("Garasi Bertingkat", "Parkiran tertutup berlorong, tikungan rapat.", true, C.call(.04, .04, .04), C.call(1, .85, .1), 1.6),
		_area("Stadion Indoor", "Arena tertutup dengan lintasan lebar.", true, C.call(.05, .02, .08), C.call(1, .2, .8), 2.0),
		_area("Tambang Bawah Tanah", "Gua tambang gelap, lintasan sempit.", true, C.call(.03, .02, .02), C.call(1, .4, .1), 2.5),
		_area("Pabrik Neon", "Pabrik futuristik, kecepatan tinggi.", true, C.call(.01, .02, .04), C.call(.3, 1, .4), 3.2),
	]
	SLOTS = [
		_slot("Spion", ["Spion Sport", "Spion Aero", "Spion Karbon", "Spion Kamera Racing"], [0.8, 0, 0, 0.3, 0, 0, 0], 200, 5),
		_slot("Bumper Depan", ["Lip Sport", "Bumper Aero", "Splitter Karbon", "Splitter Racing"], [0.6, 0, 0.6, 0.5, 0, 0, 0], 600, 12),
		_slot("Bumper Belakang", ["Lip Belakang", "Diffuser Aero", "Diffuser Karbon", "Diffuser Racing"], [0.8, 0, 0.6, 0.3, 0, 0, 0], 600, 12),
		_slot("Spoiler", ["Spoiler Bebek", "Spoiler Sayap", "Sayap GT", "Sayap Tinggi Racing"], [-0.3, 0, 1.0, 0.8, 0, 0, 0], 900, 15),
		_slot("Side Skirt", ["Skirt Sport", "Skirt Aero", "Skirt Karbon", "Skirt Racing"], [0.3, 0, 0.5, 0.4, 0, 0, 0], 500, 10),
		_slot("Kap Mesin", ["Kap Scoop", "Kap Aluminium", "Kap Karbon", "Kap Karbon Vent"], [0.5, 0.4, 0, 0, 0, -4, 0], 700, 12),
		_slot("Velg", ["Velg Sport 17", "Velg Forged 18", "Velg Ringan 19", "Velg Magnesium 19"], [0, 0.5, 0, 0.8, 0, -2, 0], 1200, 18),
		_slot("Ban", ["Ban Sport", "Ban Semi-Slick", "Ban Slick", "Ban Slick Soft"], [0, 0, 2.0, 0.4, 1.5, 0, 0], 1500, 20),
		_slot("Knalpot", ["Knalpot Sport", "Knalpot Stainless", "Knalpot Titanium", "Knalpot Race Dual"], [1.2, 1.0, 0, 0, 0, -3, 0], 1000, 14),
		_slot("Lampu Depan", ["Lampu LED", "Lampu Projector", "Lampu Laser", "Lampu Matrix"], [0, 0, 0, 0.2, 0, 0, 0], 400, 8),
		_slot("Rem", ["Rem Sport", "Rem Cakram Besar", "Rem Keramik", "Rem Karbon-Keramik"], [0, 0, 0, 0, 4.0, 0, 0], 1100, 16),
		_slot("Suspensi", ["Per Sport", "Coilover", "Coilover Adjustable", "Suspensi Aktif"], [0, 0, 0.8, 1.5, 0, 0, 0], 1400, 18),
		_slot("Transmisi", ["Rasio Sport", "Close Ratio", "Sequential", "Dual-Clutch Racing"], [2.0, 1.8, 0, 0, 0, 0, 0], 2000, 25),
		_slot("Turbo / Supercharger", ["Turbo Kecil", "Turbo Besar", "Twin Turbo", "Supercharger Racing"], [2.5, 2.5, 0, 0, 0, 8, 0], 3000, 30),
		_slot("Filter Udara", ["Filter Terbuka", "Intake Dingin", "Intake Racing", "Intake Karbon"], [1.0, 1.2, 0, 0, 0, -1, 0], 800, 10),
		_slot("Tabung Nitro", ["Nitro Kecil", "Nitro Sedang", "Nitro Besar", "Nitro Dual"], [0, 0, 0, 0, 0, 4, 0.8], 1500, 20),
		_slot("Paket Ringan", ["Lepas Jok", "Panel Ringan", "Kaca Polikarbonat", "Rangka Karbon"], [0, 0.5, 0, 0, 0, -18, 0], 2500, 28),
	]

# ---------------------------------------------------------------- PRNG (mulberry32, sama dengan port JS yang tervalidasi)
class Rng:
	var a: int
	func _init(seed_: int) -> void:
		a = seed_ & 0xFFFFFFFF
	static func _imul(x: int, y: int) -> int:
		return (x * y) & 0xFFFFFFFF
	func f() -> float:
		a = (a + 0x6D2B79F5) & 0xFFFFFFFF
		var t: int = a
		t = _imul(t ^ (t >> 15), t | 1)
		t = ((t + _imul(t ^ (t >> 7), t | 61)) & 0xFFFFFFFF) ^ t
		return float((t ^ (t >> 14)) & 0xFFFFFFFF) / 4294967296.0
	func r(lo: float, hi: float) -> float:
		return lo + (hi - lo) * f()

# ---------------------------------------------------------------- lookup
static func find_car(id: String) -> Dictionary:
	for c in CARS:
		if c.id == id:
			return c
	return CARS[0]

static func find_engine(id: String) -> Dictionary:
	for e in ENGINES:
		if e.id == id:
			return e
	return ENGINES[0]

static func part_coins(slot: int, tier: int) -> int:
	tier = clampi(tier, 0, 4)
	return roundi(SLOTS[slot].bp * PRICE_MUL[tier])

static func part_dia(slot: int, tier: int) -> int:
	return SLOTS[slot].d4 if tier == 4 else 0

static func part_name(slot: int, tier: int) -> String:
	return SLOTS[slot].tiers[tier - 1] if (tier >= 1 and tier <= 4) else "Standar"

static func stock_setup(car_id: String) -> Dictionary:
	var tiers: Array = []
	tiers.resize(NUM_SLOTS)
	tiers.fill(0)
	return {"car": car_id, "engine": find_car(car_id).engine, "oil": 0, "oil_life": 100.0, "tiers": tiers, "paint": 0}

static func compute(s: Dictionary) -> Dictionary:
	var car: Dictionary = find_car(s.car)
	var def_e: Dictionary = find_engine(car.engine)
	var eng: Dictionary = find_engine(s.engine)
	var m := [0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0]
	for i in NUM_SLOTS:
		var k: float = TIER_MUL[clampi(int(s.tiers[i]), 0, 4)]
		var b: Array = SLOTS[i].m
		for j in 7:
			m[j] += float(b[j]) * k
	var oil: Dictionary = OILS[clampi(int(s.oil), 0, OILS.size() - 1)]
	var life: float = 1.0 if s.oil_life >= 30.0 else lerpf(0.85, 1.0, maxf(0.0, s.oil_life) / 30.0)
	var r := {}
	r.hp = eng.hp * oil.pm * life
	r.tq = eng.tq * oil.pm * life
	r.mass = maxf(650.0, car.mass + eng.w - def_e.w + m[5])
	var hpkg: float = r.hp / r.mass
	r.accel = (2.5 + hpkg * 22.0) * (1.0 + m[1] * 0.01)
	var hr: float = sqrt(maxf(1.0, r.hp) / maxf(1.0, def_e.hp))
	r.top = clampf(car.top * (1.0 + 0.35 * (hr - 1.0)) + m[0], 80.0, 460.0)
	r.grip = car.grip * (1.0 + m[2] * 0.01)
	r.handling = car.hand * (1.0 + m[3] * 0.01) * pow(1000.0 / r.mass, 0.15)
	r.brake = 16.0 * car.brake * (1.0 + m[4] * 0.01)
	r.nitro = 3.0 + m[6]
	r.redline = eng.red + oil.rev
	r.idle = eng.idle
	r.sound = eng.snd
	r.height = -0.015 * float(s.tiers[11])
	r.rating = clampf((0.12 * r.top + 1.4 * r.accel + 10.0 * r.grip + 8.0 * r.handling + 0.25 * r.brake - 30.0) * 0.9, 1.0, 100.0)
	return r

static func make_level(area: int, level: int) -> Dictionary:
	area = clampi(area, 0, NUM_AREAS - 1)
	level = clampi(level, 0, LEVELS_PER_AREA - 1)
	var L := {"area": area, "level": level}
	L.global = area * LEVELS_PER_AREA + level
	L.seed = 7919 * (L.global + 1) + 104729 * (area + 3)
	var R := Rng.new(L.seed)
	var t0: float = float(L.global) / float(TOTAL_LEVELS - 1)
	L.boss = (level % 10) == 9
	var mm: int = level % 5
	L.mode = Mode.SPRINT if mm == 3 else (Mode.TIME_ATTACK if mm == 4 else Mode.CIRCUIT)
	if L.boss:
		L.mode = Mode.CIRCUIT
	L.laps = 1 if L.mode == Mode.SPRINT else (2 if L.mode == Mode.TIME_ATTACK else 2 + level / 20)
	if L.boss:
		L.laps = 3 + area / 3
	var enc: bool = AREAS[area].enc
	var bas: float = R.r(2600.0, 4800.0) if L.mode == Mode.SPRINT else R.r(900.0, 1900.0)
	L.length = bas + area * 80.0
	L.curv = clampf(0.25 + 0.55 * R.f() + 0.1 * t0, 0.15, 0.95)
	L.hill = R.r(0.0, 0.45) if enc else R.r(0.15, 0.9)
	L.width = clampf(R.r(1500.0, 1900.0) - t0 * 450.0 - (150.0 if enc else 0.0), 900.0, 1900.0) * 0.01
	L.num_ai = clampi(3 + level / 12 + (1 if L.boss else 0), 3, 6)
	L.ai_top = lerpf(135.0, 330.0, pow(t0, 0.9)) * (1.05 if L.boss else 1.0)
	L.ai_skill = lerpf(0.55, 1.0, t0)
	L.par = (L.length * L.laps) / (L.ai_top * 0.55 / 3.6) + 5.0
	if L.mode == Mode.TIME_ATTACK:
		L.par *= 0.92
	var rb: float = (300.0 + 14.0 * L.global) * AREAS[area].rm
	L.coins = roundi(rb * (2.5 if L.boss else 1.0) * (1.2 if L.mode == Mode.SPRINT else 1.0))
	L.dia = (4 + area * 2) if L.boss else 0
	var mn := ["Balap", "Sprint", "Time Attack"]
	L.title = "%d-%d  %s%s" % [area + 1, level + 1, mn[L.mode], "  [BOSS]" if L.boss else ""]
	return L

static func stars_for(spec: Dictionary, sec: float) -> int:
	return 3 if sec <= spec.par else (2 if sec <= spec.par * 1.25 else 1)
