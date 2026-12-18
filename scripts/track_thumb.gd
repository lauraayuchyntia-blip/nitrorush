class_name TrackThumb
extends RefCounted
## Gambar bentuk lintasan (dan profil tanjakan) dari generator yang sama dengan di game -> dipakai di layar pilih level.

static func _disk(img: Image, x: float, y: float, r: float, col: Color) -> void:
	var xi := roundi(x)
	var yi := roundi(y)
	var ri := ceili(r)
	for ox in range(-ri, ri + 1):
		for oy in range(-ri, ri + 1):
			if ox * ox + oy * oy <= r * r:
				var px := xi + ox
				var py := yi + oy
				if px >= 0 and py >= 0 and px < img.get_width() and py < img.get_height():
					img.set_pixel(px, py, col)

## return {"tex": ImageTexture, "elev": ImageTexture (opsional), "rise": float meter}
static func render(spec: Dictionary, px: int, line_w: float = 2.2, with_elev: bool = false, ew: int = 480, eh: int = 70) -> Dictionary:
	var t := Track.new()
	t.generate(spec)
	var img := Image.create(px, px, false, Image.FORMAT_RGBA8)
	var size: Vector2 = t.bmax - t.bmin
	var margin: float = px * 0.1
	var sc: float = (px - 2.0 * margin) / maxf(size.x, size.y)
	var ctr: Vector2 = (t.bmin + t.bmax) * 0.5
	var zmin := 1e9
	var zmax := -1e9
	for z in t.Z:
		zmin = minf(zmin, z)
		zmax = maxf(zmax, z)
	var zr: float = maxf(0.01, zmax - zmin)
	var half_px: float = px * 0.5
	var segs: int = t.n if t.closed else t.n - 1
	# garis tepi gelap (outline) lalu warna ketinggian
	for pass_i in 2:
		for i in segs:
			var a: Vector2 = t.P[i]
			var b: Vector2 = t.P[(i + 1) % t.n]
			var pa := Vector2(half_px + (a.x - ctr.x) * sc, half_px - (a.y - ctr.y) * sc)
			var pb := Vector2(half_px + (b.x - ctr.x) * sc, half_px - (b.y - ctr.y) * sc)
			var zc: float = (t.Z[i] + t.Z[(i + 1) % t.n]) * 0.5
			var col := Color(.35, .8, 1.0).lerp(Color(1.0, .6, .2), clampf((zc - zmin) / zr, 0.0, 1.0)) if pass_i == 1 else Color(0, 0, 0, .55)
			var rad: float = line_w if pass_i == 1 else line_w + 1.6
			var steps: int = maxi(1, ceili(pa.distance_to(pb) / 0.6))
			for s in steps + 1:
				var p: Vector2 = pa.lerp(pb, float(s) / steps)
				_disk(img, p.x, p.y, rad, col)
	# penanda start (hijau) & finish sprint (merah)
	var si: int = clampi(roundi(t.start_s / t.sp), 0, t.n - 1)
	var ps := Vector2(half_px + (t.P[si].x - ctr.x) * sc, half_px - (t.P[si].y - ctr.y) * sc)
	_disk(img, ps.x, ps.y, line_w + 2.6, Color.WHITE)
	_disk(img, ps.x, ps.y, line_w + 1.2, Color(.2, .9, .35))
	if not t.closed:
		var pe := Vector2(half_px + (t.P[t.n - 1].x - ctr.x) * sc, half_px - (t.P[t.n - 1].y - ctr.y) * sc)
		_disk(img, pe.x, pe.y, line_w + 2.6, Color.WHITE)
		_disk(img, pe.x, pe.y, line_w + 1.2, Color(.95, .25, .2))
	var out := {"tex": ImageTexture.create_from_image(img), "rise": zmax - zmin, "length": t.total, "closed": t.closed}
	if with_elev:
		var e := Image.create(ew, eh, false, Image.FORMAT_RGBA8)
		e.fill(Color(1, 1, 1, 0.05))
		var prev_y := -1
		for x in ew:
			var s_: float = float(x) / (ew - 1) * t.total
			var f: float = s_ / t.sp
			var i0: int = clampi(floori(f), 0, t.n - 1)
			var i1: int = (i0 + 1) % t.n if t.closed else mini(i0 + 1, t.n - 1)
			var z: float = lerpf(t.Z[i0], t.Z[i1], f - floori(f))
			var yy: int = clampi(roundi((1.0 - (z - zmin) / zr) * (eh - 10) + 5), 0, eh - 1)
			for y in range(yy, eh):
				e.set_pixel(x, y, Color(.35, .8, 1.0, 0.28).lerp(Color(1.0, .6, .2, 0.28), 1.0 - float(y - yy) / maxf(1.0, eh - yy) if false else 0.0))
			e.set_pixel(x, yy, Color(1, .75, .3, 1))
			if yy > 0:
				e.set_pixel(x, maxi(0, yy - 1), Color(1, .75, .3, 1))
			prev_y = yy
		out.elev = ImageTexture.create_from_image(e)
	t.free()
	return out
