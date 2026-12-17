class_name Player
extends CharacterBody2D
## Top-down player: 4-direction movement, placeholder sprite (16x24, origin at feet).

const SPEED := 70.0
const CAMERA_OFFSET := Vector2(0, -12)  # aim at the player's torso, not the feet
const CAMERA_SPEED := 8.0
## Longest frame time the camera smoothing will use. Godot's built-in smoothing
## goes unstable after a frame longer than ~0.25 s (a window drag, a hitch) and
## can throw the camera off the map for good; this follow can't.
const CAMERA_MAX_DELTA := 0.1

var facing := Vector2.DOWN
## Nearest node in group "interactable" within its interact_range (or null).
var current_interactable: Node2D
var _walk_t := 0.0
var _moving := false
var _shake_t := 0.0
var _shake_len := 0.0
var _shake_amp := 0.0
var _shake_rng := RandomNumberGenerator.new()  # own RNG: keeps seeded tests deterministic

@onready var fishing: FishingController = $FishingController
@onready var camera: Camera2D = $Camera2D


func _ready() -> void:
	add_to_group("player")


func _physics_process(delta: float) -> void:
	var dir := Vector2.ZERO
	if not fishing.blocks_movement() and not GameState.modal_open:
		dir = Input.get_vector("move_left", "move_right", "move_up", "move_down")
	velocity = dir * SPEED
	_moving = dir != Vector2.ZERO
	if _moving:
		if absf(dir.x) > absf(dir.y):
			facing = Vector2(signf(dir.x), 0.0)
		else:
			facing = Vector2(0.0, signf(dir.y))
		_walk_t += delta
	move_and_slide()
	_update_interactable()
	if Input.is_action_just_pressed("interact") and current_interactable != null \
			and not fishing.blocks_movement() and not fishing.input_locked and not GameState.modal_open:
		current_interactable.call("interact", self)
	queue_redraw()


func _update_interactable() -> void:
	current_interactable = null
	var best := INF
	for n: Node2D in get_tree().get_nodes_in_group("interactable"):
		var d := global_position.distance_to(n.global_position)
		if d <= float(n.get("interact_range")) and d < best:
			best = d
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
	var outline := Color("#1b1b2f")
	var skin := Color("#f0c8a0")
	var shirt := Color("#e8573a")
	var pants := Color("#3a4470")
	var hat := Color("#e8d08a")
	var step := int(_walk_t * 8.0) % 2 if _moving else 0

	draw_circle(Vector2(0, -1), 6.0, Color(0, 0, 0, 0.25))
	# Legs
	draw_rect(Rect2(-4, -7, 3, 7 - step), pants)
	draw_rect(Rect2(1, -7, 3, 6 + step), pants)
	# Body
	draw_rect(Rect2(-5, -16, 10, 10), shirt)
	draw_rect(Rect2(-5, -16, 10, 10), outline, false, 1.0)
	# Head
	draw_rect(Rect2(-4, -24, 8, 8), skin)
	draw_rect(Rect2(-4, -24, 8, 8), outline, false, 1.0)
	# Straw hat
	draw_rect(Rect2(-6, -25, 12, 3), hat)
	draw_rect(Rect2(-4, -28, 8, 3), hat)
	# Face
	if facing == Vector2.DOWN:
		draw_rect(Rect2(-2, -20, 1, 2), outline)
		draw_rect(Rect2(1, -20, 1, 2), outline)
	elif facing.x != 0.0:
		draw_rect(Rect2(facing.x * 2.0 - 0.5, -20, 1, 2), outline)
