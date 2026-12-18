class_name Vehicle
extends Node3D
## Mobil: visual dirakit dari primitif (tiap part terlihat), fisika arcade kinematik, suara mesin.

# --- kontrol
var steer := 0.0
var throttle := 0.0
var brake := 0.0
var handbrake := false
var nitro_on := false
# --- data
var setup: Dictionary
var st: Dictionary
var is_ai := false
var is_player := false
var label := ""
var body_color: Color
var speed := 0.0
var vel := Vector2.ZERO
var yaw := 0.0 # derajat, forward = (sin, cos) di bidang xz
var rpm := 900.0
var nitro_left := 3.0
var gear := 1
var drifting := false
var nitroing := false
var hit_wall := false
var muted := false
# --- balapan
var hint := 0
var s := 0.0
var lat := 0.0
var progress := 0.0
var prev_s := 0.0
var finished := false
var finish_time := 0.0
var place := 0
var cp_hits := 0
var trk: Track
var ai_mul := 1.0
var ai_lane := 0.0
var ai_top_ms := 0.0
var last_tan := Vector3(0, 0, 1)

var _root: Node3D
var _wheels: Array = [] # FL, FR, RL, RR
var _flame: MeshInstance3D
var _eng: AudioStreamPlayer
var _spin := 0.0
var _cur_y := 0.0
var _pitch := 0.0
var _roll := 0.0
var len_ := 4.3
var wid := 1.8

static var _box_mesh: BoxMesh
static var _cyl_mesh: CylinderMesh
static var _sph_mesh: SphereMesh
static var _wav_cache: Dictionary = {}

static func _meshes() -> void:
	if _box_mesh == null:
		_box_mesh = BoxMesh.new()
		_box_mesh.size = Vector3.ONE
		_cyl_mesh = CylinderMesh.new()
		_cyl_mesh.top_radius = 0.5
		_cyl_mesh.bottom_radius = 0.5
		_cyl_mesh.height = 1.0
		_cyl_mesh.radial_segments = 14
		_cyl_mesh.rings = 1
		_sph_mesh = SphereMesh.new()
		_sph_mesh.radius = 0.5
		_sph_mesh.height = 1.0
		_sph_mesh.radial_segments = 10
		_sph_mesh.rings = 5


# Loft: tiap section = [z, wb, wm, wt, yb, ym, yt] (setengah lebar bawah/tengah/atas, tinggi bawah/tengah/atas)
static func _loft_mesh(secs: Array) -> ArrayMesh:
	var st_ := SurfaceTool.new()
	st_.begin(Mesh.PRIMITIVE_TRIANGLES)
	st_.set_smooth_group(0)
	var rings: Array = []
	for sc in secs:
		var z: float = sc[0]
		var ring: Array = [Vector3(-sc[1], sc[4], z), Vector3(sc[1], sc[4], z), Vector3(sc[2], sc[5], z), Vector3(sc[3], sc[6], z), Vector3(-sc[3], sc[6], z), Vector3(-sc[2], sc[5], z)]
		rings.append(ring)
	var n: int = 6
	for i in range(rings.size() - 1):
		for j in n:
			var j2: int = (j + 1) % n
			var a: Vector3 = rings[i][j]
			var b: Vector3 = rings[i][j2]
			var c: Vector3 = rings[i + 1][j2]
			var d: Vector3 = rings[i + 1][j]
			for v in [a, c, b, a, d, c]:
				st_.set_uv(Vector2(v.x * 0.5 + 0.5, v.z * 0.2))
				st_.add_vertex(v)
	# tutup depan & belakang
	for end in [0, rings.size() - 1]:
		var r: Array = rings[end]
		var cen := Vector3.ZERO
		for v in r:
			cen += v
		cen /= n
		for j in n:
			var j2: int = (j + 1) % n
			var tri: Array = [cen, r[j], r[j2]] if end == 0 else [cen, r[j2], r[j]]
			for v in tri:
				st_.set_uv(Vector2(0.5, 0.5))
				st_.add_vertex(v)
	st_.generate_normals()
	return st_.commit()

static func _roof_secs(secs: Array) -> Array:
	var out: Array = []
	for sc in secs:
		var yt: float = sc[6]
		var wb: float = lerpf(sc[2], sc[3], 0.7)
		out.append([sc[0], wb * 1.02, lerpf(wb, sc[3], 0.6) * 1.02, sc[3] * 1.02, yt * 0.8, yt * 0.92, yt + 0.015])
	return out

static func _body_secs(L: float, W: float, H: float) -> Array:
	var out: Array = []
	var N: int = 14
	for i in N + 1:
		var u: float = lerpf(-1.0, 1.0, float(i) / N)
		var au: float = absf(u)
		var taper: float = 1.0 - 0.16 * pow(au, 4.0)
		var hw: float = W * 0.5 * taper
		var top: float = H
		if u > 0.35:
			top = H * (1.0 - 0.3 * smoothstep(0.35, 1.0, u))
		elif u < -0.55:
			top = H * (1.0 - 0.12 * smoothstep(-0.55, -1.0, u))
		var bot: float = 0.0 + 0.06 * smoothstep(0.7, 1.0, au)
		out.append([u * L * 0.5, hw * 0.88, hw, hw * 0.84, bot, top * 0.55, top])
	return out

static func _cabin_secs(L: float, W: float, H: float) -> Array:
	var out: Array = []
	var N: int = 10
	for i in N + 1:
		var u: float = lerpf(-1.0, 1.0, float(i) / N)
		var top: float = H
		if u > 0.1:
			top = H * (1.0 - 0.8 * smoothstep(0.1, 1.0, u))
		elif u < -0.2:
			top = H * (1.0 - 0.55 * smoothstep(-0.2, -1.0, u))
		var wd: float = W * 0.5 * (0.9 - 0.06 * absf(u))
		out.append([u * L * 0.5, wd, wd * 0.95, wd * 0.74, 0.0, top * 0.5, top])
	return out

func _mi(parent: Node3D, mesh: Mesh, p: Vector3, scl: Vector3, mat: Material, euler_deg: Vector3 = Vector3.ZERO) -> MeshInstance3D:
	var m := MeshInstance3D.new()
	m.mesh = mesh
	m.material_override = mat
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(m)
	m.position = p
	m.scale = scl
	m.rotation_degrees = euler_deg
	return m

func _box(parent: Node3D, p: Vector3, size: Vector3, mat: Material, euler_deg: Vector3 = Vector3.ZERO) -> MeshInstance3D:
	return _mi(parent, _box_mesh, p, size, mat, euler_deg)

func _cyl(parent: Node3D, p: Vector3, diam: float, length: float, mat: Material, euler_deg: Vector3) -> MeshInstance3D:
	return _mi(parent, _cyl_mesh, p, Vector3(diam, length, diam), mat, euler_deg)

func _sph(parent: Node3D, p: Vector3, size: Vector3, mat: Material) -> MeshInstance3D:
	return _mi(parent, _sph_mesh, p, size, mat)

static func _style(b: int) -> Array: # L, W, H, cabinL, cabinH, cabinZ
	match b:
		Catalog.Body.HATCH: return [3.7, 1.72, .55, 1.8, .5, -.2]
		Catalog.Body.SEDAN: return [4.5, 1.78, .55, 2.0, .5, -.1]
		Catalog.Body.COUPE: return [4.3, 1.82, .5, 1.6, .42, -.25]
		Catalog.Body.MUSCLE: return [4.7, 1.9, .6, 1.7, .45, -.3]
		Catalog.Body.SUPER: return [4.4, 1.95, .42, 1.4, .36, -.1]
	return [4.5, 1.9, .75, 2.2, .6, -.2]

func build(setup_: Dictionary, ai: bool, color_seed: int = 0) -> void:
	setup = setup_
	is_ai = ai
	var car: Dictionary = Catalog.find_car(setup.car)
	body_color = car.col
	if int(setup.paint) > 0:
		body_color = Catalog.PAINTS[int(setup.paint)]
	if ai:
		var rr := Catalog.Rng.new(color_seed * 131 + 7)
		body_color = Color.from_hsv(rr.f(), 0.75, 0.95)
	refresh_visual()

func refresh_visual() -> void:
	_meshes()
	if _root != null:
		_root.queue_free()
	st = Catalog.compute(setup)
	var car: Dictionary = Catalog.find_car(setup.car)
	var bs: Array = _style(car.body)
	len_ = bs[0]
	wid = bs[1]
	var bh: float = bs[2]
	var cl: float = bs[3]
	var ch: float = bs[4]
	var cz: float = bs[5]
	_root = Node3D.new()
	_root.name = "Visual"
	add_child(_root)
	var T := func(slot: int) -> int: return int(setup.tiers[slot])
	var mBody := Mats.get_mat("T_Flat", body_color.lightened(0.1), 1.0, 0.0, 0.45, 2.2)
	var mDark := Mats.get_mat("T_Carbon", Color(.12, .12, .14), 4.0, 0.0, 0.1, 0.5)
	var mGlass := Mats.get_mat("T_Flat", Color(.06, .1, .16), 1.0, 0.0, 0.8, 3.0)
	var mCarbon := Mats.get_mat("T_Carbon", Color.WHITE, 6.0, 0.0, 0.3, 1.2)
	var mMetal := Mats.get_mat("T_Metal", Color(.85, .87, .92), 1.0, 0.0, 0.3, 1.5)
	var mTire := Mats.get_mat("T_Carbon", Color(.08, .08, .09), 3.0, 0.0, 0.05, 0.0)
	var base_y: float = 0.30 + st.height
	var hw: float = wid * 0.5
	_mi(_root, _loft_mesh(_body_secs(len_, wid, bh)), Vector3(0, base_y, 0), Vector3.ONE, mBody)
	_mi(_root, _loft_mesh(_cabin_secs(cl, wid, ch)), Vector3(0, base_y + bh * 0.92, cz), Vector3.ONE, mGlass)
	_mi(_root, _loft_mesh(_roof_secs(_cabin_secs(cl, wid, ch))), Vector3(0, base_y + bh * 0.92, cz), Vector3.ONE, mBody)
	# bayangan palsu
	var sh := MeshInstance3D.new()
	var qm := QuadMesh.new()
	qm.size = Vector2(wid * 1.5, len_ * 1.25)
	sh.mesh = qm
	var gt := GradientTexture2D.new()
	gt.fill = GradientTexture2D.FILL_RADIAL
	gt.fill_from = Vector2(0.5, 0.5)
	gt.fill_to = Vector2(1.0, 0.5)
	var gr := Gradient.new()
	gr.colors = PackedColorArray([Color(0, 0, 0, 0.55), Color(0, 0, 0, 0.0)])
	gt.gradient = gr
	var sm := StandardMaterial3D.new()
	sm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	sm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	sm.albedo_texture = gt
	sm.cull_mode = BaseMaterial3D.CULL_DISABLED
	sh.material_override = sm
	sh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_root.add_child(sh)
	sh.rotation_degrees = Vector3(-90, 0, 0)
	sh.position = Vector3(0, 0.04, 0)
	var mTail := Mats.get_mat("T_LightStrip", Color(1, .05, .05), 1.0, 1.2, 0.0, 0.0)
	_box(_root, Vector3(-hw * 0.6, base_y + bh * 0.75, -len_ * 0.5 - 0.01), Vector3(wid * 0.25, 0.12, 0.04), mTail)
	_box(_root, Vector3(hw * 0.6, base_y + bh * 0.75, -len_ * 0.5 - 0.01), Vector3(wid * 0.25, 0.12, 0.04), mTail)
	# lampu depan: tier menentukan warna & ukuran
	var hl: int = T.call(9)
	var hc := Color(1, .95, .8) if hl == 0 else (Color(.9, .95, 1) if hl == 1 else (Color(.6, .85, 1) if hl == 2 else Color(.7, 1, .9)))
	var mHead := Mats.get_mat("T_LightStrip", hc, 1.0, 1.4, 0.0, 0.0)
	_box(_root, Vector3(-hw * 0.62, base_y + bh * 0.7, len_ * 0.5 + 0.01), Vector3(wid * (0.2 + 0.03 * hl), 0.1 + 0.015 * hl, 0.05), mHead)
	_box(_root, Vector3(hw * 0.62, base_y + bh * 0.7, len_ * 0.5 + 0.01), Vector3(wid * (0.2 + 0.03 * hl), 0.1 + 0.015 * hl, 0.05), mHead)
	if hl >= 3:
		_box(_root, Vector3(0, base_y + bh * 0.7, len_ * 0.5 + 0.01), Vector3(wid * 0.7, 0.03, 0.04), mHead)
	# roda: velg, ban, kaliper rem
	var wt: int = T.call(6)
	var tt: int = T.call(7)
	var bt: int = T.call(10)
	var wr: float = 0.32 + 0.018 * wt + (0.05 if car.body == Catalog.Body.SUV else 0.0)
	var ww: float = 0.24 + 0.02 * tt
	var cal_col := Color(.25, .25, .27)
	if bt == 1: cal_col = Color(.9, .1, .1)
	elif bt == 2: cal_col = Color(1, .8, .1)
	elif bt == 3: cal_col = Color(.1, .6, 1)
	elif bt >= 4: cal_col = Color(.9, .3, 1)
	var mRim: ShaderMaterial
	if wt == 0: mRim = mMetal
	elif wt >= 3: mRim = Mats.get_mat("T_Metal", Color(1, .75, .25), 1.0, 0.2, 0.4, 2.0)
	else: mRim = Mats.get_mat("T_Metal", Color(.95, .95, 1), 1.0, 0.0, 0.4, 1.8)
	var mCal := Mats.get_mat("T_Metal", cal_col, 1.0, 0.6 if bt >= 4 else 0.0, 0.2, 1.0)
	_wheels.clear()
	var wx: float = hw - ww * 0.5 + 0.04
	var wz: float = len_ * 0.32
	for pr in [[-wx, wz], [wx, wz], [-wx, -wz], [wx, -wz]]:
		var x: float = pr[0]
		var z: float = pr[1]
		var piv := Node3D.new()
		_root.add_child(piv)
		piv.position = Vector3(x, wr + 0.02 + st.height * 0.3, z)
		_cyl(piv, Vector3.ZERO, wr * 2.0, ww, mTire, Vector3(0, 0, 90))
		var sg: float = -1.0 if x < 0 else 1.0
		_cyl(piv, Vector3(sg * (ww * 0.5 - 0.01), 0, 0), wr * 1.3, 0.04, mRim, Vector3(0, 0, 90))
		for k in 3:
			_box(piv, Vector3(sg * ww * 0.5, 0, 0), Vector3(0.02, wr * 1.25, 0.045), mRim, Vector3(k * 60.0, 0, 0))
		_box(_root, Vector3(x, wr + 0.02 + wr * 0.45, z), Vector3(ww * 0.55, wr * 0.35, wr * 0.5), mCal)
		_wheels.append(piv)
	# spion
	var mt: int = T.call(0)
	var mMir: ShaderMaterial = mCarbon if mt >= 3 else mBody
	for s2 in [-1.0, 1.0]:
		var ms: float = 0.12 + 0.025 * mt
		_box(_root, Vector3(s2 * (wid * 0.5 + ms * 0.5), base_y + bh + 0.05, cz + cl * 0.45), Vector3(ms, ms * 0.7, 0.16), mMir)
		if mt >= 1:
			_box(_root, Vector3(s2 * (wid * 0.5 - 0.02), base_y + bh + 0.03, cz + cl * 0.45), Vector3(0.12, 0.03, 0.05), mDark)
		if mt >= 4:
			_box(_root, Vector3(s2 * (wid * 0.5 + ms), base_y + bh + 0.05, cz + cl * 0.45 + 0.09), Vector3(0.04, 0.04, 0.04), Mats.get_mat("T_LightStrip", Color(.3, .8, 1), 1.0, 1.5, 0.0, 0.0))
	# bumper depan / splitter
	var fb: int = T.call(1)
	var mFb: ShaderMaterial = mCarbon if fb >= 3 else (mDark if fb >= 1 else mBody)
	_box(_root, Vector3(0, base_y + 0.06, len_ * 0.5 + 0.02 + 0.03 * fb), Vector3(wid * (0.98 + 0.01 * fb), 0.12 + 0.01 * fb, 0.1 + 0.06 * fb), mFb)
	if fb >= 2:
		_box(_root, Vector3(0, base_y - 0.02, len_ * 0.5 + 0.12 + 0.03 * fb), Vector3(wid * 1.05, 0.025, 0.28 + 0.05 * fb), mCarbon)
	# bumper belakang / diffuser
	var rb: int = T.call(2)
	var mRb: ShaderMaterial = mCarbon if rb >= 3 else (mDark if rb >= 1 else mBody)
	_box(_root, Vector3(0, base_y + 0.06, -len_ * 0.5 - 0.02 - 0.02 * rb), Vector3(wid * 0.98, 0.12, 0.1 + 0.04 * rb), mRb)
	if rb >= 2:
		for f2 in range(-2, 3):
			_box(_root, Vector3(f2 * wid * 0.12, base_y + 0.03, -len_ * 0.5 - 0.12), Vector3(0.03, 0.14, 0.3), mCarbon)
	# spoiler
	var sp: int = T.call(3)
	var zr: float = -len_ * 0.5 + 0.2
	if sp > 0:
		var w2: float = wid * (0.7 + 0.07 * sp)
		var hh: float = base_y + bh + 0.1 + 0.07 * sp
		var mSp: ShaderMaterial = mCarbon if sp >= 3 else mBody
		if sp == 1:
			_box(_root, Vector3(0, base_y + bh + 0.05, zr - 0.1), Vector3(wid * 0.8, 0.04, 0.16), mSp)
		else:
			_box(_root, Vector3(0, hh, zr - 0.15), Vector3(w2, 0.04, 0.3 + 0.04 * sp), mSp, Vector3(-4, 0, 0))
			_box(_root, Vector3(-w2 * 0.3, hh - 0.08, zr - 0.15), Vector3(0.05, 0.22, 0.08), mDark)
			_box(_root, Vector3(w2 * 0.3, hh - 0.08, zr - 0.15), Vector3(0.05, 0.22, 0.08), mDark)
			if sp >= 4:
				_box(_root, Vector3(-w2 * 0.5, hh + 0.02, zr - 0.15), Vector3(0.03, 0.18, 0.42), mDark)
				_box(_root, Vector3(w2 * 0.5, hh + 0.02, zr - 0.15), Vector3(0.03, 0.18, 0.42), mDark)
	# side skirt
	var sk: int = T.call(4)
	if sk > 0:
		for s2 in [-1.0, 1.0]:
			_box(_root, Vector3(s2 * (wid * 0.5 + 0.01 + 0.01 * sk), base_y + 0.03, 0), Vector3(0.04 + 0.015 * sk, 0.08 + 0.01 * sk, len_ * 0.45), mCarbon if sk >= 3 else mDark)
	# kap mesin
	var hd: int = T.call(5)
	if hd > 0:
		_box(_root, Vector3(0, base_y + bh + 0.08, len_ * 0.3), Vector3(wid * 0.3, 0.12, len_ * 0.14), mCarbon if hd >= 3 else mBody)
		if hd >= 4:
			var mV := Mats.get_mat("T_LightStrip", Color(1, .4, .1), 1.0, 1.0, 0.0, 0.0)
			_box(_root, Vector3(-wid * 0.28, base_y + bh + 0.05, len_ * 0.3), Vector3(wid * 0.1, 0.03, len_ * 0.12), mV)
			_box(_root, Vector3(wid * 0.28, base_y + bh + 0.05, len_ * 0.3), Vector3(wid * 0.1, 0.03, len_ * 0.12), mV)
	# knalpot
	var ex: int = T.call(8)
	var pipes: int = 2 if ex >= 4 else 1
	var mEx: ShaderMaterial = Mats.get_mat("T_Metal", Color(.6, .45, .9), 1.0, 0.3, 0.5, 2.0) if ex >= 3 else mMetal
	for pi in pipes:
		var px: float = wid * 0.28 if pipes == 1 else (-wid * 0.3 if pi == 0 else wid * 0.3)
		_cyl(_root, Vector3(px, base_y + 0.07, -len_ * 0.5 - 0.06), 0.1 + 0.015 * ex, 0.16, mEx, Vector3(90, 0, 0))
		if pipes == 2 and pi == 1:
			_cyl(_root, Vector3(px + 0.18, base_y + 0.07, -len_ * 0.5 - 0.06), 0.1 + 0.015 * ex, 0.16, mEx, Vector3(90, 0, 0))
	# nyala nitro
	_flame = _sph(_root, Vector3(0, base_y + 0.1, -len_ * 0.5 - 0.7), Vector3(0.22, 0.22, 1.2), Mats.get_mat("T_LightStrip", Color(.3, .7, 1), 1.0, 2.2, 0.0, 0.0))
	_flame.visible = false
	# tabung nitro
	var nt: int = T.call(15)
	if nt > 0:
		var mN := Mats.get_mat("T_Metal", Color(.2, .55, 1), 1.0, 0.2, 0.4, 1.5)
		_cyl(_root, Vector3(0, base_y + bh + 0.12, cz - cl * 0.5 + 0.1), 0.16, 0.72, mN, Vector3(0, 0, 90))
		if nt >= 4:
			_cyl(_root, Vector3(0, base_y + bh + 0.25, cz - cl * 0.5 + 0.1), 0.16, 0.72, mN, Vector3(0, 0, 90))
	if hl >= 3:
		_box(_root, Vector3(0, 0.12 + st.height, 0), Vector3(wid * 0.9, 0.02, len_ * 0.9), Mats.get_mat("T_LightStrip", Color(.2, .9, 1), 1.0, 1.5, 0.0, 0.0))
	# suara mesin
	if _eng == null:
		_eng = AudioStreamPlayer.new()
		add_child(_eng)
	var names := ["S_Eng_I4", "S_Eng_V6", "S_Eng_V8", "S_Eng_Rotary", "S_Eng_Diesel", "S_Eng_Electric"]
	var nm: String = names[clampi(int(st.sound), 0, 5)]
	_eng.stream = _loop_wav(nm)
	_eng.volume_db = -80.0
	if not _eng.playing:
		_eng.play()

static func _loop_wav(nm: String) -> AudioStream:
	if _wav_cache.has(nm):
		return _wav_cache[nm]
	var w: AudioStreamWAV = load("res://audio/%s.wav" % nm).duplicate()
	if w.format == AudioStreamWAV.FORMAT_16_BITS:
		w.loop_mode = AudioStreamWAV.LOOP_FORWARD
		w.loop_begin = 0
		w.loop_end = w.data.size() / (4 if w.stereo else 2)
	_wav_cache[nm] = w
	return w

# ---------------------------------------------------------------- penempatan
func place_on_track(t: Track, s_: float, lateral: float) -> void:
	trk = t
	var smp: Array = t.sample_at(s_)
	var pp: Vector3 = smp[0]
	var tn: Vector3 = smp[1]
	var rt: Vector3 = smp[2]
	position = pp + rt * lateral
	_cur_y = position.y
	yaw = rad_to_deg(atan2(tn.x, tn.z))
	speed = 0.0
	vel = Vector2.ZERO
	hint = clampi(roundi(t.wrap_s(s_) / t.sp), 0, t.n - 1)
	s = t.wrap_s(s_)
	prev_s = s
	progress = s_ - t.start_s
	if t.closed and s_ < 0.0:
		progress = s_
	lat = lateral
	finished = false
	place = 0
	cp_hits = 0
	nitro_left = st.nitro
	rotation = Vector3(0, deg_to_rad(yaw), 0)

func half_len() -> float:
	return len_ * 0.5

# ---------------------------------------------------------------- fisika (arcade kinematik)
func step(dt: float, racing: bool) -> void:
	if trk == null:
		return
	var top_ms: float = st.top / 3.6
	var acc: float = st.accel
	nitroing = nitro_on and nitro_left > 0.0 and throttle > 0.1 and racing
	if nitroing:
		nitro_left -= dt
		top_ms *= 1.28
		acc *= 1.9
	if is_ai and ai_top_ms > 0.0:
		top_ms = minf(top_ms, ai_top_ms * ai_mul)
	var off_road: bool = (not trk.enclosed) and absf(lat) > trk.half + 0.7
	if off_road:
		top_ms *= 0.5
	var yr: float = deg_to_rad(yaw)
	var fwd := Vector2(sin(yr), cos(yr))
	var vlong: float = vel.dot(fwd)
	var spd: float = absf(vlong)
	# setir: ubah arah hadap dulu; kecepatan dunia tetap -> muncul slip lateral (drift). Kanan = yaw berkurang.
	var yaw_rate: float = steer * 105.0 * st.handling * clampf(spd / 7.0, 0.0, 1.0) / (1.0 + spd / 42.0)
	if handbrake:
		yaw_rate *= 1.45
	if vlong < 0.0:
		yaw_rate = -yaw_rate
	yaw -= yaw_rate * dt
	yr = deg_to_rad(yaw)
	fwd = Vector2(sin(yr), cos(yr))
	var rgt := Vector2(-fwd.y, fwd.x)
	vlong = vel.dot(fwd)
	var vlat: float = vel.dot(rgt)
	if racing:
		var t: float = clampf(throttle, 0.0, 1.0)
		if t > 0.01:
			var f: float = clampf(1.0 - pow(maxf(0.0, vlong) / top_ms, 2.4), 0.0, 1.0)
			vlong += acc * t * f * dt
		if brake > 0.01:
			if vlong > 0.5:
				vlong -= st.brake * brake * dt
			else:
				vlong -= acc * 0.5 * brake * dt
		if t < 0.01 and brake < 0.01:
			vlong -= signf(vlong) * minf(absf(vlong), 1.6 * dt + vlong * vlong * 0.0006 * dt)
		if handbrake:
			vlong -= signf(vlong) * minf(absf(vlong), 5.0 * dt)
	else:
		vlong -= signf(vlong) * minf(absf(vlong), 12.0 * dt)
	if vlong > top_ms:
		vlong = lerpf(vlong, top_ms, 4.0 * dt)
	if off_road:
		vlong -= signf(vlong) * minf(absf(vlong), 6.0 * dt)
	vlong = maxf(vlong, -8.0)
	var grip_k: float = (8.5 * st.grip) * (0.22 if handbrake else 1.0) / (1.0 + spd / 120.0)
	if off_road:
		grip_k *= 0.6
	var slip: float = absf(vlat)
	vlat *= exp(-grip_k * dt)
	drifting = slip > 4.5 and spd > 8.0
	vel = fwd * vlong + rgt * vlat
	speed = vlong
	var np: Vector3 = position + Vector3(vel.x, 0, vel.y) * dt
	hint = trk.query(np, hint)
	var q_s: float = trk.q_s
	var q_lat: float = trk.q_lat
	var q_h: float = trk.q_h
	var tn: Vector3 = trk.q_tan
	last_tan = tn
	var lim: float = trk.limit - 0.9
	hit_wall = false
	if absf(q_lat) > lim:
		var over: float = absf(q_lat) - lim
		var rt := Vector3(-tn.z, 0, tn.x)
		var sg: float = signf(q_lat)
		np -= rt * sg * over
		var nrm := Vector2(-rt.x * sg, -rt.z * sg)
		var into: float = vel.dot(-nrm)
		if into > 0.0:
			vel += nrm * into * 1.4
			vel *= maxf(0.6, clampf(1.0 - into * 0.035, 0.0, 1.0))
			if into > 6.0:
				hit_wall = true
		var f2 := Vector2(sin(yr), cos(yr))
		speed = vel.dot(f2)
		q_lat = signf(q_lat) * lim
	lat = q_lat
	s = q_s
	var d: float = s - prev_s
	if trk.closed:
		if d < -trk.total * 0.5:
			d += trk.total
		elif d > trk.total * 0.5:
			d -= trk.total
	progress += d
	prev_s = s
	# tinggi & kemiringan
	var target_y: float = q_h - trk.surface_drop(absf(lat))
	_cur_y = lerpf(_cur_y, target_y, 1.0 - exp(-18.0 * dt))
	np.y = _cur_y
	var pa: Vector3 = trk.sample_at(s + 2.5)[0]
	var pb: Vector3 = trk.sample_at(s - 2.5)[0]
	var tgt_pitch: float = -atan2(pa.y - pb.y, 5.0)
	_pitch = lerpf(_pitch, tgt_pitch, 1.0 - exp(-10.0 * dt))
	var tgt_roll: float = deg_to_rad(-steer * clampf(spd / 30.0, 0.0, 1.0) * 3.5 + vlat * 0.25)
	_roll = lerpf(_roll, tgt_roll, 1.0 - exp(-8.0 * dt))
	position = np
	rotation = Vector3(_pitch, deg_to_rad(yaw), _roll)
	# roda
	_spin += vlong / 0.35 * dt
	if _wheels.size() == 4:
		var steer_ang: float = -steer * deg_to_rad(25.0)
		for i in 4:
			var wn: Node3D = _wheels[i]
			wn.rotation = Vector3(_spin, steer_ang if i < 2 else 0.0, 0.0)
	if _flame:
		_flame.visible = nitroing
		if nitroing:
			_flame.scale = Vector3(0.22, 0.22, 1.0 + 0.4 * sin(Time.get_ticks_msec() * 0.06))
	# rpm 6 gigi
	var frac: float = clampf(absf(vlong) / maxf(1.0, st.top / 3.6), 0.0, 1.0)
	var gs: float = frac * 6.0
	var g: int = clampi(floori(gs), 0, 5)
	gear = g + 1
	var in_g: float = gs - g
	var rpm_t: float = lerpf(st.idle, st.redline, in_g) if g == 0 else lerpf(st.redline * 0.55, st.redline, in_g)
	if throttle < 0.05:
		rpm_t = lerpf(st.idle, rpm_t, 0.55)
	rpm = lerpf(rpm, maxf(st.idle, rpm_t), 1.0 - exp(-9.0 * dt))

func update_audio(dt: float, cam_pos: Vector3, sfx_vol: float) -> void:
	if _eng == null or _eng.stream == null:
		return
	var f: float = inverse_lerp(st.idle, st.redline, rpm)
	_eng.pitch_scale = lerpf(0.55, 1.9, clampf(f, 0.0, 1.0))
	var v := 0.0
	if not muted:
		v = 0.55 if is_player else clampf(1.0 - position.distance_to(cam_pos) / 70.0, 0.0, 1.0) * 0.35
	v *= sfx_vol
	_eng.volume_db = linear_to_db(maxf(v, 0.0001))

func silence() -> void:
	muted = true
	if _eng:
		_eng.volume_db = -80.0
