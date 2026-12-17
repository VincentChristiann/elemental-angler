extends Node
## Drives the real UI: build shop -> open menu -> auction a fish -> result.
##   godot --headless res://tests/ui_test.tscn
## Set env UI_TEST_SHOTS=dir to save screenshots (needs a rendering display).

var _fails := 0


func _check(ok: bool, what: String) -> void:
	print(("PASS  " if ok else "FAIL  ") + what)
	if not ok:
		_fails += 1


func _frames(n: int) -> void:
	for i in n:
		await get_tree().process_frame


func _shot(name: String) -> void:
	var dir := OS.get_environment("UI_TEST_SHOTS")
	if dir == "":
		return
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("%s/%s.png" % [dir, name])


func _find(node: Node, type: String) -> Array[Node]:
	var out: Array[Node] = []
	for c in node.get_children():
		if c.get_class() == type or (c.get_script() != null and c.get_script().get_global_name() == type):
			out.append(c)
		out.append_array(_find(c, type))
	return out


func _ready() -> void:
	seed(7)
	var main := (load("res://scenes/main.tscn") as PackedScene).instantiate()
	add_child(main)
	await _frames(3)
	var player := main.get_node("Player") as Player
	var shop: Shop
	for n in get_tree().get_nodes_in_group("interactable"):
		shop = n as Shop
	var map := get_tree().get_first_node_in_group("island_map") as IslandMap
	_check(map.depth_at(shop.global_position) == -1, "shop plot is on land")

	# Stand south of the sign and build.
	player.global_position = shop.global_position + Vector2(0, 14)
	await _frames(3)
	_check(player.current_interactable == shop, "player detects the shop plot")
	await _shot("1_plot")
	Input.action_press("interact")
	await _frames(3)
	Input.action_release("interact")
	await _frames(2)
	_check(shop.is_built() and GameState.gold == 0, "pressing [F] builds the shop for 300")
	await _shot("2_built")

	# Building blocks the player.
	player.global_position = shop.global_position + Vector2(0, 14)
	Input.action_press("move_up")
	await _frames(90)
	Input.action_release("move_up")
	_check(player.global_position.y > shop.global_position.y - 1.0, "player cannot walk through the shop")

	# Catch a few fish, open the menu.
	for id in [&"pearl_octopus", &"tidecaller_turtle", &"ripple_guppy"]:
		GameState.fish_caught.emit(FishDatabase.get_by_id(id))
	player.global_position = shop.global_position + Vector2(0, 14)
	await _frames(3)
	Input.action_press("interact")
	await _frames(3)
	Input.action_release("interact")
	await _frames(3)
	var menu := _find(main, "ShopMenu")[0] as ShopMenu
	_check(menu.visible and GameState.modal_open, "menu opens and freezes the world")
	var clock := GameState.time_of_day
	await _frames(30)
	_check(GameState.time_of_day == clock, "day clock stops while menu is open")
	var items := _find(menu, "ItemList")[0] as ItemList
	_check(items.item_count == 3, "menu lists the 3 catches")
	await _shot("3_list")

	# Start an auction through the real button.
	items.select(0)
	items.item_selected.emit(0)
	var start: Button
	for b in _find(menu, "Button"):
		if (b as Button).text == "Start auction":
			start = b
	start.pressed.emit()
	await _frames(2)
	Engine.time_scale = 20.0
	await get_tree().create_timer(0.15 * 3.0 / 20.0 * 20.0).timeout  # a few frames of arrivals
	await _shot("4_gather")
	var mgr: AuctionManager = menu._mgr
	var guard := 0
	while mgr.round_index < 2 and guard < 4000:
		await _frames(1)
		guard += 1
	Engine.time_scale = 1.0
	await _frames(2)
	await _shot("5_auction")
	Engine.time_scale = 20.0
	var gold_before := GameState.gold
	guard = 0
	while mgr.state != AuctionManager.State.DONE and guard < 20000:
		await _frames(1)
		guard += 1
	Engine.time_scale = 1.0
	await _frames(3)
	_check(mgr.state == AuctionManager.State.DONE, "auction ran to completion through the UI")
	var result_visible := false
	for l in _find(menu, "Label"):
		if (l as Label).text in ["SOLD!", "Unsold"] and (l as Label).is_visible_in_tree():
			result_visible = true
	_check(result_visible, "result screen is shown")
	_check(GameState.gold >= gold_before, "gold did not go down")
	await _shot("6_result")

	# Continue -> back to the list; Esc closes.
	for b in _find(menu, "Button"):
		if (b as Button).text == "Continue":
			(b as Button).pressed.emit()
	await _frames(2)
	_check(items.is_visible_in_tree(), "Continue returns to the fish list")
	menu.close()
	_check(not GameState.modal_open, "closing releases the world")

	print("RESULT: %s" % ("OK" if _fails == 0 else "%d FAILED" % _fails))
	get_tree().quit(1 if _fails > 0 else 0)
