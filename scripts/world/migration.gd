class_name Migration
extends Node2D
## A school of migrating fish heading out to sea. Row (or walk the ice) into it
## to follow it and discover a new region.

const WAIT := Vector2(90.0, 200.0)  # seconds between schools
const LASTS := 60.0
const REACH := 34.0

var map: IslandMap
var player: Player
var running := false
var _in := 0.0
var _age := 0.0
var _heading := Vector2.RIGHT


func _ready() -> void:
	z_index = -1
	_in = randf_range(WAIT.x, WAIT.y)
	visible = false


## Starts a school in open water (false if there is nowhere to go).
func begin() -> bool:
	for i in 80:
		var a := randf() * TAU
		var at := map.pixel_rect.get_center() + Vector2.from_angle(a) * randf_range(190.0, 260.0)
		if not map.pixel_rect.grow(-48.0).has_point(at) or map.depth_at(at) != 1:
			continue
		position = at
		_heading = Vector2.from_angle(a).orthogonal()
		running = true
		visible = true
		_age = 0.0
		GameState.notice.emit("A great school of fish is migrating past. Row into it to follow!")
		return true
	return false


func end() -> void:
	running = false
	visible = false
	_in = randf_range(WAIT.x, WAIT.y)


func _process(delta: float) -> void:
	if GameState.modal_open:
		return
	if not running:
		if WorldState.discovery_enabled and not GameState.undiscovered_regions().is_empty():
			_in -= delta
			if _in <= 0.0 and not begin():
				_in = 10.0
		return
	_age += delta
	var next := position + _heading * 9.0 * delta
	if map.depth_at(next) == 1 and map.pixel_rect.grow(-32.0).has_point(next):
		position = next
	else:
		_heading = _heading.rotated(PI * 0.5)
	queue_redraw()
	var on_water := player.aboard != null or map.depth_at(player.global_position) >= 0
	if on_water and player.indoors == null and player.global_position.distance_to(position) <= REACH:
		end()
		WorldState.follow_migration()
	elif _age >= LASTS:
		end()


func _draw() -> void:
	var side := _heading.orthogonal()
	for i in 13:  # a wedge of dark shapes with silver flashes
		var row := (i + 1) / 2
		var wing := -1.0 if i % 2 == 0 else 1.0
		var at := -_heading * row * 7.0 + side * wing * row * 6.0 + side * sin(_age * 4.0 + i) * 2.0
		draw_line(at - _heading * 5.0, at + _heading * 5.0, Color(0.04, 0.07, 0.2, 0.95), 5.0)
		draw_line(at - _heading * 8.0 - side * 2.0, at - _heading * 5.0, Color(0.04, 0.07, 0.2, 0.95), 2.0)
		draw_line(at - _heading * 8.0 + side * 2.0, at - _heading * 5.0, Color(0.04, 0.07, 0.2, 0.95), 2.0)
		if fmod(_age * 2.0 + i * 0.37, 2.0) < 0.3:
			draw_line(at - _heading * 2.0, at + _heading * 2.0, Color(0.9, 0.97, 1.0, 1.0), 2.0)
	draw_arc(Vector2.ZERO, REACH, 0.0, TAU, 24, Color(1, 1, 1, 0.45 + 0.25 * sin(_age * 3.0)), 2.0)
