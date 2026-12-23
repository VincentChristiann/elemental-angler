class_name WeatherOverlay
extends CanvasLayer
## Screen-space weather: rain and snow, drifting fog, and full thunderstorms with
## gusting wind, passing cloud shadows, forked lightning and delayed thunder.
## Purely visual; the odds effects live in WorldState.

const VIEW := Vector2(480, 270)
const MAX_DROPS := 260

var _canvas: Control
var _drops: Array[Vector2] = []
var _depth: Array[float] = []   ## near drops are longer, brighter and faster
var _clouds: Array[Vector2] = []
var _cloud_tex: GradientTexture2D
var _flash := 0.0
var _flash_in := 2.0
var _again := -1.0              ## a second flicker of the same strike
var _bolt: PackedVector2Array
var _forks: Array[PackedVector2Array] = []
var _bolt_t := 0.0
var _thunder_in := -1.0
var _wind := 0.25
var _fog_t := 0.0


func _ready() -> void:
	layer = 4
	_canvas = Control.new()
	_canvas.set_anchors_preset(Control.PRESET_FULL_RECT)
	_canvas.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_canvas.draw.connect(_draw_weather)
	add_child(_canvas)
	for i in MAX_DROPS:
		_drops.append(Vector2(randf() * VIEW.x, randf() * VIEW.y))
		_depth.append(randf_range(0.6, 1.3))
	for i in 5:
		_clouds.append(Vector2(randf() * (VIEW.x + 300.0) - 150.0, randf() * VIEW.y))
	var fade := Gradient.new()
	fade.set_color(0, Color(0.03, 0.04, 0.1, 0.42))
	fade.set_color(1, Color(0.03, 0.04, 0.1, 0.0))
	_cloud_tex = GradientTexture2D.new()
	_cloud_tex.gradient = fade
	_cloud_tex.fill = GradientTexture2D.FILL_RADIAL
	_cloud_tex.fill_from = Vector2(0.5, 0.5)
	_cloud_tex.fill_to = Vector2(1.0, 0.5)


func _drop_count() -> int:
	match WorldState.weather:
		&"storm":
			return MAX_DROPS
		&"rain":
			return 120
		&"snow":
			return 90
	return 0


func _process(delta: float) -> void:
	var w := WorldState.weather
	_fog_t += delta
	var speed: float = {&"rain": 270.0, &"storm": 430.0, &"snow": 40.0}.get(w, 0.0)
	# Gusts: the wind swings and surges in a storm.
	var gust := 0.25
	if w == &"storm":
		gust = 0.62 + sin(_fog_t * 0.9) * 0.22 + sin(_fog_t * 2.7) * 0.1
	_wind = lerpf(_wind, gust, clampf(delta * 2.0, 0.0, 1.0))
	if speed > 0.0:
		for i in _drop_count():
			var d := _drops[i]
			d.y += speed * _depth[i] * delta
			d.x += (speed * _depth[i] * _wind if w != &"snow" else sin(_fog_t + i) * 10.0) * delta
			if d.y > VIEW.y:
				d = Vector2(randf() * VIEW.x, -10.0)
			d.x = fposmod(d.x, VIEW.x)
			_drops[i] = d
	if w == &"storm":
		for i in _clouds.size():
			_clouds[i].x += (30.0 + i * 8.0) * delta
			if _clouds[i].x > VIEW.x + 180.0:
				_clouds[i] = Vector2(-180.0, randf() * VIEW.y)
		_flash_in -= delta
		if _flash_in <= 0.0:
			_strike()
			_flash_in = randf_range(2.5, 6.5)
	if _again > 0.0:
		_again -= delta
		if _again <= 0.0 and not Settings.no_flash:
			_flash = 0.7
	if _thunder_in > 0.0:
		_thunder_in -= delta
		if _thunder_in <= 0.0:
			Audio.play(&"thunder", randf_range(0.8, 1.15))
	_flash = maxf(0.0, _flash - delta * 4.0)
	_bolt_t = maxf(0.0, _bolt_t - delta)
	_canvas.queue_redraw()


## One lightning strike: the bolt and flash now, the thunder a moment later.
func _strike() -> void:
	_thunder_in = randf_range(0.2, 1.4)
	if Settings.no_flash:
		return
	_flash = 1.0
	_again = 0.16 if randf() < 0.6 else -1.0
	_bolt_t = 0.22
	var at := Vector2(randf_range(40, VIEW.x - 40), -4)
	_bolt = PackedVector2Array([at])
	_forks.clear()
	var floor_y := randf_range(VIEW.y * 0.35, VIEW.y * 0.75)
	while at.y < floor_y:
		at += Vector2(randf_range(-14, 14), randf_range(9, 20))
		_bolt.append(at)
		if randf() < 0.22:
			var side := -1.0 if randf() < 0.5 else 1.0
			var tip := at + Vector2(side * randf_range(8, 20), randf_range(8, 16))
			_forks.append(PackedVector2Array([at, tip, tip + Vector2(side * randf_range(4, 14), randf_range(8, 18))]))


func _draw_weather() -> void:
	match WorldState.weather:
		&"rain", &"storm":
			if WorldState.weather == &"storm":
				for c in _clouds:
					_canvas.draw_texture_rect(_cloud_tex, Rect2(c - Vector2(170, 90), Vector2(340, 180)), false)
			for i in _drop_count():
				var d := _drops[i]
				var length := 7.0 * _depth[i] * (1.5 if WorldState.weather == &"storm" else 1.0)
				_canvas.draw_line(d, d + Vector2(_wind, 1.0).normalized() * length,
						Color(0.72, 0.83, 1.0, 0.28 + 0.3 * _depth[i]), 1.0)
		&"snow":
			for i in _drop_count():
				_canvas.draw_rect(Rect2(_drops[i], Vector2(2, 2)), Color(1, 1, 1, 0.85))
		&"fog":
			for i in 5:
				var x := fposmod(_fog_t * (6.0 + i * 2.0) + i * 130.0, VIEW.x + 200.0) - 100.0
				_canvas.draw_rect(Rect2(x, 20.0 + i * 50.0, 200, 40), Color(0.85, 0.9, 0.95, 0.16))
		&"heat":
			_canvas.draw_rect(Rect2(Vector2.ZERO, VIEW), Color(1.0, 0.55, 0.2, 0.07))
	if _flash > 0.0:
		_canvas.draw_rect(Rect2(Vector2.ZERO, VIEW), Color(0.85, 0.9, 1.0, 0.5 * _flash))
	if _bolt_t > 0.0 and _bolt.size() > 1:
		_canvas.draw_polyline(_bolt, Color(0.55, 0.65, 1.0, 0.45), 5.0)
		_canvas.draw_polyline(_bolt, Color(1, 1, 0.95), 2.0)
		for f in _forks:
			_canvas.draw_polyline(f, Color(0.92, 0.94, 1.0, 0.9), 1.0)
