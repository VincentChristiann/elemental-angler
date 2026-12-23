extends Node2D
## Entry point: loads the save (if any), builds the current region's map, shop
## and boat around a persistent player, and handles sailing between regions.

const PLAYER_SCENE := preload("res://scenes/player.tscn")

var player: Player
var hud: Hud

var _region_nodes: Array[Node] = []
var _tint: CanvasModulate
var _tint_gradient := Gradient.new()
var _fade: ColorRect
var _weather_tint := Color.WHITE
var _weather: WeatherOverlay
var _interior: Interior
var _left_boat: Boat  # the boat you stepped out of to board the market
var _changing_rooms := false


func _ready() -> void:
	y_sort_enabled = true  # the player walks behind the shop building

	if SaveSystem.enabled and SaveSystem.has_save():
		if SaveSystem.load_game() and SaveSystem.offline_seconds > 60.0:
			var earned := Auctioneers.offline_catch_up(SaveSystem.offline_seconds)
			if earned > 0:  # the HUD does not exist yet: say it once the world is up
				var msg := "While you were away your auctioneers earned %d Fish Coins. Collect them at the desk inside your shop." % earned
				get_tree().create_timer(1.5).timeout.connect(func() -> void: GameState.notice.emit(msg))
		SaveSystem.offline_seconds = 0.0

	player = PLAYER_SCENE.instantiate() as Player
	add_child(player)
	_build_region(SaveSystem.loaded_player_pos)
	SaveSystem.loaded_player_pos = Vector2.INF

	hud = Hud.new()
	add_child(hud)
	hud.bind(player)
	if SaveSystem.enabled and not GameState.has_character():
		_open_character_creator()

	# Day/night tint keyed by hour of day (stops while a menu is open).
	_tint_gradient.offsets = PackedFloat32Array([0.0, 0.2, 0.3, 0.4, 0.7, 0.8, 0.88, 1.0])
	_tint_gradient.colors = PackedColorArray([
		Color(0.45, 0.5, 0.78), Color(0.5, 0.55, 0.8), Color(1.0, 0.88, 0.78), Color.WHITE,
		Color.WHITE, Color(1.0, 0.76, 0.6), Color(0.5, 0.5, 0.75), Color(0.45, 0.5, 0.78)])
	_tint = CanvasModulate.new()
	add_child(_tint)
	_weather = WeatherOverlay.new()
	add_child(_weather)

	# Screen fade used while sailing.
	var fade_layer := CanvasLayer.new()
	fade_layer.layer = 20
	add_child(fade_layer)
	_fade = ColorRect.new()
	_fade.color = Color(0.05, 0.06, 0.12, 0.0)
	_fade.size = Vector2(480, 270)
	_fade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	fade_layer.add_child(_fade)

	GameState.region_changed.connect(_on_region_changed)
	GameState.interior_requested.connect(enter)


## New game: shows the character creator over the world, then applies the result.
func _open_character_creator() -> void:
	var layer := CanvasLayer.new()
	layer.layer = 30
	add_child(layer)
	var creator := CharacterCreator.new()
	layer.add_child(creator)
	GameState.modal_open = true
	creator.finished.connect(func(c: Dictionary) -> void:
		GameState.apply_character(c)
		GameState.modal_open = false
		layer.queue_free()
		SaveSystem.request_save()
		GameState.notice.emit("Welcome, %s!" % GameState.player_name())
		Quests.announce_chapter())


## Debug builds only (running from the editor): F9 gives gold and essence so
## you can try the elements without hours of play; F8 steps through the weather.
func _unhandled_key_input(event: InputEvent) -> void:
	if OS.is_debug_build() and event is InputEventKey and event.pressed and not event.echo \
			and (event as InputEventKey).keycode == KEY_F8:
		var order: Array[StringName] = [&"storm", &"clear", &"rain"]
		var next := order[(order.find(WorldState.weather) + 1) % order.size()]
		WorldState.set_weather(next, 12.0)
		GameState.notice.emit("[debug] Weather: %s" % WorldState.weather_name())
	if OS.is_debug_build() and event is InputEventKey and event.pressed and not event.echo \
			and (event as InputEventKey).keycode == KEY_F9:
		GameState.gold += 20000
		GameState.gems += 50
		for e in GameState.tree_elements():
			Inventory.essence[e] = Inventory.essence_of(e) + 100
			Inventory.essence_changed.emit(e, Inventory.essence_of(e))
		GameState.notice.emit("[debug] +20000 Fish Coins, +50 Gems, +100 essence of every tree element")


func _process(_delta: float) -> void:
	_weather_tint = _weather_tint.lerp(WorldState.weather_tint(), clampf(_delta * 0.8, 0.0, 1.0))
	# Rooms are lamp-lit: no night tint or weather inside.
	_tint.color = Color.WHITE if _interior != null else _tint_gradient.sample(GameState.time_of_day) * _weather_tint
	_weather.visible = _interior == null
	_voyage()


## Rowing the one sea: the camera follows you off the map, and past halfway the
## next island's waters take over under you.
func _voyage() -> void:
	if _interior != null or _changing_rooms:
		return
	var open := player.aboard != null
	var want := Rect2(-100000, -100000, 200000, 200000) if open else Rect2(Vector2.ZERO, SeaChart.centre() * 2.0)
	if player.camera.limit_left != int(want.position.x):
		player.set_camera_limits(want)
	if not open or GameState.modal_open or player.fishing.blocks_movement() or GameState.pending_event != null:
		return
	var next := SeaChart.handover(player.global_position)
	if next != null:
		sail_into(next)


func sail_into(next: RegionData) -> void:
	var world := SeaChart.to_world(player.global_position)
	var heading := player.facing
	var lag := player.camera.global_position - player.global_position
	GameState.sail_across(next)
	_build_region(Vector2.INF)
	for n in _region_nodes:
		if n is Boat:
			var boat := n as Boat
			boat.global_position = SeaChart.to_local(world)
			boat.heading = heading
			player.global_position = boat.global_position
			player.board(boat, true)
	player.set_camera_limits(Rect2(-100000, -100000, 200000, 200000))
	player.camera.global_position = player.global_position + lag
	SaveSystem.request_save()


## (Re)builds map, shop and boat for GameState.current_region. `pos` is where to
## put the player (Vector2.INF = at the dock).
func _build_region(pos: Vector2) -> void:
	player.leave_boat()  # you arrive on foot at the new dock
	for n in _region_nodes:
		if is_instance_valid(n):  # gathered things are already gone
			n.queue_free()
	_region_nodes.clear()
	var region := GameState.current_region

	var map := IslandMap.new()
	map.region = region
	map.z_index = -1
	add_child(map)
	_region_nodes.append(map)

	var sea := Sea.new()
	sea.map = map
	add_child(sea)
	_region_nodes.append(sea)

	for slot in GameState.SHOP_SLOTS:
		var shop := Shop.new()
		shop.region_id = region.id
		shop.slot = slot
		shop.position = map.shop_positions[slot]
		add_child(shop)
		_region_nodes.append(shop)

	for d: Dictionary in map.decorations():
		if not d["flat"]:
			var prop := Prop.new()
			prop.sprite = d["sprite"]
			prop.solid = d["solid"]
			prop.position = d["position"]
			add_child(prop)
			_region_nodes.append(prop)

	var store := Storehouse.new()
	store.position = map.storehouse_position
	add_child(store)
	_region_nodes.append(store)

	var boat := Boat.new()
	boat.position = map.boat_position
	add_child(boat)
	_region_nodes.append(boat)

	for at in map.camp_positions:
		var camp := Camp.new()
		camp.position = at
		add_child(camp)
		_region_nodes.append(camp)

	_add_places(map)

	var market := MarketBoat.new()
	market.position = map.market_position
	add_child(market)
	_region_nodes.append(market)

	var wildlife := Wildlife.new()
	wildlife.map = map
	wildlife.player = player
	add_child(wildlife)
	_region_nodes.append(wildlife)
	_region_nodes.append_array(wildlife.populate(self))

	var ice := IcePath.new()
	ice.map = map
	add_child(ice)
	_region_nodes.append(ice)
	player.ice = ice

	if region.id == LavaRing.REGION:
		var lava := LavaRing.place(map, player)
		if lava != null:
			add_child(lava)
			_region_nodes.append(lava)

	var migration := Migration.new()
	migration.map = map
	migration.player = player
	add_child(migration)
	_region_nodes.append(migration)

	var folk := Townsfolk.new()
	folk.map = map
	folk.player = player
	add_child(folk)
	_region_nodes.append(folk)
	_region_nodes.append_array(folk.populate(self))

	# A saved position is only trusted if it is still on land.
	var start := map.spawn_position
	if pos != Vector2.INF and map.depth_at(pos) == -1 and not _inside_prop(pos):
		start = pos
	player.global_position = start
	player.set_camera_limits(map.pixel_rect)
	player.snap_camera()


## The inn, the building plots, ruins and things to gather.
func _add_places(map: IslandMap) -> void:
	var spots: Array = [[Home.Owner.INN, 0, map.inn_position]]
	for i in map.neighbour_plots.size():
		spots.append([Home.Owner.NEIGHBOUR, i, map.neighbour_plots[i]])
	for i in map.your_plots.size():
		spots.append([Home.Owner.YOU, i, map.your_plots[i]])
	for spot: Array in spots:
		var home := Home.new()
		home.owner_kind = spot[0]
		home.plot = spot[1]
		home.region_id = map.region.id
		home.position = spot[2]
		add_child(home)
		_region_nodes.append(home)
		if home.owner_kind != Home.Owner.NEIGHBOUR:
			for n in (3 if home.owner_kind == Home.Owner.INN else Housing.BEDS):
				var guest := Guest.new()
				guest.home = home
				guest.index = n
				guest.route = map.routes.get(spot[2], PackedVector2Array())
				add_child(guest)
				_region_nodes.append(guest)
	_add_sea_finds(map)
	for i in map.ruin_positions.size():
		var ruin := Ruin.new()
		ruin.which = i
		ruin.region_id = map.region.id
		ruin.position = map.ruin_positions[i]
		add_child(ruin)
		_region_nodes.append(ruin)
	# Things to gather, in the same places each day.
	var rng := RandomNumberGenerator.new()
	rng.seed = hash("forage/%s" % map.region.id)
	var kinds: Array[StringName] = [&"driftwood", &"shell", &"berries", &"bottle"]
	var blocked := map.blocked_rects()
	var made := 0
	for i in 900:
		if made >= 36:
			break
		var at := map.pixel_rect.get_center() + Vector2(rng.randf_range(-540, 540), rng.randf_range(-400, 400))
		if map.depth_at(at) != -1 or blocked.any(func(r: Rect2) -> bool: return r.has_point(at)):
			continue
		var kind: StringName = kinds[made % kinds.size()]
		if kind in [&"shell", &"bottle"]:  # these wash up on the beach
			var shore := false
			for d: Vector2 in [Vector2(48, 0), Vector2(-48, 0), Vector2(0, 48), Vector2(0, -48)]:
				shore = shore or map.depth_at(at + d) >= 0
			if not shore:
				continue
		var thing := Forage.new()
		thing.kind = kind
		thing.id = "%s:%d" % [map.region.id, made]
		thing.position = at.round()
		made += 1
		if Forage.picked(thing.id):
			thing.free()
			continue
		add_child(thing)
		_region_nodes.append(thing)


## Wrecks and lost crates out past the shallows, new every day.
func _add_sea_finds(map: IslandMap) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash("finds/%s/%d" % [map.region.id, GameState.day])
	for i in 7:
		var at := SeaChart.centre() + Vector2.from_angle(TAU * i / 7.0 + rng.randf() * 0.6) * rng.randf_range(720.0, 1100.0)
		var find := Forage.new()
		find.kind = &"wreck" if i < 2 else &"crate"
		find.id = "sea/%s:%d" % [map.region.id, i]
		find.position = at.round()
		if Forage.picked(find.id) or map.depth_at(at) != 1:
			find.free()
			continue
		add_child(find)
		_region_nodes.append(find)


# --- Rooms --------------------------------------------------------------------

## Walks into a building: `kind` is &"shop" (`place` is that Shop),
## &"storehouse" or &"market".
func enter(kind: StringName, place: Node) -> void:
	if _interior != null or _changing_rooms:
		return
	_changing_rooms = true
	await _fade_to(1.0)
	_left_boat = player.aboard
	player.leave_boat()
	if _left_boat != null:
		_left_boat.global_position = player.global_position
		_left_boat.heading = player.facing
	player.outside_position = player.global_position
	_interior = Interior.new()
	_interior.kind = kind
	_interior.shop = place as Shop
	_interior.home = place as Home
	_interior.position = Interior.ORIGIN
	_interior.exit_requested.connect(leave)
	add_child(_interior)
	player.indoors = _interior
	player.global_position = Interior.ORIGIN + Interior.ENTRY
	player.facing = Vector2.UP
	player.camera.zoom = Vector2.ONE * Interior.ZOOM
	player.set_camera_limits(Rect2(Interior.ORIGIN, Interior.SIZE))
	player.snap_camera()
	await _fade_to(0.0)
	_changing_rooms = false


## Back out through the door, to where you were.
func leave() -> void:
	if _interior == null or _changing_rooms:
		return
	_changing_rooms = true
	await _fade_to(1.0)
	_interior.queue_free()
	_interior = null
	player.indoors = null
	player.camera.zoom = Vector2.ONE
	player.global_position = player.outside_position
	player.facing = Vector2.DOWN
	for n in _region_nodes:
		if is_instance_valid(n) and n is IslandMap:
			player.set_camera_limits((n as IslandMap).pixel_rect)
	if is_instance_valid(_left_boat):
		player.board(_left_boat, true)
	_left_boat = null
	player.snap_camera()
	await _fade_to(0.0)
	_changing_rooms = false


func _fade_to(alpha: float) -> void:
	GameState.modal_open = true
	var t := create_tween()
	t.tween_property(_fade, "color:a", alpha, 0.15)
	await t.finished
	if alpha == 0.0:
		GameState.modal_open = false


func _inside_prop(pos: Vector2) -> bool:
	return _region_nodes.any(func(n: Variant) -> bool: return is_instance_valid(n) and n is Prop and (n as Prop).blocks(pos))


func _on_region_changed(region: RegionData) -> void:
	if GameState.sailing:  # sail_into() handles it
		return
	GameState.modal_open = true
	var out := create_tween()
	out.tween_property(_fade, "color:a", 1.0, 0.35)
	await out.finished
	_build_region(Vector2.INF)
	await get_tree().process_frame
	player.snap_camera()
	var back := create_tween()
	back.tween_property(_fade, "color:a", 0.0, 0.45)
	await back.finished
	GameState.modal_open = false
	GameState.notice.emit("Arrived at %s." % region.display_name)
