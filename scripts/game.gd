extends Node
## Game utama: state, balapan, AI, kamera, audio. 3D dirender di SubViewport (agar resolusi bisa dihemat), UI di CanvasLayer.

enum State { MENU, COUNTDOWN, RACING, PAUSED, FINISHED }

var state: int = State.MENU
var svp: SubViewport
var world: Node3D
var cam: Camera3D
var env_node: WorldEnvironment
var ui: GameUI
var trk: Track
var player: Vehicle
var cars: Array = []
var showroom: Vehicle
var show_root: Node3D
var spec: Dictionary
var result: Dictionary = {}
var race_time := 0.0
var time_left := 0.0
var count_t := 0.0
var count_shown := 4
var finish_wait := 0.0
var bonus_flash := 0.0
var player_place := 1
var lap := 1
var finish_dist := 0.0
var cp_interval := 0.0
var wrong_way := false
var _wrong_t := 0.0
var garage_view := false
var _cam_yaw := 0.0
var _cam_fov := 65.0
var _menu_orbit := 0.0
var music: AudioStreamPlayer
var sfx_players: Array = []
var _sfx_i := 0
var _clips: Dictionary = {}
# argumen otomatis untuk uji/screenshot
var _demo := ""
var _shot_path := ""
var _shot_frames := 0
var _frame := 0
var _autodrive := false
var _touchtest := false
var _sim_all := false

func _ready() -> void:
	GameSave.load_data()
	# --- 3D di SubViewport
	svp = SubViewport.new()
	svp.msaa_3d = Viewport.MSAA_DISABLED
	svp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	svp.handle_input_locally = false
	add_child(svp)
	var tr := TextureRect.new()
	tr.texture = svp.get_texture()
	tr.set_anchors_preset(Control.PRESET_FULL_RECT)
	tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	tr.stretch_mode = TextureRect.STRETCH_SCALE
	tr.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var bg := CanvasLayer.new()
	bg.layer = 0
	add_child(bg)
	bg.add_child(tr)
	world = Node3D.new()
	svp.add_child(world)
	cam = Camera3D.new()
	cam.near = 0.3
	cam.far = 700.0
	cam.fov = 65.0
	world.add_child(cam)
	env_node = WorldEnvironment.new()
	world.add_child(env_node)
	music = AudioStreamPlayer.new()
	add_child(music)
	for i in 4:
		var p := AudioStreamPlayer.new()
		add_child(p)
		sfx_players.append(p)
	get_tree().root.size_changed.connect(_on_resize)
	ui = GameUI.new()
	ui.game = self
	add_child(ui)
	apply_settings()
	_parse_args()
	enter_menu()
	_run_demo()
	if _sim_all:
		_autodrive = true
		_sim()

func _parse_args() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--demo="):
			_demo = a.substr(7)
		elif a.begins_with("--shot="):
			_shot_path = a.substr(7)
		elif a.begins_with("--frames="):
			_shot_frames = int(a.substr(9))
		elif a == "--touchtest":
			_touchtest = true
		elif a == "--autodrive":
			_autodrive = true
		elif a == "--maxparts":
			for i in Catalog.NUM_SLOTS:
				GameSave.current().tiers[i] = 4
		elif a.begins_with("--car="):
			var cid: String = a.substr(6)
			if not GameSave.d.cars.has(cid):
				GameSave.d.cars.append(cid)
			GameSave.d.selected = cid
			GameSave.setup(cid)
		elif a.begins_with("--paint="):
			GameSave.current().paint = int(a.substr(8))
		elif a == "--sim":
			_sim_all = true

func _run_demo() -> void:
	if _demo == "":
		return
	var parts := _demo.split(":")
	match parts[0]:
		"garage":
			if parts.size() > 1:
				ui.garage_tab = parts[1]
			ui.go(GameUI.Screen.GARAGE)
		"levels":
			ui.go(GameUI.Screen.LEVELS)
		"settings":
			ui.go(GameUI.Screen.SETTINGS)
		"race":
			start_race(int(parts[1]), int(parts[2]))

func _on_resize() -> void:
	_update_svp_size()

func _update_svp_size() -> void:
	var ws: Vector2i = DisplayServer.window_get_size()
	var shrink: int = 2 if GameSave.d.res == 1 else 1
	svp.size = Vector2i(maxi(64, ws.x / shrink), maxi(64, ws.y / shrink))

# ---------------------------------------------------------------- audio
func clip(nm: String) -> AudioStream:
	if not _clips.has(nm):
		_clips[nm] = load("res://audio/%s.wav" % nm)
	return _clips[nm]

func play_sfx(nm: String, vol: float = 1.0) -> void:
	var p: AudioStreamPlayer = sfx_players[_sfx_i]
	_sfx_i = (_sfx_i + 1) % sfx_players.size()
	p.stream = clip(nm)
	p.volume_db = linear_to_db(maxf(0.0001, vol * GameSave.d.sfx))
	p.play()

func apply_settings() -> void:
	var d: Dictionary = GameSave.d
	Engine.max_fps = int(d.fps)
	_update_svp_size()
	music.volume_db = linear_to_db(maxf(0.0001, d.music * 0.5))
	if music.stream == null:
		var m: AudioStreamWAV = clip("S_Music_Loop").duplicate()
		m.loop_mode = AudioStreamWAV.LOOP_FORWARD
		m.loop_begin = 0
		m.loop_end = m.data.size() / 2
		music.stream = m
	if d.music > 0.01:
		if not music.playing:
			music.play()
	else:
		music.stop()

func scenery_count() -> int:
	if not GameSave.d.scenery:
		return 0
	return 0 if GameSave.d.quality == 0 else (70 if GameSave.d.quality == 1 else 150)

# ---------------------------------------------------------------- lingkungan
func set_env(sky: Color, top: Color, bottom: Color, dens: float, use_sky: bool) -> void:
	Mats.fog_col = sky
	Mats.fog_dens = dens
	Mats.clear()
	var e := Environment.new()
	if use_sky:
		var sm := ProceduralSkyMaterial.new()
		sm.sky_top_color = top
		sm.sky_horizon_color = sky
		sm.ground_horizon_color = sky
		sm.ground_bottom_color = bottom
		sm.sky_curve = 0.15
		var sk := Sky.new()
		sk.sky_material = sm
		e.background_mode = Environment.BG_SKY
		e.sky = sk
	else:
		e.background_mode = Environment.BG_COLOR
		e.background_color = sky
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color.WHITE
	env_node.environment = e

func clear_race() -> void:
	for v in cars:
		if is_instance_valid(v):
			v.queue_free()
	cars.clear()
	player = null
	if trk:
		trk.queue_free()
		trk = null

# ---------------------------------------------------------------- menu / showroom
func enter_menu() -> void:
	clear_race()
	state = State.MENU
	set_env(Color(.09, .10, .16), Color(.04, .05, .10), Color(.02, .02, .04), 0.02, false)
	if show_root:
		show_root.queue_free()
		show_root = null
	show_root = Node3D.new()
	world.add_child(show_root)
	show_root.position = Vector3(0, -500, 0)
	var fl := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = 4.5
	cm.bottom_radius = 4.5
	cm.height = 0.1
	fl.mesh = cm
	fl.material_override = Mats.get_mat("T_Carbon", Color(.5, .5, .6), 6.0, 0.0, 0.4, 1.0)
	show_root.add_child(fl)
	var ring := MeshInstance3D.new()
	var rm := CylinderMesh.new()
	rm.top_radius = 4.7
	rm.bottom_radius = 4.7
	rm.height = 0.06
	ring.mesh = rm
	ring.position.y = -0.02
	ring.material_override = Mats.get_mat("T_LightStrip", Color(.2, .8, 1), 1.0, 1.5, 0.0, 0.0)
	show_root.add_child(ring)
	showroom = Vehicle.new()
	show_root.add_child(showroom)
	showroom.build(GameSave.current(), false)
	showroom.position = Vector3(0, 0.05, 0)
	showroom.silence()
	ui.go(GameUI.Screen.MAIN)

func refresh_showroom() -> void:
	if showroom == null:
		return
	var cur: Dictionary = GameSave.current()
	showroom.setup = cur
	showroom.body_color = Catalog.PAINTS[int(cur.paint)] if int(cur.paint) > 0 else Catalog.find_car(cur.car).col
	showroom.refresh_visual()
	showroom.silence()

# ---------------------------------------------------------------- mulai balapan
func start_race(area: int, level: int) -> void:
	clear_race()
	if show_root:
		show_root.queue_free()
		show_root = null
		showroom = null
	spec = Catalog.make_level(area, level)
	var A: Dictionary = Catalog.AREAS[area]
	if A.enc:
		set_env(A.sky, A.sky, A.sky * 0.5, 0.014, false)
	else:
		set_env(Color(.62, .78, .95), Color(.15, .4, .85), Color(.35, .4, .35), 0.0035, true)
	trk = Track.new()
	world.add_child(trk)
	trk.generate(spec)
	trk.build_visual(0 if A.enc else scenery_count())
	player = Vehicle.new()
	world.add_child(player)
	player.is_player = true
	player.build(GameSave.current(), false)
	player.label = "KAMU"
	if _autodrive:
		player.ai_top_ms = player.st.top / 3.6
	cars.append(player)
	# lawan
	var order: Array = Catalog.CARS.duplicate()
	order.sort_custom(func(a, b): return a.top < b.top)
	var ai_idx: int = order.size() - 1
	for i in order.size():
		if order[i].top * 1.08 >= spec.ai_top:
			ai_idx = i
			break
	var max_ms := 0.0
	var rr := Catalog.Rng.new(int(spec.seed) + 5)
	for i in int(spec.num_ai):
		var v := Vehicle.new()
		world.add_child(v)
		var cd: Dictionary = order[clampi(ai_idx - (1 if i % 3 == 2 else 0), 0, order.size() - 1)]
		v.build(Catalog.stock_setup(cd.id), true, int(spec.seed) + i)
		v.is_ai = true
		v.label = "BOT %d" % (i + 1)
		v.ai_top_ms = spec.ai_top * lerpf(0.90, 1.0, rr.f()) / 3.6
		v.ai_lane = rr.r(-0.35, 0.35) * trk.half
		max_ms = maxf(max_ms, v.ai_top_ms)
		cars.append(v)
	trk.build_safe_speed(max_ms * 1.05, lerpf(0.75, 1.15, spec.ai_skill))
	var n: int = cars.size()
	for i in n:
		var row: int = i / 2
		var col: int = i % 2
		var sd: float = trk.start_s - 6.0 - row * 7.0
		var lt: float = (-1.0 if col == 0 else 1.0) * trk.half * 0.28
		cars[n - 1 - i].place_on_track(trk, sd, lt)
	for c in cars:
		c.throttle = 0.0
		c.brake = 0.0
		c.steer = 0.0
		c.step(0.0001, false)
	finish_dist = spec.laps * trk.total if trk.closed else trk.total - trk.start_s - 8.0
	cp_interval = finish_dist / 8.0
	race_time = 0.0
	time_left = spec.par * 0.45 if spec.mode == Catalog.Mode.TIME_ATTACK else 0.0
	lap = 1
	wrong_way = false
	bonus_flash = 0.0
	state = State.COUNTDOWN
	count_t = 3.99
	count_shown = 4
	_cam_yaw = deg_to_rad(player.yaw)
	cam.h_offset = 0.0
	_snap_camera()
	result = {}
	ui.go(GameUI.Screen.HUD)

func restart() -> void:
	start_race(spec.area, spec.level)

func pause_game(p: bool) -> void:
	if state == State.RACING and p:
		state = State.PAUSED
		ui.go(GameUI.Screen.PAUSE)
		for c in cars:
			c.muted = true
	elif state == State.PAUSED and not p:
		state = State.RACING
		ui.go(GameUI.Screen.HUD)
		for c in cars:
			c.muted = false

func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_PAUSED or what == NOTIFICATION_APPLICATION_FOCUS_OUT:
		if state == State.RACING:
			pause_game(true)

# ---------------------------------------------------------------- input pemain
func _key(k: Key) -> bool:
	return Input.is_key_pressed(k)

func read_player_input(dt: float) -> void:
	var T: Dictionary = ui.touch
	var s := 0.0
	if GameSave.d.tilt:
		var acc: Vector3 = Input.get_accelerometer()
		var tv: float = acc.y
		if GameSave.d.tilt_inv:
			tv = -tv
		s = clampf(tv * 0.26, -1.0, 1.0)
	else:
		s = (1.0 if T.right else 0.0) - (1.0 if T.left else 0.0)
	s += (1.0 if (_key(KEY_RIGHT) or _key(KEY_D)) else 0.0) - (1.0 if (_key(KEY_LEFT) or _key(KEY_A)) else 0.0)
	player.steer = move_toward(player.steer, clampf(s, -1.0, 1.0), 6.0 * dt * (1.0 if absf(s) > 0.01 else 1.6))
	player.throttle = 1.0 if (T.gas or _key(KEY_UP) or _key(KEY_W)) else 0.0
	player.brake = 1.0 if (T.brake or _key(KEY_DOWN) or _key(KEY_S)) else 0.0
	player.handbrake = T.drift or _key(KEY_SPACE)
	player.nitro_on = T.nitro or _key(KEY_SHIFT) or (GameSave.d.auto_nitro and player.throttle > 0.0 and absf(player.steer) < 0.2)
	if Input.is_key_pressed(KEY_ESCAPE) or Input.is_action_just_pressed("ui_cancel"):
		pause_game(true)

# ---------------------------------------------------------------- AI
func ai_drive(v: Vehicle, dt: float) -> void:
	var look: float = 9.0 + maxf(0.0, v.speed) * 0.5
	var smp: Array = trk.sample_at(v.s + look)
	var p: Vector3 = smp[0]
	var r: Vector3 = smp[2]
	var lane: float = v.ai_lane
	for o in cars:
		if o == v:
			continue
		var ds: float = o.progress - v.progress
		if ds > 1.0 and ds < 16.0 and absf(o.lat - v.lat) < 2.4:
			var side: float = 1.0 if v.lat >= o.lat else -1.0
			lane = clampf(o.lat + side * 2.8, -trk.half * 0.8, trk.half * 0.8)
	var target: Vector3 = p + r * lane
	var to: Vector3 = target - v.position
	to.y = 0
	var desired: float = rad_to_deg(atan2(to.x, to.z))
	var err: float = wrapf(desired - v.yaw, -180.0, 180.0)
	v.steer = move_toward(v.steer, clampf(-err / 20.0, -1.0, 1.0), 8.0 * dt)
	var safe: float = trk.safe_at(v.s + 8.0 + maxf(0.0, v.speed) * 0.8)
	var skill: float = spec.ai_skill
	var tgt: float = minf(v.ai_top_ms * v.ai_mul, safe * lerpf(0.85, 1.02, skill))
	if v.speed < tgt:
		v.throttle = 1.0
		v.brake = 0.0
	else:
		v.throttle = 0.0
		v.brake = clampf((v.speed - tgt) / 7.0, 0.0, 1.0)
	v.handbrake = false
	if skill > 0.6 and v.throttle > 0.0 and absf(v.steer) < 0.1 and v.nitro_left > 1.0 and randf() < 0.01:
		v.nitro_on = true
	elif not (v.nitro_on and v.nitro_left > 0.0 and absf(v.steer) < 0.15):
		v.nitro_on = false
	if absf(v.lat) > trk.limit - 1.2:
		v.throttle *= 0.5

func rubber_band() -> void:
	for c in cars:
		if not c.is_ai:
			continue
		var gap: float = c.progress - player.progress
		var target := 1.0
		if gap > 40.0:
			target = lerpf(1.0, 0.82, clampf((gap - 40.0) / 160.0, 0.0, 1.0))
		elif gap < -30.0:
			target = lerpf(1.0, 1.07, clampf((-gap - 30.0) / 120.0, 0.0, 1.0))
		c.ai_mul = lerpf(c.ai_mul, target, 0.02)

const COL_OFF := [-1.3, 0.0, 1.3]
func car_collisions() -> void:
	for i in cars.size():
		for j in range(i + 1, cars.size()):
			var a: Vehicle = cars[i]
			var b: Vehicle = cars[j]
			var d0: Vector3 = b.position - a.position
			if d0.x * d0.x + d0.z * d0.z > 36.0:
				continue
			var fa := Vector2(sin(deg_to_rad(a.yaw)), cos(deg_to_rad(a.yaw)))
			var fb := Vector2(sin(deg_to_rad(b.yaw)), cos(deg_to_rad(b.yaw)))
			var pa := Vector2(a.position.x, a.position.z)
			var pb := Vector2(b.position.x, b.position.z)
			var best := 1e9
			var bn := Vector2.ZERO
			for x in 3:
				for y in 3:
					var d: Vector2 = (pb + fb * COL_OFF[y]) - (pa + fa * COL_OFF[x])
					var dist: float = d.length()
					if dist < best and dist > 0.001:
						best = dist
						bn = d / dist
			var R := 1.9
			if best < R:
				var push := Vector3(bn.x, 0, bn.y) * (R - best) * 0.5
				a.position -= push
				b.position += push
				var rel: float = (a.vel - b.vel).dot(bn)
				if rel > 0.0:
					a.vel -= bn * rel * 0.55
					b.vel += bn * rel * 0.55
					if rel > 5.0 and (a.is_player or b.is_player):
						play_sfx("S_Crash", clampf(rel / 20.0, 0.0, 1.0))

# ---------------------------------------------------------------- loop
func _process(delta: float) -> void:
	var dt: float = minf(delta, 0.05)
	_frame += 1
	_tick(dt)
	if _touchtest and state == State.RACING:
		if _frame == 400:
			for pr in [[1920 - 40 - 150, 1080 - 40 - 130], [40 + 115 + 260, 1080 - 40 - 115]]:
				var t := InputEventScreenTouch.new()
				t.index = 1 if pr[0] < 1000 else 0
				t.position = Vector2(pr[0], pr[1])
				t.pressed = true
				Input.parse_input_event(t)
		if _frame % 60 == 0 and _frame >= 400:
			print("TOUCHTEST throttle=", player.throttle, " steer=", snappedf(player.steer, 0.01), " kmh=", roundi(absf(player.speed) * 3.6))
	if _shot_path != "" and _frame >= _shot_frames:
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png(_shot_path)
		get_tree().quit()

func _tick(dt: float) -> void:
	if state == State.MENU:
		_update_menu_cam(dt)
		return
	if state == State.PAUSED:
		return
	if state == State.COUNTDOWN:
		count_t -= dt
		var shown: int = ceili(count_t)
		if shown != count_shown:
			count_shown = shown
			if shown >= 1 and shown <= 3:
				play_sfx("S_Beep")
		for c in cars:
			c.throttle = 0.0
			c.brake = 1.0
			c.step(dt, false)
			c.update_audio(dt, cam.global_position, GameSave.d.sfx)
		_update_camera(dt)
		if count_t <= 0.0:
			state = State.RACING
			play_sfx("S_Go")
		return
	if state == State.RACING:
		race_time += dt
		if not _autodrive:
			read_player_input(dt)
	for c in cars:
		if c.is_ai:
			if c.finished:
				c.throttle = 0.0
				c.brake = 0.5
				c.steer *= 0.9
			else:
				ai_drive(c, dt)
		elif _autodrive and state == State.RACING:
			ai_drive(c, dt)
		elif state == State.FINISHED:
			c.throttle = 0.0
			c.brake = 0.4
			c.handbrake = false
			c.nitro_on = false
	rubber_band()
	for c in cars:
		c.step(dt, true)
		c.update_audio(dt, cam.global_position, GameSave.d.sfx)
	car_collisions()
	_rank_and_finish()
	if player.hit_wall:
		play_sfx("S_Crash", 0.7)
		player.hit_wall = false
		if GameSave.d.vibrate:
			Input.vibrate_handheld(60)
	if player.drifting and Engine.get_process_frames() % 20 == 0 and state == State.RACING:
		play_sfx("S_Skid", 0.25)
	if player.nitroing and Engine.get_process_frames() % 45 == 0:
		play_sfx("S_Nitro", 0.35)
	if state == State.RACING:
		var f: Vector3 = -player.global_transform.basis.z
		f = Vector3(sin(deg_to_rad(player.yaw)), 0, cos(deg_to_rad(player.yaw)))
		var wrong: bool = player.speed > 5.0 and f.dot(player.last_tan) < -0.3
		_wrong_t = maxf(0.0, _wrong_t + (dt if wrong else -dt * 2.0))
		wrong_way = _wrong_t > 1.0
	if spec.mode == Catalog.Mode.TIME_ATTACK and state == State.RACING:
		time_left -= dt
		bonus_flash = maxf(0.0, bonus_flash - dt)
		while player.cp_hits < 8 and player.progress >= (player.cp_hits + 1) * cp_interval:
			player.cp_hits += 1
			time_left += spec.par * 0.09
			bonus_flash = 1.5
			play_sfx("S_Coin")
		if time_left <= 0.0:
			time_left = 0.0
			_finish_race(true)
	lap = clampi(floori(maxf(0.0, player.progress) / trk.total) + 1, 1, int(spec.laps)) if trk.closed else 1
	if state == State.FINISHED:
		finish_wait -= dt
		if finish_wait <= 0.0 and ui.current != GameUI.Screen.RESULT:
			ui.go(GameUI.Screen.RESULT)
	_update_camera(dt)

func _rank_and_finish() -> void:
	for c in cars:
		if not c.finished and c.progress >= finish_dist and (spec.mode != Catalog.Mode.TIME_ATTACK or c.is_player):
			c.finished = true
			c.finish_time = race_time
	var sorted: Array = cars.duplicate()
	sorted.sort_custom(func(a, b):
		if a.finished and b.finished: return a.finish_time < b.finish_time
		if a.finished: return true
		if b.finished: return false
		return a.progress > b.progress)
	for i in sorted.size():
		sorted[i].place = i + 1
	player_place = player.place
	if state == State.RACING and player.finished:
		_finish_race(false)

func _finish_race(timeout: bool) -> void:
	if state != State.RACING:
		return
	var r := {"timeout": timeout, "time": race_time, "place": player.place, "stars": 0, "coins": 0, "dia": 0, "first": false, "new_best": false}
	var ta: bool = spec.mode == Catalog.Mode.TIME_ATTACK
	r.won = (not timeout) and (ta or r.place <= 3)
	var pm: float = 1.0 if r.place == 1 else (0.7 if r.place == 2 else (0.5 if r.place == 3 else 0.12))
	if ta:
		pm = 0.12 if timeout else 1.0
	r.coins = roundi(spec.coins * pm)
	if r.won:
		r.stars = Catalog.stars_for(spec, race_time)
		var old: float = GameSave.d.best[spec.global]
		r.new_best = old <= 0.0 or race_time < old
		r.first = GameSave.record(spec, r.stars, race_time)
		if r.first:
			r.dia = spec.dia + (1 if r.stars == 3 else 0)
	GameSave.d.coins += r.coins
	GameSave.d.diamonds += r.dia
	var su: Dictionary = GameSave.current()
	su.oil_life = maxf(0.0, su.oil_life - 8.0 * Catalog.OILS[clampi(int(su.oil), 0, 3)].wear)
	GameSave.flush()
	result = r
	state = State.FINISHED
	finish_wait = 0.8 if timeout else 2.4
	play_sfx("S_Buy" if r.won else "S_Crash")
	player.finished = true

# ---------------------------------------------------------------- kamera
func _snap_camera() -> void:
	var f := Vector3(sin(_cam_yaw), 0, cos(_cam_yaw))
	cam.position = player.position - f * 7.0 + Vector3.UP * 2.6
	cam.look_at(player.position + Vector3.UP * 1.0 + f * 4.0)

func _update_camera(dt: float) -> void:
	if player == null:
		return
	var tyaw: float = deg_to_rad(player.yaw)
	if player.vel.length() > 8.0:
		var vy: float = atan2(player.vel.x, player.vel.y)
		tyaw += clampf(angle_difference(tyaw, vy), -0.44, 0.44) * 0.4
	_cam_yaw = lerp_angle(_cam_yaw, tyaw, 1.0 - exp(-5.5 * dt))
	var sp: float = absf(player.speed)
	var dist: float = 6.2 + sp * 0.022
	var height: float = 2.3 + sp * 0.006
	var f := Vector3(sin(_cam_yaw), 0, cos(_cam_yaw))
	var pp: Vector3 = player.position
	var want: Vector3 = pp - f * dist + Vector3.UP * height
	if state == State.FINISHED:
		want = pp + f * 3.0 + Vector3(f.z, 0, -f.x) * 5.0 + Vector3.UP * 2.0
	cam.position = cam.position.lerp(want, 1.0 - exp(-9.0 * dt))
	var tgt: Vector3 = pp + Vector3.UP * 1.0 + f * 5.0
	var look := Transform3D(Basis.looking_at(tgt - cam.position, Vector3.UP), cam.position)
	cam.global_transform = Transform3D(cam.global_transform.basis.slerp(look.basis, 1.0 - exp(-12.0 * dt)), cam.position)
	var tf: float = 66.0 + clampf(sp * 0.22, 0.0, 22.0) + (10.0 if player.nitroing else 0.0)
	_cam_fov = lerpf(_cam_fov, tf, 1.0 - exp(-4.0 * dt))
	cam.fov = _cam_fov

func _update_menu_cam(dt: float) -> void:
	if show_root == null:
		return
	_menu_orbit += dt * (22.0 if garage_view else 10.0)
	var c: Vector3 = show_root.position
	var ang: float = deg_to_rad(_menu_orbit)
	var r: float = 8.0 if garage_view else 8.5
	var p: Vector3 = c + Vector3(sin(ang) * r, 1.7 if garage_view else 2.4, cos(ang) * r)
	cam.position = cam.position.lerp(p, 1.0 - exp(-3.0 * dt))
	cam.look_at(c + Vector3.UP * 0.8)
	cam.fov = 45.0
	cam.h_offset = 2.2 if garage_view else 0.0
	if showroom:
		showroom.update_audio(dt, cam.position, 0.0)

# ---------------------------------------------------------------- simulasi cepat (uji otomatis seluruh 300 level)
func _sim() -> void:
	var bad := 0
	var rows: PackedStringArray = []
	for g in Catalog.TOTAL_LEVELS:
		var a: int = g / 50
		var l: int = g % 50
		start_race(a, l)
		var steps := 0
		var stuck := 0.0
		var max_steps := 20000
		while state != State.FINISHED and steps < max_steps:
			_tick(0.05)
			steps += 1
			if state == State.RACING and absf(player.speed) < 2.0:
				stuck += 0.05
			else:
				stuck = maxf(0.0, stuck - 0.05)
			if stuck > 8.0:
				break
		var ok: bool = state == State.FINISHED and stuck <= 8.0
		if not ok:
			bad += 1
		rows.append("%d-%d mode=%d len=%d place=%d time=%.0f par=%.0f %s" % [a + 1, l + 1, spec.mode, roundi(trk.total), player.place, race_time, spec.par, "OK" if ok else "GAGAL(stuck=%.0f steps=%d)" % [stuck, steps]])
	for r in rows:
		print("SIM ", r)
	print("SIM SUMMARY gagal=", bad, " dari ", Catalog.TOTAL_LEVELS)
	get_tree().quit()
