class_name Islander
extends Node2D
## One of the townsfolk: strolls the island, or fishes from the shore or a small
## boat. Drawn with the player's sprite in their own colours. [F] robs them.

enum Job { STROLL, SHORE, BOAT }

var id := ""
var who := ""
var job := Job.STROLL
var look: Dictionary = {}
var region_id: StringName
var map: IslandMap
var blocked: Array[Rect2] = []
var facing := Vector2.DOWN
var interact_range := 24.0

var _t := 0.0
var _phase := 0        # fishers: 0 casting, 1 waiting, 2 reeling, 3 showing a catch
var _left := 0.0
var _goal := Vector2.ZERO
var _home := Vector2.ZERO
var _caught: FishData
var _moving := false


func _ready() -> void:
	_home = position
	_goal = position
	_left = randf_range(1.0, 4.0)
	_t = randf() * 10.0
	if job == Job.BOAT:
		_phase = 1
		add_to_group("boat_islander")
	_update_interactable()


func robbed() -> bool:
	return (GameState.town_today()["robbed"] as Array).has(id)


func _update_interactable() -> void:
	var want := job != Job.BOAT and not robbed()
	if want and not is_in_group("islander"):
		add_to_group("interactable")
		add_to_group("islander")
	elif not want and is_in_group("islander"):
		remove_from_group("interactable")
		remove_from_group("islander")


## Busy with a fish on the line, so easier to rob.
func distracted() -> bool:
	return job != Job.STROLL and _phase >= 2


func prompt_text() -> String:
	return "Steal from %s%s" % [who, " (busy with a fish!)" if distracted() else ""]


func interact(_player: Node) -> void:
	GameState.notice.emit(Town.rob(id, who, region_id, distracted(), randf()))
	Audio.play(&"coin")
	_update_interactable()


func _process(delta: float) -> void:
	_t += delta
	_left -= delta
	_update_interactable()
	if job == Job.STROLL:
		_stroll(delta)
	elif _left <= 0.0:
		_next_phase()
	queue_redraw()


func _dry(p: Vector2) -> bool:
	for off: Vector2 in [Vector2(-5, -2), Vector2(5, -2), Vector2(0, 2)]:
		if map.depth_at(p + off) != -1:
			return false
	return not blocked.any(func(r: Rect2) -> bool: return r.has_point(p))


func _stroll(delta: float) -> void:
	_moving = position.distance_to(_goal) > 1.0 and _left <= 0.0
	if _moving:
		var next := position.move_toward(_goal, 26.0 * delta)
		if _dry(next):
			var d := next - position
			facing = Vector2(signf(d.x), 0) if absf(d.x) > absf(d.y) else Vector2(0, signf(d.y))
			position = next
		else:
			_goal = position
	elif _left <= 0.0:  # arrived: stand about, then pick somewhere else
		_left = randf_range(1.5, 5.0)
		for i in 8:
			var p := _home + Vector2.from_angle(randf() * TAU) * randf_range(20.0, 90.0)
			if _dry(p):
				_goal = p
				break


func _next_phase() -> void:
	_phase = (_phase + 1) % 4
	match _phase:
		0:
			_left = 0.9
		1:
			_left = randf_range(5.0, 14.0)
		2:
			_left = randf_range(2.5, 6.0)
		3:
			_left = 1.6
			_caught = Town.random_catch(region_id, rng_now(), Rarity.Type.RARE).fish
	_t = 0.0


func rng_now() -> RandomNumberGenerator:
	var rng := RandomNumberGenerator.new()
	rng.randomize()
	return rng


func _side() -> String:
	return "down" if facing == Vector2.DOWN else "up" if facing == Vector2.UP else "left" if facing == Vector2.LEFT else "right"


func _draw() -> void:
	var ride := Vector2.ZERO
	if job == Job.BOAT:
		ride = Vector2(0, Sea.bob(global_position))
		draw_set_transform(ride, Sea.tilt(global_position))
		var hull := Art.frame("boat_rowboat_%s" % _side(), 0)
		if hull != null:
			draw_texture(hull, -hull.get_size() / 2.0 - Vector2(0, Boat.SPRITE_LIFT[0]))
	_draw_person()
	draw_set_transform(Vector2.ZERO)
	if job != Job.STROLL:
		_draw_line(ride)


func _draw_person() -> void:
	var sprite := "player_default_%s_%s" % ["walk" if _moving else "idle", _side()]
	var index := int(_t * (10.0 if _moving else 5.0))
	if job != Job.STROLL and _phase != 3:
		var act := "reel" if _phase == 2 else "cast"
		var body := "player_default_%s_%s" % [act, _side()]
		if Art.texture(body) != null:
			sprite = body
			index = int(_t * 8.0) if _phase == 2 else mini(int(_t * 9.0), 7) if _phase == 0 else 7
	var tex := SpriteLook.frame(sprite, index, look)
	if tex == null:
		Character.draw(self, look, facing, int(_t * 8.0) % 2 if _moving else 0)
		return
	var size := tex.get_size()
	var feet := size.y - 2.0
	if job == Job.BOAT:  # seated: legs hidden below the waist
		var shown := feet - 9.0
		draw_texture_rect_region(tex, Rect2(-size.x / 2.0, Boat.SEAT[0] - 4.0 - shown, size.x, shown), Rect2(0, 0, size.x, shown))
		return
	draw_circle(Vector2(0, -1), 7.0, Color(0, 0, 0, 0.22))
	draw_texture(tex, Vector2(-size.x / 2.0, -feet))


func _draw_line(ride: Vector2) -> void:
	var hand := Vector2(facing.x * 6.0, -14.0) + ride
	if _phase == 3 and _caught != null:  # holds up the catch
		var icon := Art.texture("fish_%s" % _caught.id)
		if icon != null:
			draw_texture_rect(icon, Rect2(-8, -46, 16, 16), false)
		return
	var tip := hand + facing * 12.0 + Vector2(0, -8)
	draw_line(hand, tip, Color("#6b4423"), 1.0)
	if _phase == 0:
		return
	var reach := 42.0 if _phase == 1 else lerpf(42.0, 20.0, clampf(_t / 4.0, 0.0, 1.0))
	var at := facing * reach + Vector2(0, 2)
	at.y += Sea.bob(global_position + at)
	draw_line(tip, at, Color(1, 1, 1, 0.55), 1.0)
	draw_circle(at, 2.0, Color("#f4f4f8"))
	draw_circle(at + Vector2(0, -1), 1.2, Color("#e8573a"))
	if _phase == 2:
		var splash := Art.frame("effect_bubbles", int(_t * 8.0) % 4)
		if splash != null:
			draw_texture(splash, at - splash.get_size() / 2.0)
