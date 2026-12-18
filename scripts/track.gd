class_name Track
extends Node3D
## Lintasan prosedural (satuan meter). Logika sama dengan generator yang divalidasi 300/300.

const SKIRT := 22.0
var spec: Dictionary
var closed: bool
var enclosed: bool
var P: PackedVector2Array
var Z: PackedFloat32Array
var pos: PackedVector3Array
var tan_: PackedVector3Array
var right_: PackedVector3Array
var n: int
var sp: float
var total: float
var half: float
var limit: float
var min_r: float
var wall_h := 7.0
var start_s: float
var bmin: Vector2
var bmax: Vector2
var safe_speed: PackedFloat32Array
# hasil query()
var q_s: float
var q_lat: float
var q_h: float
var q_tan: Vector3

static func _poly_len(p: PackedVector2Array, cl: bool) -> float:
	var l := 0.0
	for i in p.size() - 1:
		l += p[i].distance_to(p[i + 1])
	if cl:
		l += p[p.size() - 1].distance_to(p[0])
	return l

static func _min_radius(p: PackedVector2Array, cl: bool, stride: int) -> float:
	var cnt: int = p.size()
	var mn := 1e9
	var iters: int = cnt if cl else cnt - 2 * stride
	for i in iters:
		var a: int = (i - stride + cnt) % cnt if cl else i
		var b: int = i if cl else i + stride
		var c: int = (i + stride) % cnt if cl else i + 2 * stride
		var A: Vector2 = p[a]
		var B: Vector2 = p[b]
		var C: Vector2 = p[c]
		var area: float = 0.5 * absf((B.x - A.x) * (C.y - A.y) - (B.y - A.y) * (C.x - A.x))
		if area < 0.0001:
			continue
		var r: float = A.distance_to(B) * B.distance_to(C) * C.distance_to(A) / (4.0 * area)
		if r < mn:
			mn = r
	return mn

## return [points, spacing]
static func _resample(inp: PackedVector2Array, cl: bool, tgt: float) -> Array:
	var m: int = inp.size()
	var cum := PackedFloat32Array()
	cum.resize(m)
	cum[0] = 0.0
	for i in range(1, m):
		cum[i] = cum[i - 1] + inp[i].distance_to(inp[i - 1])
	var tot: float = cum[m - 1]
	if cl:
		tot += inp[m - 1].distance_to(inp[0])
	var cnt_n: int = maxi(8, roundi(tot / tgt))
	var spc: float = tot / cnt_n
	var cnt: int = cnt_n if cl else cnt_n + 1
	var out := PackedVector2Array()
	var seg := 0
	for i in cnt:
		var s: float = minf(i * spc, tot - 0.001)
		while seg + 1 < m and cum[seg + 1] <= s:
			seg += 1
		var nx: int = (seg + 1) % m
		var s0: float = cum[seg]
		var s1: float = cum[seg + 1] if seg + 1 < m else tot
		var t: float = (s - s0) / (s1 - s0) if (s1 - s0) > 1e-4 else 0.0
		out.append(inp[seg].lerp(inp[nx], t))
	return [out, spc]

func generate(sp_: Dictionary) -> void:
	spec = sp_
	closed = spec.mode != Catalog.Mode.SPRINT
	enclosed = Catalog.AREAS[spec.area].enc
	var R := Catalog.Rng.new(spec.seed)
	half = spec.width * 0.5
	limit = half + (1.2 if enclosed else SKIRT)
	var half_ext: float = limit + (0.0 if enclosed else SKIRT)
	min_r = half_ext * 1.2
	var target: float = spec.length
	var raw := PackedVector2Array()
	var scale := 1.0
	if closed:
		var A := []
		var Ph := []
		A.resize(8)
		Ph.resize(8)
		for k in range(2, 8):
			A[k] = R.r(0.5, 1.0) * spec.curv * 0.55 / pow(k, 1.1)
			Ph[k] = R.f() * TAU
		var asp: float = R.r(0.6, 1.0)
		for at in 14:
			raw = PackedVector2Array()
			var M := 720
			for i in M:
				var th: float = TAU * i / M
				var r := 1.0
				for k in range(2, 8):
					r += scale * A[k] * sin(k * th + Ph[k])
				raw.append(Vector2(cos(th) * r, sin(th) * r * asp))
			var f: float = target / _poly_len(raw, true)
			for i in raw.size():
				raw[i] *= f
			if _min_radius(raw, true, 6) >= min_r:
				break
			scale *= 0.82
			asp = lerpf(asp, 1.0, 0.25)
	else:
		var Ds := 2.5
		var M: int = maxi(16, roundi(target / Ds))
		var A := []
		var Ph := []
		var Lam := []
		A.resize(4)
		Ph.resize(4)
		Lam.resize(4)
		var sum := 0.0
		for k in range(1, 4):
			A[k] = R.r(0.4, 1.0) * spec.curv / k
			Ph[k] = R.f() * TAU
			Lam[k] = target / (k * R.r(0.7, 1.3))
			sum += A[k]
		if sum > 1.25:
			for k in range(1, 4):
				A[k] *= 1.25 / sum
		for at in 10:
			raw = PackedVector2Array()
			var p := Vector2.ZERO
			for i in M + 1:
				var s: float = i * Ds
				var h := 0.0
				for k in range(1, 4):
					h += scale * A[k] * sin(TAU * s / Lam[k] + Ph[k])
				raw.append(p)
				p += Vector2(cos(h), sin(h)) * Ds
			if _min_radius(raw, false, 5) >= min_r:
				break
			scale *= 0.82
	var rs: Array = _resample(raw, closed, 5.0)
	P = rs[0]
	sp = rs[1]
	n = P.size()
	total = n * sp if closed else (n - 1) * sp
	var R2 := Catalog.Rng.new(int(spec.seed) ^ 0x5bd1e995)
	var amp: float = minf(25.0, spec.hill * 0.009 * total)
	var p1: float = R2.f() * 6.283
	var p2: float = R2.f() * 6.283
	var p3: float = R2.f() * 6.283
	Z = PackedFloat32Array()
	Z.resize(n)
	for i in n:
		var u: float = TAU * (i * sp) / total
		Z[i] = amp * (sin(u + p1) + 0.45 * sin(2.0 * u + p2) + 0.2 * sin(3.0 * u + p3)) * 0.55
	if not closed:
		Z[0] = 0.0
	pos = PackedVector3Array()
	tan_ = PackedVector3Array()
	right_ = PackedVector3Array()
	bmin = Vector2(1e9, 1e9)
	bmax = Vector2(-1e9, -1e9)
	for i in n:
		pos.append(Vector3(P[i].x, Z[i], P[i].y))
		var a: int = (i - 1 + n) % n if closed else maxi(0, i - 1)
		var b: int = (i + 1) % n if closed else mini(n - 1, i + 1)
		var t: Vector2 = (P[b] - P[a]).normalized()
		tan_.append(Vector3(t.x, 0, t.y))
		right_.append(Vector3(-t.y, 0, t.x))
		bmin = bmin.min(P[i])
		bmax = bmax.max(P[i])
	start_s = 0.0 if closed else 45.0

# ---------------------------------------------------------------- query
func wrap_i(i: int) -> int:
	return posmod(i, n) if closed else clampi(i, 0, n - 1)

func wrap_s(s: float) -> float:
	return fposmod(s, total) if closed else clampf(s, 0.0, total)

## pos, tan, right pada jarak s
func sample_at(s: float) -> Array:
	s = wrap_s(s)
	var f: float = s / sp
	var i: int = floori(f)
	var t: float = f - i
	var a: int = wrap_i(i)
	var b: int = wrap_i(i + 1)
	var tn: Vector3 = tan_[a].slerp(tan_[b], t).normalized() if tan_[a].dot(tan_[b]) < 0.9999 else tan_[a]
	return [pos[a].lerp(pos[b], t), tn, Vector3(-tn.z, 0, tn.x)]

## Cari titik terdekat pada centerline mulai dari hint; hasil di q_*. Mengembalikan hint baru.
func query(p: Vector3, hint: int) -> int:
	var best: int = hint
	var bd := 1e18
	for pass_i in 2:
		var lo: int = -14 if pass_i == 0 else 0
		var hi: int = 14 if pass_i == 0 else n - 1
		for k in range(lo, hi + 1):
			var i: int = wrap_i(hint + k) if pass_i == 0 else k
			var dx: float = pos[i].x - p.x
			var dz: float = pos[i].z - p.z
			var d: float = dx * dx + dz * dz
			if d < bd:
				bd = d
				best = i
		if bd < (half + 12.0) * (half + 12.0):
			break
	var a: int = best
	var c0: int = wrap_i(best - 1)
	var c1: int = wrap_i(best + 1)
	var d1: Vector3 = pos[c1] - pos[a]
	d1.y = 0
	var w: Vector3 = p - pos[a]
	w.y = 0
	var proj1: float = w.dot(d1) / maxf(0.0001, d1.length_squared())
	var sa: int
	var ts: float
	if proj1 >= 0.0 and (closed or best < n - 1):
		sa = a
		ts = clampf(proj1, 0.0, 1.0)
	else:
		var d0: Vector3 = pos[a] - pos[c0]
		d0.y = 0
		var w0: Vector3 = p - pos[c0]
		w0.y = 0
		var proj0: float = w0.dot(d0) / maxf(0.0001, d0.length_squared())
		sa = c0
		ts = clampf(proj0, 0.0, 1.0)
		if not closed and best == 0:
			sa = 0
			ts = clampf(proj1, 0.0, 1.0)
	var sb: int = wrap_i(sa + 1)
	var cp: Vector3 = pos[sa].lerp(pos[sb], ts)
	q_tan = tan_[sa].slerp(tan_[sb], ts).normalized() if tan_[sa].dot(tan_[sb]) < 0.9999 else tan_[sa]
	var rt := Vector3(-q_tan.z, 0, q_tan.x)
	q_lat = Vector3(p.x - cp.x, 0, p.z - cp.z).dot(rt)
	q_h = cp.y
	q_s = (sa + ts) * sp
	return best

func surface_drop(abs_lat: float) -> float:
	if enclosed:
		return 0.0
	return clampf((abs_lat - (half + 8.0)) / 14.0, 0.0, 1.0) * 6.0

func build_safe_speed(max_ms: float, lat: float) -> void:
	safe_speed = PackedFloat32Array()
	safe_speed.resize(n)
	for i in n:
		var a: int = wrap_i(i - 2)
		var b: int = wrap_i(i + 2)
		var A := Vector2(pos[a].x, pos[a].z)
		var B := Vector2(pos[i].x, pos[i].z)
		var C := Vector2(pos[b].x, pos[b].z)
		var area: float = 0.5 * absf((B.x - A.x) * (C.y - A.y) - (B.y - A.y) * (C.x - A.x))
		var r := 9999.0
		if area > 0.001:
			r = A.distance_to(B) * B.distance_to(C) * C.distance_to(A) / (4.0 * area)
		safe_speed[i] = minf(max_ms, sqrt(lat * 9.8 * maxf(8.0, r)))
	for it in (2 if closed else 1):
		for i in range(n - 1, -1, -1):
			if not closed and i == n - 1:
				continue
			var nx: int = wrap_i(i + 1)
			var lim: float = sqrt(safe_speed[nx] * safe_speed[nx] + 2.0 * 14.0 * sp)
			if safe_speed[i] > lim:
				safe_speed[i] = lim

func safe_at(s: float) -> float:
	return safe_speed[wrap_i(floori(wrap_s(s) / sp))]

# ---------------------------------------------------------------- mesh
class MB:
	var v := PackedVector3Array()
	var u := PackedVector2Array()
	var t := PackedInt32Array()
	func add(p: Vector3, uv: Vector2) -> int:
		v.append(p)
		u.append(uv)
		return v.size() - 1
	func quad(a: int, b: int, c: int, d: int) -> void:
		t.append_array([a, b, c, a, c, d])
	func build() -> ArrayMesh:
		var nrm := PackedVector3Array()
		nrm.resize(v.size())
		for i in range(0, t.size(), 3):
			var fn: Vector3 = (v[t[i + 1]] - v[t[i]]).cross(v[t[i + 2]] - v[t[i]])
			nrm[t[i]] += fn
			nrm[t[i + 1]] += fn
			nrm[t[i + 2]] += fn
		for i in nrm.size():
			nrm[i] = nrm[i].normalized() if nrm[i].length_squared() > 1e-12 else Vector3.UP
		var arr := []
		arr.resize(Mesh.ARRAY_MAX)
		arr[Mesh.ARRAY_VERTEX] = v
		arr[Mesh.ARRAY_NORMAL] = nrm
		arr[Mesh.ARRAY_TEX_UV] = u
		arr[Mesh.ARRAY_INDEX] = t
		var m := ArrayMesh.new()
		m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
		return m
	func box(c: Vector3, sx: float, sy: float, sz: float) -> void:
		var h := Vector3(sx, sy, sz) * 0.5
		var p := []
		for i in 8:
			p.append(c + Vector3(h.x if (i & 1) else -h.x, h.y if (i & 2) else -h.y, h.z if (i & 4) else -h.z))
		var q := []
		for i in 8:
			q.append(add(p[i], Vector2(float(i & 1), float((i >> 1) & 1))))
		quad(q[0], q[1], q[3], q[2])
		quad(q[4], q[6], q[7], q[5])
		quad(q[0], q[2], q[6], q[4])
		quad(q[1], q[5], q[7], q[3])
		quad(q[0], q[4], q[5], q[1])
		quad(q[2], q[3], q[7], q[6])
	# kotak berorientasi: sumbu r (kanan), f (maju), y atas
	func obox(c: Vector3, r: Vector3, f: Vector3, sx: float, sy: float, sz: float) -> void:
		var hx: Vector3 = r * (sx * 0.5)
		var hy: Vector3 = Vector3.UP * (sy * 0.5)
		var hz: Vector3 = f * (sz * 0.5)
		var q := []
		for i in 8:
			var p: Vector3 = c + (hx if (i & 1) else -hx) + (hy if (i & 2) else -hy) + (hz if (i & 4) else -hz)
			q.append(add(p, Vector2(float(i & 1), float((i >> 1) & 1))))
		quad(q[0], q[1], q[3], q[2])
		quad(q[4], q[6], q[7], q[5])
		quad(q[0], q[2], q[6], q[4])
		quad(q[1], q[5], q[7], q[3])
		quad(q[0], q[4], q[5], q[1])
		quad(q[2], q[3], q[7], q[6])
	# gunung bergerigi (radius tiap sisi diacak) + alas
	func peak(c: Vector3, r: float, h: float, sides: int, rng) -> void:
		var tip: int = add(c + Vector3(rng.r(-0.15, 0.15) * r, h, rng.r(-0.15, 0.15) * r), Vector2(0.5, 1))
		var mid := []
		var base := []
		for i in sides:
			var a: float = TAU * (i + rng.r(-0.25, 0.25)) / sides
			var rr: float = r * rng.r(0.75, 1.15)
			base.append(add(c + Vector3(cos(a) * rr, 0, sin(a) * rr), Vector2(float(i) / sides, 0)))
			mid.append(add(c + Vector3(cos(a) * rr * 0.55, h * rng.r(0.45, 0.6), sin(a) * rr * 0.55), Vector2(float(i) / sides, 0.5)))
		for i in sides:
			var j: int = (i + 1) % sides
			t.append_array([tip, mid[i], mid[j]])
			quad(mid[i], base[i], base[j], mid[j])
	# bukit membulat
	func dome(c: Vector3, r: float, h: float, sides: int, rings: int) -> void:
		var top: int = add(c + Vector3(0, h, 0), Vector2(0.5, 1))
		var prev := []
		for rg in range(1, rings + 1):
			var ang: float = float(rg) / rings * PI * 0.5
			var rad: float = r * sin(ang)
			var y: float = h * cos(ang)
			var row := []
			for i in sides:
				var a: float = TAU * i / sides
				row.append(add(c + Vector3(cos(a) * rad, y, sin(a) * rad), Vector2(float(i) / sides, 1.0 - float(rg) / rings)))
			if rg == 1:
				for i in sides:
					t.append_array([top, row[i], row[(i + 1) % sides]])
			else:
				for i in sides:
					var j: int = (i + 1) % sides
					quad(prev[i], row[i], row[j], prev[j])
			prev = row
	func cone(c: Vector3, r: float, h: float, sides: int) -> void:
		var tip: int = add(c + Vector3(0, h, 0), Vector2(0.5, 1))
		var ring := []
		for i in sides:
			var a: float = TAU * i / sides
			ring.append(add(c + Vector3(cos(a) * r, 0, sin(a) * r), Vector2(float(i) / sides, 0)))
		for i in sides:
			t.append_array([tip, ring[i], ring[(i + 1) % sides]])

func _part(nm: String, m: Mesh, mat: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = nm
	mi.mesh = m
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)
	return mi

func build_visual(scenery_count: int) -> void:
	var A: Dictionary = Catalog.AREAS[spec.area]
	var road := MB.new()
	var curb := MB.new()
	var side := MB.new()
	var wall := MB.new()
	var ceil_ := MB.new()
	var glow := MB.new()
	var start := MB.new()
	var cnt: int = n + 1 if closed else n
	var zmin := 1e9
	for z in Z:
		zmin = minf(zmin, z)
	var uv_sc := 1.0 / 6.0
	var cw := 0.7
	for k in cnt:
		var i: int = k % n if closed else k
		var v: float = k * sp * uv_sc
		var c: Vector3 = pos[i]
		var r: Vector3 = right_[i]
		var first: bool = k == 0
		road.add(c - r * half, Vector2(0, v))
		road.add(c + r * half, Vector2(1, v))
		var cv: float = k * sp * 0.5
		curb.add(c - r * half + Vector3.UP * 0.02, Vector2(0, cv))
		curb.add(c - r * (half + cw) + Vector3.UP * 0.02, Vector2(1, cv))
		curb.add(c + r * half + Vector3.UP * 0.02, Vector2(0, cv))
		curb.add(c + r * (half + cw) + Vector3.UP * 0.02, Vector2(1, cv))
		if not first:
			var a: int = road.v.size()
			road.quad(a - 4, a - 2, a - 1, a - 3)
			var b: int = curb.v.size()
			curb.quad(b - 8, b - 4, b - 3, b - 7)
			curb.quad(b - 6, b - 2, b - 1, b - 5)
		if enclosed:
			var lim: float = limit
			wall.add(c - r * lim, Vector2(0, v * 2))
			wall.add(c - r * lim + Vector3.UP * wall_h, Vector2(1, v * 2))
			wall.add(c + r * lim, Vector2(0, v * 2))
			wall.add(c + r * lim + Vector3.UP * wall_h, Vector2(1, v * 2))
			side.add(c - r * (half + cw), Vector2(0, v))
			side.add(c - r * lim, Vector2(1, v))
			side.add(c + r * (half + cw), Vector2(0, v))
			side.add(c + r * lim, Vector2(1, v))
			ceil_.add(c - r * lim + Vector3.UP * wall_h, Vector2(0, v))
			ceil_.add(c + r * lim + Vector3.UP * wall_h, Vector2(1, v))
			var gy := 2.4
			var gw := 0.25
			glow.add(c - r * (lim - 0.02) + Vector3.UP * gy, Vector2(0, v * 4))
			glow.add(c - r * (lim - 0.02) + Vector3.UP * (gy + gw), Vector2(1, v * 4))
			glow.add(c + r * (lim - 0.02) + Vector3.UP * gy, Vector2(0, v * 4))
			glow.add(c + r * (lim - 0.02) + Vector3.UP * (gy + gw), Vector2(1, v * 4))
			glow.add(c - r * 0.6 + Vector3.UP * (wall_h - 0.03), Vector2(0, v * 4))
			glow.add(c + r * 0.6 + Vector3.UP * (wall_h - 0.03), Vector2(1, v * 4))
			if not first:
				var a: int = wall.v.size()
				wall.quad(a - 8, a - 4, a - 3, a - 7)
				wall.quad(a - 6, a - 2, a - 1, a - 5)
				var b: int = side.v.size()
				side.quad(b - 8, b - 4, b - 3, b - 7)
				side.quad(b - 6, b - 2, b - 1, b - 5)
				var c2: int = ceil_.v.size()
				ceil_.quad(c2 - 4, c2 - 2, c2 - 1, c2 - 3)
				var g: int = glow.v.size()
				glow.quad(g - 12, g - 6, g - 5, g - 11)
				glow.quad(g - 10, g - 4, g - 3, g - 9)
				glow.quad(g - 8, g - 2, g - 1, g - 7)
		else:
			var near: float = half + cw
			var mid: float = half + 8.0
			var far: float = half + 8.0 + 14.0
			side.add(c - r * near, Vector2(0, v * 2))
			side.add(c - r * mid, Vector2(1, v * 2))
			side.add(c - r * far + Vector3.DOWN * 6.0, Vector2(2, v * 2))
			side.add(c + r * near, Vector2(0, v * 2))
			side.add(c + r * mid, Vector2(1, v * 2))
			side.add(c + r * far + Vector3.DOWN * 6.0, Vector2(2, v * 2))
			if not first:
				var a: int = side.v.size()
				side.quad(a - 12, a - 6, a - 5, a - 11)
				side.quad(a - 11, a - 5, a - 4, a - 10)
				side.quad(a - 9, a - 3, a - 2, a - 8)
				side.quad(a - 8, a - 2, a - 1, a - 7)
	# garis start/finish
	var ss: Array = sample_at(start_s)
	var sp0: Vector3 = ss[0]
	var st: Vector3 = ss[1]
	var sr: Vector3 = ss[2]
	var q0: int = start.add(sp0 - sr * half + Vector3.UP * 0.04, Vector2(0, 0))
	var q1: int = start.add(sp0 + sr * half + Vector3.UP * 0.04, Vector2(12, 0))
	var q2: int = start.add(sp0 + sr * half + st * 2.4 + Vector3.UP * 0.04, Vector2(12, 1))
	var q3: int = start.add(sp0 - sr * half + st * 2.4 + Vector3.UP * 0.04, Vector2(0, 1))
	start.quad(q0, q3, q2, q1)
	_part("Road", road.build(), Mats.get_mat("T_Road", Color.WHITE, 0.8, 0.0, 0.15, 1.0))
	_part("Curb", curb.build(), Mats.get_mat("T_Curb", Color.WHITE, 0.5, 0.0, 0.1, 1.0))
	_part("Start", start.build(), Mats.get_mat("T_Checker", Color.WHITE, 1.0, 0.0, 0.1, 1.0))
	if enclosed:
		_part("Side", side.build(), Mats.get_mat("T_Asphalt", Color(.6, .6, .65), 1.0, 0.0, 0.05, 1.0))
		_part("Wall", wall.build(), Mats.get_mat("T_Concrete", Color.WHITE.lerp(A.acc, 0.12), 1.0, 0.0, 0.2, 1.0))
		_part("Ceil", ceil_.build(), Mats.get_mat("T_Metal", Color(.5, .5, .55), 1.0, 0.0, 0.1, 1.0))
		_part("Glow", glow.build(), Mats.get_mat("T_LightStrip", A.acc, 1.0, 1.6, 0.0, 1.0))
	else:
		_part("Side", side.build(), Mats.get_mat("T_Sand", Color.WHITE, 0.6, 0.0, 0.05, 1.0))
		var gm := MB.new()
		var g0: float = zmin - 6.2
		var cmin: Vector2 = bmin - Vector2.ONE * 400.0
		var cmax: Vector2 = bmax + Vector2.ONE * 400.0
		var uvs := 1.0 / 12.0
		var a0: int = gm.add(Vector3(cmin.x, g0, cmin.y), cmin * uvs)
		var a1: int = gm.add(Vector3(cmax.x, g0, cmin.y), Vector2(cmax.x, cmin.y) * uvs)
		var a2: int = gm.add(Vector3(cmax.x, g0, cmax.y), cmax * uvs)
		var a3: int = gm.add(Vector3(cmin.x, g0, cmax.y), Vector2(cmin.x, cmax.y) * uvs)
		gm.quad(a0, a3, a2, a1)
		_part("Ground", gm.build(), Mats.get_mat("T_Grass", Color.WHITE, 1.0, 0.0, 0.05, 1.0))
		_build_scenery(scenery_count)
		if scenery_count > 0:
			_build_world(g0)
	_build_props(scenery_count > 0)

func _build_scenery(count: int) -> void:
	if count <= 0:
		return
	var trunks := MB.new()
	var leaves := MB.new()
	var R := Catalog.Rng.new(int(spec.seed) + 99)
	for k in count:
		var idx: int = floori(R.f() * (n - 1))
		var sd: float = -1.0 if R.f() < 0.5 else 1.0
		var off: float = half + R.r(10.0, 60.0)
		var p: Vector3 = pos[idx] + right_[idx] * sd * off
		var bad := false
		for j in range(0, n, 3):
			var dx: float = pos[j].x - p.x
			var dz: float = pos[j].z - p.z
			if dx * dx + dz * dz < (half + 5.0) * (half + 5.0):
				bad = true
				break
		if bad:
			continue
		var y: float = pos[idx].y - surface_drop(off)
		var h: float = R.r(3.0, 7.0)
		trunks.box(Vector3(p.x, y + h * 0.4, p.z), 0.6, h * 0.8, 0.6)
		leaves.cone(Vector3(p.x, y + h * 0.5, p.z), h * 0.45, h * 0.9, 6)
	if trunks.v.is_empty():
		return
	_part("Trunks", trunks.build(), Mats.get_mat("T_Concrete", Color(.45, .3, .18), 1.0, 0.0, 0.1, 1.0))
	_part("Leaves", leaves.build(), Mats.get_mat("T_Grass", Color(.35, .75, .3), 2.0, 0.0, 0.25, 1.0))

# ---------------------------------------------------------------- dunia (area terbuka)
func _far_from_track(p: Vector3, d: float) -> bool:
	for j in range(0, n, 2):
		var dx: float = pos[j].x - p.x
		var dz: float = pos[j].z - p.z
		if dx * dx + dz * dz < d * d:
			return false
	return true

func _build_world(g0: float) -> void:
	var R := Catalog.Rng.new(int(spec.seed) + 777)
	var ctr: Vector2 = (bmin + bmax) * 0.5
	var ext: Vector2 = (bmax - bmin) * 0.5
	# gunung jauh melingkar + puncak salju
	var rock := MB.new()
	var snow := MB.new()
	var nm: int = 22
	for i in nm:
		var a: float = TAU * (i + R.r(-0.3, 0.3)) / nm
		var dist: float = R.r(1.0, 1.25)
		var c := Vector3(ctr.x + cos(a) * (ext.x + 300.0) * dist, g0 - 2.0, ctr.y + sin(a) * (ext.y + 300.0) * dist)
		var r: float = R.r(90.0, 150.0)
		var h: float = R.r(70.0, 190.0)
		rock.peak(c, r, h, 7, R)
		if h > 110.0:
			snow.cone(c + Vector3(0, h * 0.74, 0), r * 0.2, h * 0.26 + 1.0, 6)
	_part("Mountains", rock.build(), Mats.get_mat("T_Concrete", Color(.46, .5, .62), 0.04, 0.0, 0.12, 0.8))
	_part("Snow", snow.build(), Mats.get_mat("T_Flat", Color(.95, .97, 1.0), 1.0, 0.0, 0.3, 1.0))
	# bukit hijau bergelombang di antara lintasan dan gunung
	var hills := MB.new()
	var tries := 0
	var made := 0
	while made < 16 and tries < 200:
		tries += 1
		var a2: float = R.r(0.0, TAU)
		var dd: float = R.r(60.0, 220.0)
		var hp := Vector3(ctr.x + cos(a2) * (ext.x + dd), g0, ctr.y + sin(a2) * (ext.y + dd))
		if not _far_from_track(hp, half + 60.0):
			continue
		hills.dome(hp, R.r(40.0, 90.0), R.r(8.0, 22.0), 12, 4)
		made += 1
	if made > 0:
		_part("Hills", hills.build(), Mats.get_mat("T_Grass", Color(.55, .85, .5), 0.05, 0.0, 0.2, 1.0))
	# semak & batu di pinggir lintasan
	var bush := MB.new()
	var rocks := MB.new()
	for k in 90:
		var idx: int = floori(R.f() * (n - 1))
		var sd: float = -1.0 if R.f() < 0.5 else 1.0
		var off: float = half + R.r(4.0, 26.0)
		var p: Vector3 = pos[idx] + right_[idx] * sd * off
		if not _far_from_track(p, half + 3.5):
			continue
		var y: float = pos[idx].y - surface_drop(off)
		if R.f() < 0.55:
			bush.dome(Vector3(p.x, y, p.z), R.r(0.9, 1.9), R.r(0.8, 1.4), 7, 2)
		else:
			rocks.peak(Vector3(p.x, y, p.z), R.r(0.7, 1.8), R.r(0.8, 1.8), 5, R)
	if not bush.v.is_empty():
		_part("Bush", bush.build(), Mats.get_mat("T_Grass", Color(.25, .6, .25), 3.0, 0.0, 0.15, 1.0))
	if not rocks.v.is_empty():
		_part("Rocks", rocks.build(), Mats.get_mat("T_Concrete", Color(.55, .55, .58), 1.0, 0.0, 0.1, 1.0))

# ---------------------------------------------------------------- properti: gerbang start, tiang lampu, rusuk terowongan, tribun
func _build_props(open_scenery: bool) -> void:
	var A: Dictionary = Catalog.AREAS[spec.area]
	var frame := MB.new()
	var lamp := MB.new()
	var banner := MB.new()
	var stand := MB.new()
	var ss: Array = sample_at(start_s)
	var sp0: Vector3 = ss[0]
	var st: Vector3 = ss[1]
	var sr: Vector3 = ss[2]
	if not enclosed:
		# gerbang start: dua tiang + balok melintang bermotif kotak-kotak
		var gh := 7.0
		frame.obox(sp0 - sr * (half + 1.2) + Vector3.UP * gh * 0.5, sr, st, 1.0, gh, 1.0)
		frame.obox(sp0 + sr * (half + 1.2) + Vector3.UP * gh * 0.5, sr, st, 1.0, gh, 1.0)
		banner.obox(sp0 + Vector3.UP * (gh - 0.5), sr, st, (half + 1.2) * 2.0 + 1.0, 1.6, 0.8)
		# tribun di sisi kanan
		for k in 4:
			stand.obox(sp0 + sr * (half + 9.0 + k * 1.6) + st * 8.0 + Vector3.UP * (1.0 + k * 1.1), sr, st, 1.6, 2.0 + k * 2.2, 26.0)
		# tiang lampu jalan
		var step: int = 14
		for i in range(0, n, step):
			for sd in [-1.0, 1.0]:
				var b: Vector3 = pos[i] + right_[i] * sd * (half + 2.2)
				var tg: Vector3 = (pos[(i + 1) % n] - pos[i]).normalized()
				frame.obox(b + Vector3.UP * 3.2, right_[i], tg, 0.22, 6.4, 0.22)
				lamp.obox(b + right_[i] * (-sd) * 0.9 + Vector3.UP * 6.5, right_[i], tg, 1.6, 0.18, 0.5)
	else:
		# rusuk beton terowongan + lampu neon di langit-langit
		for i in range(0, n, 9):
			var c: Vector3 = pos[i]
			var r: Vector3 = right_[i]
			var tg: Vector3 = (pos[(i + 1) % n] - pos[i]).normalized()
			frame.obox(c - r * (limit - 0.35) + Vector3.UP * wall_h * 0.5, r, tg, 0.7, wall_h, 1.2)
			frame.obox(c + r * (limit - 0.35) + Vector3.UP * wall_h * 0.5, r, tg, 0.7, wall_h, 1.2)
			frame.obox(c + Vector3.UP * (wall_h - 0.35), r, tg, limit * 2.0, 0.7, 1.2)
			lamp.obox(c + Vector3.UP * (wall_h - 0.75), r, tg, 2.6, 0.12, 0.7)
		# gerbang start di dalam terowongan
		banner.obox(sp0 + Vector3.UP * (wall_h - 1.4), sr, st, half * 2.0 + 1.4, 1.2, 0.6)
	if not frame.v.is_empty():
		_part("Frame", frame.build(), Mats.get_mat("T_Concrete" if enclosed else "T_Metal", Color.WHITE.lerp(A.acc, 0.18) if enclosed else Color(.8, .82, .9), 1.0, 0.0, 0.2, 1.2))
	if not lamp.v.is_empty():
		_part("Lamps", lamp.build(), Mats.get_mat("T_LightStrip", A.acc if enclosed else Color(1, .95, .75), 1.0, 1.7, 0.0, 0.0))
	if not banner.v.is_empty():
		_part("Banner", banner.build(), Mats.get_mat("T_Checker", Color.WHITE, 2.0, 0.15, 0.1, 1.0))
	if not stand.v.is_empty():
		_part("Stand", stand.build(), Mats.get_mat("T_Concrete", Color(.8, .45, .35), 1.0, 0.0, 0.1, 1.0))
