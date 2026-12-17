extends Node2D
## Milestone 1 entry point: builds the Coral Isles map, the player and the HUD.

const PLAYER_SCENE := preload("res://scenes/player.tscn")


func _ready() -> void:
	var map := IslandMap.new()
	add_child(map)

	var player := PLAYER_SCENE.instantiate() as Player
	add_child(player)
	player.global_position = map.spawn_position
	player.set_camera_limits(map.pixel_rect)
	player.camera.reset_smoothing()

	var hud := Hud.new()
	add_child(hud)
	hud.bind(player.fishing)
