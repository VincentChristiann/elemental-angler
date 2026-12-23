class_name IcePath
extends Node2D
## The Ice Path power: [R] freezes the water under your feet for a while, so you
## can walk out onto the sea. It melts after DURATION and puts you back ashore.

const DURATION := 10.0
const REST := 30.0

var map: IslandMap
var left := 0.0
var rest := 0.0
var last_dry := Vector2.ZERO
var _cells: Dictionary = {}  # Vector2i -> seconds left to show


func _ready() -> void:
	z_index = -1


func active() -> bool:
	return left > 0.0


func start(player: Player) -> bool:
	if active() or rest > 0.0 or player.aboard != null or player.indoors != null:
		return false
	left = DURATION
	last_dry = player.global_position
	map.layer.collision_enabled = false
	Audio.play(&"unlock")
	GameState.notice.emit("The water freezes under your feet. (%d seconds)" % int(DURATION))
	return true


## Ends the path. With a player, one caught out on the water is put back ashore.
func stop(player: Player) -> void:
	if not active():
		return
	left = 0.0
	rest = REST
	map.layer.collision_enabled = true
	if player != null and map.depth_at(player.global_position) >= 0:
		player.global_position = last_dry
		player.snap_camera()
		GameState.notice.emit("The ice melts and you scramble back ashore.")


func tick(player: Player, delta: float) -> void:
	for c: Vector2i in _cells.keys():
		_cells[c] -= delta
		if _cells[c] <= 0.0:
			_cells.erase(c)
			queue_redraw()
	if GameState.modal_open:
		return
	rest = maxf(0.0, rest - delta)
	if Input.is_action_just_pressed("power") and GameState.power_active(&"ice_path") and not player.fishing.blocks_movement():
		if not start(player) and rest > 0.0:
			GameState.notice.emit("Ice Path is resting (%d seconds)." % ceili(rest))
	if not active():
		return
	var inside := map.pixel_rect.grow(-20.0)
	player.global_position = player.global_position.clamp(inside.position, inside.end)
	if map.depth_at(player.global_position) < 0:
		last_dry = player.global_position
	else:
		var at := Vector2i(player.global_position / IslandMap.TILE)
		for off: Vector2i in [Vector2i.ZERO, Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
			if map.depth_at(Vector2(at + off) * IslandMap.TILE + Vector2(8, 8)) >= 0:
				_cells[at + off] = 2.0
		queue_redraw()
	left -= delta
	if left <= 0.0 and not player.fishing.blocks_movement():
		left = 0.001
		stop(player)


func _draw() -> void:
	for c: Vector2i in _cells:
		var a := clampf(float(_cells[c]), 0.0, 1.0)
		var r := Rect2(Vector2(c) * IslandMap.TILE, Vector2(IslandMap.TILE, IslandMap.TILE))
		draw_rect(r, Color(0.72, 0.9, 1.0, 0.85 * a))
		draw_rect(r, Color(1, 1, 1, 0.9 * a), false, 1.0)
		draw_line(r.position + Vector2(3, 4), r.position + Vector2(9, 8), Color(1, 1, 1, 0.8 * a), 1.0)
