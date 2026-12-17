extends Node2D
## Entry point: builds the Coral Isles map, shop plot, player, day/night tint and HUD.

const PLAYER_SCENE := preload("res://scenes/player.tscn")

var _tint: CanvasModulate
var _tint_gradient := Gradient.new()


func _ready() -> void:
	y_sort_enabled = true  # the player walks behind the shop building

	var map := IslandMap.new()
	map.z_index = -1
	add_child(map)

	var shop := Shop.new()
	shop.position = map.shop_position
	add_child(shop)

	var player := PLAYER_SCENE.instantiate() as Player
	add_child(player)
	player.global_position = map.spawn_position
	player.set_camera_limits(map.pixel_rect)
	player.camera.reset_smoothing()

	var hud := Hud.new()
	add_child(hud)
	hud.bind(player)

	# Day/night tint keyed by hour of day (stops while a menu is open).
	_tint_gradient.offsets = PackedFloat32Array([0.0, 0.2, 0.3, 0.4, 0.7, 0.8, 0.88, 1.0])
	_tint_gradient.colors = PackedColorArray([
		Color(0.45, 0.5, 0.78), Color(0.5, 0.55, 0.8), Color(1.0, 0.88, 0.78), Color.WHITE,
		Color.WHITE, Color(1.0, 0.76, 0.6), Color(0.5, 0.5, 0.75), Color(0.45, 0.5, 0.78)])
	_tint = CanvasModulate.new()
	add_child(_tint)


func _process(_delta: float) -> void:
	_tint.color = _tint_gradient.sample(GameState.time_of_day)
