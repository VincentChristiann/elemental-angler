class_name Thief
extends Node2D
## Creeps up on you, snatches a fish or some coins, and runs. Press [F] near
## them before the snatch to scare them off, or after it to take your things back.

const SNEAK := 46.0
const FLEE := 58.0          # you walk at 70, so you can run them down
const GRAB_RANGE := 12.0
const ESCAPE_AFTER := 11.0
const COIN_SHARE := 0.1
const COIN_MAX := 150

var map: IslandMap
var player: Player
var blocked: Array[Rect2] = []
var look := {"skin": 3, "hair_color": 0, "outfit": 4, "hat": 3}
var interact_range := 30.0
var fleeing := false
var loot_fish: CatchRecord
var loot_coins := 0

var _facing := Vector2.DOWN
var _t := 0.0
var _flee_t := 0.0
var _grid: AStarGrid2D   # a way round the sea and solid things
var _path: PackedVector2Array
var _repath := 0.0


func _ready() -> void:
	add_to_group("interactable")
	add_to_group("thief")
	_grid = AStarGrid2D.new()
	_grid.region = Rect2i(Vector2i.ZERO, IslandMap.MAP_SIZE)
	_grid.cell_size = Vector2(IslandMap.TILE, IslandMap.TILE)
	_grid.offset = _grid.cell_size / 2.0
	_grid.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
	_grid.update()
	for y in IslandMap.MAP_SIZE.y:
		for x in IslandMap.MAP_SIZE.x:
			if map.depth_at(_grid.get_point_position(Vector2i(x, y))) != -1:
				_grid.set_point_solid(Vector2i(x, y))
	for r in blocked:
		var from := Vector2i((r.position / IslandMap.TILE - Vector2(0.5, 0.5)).ceil())
		var to := Vector2i((r.end / IslandMap.TILE - Vector2(0.5, 0.5)).floor())
		if to.x >= from.x and to.y >= from.y:
			_grid.fill_solid_region(Rect2i(from, to - from + Vector2i.ONE))
	GameState.notice.emit("A thief is creeping up on you! Press [F] near them.")
	Audio.play(&"warn")


func prompt_text() -> String:
	return "Take your things back" if fleeing else "Chase off the thief"


func interact(_player: Node) -> void:
	if fleeing:
		if loot_fish != null:
			Inventory.add_record(loot_fish)
			GameState.notice.emit("You grab your %s back!" % loot_fish.title())
		else:
			GameState.gold += loot_coins
			GameState.notice.emit("You get your %d coins back!" % loot_coins)
		loot_fish = null
		loot_coins = 0
	else:
		GameState.notice.emit("The thief bolts, empty-handed.")
	Audio.play(&"coin")
	queue_free()


## Takes the most valuable fish you carry, or failing that some coins.
func snatch() -> void:
	var best: CatchRecord = null
	for r in Inventory.catches:
		if r.shop_key == "" and (best == null or r.base_value() > best.base_value()):
			best = r
	if best != null:
		loot_fish = best
		Inventory.remove_catch(best)
		GameState.notice.emit("They snatched your %s! Run them down!" % best.title())
	else:
		loot_coins = mini(COIN_MAX, int(GameState.gold * COIN_SHARE))
		GameState.gold -= loot_coins
		GameState.notice.emit("They took %d coins! Run them down!" % loot_coins)
	fleeing = true
	Audio.play(&"error")


func _dry(p: Vector2) -> bool:
	return map.depth_at(p) == -1 and not blocked.any(func(r: Rect2) -> bool: return r.has_point(p))


## Walks the shortest dry route towards the player.
func _approach(delta: float) -> void:
	_repath -= delta
	if _repath <= 0.0:
		_repath = 0.4
		var from := Vector2i(position / IslandMap.TILE)
		var goal := Vector2i(player.global_position / IslandMap.TILE)
		_path = _grid.get_point_path(from, goal, true)
		if _path.size() > 1:
			_path.remove_at(0)  # the cell we are already in
	var target := player.global_position
	while not _path.is_empty() and position.distance_to(_path[0]) < 3.0:
		_path.remove_at(0)
	if _path.size() > 1:
		target = _path[0]
	var d := target - position
	if d.length() > 0.5:
		position = position.move_toward(target, SNEAK * delta)
		_facing = Vector2(signf(d.x), 0) if absf(d.x) > absf(d.y) else Vector2(0, signf(d.y))


## One step towards `from.angle()`, sliding round whatever is in the way.
func _go(from: Vector2, speed: float, delta: float) -> void:
	for turn: float in [0.0, 0.7, -0.7, 1.4, -1.4, 2.2, -2.2]:
		var d := from.rotated(turn)
		if _dry(position + d * 8.0):
			position += d * speed * delta
			_facing = Vector2(signf(d.x), 0) if absf(d.x) > absf(d.y) else Vector2(0, signf(d.y))
			return


func _process(delta: float) -> void:
	_t += delta
	queue_redraw()
	if GameState.modal_open:
		return
	if player.indoors != null or player.aboard != null:
		if fleeing:
			GameState.notice.emit("The thief got away.")
		queue_free()
		return
	if player.fishing.blocks_movement() and not fleeing:
		return  # they wait: you could not react with a line out
	var to := player.global_position - position
	if fleeing:
		_flee_t += delta
		_go(-to.normalized(), FLEE, delta)
		if _flee_t >= ESCAPE_AFTER:
			GameState.notice.emit("The thief got away with it.")
			queue_free()
		return
	_approach(delta)
	if to.length() <= GRAB_RANGE:
		snatch()
	elif _t > 25.0:
		queue_free()  # could not reach you


func _draw() -> void:
	var side := "down" if _facing == Vector2.DOWN else "up" if _facing == Vector2.UP else "left" if _facing == Vector2.LEFT else "right"
	var tex := SpriteLook.frame("player_default_walk_%s" % side, int(_t * 10.0), look)
	if tex != null:
		draw_circle(Vector2(0, -1), 7.0, Color(0, 0, 0, 0.3))
		draw_texture(tex, Vector2(-tex.get_width() / 2.0, -tex.get_height() + 2.0))
	else:
		Character.draw(self, look, _facing, int(_t * 8.0) % 2)
	# A red mark so you can spot them.
	var y := -44.0 + sin(_t * 8.0)
	draw_rect(Rect2(-2, y, 4, 7), Color("#1b1b2f"))
	draw_rect(Rect2(-1, y + 1, 2, 3), Color("#ff5a4a"))
	draw_rect(Rect2(-1, y + 5, 2, 1), Color("#ff5a4a"))
