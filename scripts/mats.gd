class_name Mats
extends RefCounted
## Cache material (ShaderMaterial dari shaders/nitro_surface.gdshader).

static var fog_col: Color = Color(0.5, 0.6, 0.8)
static var fog_dens: float = 0.004
static var _cache: Dictionary = {}
static var _shader: Shader
static var _tex: Dictionary = {}

static func clear() -> void:
	_cache.clear()

static func texture(name: String) -> Texture2D:
	if not _tex.has(name):
		_tex[name] = load("res://textures/%s.png" % name)
	return _tex[name]

static func get_mat(tex: String, tint: Color = Color.WHITE, tiling: float = 1.0, emis: float = 0.0, rim: float = 0.25, gloss: float = 1.0) -> ShaderMaterial:
	var key := "%s|%s|%s|%s|%s|%s" % [tex, tint.to_html(false), tiling, emis, rim, gloss]
	if _cache.has(key):
		return _cache[key]
	if _shader == null:
		_shader = load("res://shaders/nitro_surface.gdshader")
	var m := ShaderMaterial.new()
	m.shader = _shader
	m.set_shader_parameter("tex", texture(tex))
	m.set_shader_parameter("tint", tint)
	m.set_shader_parameter("tiling", tiling)
	m.set_shader_parameter("emis", emis)
	m.set_shader_parameter("rim", rim)
	m.set_shader_parameter("gloss", gloss)
	m.set_shader_parameter("fog_col", fog_col)
	m.set_shader_parameter("fog_dens", fog_dens)
	_cache[key] = m
	return m
