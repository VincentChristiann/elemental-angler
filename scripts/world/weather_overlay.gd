class_name WeatherOverlay
extends CanvasLayer
## Screen-space weather: rain and snow streaks, drifting fog and storm flashes.
## Purely visual; the odds effects live in WorldState.

const VIEW := Vector2(480, 270)

var _canvas: Control
var _drops: Array[Vector2] = []
var _flash := 0.0
var _flash_in := 4.0
var _fog_t := 0.0


func _ready() -> void:
	layer = 4
	_canvas = Control.new()
	_canvas.set_anchors_preset(Control.PRESET_FULL_RECT)
	_canvas.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_canvas.draw.connect(_draw_weather)
	add_child(_canvas)
	for i in 90:
		_drops.append(Vector2(randf() * VIEW.x, randf() * VIEW.y))


func _process(delta: float) -> void:
	var w := WorldState.weather
	_fog_t += delta
	var speed := 0.0
	match w:
		&"rain":
			speed = 260.0
		&"storm":
			speed = 360.0
		&"snow":
			speed = 40.0
	if speed > 0.0:
		for i in _drops.size():
			var d := _drops[i]
			d.y += speed * delta
			d.x += (speed * 0.25 if w != &"snow" else sin(_fog_t + i) * 10.0) * delta
			if d.y > VIEW.y:
				d = Vector2(randf() * VIEW.x, -6.0)
			if d.x > VIEW.x:
				d.x -= VIEW.x
			_drops[i] = d
	if w == &"storm":
		_flash_in -= delta
		if _flash_in <= 0.0:
			_flash = 0.0 if Settings.no_flash else 1.0
			_flash_in = randf_range(3.0, 8.0)
	_flash = maxf(0.0, _flash - delta * 3.0)
	_canvas.queue_redraw()


func _draw_weather() -> void:
	match WorldState.weather:
		&"rain", &"storm":
			for d in _drops:
				_canvas.draw_line(d, d + Vector2(-2, 6), Color(0.7, 0.8, 1.0, 0.55), 1.0)
		&"snow":
			for d in _drops:
				_canvas.draw_rect(Rect2(d, Vector2(2, 2)), Color(1, 1, 1, 0.85))
		&"fog":
			for i in 5:
				var x := fposmod(_fog_t * (6.0 + i * 2.0) + i * 130.0, VIEW.x + 200.0) - 100.0
				_canvas.draw_rect(Rect2(x, 20.0 + i * 50.0, 200, 40), Color(0.85, 0.9, 0.95, 0.16))
		&"heat":
			_canvas.draw_rect(Rect2(Vector2.ZERO, VIEW), Color(1.0, 0.55, 0.2, 0.07))
	if _flash > 0.0:
		_canvas.draw_rect(Rect2(Vector2.ZERO, VIEW), Color(1, 1, 1, 0.45 * _flash))
