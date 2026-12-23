class_name Sea
extends Node2D
## The living sea around an island: draws the wave shader over the water tiles,
## throws spray on the shore in storms, and tells floating things how to ride
## the swell (Sea.bob / Sea.tilt). Purely visual.

## Weather -> [sea roughness, rain on the water].
const STATES := {
	&"clear": [0.28, 0.0], &"heat": [0.16, 0.0], &"fog": [0.12, 0.0],
	&"snow": [0.38, 0.0], &"rain": [0.55, 0.55], &"storm": [1.0, 1.0],
}
## Rowing in a thunderstorm, by boat tier (rowboat .. galleon): speed kept, and
## how hard the wind shoves the hull, in pixels a second.
const STORM_ROW: Array[float] = [0.6, 0.7, 0.8, 0.9]
const STORM_DRIFT: Array[float] = [16.0, 12.0, 8.0, 4.0]
const SHADER := preload("res://scripts/world/sea.gdshader")

## Current roughness and wave time, eased towards the weather.
static var rough := 0.28
static var phase := 0.0

var map: IslandMap
var _rain := 0.0
var _mat: ShaderMaterial
var _spray: Node2D
var _shore: Array[Vector2] = []  ## water points next to land
var _bursts: Array = []          ## [position, age]
var _next_burst := 0.0


static func storming() -> bool:
	return WorldState.weather == &"storm"


static func row_mult() -> float:
	return STORM_ROW[Boat.tier()] if storming() else 1.0


## The storm wind pushes south-east, the way the waves run, in surging gusts.
static func drift() -> Vector2:
	if not storming():
		return Vector2.ZERO
	var gust := 0.7 + 0.5 * maxf(0.0, sin(phase * 1.3)) + 0.2 * sin(phase * 3.1)
	return Vector2(0.8, 0.6) * STORM_DRIFT[Boat.tier()] * gust


## Pixels a floating thing at `at` is lifted or dropped right now.
static func bob(at: Vector2) -> float:
	var h := sin(at.x * 0.035 + at.y * 0.105 - phase * 2.1) * 0.7 + sin(at.y * 0.07 - at.x * 0.06 - phase * 1.5) * 0.3
	return h * (0.8 + rough * rough * 3.6)


## How far a hull leans (radians).
static func tilt(at: Vector2) -> float:
	return cos(at.x * 0.035 + at.y * 0.105 - phase * 2.1) * (0.02 + rough * rough * 0.13)


func _ready() -> void:
	z_index = -1  # over the sea tiles, under everything afloat
	var start: Array = STATES.get(WorldState.weather, STATES[&"clear"])
	rough = start[0]
	_rain = start[1]
	_mat = ShaderMaterial.new()
	_mat.shader = SHADER
	_mat.set_shader_parameter("mask", ImageTexture.create_from_image(_make_mask()))
	_mat.set_shader_parameter("map_size", map.pixel_rect.size)
	material = _mat
	WorldState.weather_changed.connect(_on_weather_changed)
	_spray = Node2D.new()
	_spray.draw.connect(_draw_spray)
	add_child(_spray)


func _on_weather_changed(id: StringName) -> void:
	if id == &"storm":
		GameState.notice.emit("A storm is rising! Rowing is harder and fish fight harder.")


func _draw() -> void:
	draw_rect(map.pixel_rect.grow(6000.0), Color.WHITE)  # the open sea too


## One pixel per tile: red = open water, green = tiles to the nearest land.
func _make_mask() -> Image:
	var size := IslandMap.MAP_SIZE
	var dist := {}
	var queue: Array[Vector2i] = []
	for y in size.y:
		for x in size.x:
			var c := Vector2i(x, y)
			if map.tile_at(c) in [IslandMap.Tile.SAND, IslandMap.Tile.GRASS]:
				dist[c] = 0.0
				queue.append(c)
	var head := 0
	while head < queue.size():
		var c := queue[head]
		head += 1
		for d: Vector2i in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
			var n := c + d
			if n.x >= 0 and n.y >= 0 and n.x < size.x and n.y < size.y and not dist.has(n) and dist[c] < 6.0:
				dist[n] = dist[c] + 1.0
				queue.append(n)
	var img := Image.create(size.x, size.y, false, Image.FORMAT_RGBA8)
	for y in size.y:
		for x in size.x:
			var c := Vector2i(x, y)
			var wet := map.tile_at(c) in [IslandMap.Tile.DEEP, IslandMap.Tile.SHALLOW]
			img.set_pixel(x, y, Color(1.0 if wet else 0.0, float(dist.get(c, 6.0)) / 6.0, 0.0))
			if wet and dist.get(c, 6.0) == 1.0:
				_shore.append(Vector2(c * IslandMap.TILE) + Vector2(8, 8))
	return img


func _process(delta: float) -> void:
	var want: Array = STATES.get(WorldState.weather, STATES[&"clear"])
	rough = move_toward(rough, want[0], delta * 0.25)  # a storm builds over a few seconds
	_rain = move_toward(_rain, want[1], delta * 0.4)
	phase += delta * (0.55 + rough * 1.1)
	_mat.set_shader_parameter("rough", rough)
	_mat.set_shader_parameter("phase", phase)
	_mat.set_shader_parameter("rain", _rain)
	# Waves break on the shore.
	_next_burst -= delta
	if rough > 0.7 and _next_burst <= 0.0 and not _shore.is_empty():
		_bursts.append([_shore.pick_random() + Vector2(randf_range(-5, 5), randf_range(-3, 3)), 0.0])
		_next_burst = randf_range(0.04, 0.16)
	for b: Array in _bursts:
		b[1] += delta
	_bursts = _bursts.filter(func(b: Array) -> bool: return b[1] < 0.45)
	_spray.queue_redraw()


func _draw_spray() -> void:
	for b: Array in _bursts:
		var tex := Art.frame("effect_splash", int(float(b[1]) / 0.45 * 4.0))
		if tex != null:
			_spray.draw_texture(tex, (b[0] as Vector2) - Vector2(tex.get_width() / 2.0, tex.get_height() - 8.0),
					Color(1, 1, 1, 0.9))
		else:
			_spray.draw_arc(b[0], 2.0 + float(b[1]) * 16.0, PI, TAU, 8, Color(1, 1, 1, 0.7), 1.0)
