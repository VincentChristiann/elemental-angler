class_name Player
extends CharacterBody2D
## Top-down player: 4-direction movement, placeholder sprite (16x24, origin at feet).

const SPEED := 70.0
const ROW_SPEED := 60.0  # times the boat's own speed
## How far from the boat you can step off onto land or the dock.
const LANDING_REACH := 40.0
const CAMERA_OFFSET := Vector2(0, -12)  # aim at the player's torso, not the feet
const CAMERA_SPEED := 8.0
## Longest frame time the camera smoothing will use. Godot's built-in smoothing
## goes unstable after a frame longer than ~0.25 s (a window drag, a hitch) and
## can throw the camera off the map for good; this follow can't.
const CAMERA_MAX_DELTA := 0.1

var facing := Vector2.DOWN
## Nearest node in group "interactable" within its interact_range (or null).
var current_interactable: Node2D
## The boat you are sitting in (null on foot). The player node is then the boat.
var aboard: Boat
var ice: IcePath  # this island's frozen trail (set by main)
## The room you are in (null outdoors), and where you stood when you went in.
var indoors: Node2D
var outside_position := Vector2.ZERO
var _walk_t := 0.0
var _moving := false
var _shake_t := 0.0
var _shake_len := 0.0
var _shake_amp := 0.0
var _shake_rng := RandomNumberGenerator.new()  # own RNG: keeps seeded tests deterministic

@onready var fishing: FishingController = $FishingController
@onready var camera: Camera2D = $Camera2D


const RUN := 1.6  ## holding Shift on foot: the islands are big
const ROW_HARD := 1.35  ## the same, pulling hard on the oars

var _warned := -10000  ## when the sea last told you to turn back


func _ready() -> void:
	add_to_group("player")


func _physics_process(delta: float) -> void:
	var dir := Vector2.ZERO
	if not fishing.blocks_movement() and not GameState.modal_open:
		dir = Input.get_vector("move_left", "move_right", "move_up", "move_down")
	var pace := SPEED * (RUN if Input.is_action_pressed("run") else 1.0) if aboard == null \
			else ROW_SPEED * GameState.boat.speed * Sea.row_mult() * (ROW_HARD if Input.is_action_pressed("run") else 1.0)
	velocity = dir * pace * Needs.move_mult()
	_moving = dir != Vector2.ZERO
	if _moving:
		if absf(dir.x) > absf(dir.y):
			facing = Vector2(signf(dir.x), 0.0)
		else:
			facing = Vector2(0.0, signf(dir.y))
		_walk_t += delta
	if aboard == null:
		move_and_slide()
	else:
		# A storm shoves the boat about, except while you fish or read a menu.
		var shove := Vector2.ZERO if fishing.blocks_movement() or GameState.modal_open else Sea.drift()
		_row((velocity + shove) * delta)
	if ice != null:
		ice.tick(self, delta)
	_update_interactable()
	if Input.is_action_just_pressed("interact") \
			and not fishing.blocks_movement() and not GameState.modal_open \
			and (indoors != null or not fishing.input_locked):  # indoors only casting is locked
		if aboard != null:
			_interact_aboard()
		elif current_interactable != null:
			current_interactable.call("interact", self)
	queue_redraw()


## What [F] would do right now ("" = nothing), for the prompt bar.
func interact_prompt() -> String:
	if aboard != null:
		var market := _market_alongside()
		if market != null:
			return market.prompt_text()
		var mark := _fisher_alongside()
		if mark != null:
			return mark.prompt_text()
		var find := _find_alongside()
		if find != null:
			return find.prompt_text()
		return "Get off" if landing_spot() != Vector2.INF else "Sail to another region"
	if current_interactable != null:
		return str(current_interactable.call("prompt_text"))
	return ""


func board(boat: Boat, quietly := false) -> void:
	if ice != null:
		ice.stop(null)
	aboard = boat
	facing = boat.heading
	boat.visible = false
	global_position = boat.global_position
	current_interactable = null
	if not quietly:
		GameState.notice.emit("Aboard. Row with the movement keys, cast with [Space].")


## Steps off the boat; the boat stays where it is. `to` is a point on land.
func disembark(to: Vector2) -> void:
	var boat := leave_boat()
	boat.global_position = global_position
	boat.heading = facing
	global_position = to


## Drops the boating state without moving anyone (also used when changing region).
func leave_boat() -> Boat:
	var boat := aboard
	aboard = null
	if is_instance_valid(boat):
		boat.visible = true
	return boat


## A fishing islander's boat you have rowed up to (and not yet robbed).
func _fisher_alongside() -> Islander:
	for n: Node in get_tree().get_nodes_in_group("boat_islander"):
		var other := n as Islander
		if not other.is_queued_for_deletion() and not other.robbed() \
				and global_position.distance_to(other.global_position) <= 46.0:
			return other
	return null


## The market boat, when you have rowed up beside it.
func _market_alongside() -> MarketBoat:
	for m: Node in get_tree().get_nodes_in_group("market_boat"):
		var market := m as MarketBoat
		if not market.is_queued_for_deletion() and global_position.distance_to(market.global_position) <= MarketBoat.ROW_REACH:
			return market
	return null


## Where a save should put you: never inside a room.
func save_position() -> Vector2:
	if ice != null and ice.active():
		return ice.last_dry  # never save someone standing on water
	return outside_position if indoors != null else global_position


## Wreckage floating within reach of the boat.
func _find_alongside() -> Forage:
	for n: Node in get_tree().get_nodes_in_group("sea_find"):
		var find := n as Forage
		if not find.is_queued_for_deletion() and global_position.distance_to(find.global_position) <= find.interact_range:
			return find
	return null


func _interact_aboard() -> void:
	var find := _find_alongside()
	if find != null:
		find.interact(self)
		return
	var mark := _fisher_alongside()
	if _market_alongside() == null and mark != null:
		mark.interact(self)
		return
	var market := _market_alongside()
	if market != null:
		market.interact(self)
		return
	var land := landing_spot()
	if land != Vector2.INF:
		disembark(land)
	else:
		GameState.travel_opened.emit(aboard)


func _map() -> IslandMap:
	for m: Node in get_tree().get_nodes_in_group("island_map"):
		if not m.is_queued_for_deletion():
			return m as IslandMap
	return null


## Is there room for the hull with its centre at `p`?
func can_float(p: Vector2) -> bool:
	var map := _map()
	if map == null or SeaChart.blocker(p) != "":
		return false
	var h: Vector2 = Boat.HULL[Boat.tier()]
	for off: Vector2 in [Vector2.ZERO, Vector2(-h.x, 0), Vector2(h.x, 0), Vector2(0, -h.y), Vector2(0, h.y)]:
		if map.depth_at(p + off) < 0:
			return false
		for m: Node in get_tree().get_nodes_in_group("market_boat"):
			if not m.is_queued_for_deletion() and (m as MarketBoat).blocks(p + off):
				return false
	return true


func _row(step: Vector2) -> void:
	# One axis at a time, so the boat slides along a shore instead of sticking.
	for part: Vector2 in [Vector2(step.x, 0), Vector2(0, step.y)]:
		if part == Vector2.ZERO:
			continue
		if can_float(global_position + part):
			global_position += part
		else:
			var why := SeaChart.blocker(global_position + part)
			if why != "" and Time.get_ticks_msec() > _warned + 4000:
				_warned = Time.get_ticks_msec()
				GameState.notice.emit(why)


## The nearest place to stand within reach of the boat (Vector2.INF = open water).
func landing_spot() -> Vector2:
	var map := _map()
	if map == null:
		return Vector2.INF
	for r in range(8, int(LANDING_REACH) + 1, 4):
		for i in 16:
			var p := global_position + Vector2.from_angle(TAU * float(i) / 16.0 - PI / 2.0) * float(r)
			var free := true
			for off: Vector2 in [Vector2(-5, -6), Vector2(5, -6), Vector2(-5, 1), Vector2(5, 1)]:
				if map.depth_at(p + off) != -1:
					free = false
			for prop: Node in get_tree().get_nodes_in_group("solid_prop"):
				if (prop as Prop).blocks(p):
					free = false
			if free:
				return p
	return Vector2.INF


func _update_interactable() -> void:
	current_interactable = null
	if aboard != null:
		return
	var best := INF
	var best_rank := -1
	for n: Node2D in get_tree().get_nodes_in_group("interactable"):
		var d := global_position.distance_to(n.global_position)
		if d > float(n.get("interact_range")):
			continue
		# A thief comes first and townsfolk last, so doors aren't hijacked.
		var rank := 2 if n.is_in_group("thief") else 0 if n.is_in_group("islander") else 1
		if rank > best_rank or (rank == best_rank and d < best):
			best = d
			best_rank = rank
			current_interactable = n


func _process(delta: float) -> void:
	var target := global_position + CAMERA_OFFSET
	var t := 1.0 - exp(-CAMERA_SPEED * minf(delta, CAMERA_MAX_DELTA))
	camera.global_position = camera.global_position.lerp(target, t)
	if _shake_t > 0.0:
		_shake_t = maxf(0.0, _shake_t - delta)
		var k := _shake_amp * _shake_t / _shake_len
		camera.offset = Vector2(_shake_rng.randf_range(-1.0, 1.0), _shake_rng.randf_range(-1.0, 1.0)) * k
	elif camera.offset != Vector2.ZERO:
		camera.offset = Vector2.ZERO


## Screen shake: `amount` pixels at the start, fading out over `seconds`.
func shake(amount: float, seconds: float) -> void:
	_shake_amp = maxf(amount, _shake_amp * (_shake_t / maxf(_shake_len, 0.001)))
	_shake_len = seconds
	_shake_t = seconds


## Jump the camera straight to the player (after a teleport or region change).
func snap_camera() -> void:
	camera.global_position = global_position + CAMERA_OFFSET


func set_camera_limits(rect: Rect2) -> void:
	camera.limit_left = int(rect.position.x)
	camera.limit_top = int(rect.position.y)
	camera.limit_right = int(rect.end.x)
	camera.limit_bottom = int(rect.end.y)


func _draw() -> void:
	var ride := Vector2.ZERO
	if aboard != null:  # boat and sailor ride the swell together
		ride = Vector2(0, Sea.bob(global_position))
		draw_set_transform(ride, Sea.tilt(global_position))
		Boat.paint(self, facing, _moving)
	var sprite := _sprite_frame()
	if sprite != null:
		_draw_sprite(sprite)
		draw_set_transform(Vector2.ZERO)
		return
	var look: Dictionary = GameState.character if GameState.has_character() else Character.default_character()
	var step := int(_walk_t * 8.0) % 2 if _moving else 0
	if aboard == null:
		Character.draw(self, look, facing, step)
		return
	draw_set_transform(ride + Vector2(0, Boat.SEAT[Boat.tier()]), Sea.tilt(global_position))
	Character.draw(self, look, facing, 0, true)
	draw_set_transform(Vector2.ZERO)


## The player sprite for this moment (null = draw the code-drawn character).
## Its colours follow the created character (see SpriteLook).
func _sprite_frame() -> Texture2D:
	var side := "down" if facing == Vector2.DOWN else "up" if facing == Vector2.UP else "left" if facing == Vector2.LEFT else "right"
	var act: Array = fishing.pose()
	if not act.is_empty() and aboard == null:
		var body := "player_default_%s_%s" % [act[0], side]
		if Art.texture(body) != null:  # no art for this direction: keep standing
			return SpriteLook.frame(body, act[1], _look())
	var walking := _moving and aboard == null  # you sit still while the boat moves
	var sprite := "player_default_%s_%s" % ["walk" if walking else "idle", side]
	var t := _walk_t * 10.0 if walking else Time.get_ticks_msec() / 200.0
	return SpriteLook.frame(sprite, int(t), _look())


func _look() -> Dictionary:
	return GameState.character if GameState.has_character() else Character.default_character()


func _draw_sprite(sprite: Texture2D) -> void:
	var size := sprite.get_size()
	var feet := size.y - 2.0  # every frame has its feet 2 px above the bottom
	if aboard == null:
		draw_circle(Vector2(0, -1), 7.0, Color(0, 0, 0, 0.25))
		draw_texture(sprite, Vector2(-size.x / 2.0, -feet))
		return
	# Seated: the legs are hidden below the waist, which rests on the seat.
	var shown := feet - 9.0
	var seat: float = Boat.SEAT[Boat.tier()] - 4.0
	draw_texture_rect_region(sprite, Rect2(-size.x / 2.0, seat - shown, size.x, shown), Rect2(0, 0, size.x, shown))
