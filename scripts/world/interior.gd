class_name Interior
extends Node2D
## A one-screen room (seen at ZOOM, so it is small and close) you walk around in: your shop, the storehouse or the
## market boat. Every section has its own station; walk up and press [F].
## Leave by walking out of the door.

signal exit_requested

## Far below any island map, so nothing outdoors is ever in reach.
const ORIGIN := Vector2(0, 4000)
const ZOOM := 1.5
const SIZE := Vector2(480, 270) / ZOOM
const ENTRY := Vector2(160, 154)
## Where you can walk.
const FLOOR := Rect2(10, 86, 300, 78)
const DOOR := Rect2(138, 164, 44, 8)
const BACK := 100.0   # base line of the stations along the back wall
const FRONT := 146.0  # base line of the stations out on the floor

## [furniture, sign, feet position, what it opens, keeper sprite]
const LAYOUT := {
	&"shop": [
		["stage", "Auction stage", Vector2(46, BACK), &"auction", ""],
		["tank", "Fish tank", Vector2(122, BACK), &"tank", ""],
		["board", "Market board", Vector2(198, BACK), &"market", ""],
		["bench", "Workbench", Vector2(274, BACK), &"workbench", ""],
		["desk", "Auctioneer", Vector2(84, FRONT), &"auctioneer", ""],
		["table", "Builder", Vector2(236, FRONT), &"builder", ""],
	],
	&"storehouse": [
		["rack", "Rods & tackle", Vector2(60, BACK), 2, ""],
		["trophies", "Fish board", Vector2(160, BACK), 0, ""],
		["chest", "Vault", Vector2(260, BACK), 3, ""],
		["tank", "Fish tank", Vector2(84, FRONT), 1, ""],
	],
	&"market": [
		["stall", "Rod maker", Vector2(46, BACK), &"rods", "auctioneer_journeyman"],
		["stall", "Bait seller", Vector2(122, BACK), &"bait", "bidder_aquarium_owner"],
		["stall", "Outfitter", Vector2(198, BACK), &"gear", "auctioneer_apprentice"],
		["stall", "Boatwright", Vector2(274, BACK), &"boats", "npc_marlow"],
	],
	&"house": [
		["bed", "Your bed", Vector2(60, BACK), &"bed", ""],
		["kitchen", "Kitchen", Vector2(160, BACK), &"kitchen", ""],
		["chest", "Store chest", Vector2(260, BACK), &"store", ""],
	],
	&"lodge": [
		["guestbed", "Bed 1", Vector2(46, BACK), &"", ""],
		["guestbed", "Bed 2", Vector2(122, BACK), &"", ""],
		["guestbed", "Bed 3", Vector2(198, BACK), &"", ""],
		["guestbed", "Bed 4", Vector2(274, BACK), &"", ""],
		["desk", "Front desk", Vector2(84, FRONT), &"desk", ""],
		["kitchen", "Kitchen", Vector2(236, FRONT), &"kitchen", ""],
	],
	&"inn": [
		["guestbed", "Bed 1", Vector2(46, BACK), &"", ""],
		["guestbed", "Bed 2", Vector2(122, BACK), &"", ""],
		["guestbed", "Bed 3", Vector2(198, BACK), &"", ""],
		["bed", "Your room", Vector2(274, BACK), &"bed", ""],
		["desk", "Innkeeper", Vector2(84, FRONT), &"desk", "bidder_chef"],
		["kitchen", "Kitchen", Vector2(236, FRONT), &"kitchen", ""],
	],
	&"neighbour": [
		["bed", "Their bed", Vector2(60, BACK), &"", ""],
		["kitchen", "Their kitchen", Vector2(236, BACK), &"", ""],
		["host", "Neighbour", Vector2(150, FRONT), &"visit", ""],
	],
}

var kind: StringName = &"shop"
## The house or lodge, for the home rooms.
var home: Home
## Your building, when kind is &"shop".
var shop: Shop


func _ready() -> void:
	y_sort_enabled = true
	var back := Node2D.new()
	back.z_index = -1
	back.draw.connect(_draw_room.bind(back))
	add_child(back)
	for spec: Array in LAYOUT[kind]:
		var station := Station.new()
		station.furniture = spec[0]
		station.title = spec[1]
		station.position = spec[2]
		station.opens = spec[3]
		station.keeper = spec[4]
		station.room = self
		station.bed = get_tree().get_nodes_in_group("station").filter(func(n: Node) -> bool: return not n.is_queued_for_deletion() and n.get("furniture") == "guestbed").size()
		add_child(station)
	if kind in [&"shop", &"storehouse"]:
		for x: float in [30.0, SIZE.x - 30.0]:
			var crates := Sprite2D.new()
			crates.texture = Art.texture("furniture_crates")
			if crates.texture == null:
				break
			crates.offset = Vector2(0, -crates.texture.get_height() / 2.0)
			crates.position = Vector2(x, FLOOR.end.y - 2.0)
			add_child(crates)
			_wall(Rect2(x - 18, FLOOR.end.y - 18, 36, 16))
	# Walls all round, with a gap at the door.
	_wall(Rect2(0, 0, SIZE.x, FLOOR.position.y))
	_wall(Rect2(0, 0, FLOOR.position.x, SIZE.y))
	_wall(Rect2(FLOOR.end.x, 0, SIZE.x - FLOOR.end.x, SIZE.y))
	_wall(Rect2(0, FLOOR.end.y, DOOR.position.x, SIZE.y - FLOOR.end.y))
	_wall(Rect2(DOOR.end.x, FLOOR.end.y, SIZE.x - DOOR.end.x, SIZE.y - FLOOR.end.y))


## Houses and lodges are panelled like the shop.
func _finish() -> StringName:
	return kind if kind in [&"shop", &"storehouse", &"market"] else &"shop"


func _wall(rect: Rect2) -> void:
	var body := StaticBody2D.new()
	var shape := CollisionShape2D.new()
	var box := RectangleShape2D.new()
	box.size = rect.size
	shape.shape = box
	shape.position = rect.get_center()
	body.add_child(shape)
	add_child(body)


func _physics_process(_delta: float) -> void:
	var player := get_tree().get_first_node_in_group("player") as Player
	if player == null or player.indoors != self or GameState.modal_open:
		return
	if player.global_position.y - global_position.y >= FLOOR.end.y + 4.0:
		exit_requested.emit()


func _draw_room(ci: CanvasItem) -> void:
	var ink := Color("#1b1b2f")
	var deck := kind == &"market"
	# Behind the walls: open water around the boat, darkness around a house.
	ci.draw_rect(Rect2(Vector2.ZERO, SIZE), Color("#2f6fd6") if deck else Color("#14142a"))
	if deck:
		for i in 40:
			ci.draw_rect(Rect2((i * 97) % 312, (i * 53) % 176, 6, 1), Color("#5a9cf0"))
	var wood: Color = {&"shop": Color("#a8743c"), &"storehouse": Color("#7d5a3c"), &"market": Color("#b98a52")}.get(kind, Color("#9a6a40"))
	var area := Rect2(6, 20, SIZE.x - 12, DOOR.end.y - 20)
	ci.texture_repeat = CanvasItem.TEXTURE_REPEAT_ENABLED
	var floor_art := Art.texture("tileset_room_floor_%s" % _finish())
	if floor_art != null:
		ci.draw_texture_rect(floor_art, area, true)
	else:
		ci.draw_rect(area, wood)
		for y in range(int(area.position.y), int(area.end.y), 12):  # floorboards
			ci.draw_rect(Rect2(area.position.x, y, area.size.x, 1), wood.darkened(0.25))
			for x in range(int(area.position.x) + (y * 7) % 60, int(area.end.x), 60):
				ci.draw_rect(Rect2(x, y, 1, 12), wood.darkened(0.25))
	if deck:
		_draw_rail(ci, area)
	else:
		_draw_wall(ci, area)
	ci.draw_rect(Rect2(6, FLOOR.end.y, DOOR.position.x - 6, DOOR.size.y), Color("#6b4423"))
	ci.draw_rect(Rect2(DOOR.end.x, FLOOR.end.y, area.end.x - DOOR.end.x, DOOR.size.y), Color("#6b4423"))
	ci.draw_rect(area, ink, false, 2.0)
	var mat := Rect2(DOOR.position.x + 4, FLOOR.end.y - 14, 36, 16)
	ci.draw_rect(mat, Color("#8a2f2f"))  # door mat
	ci.draw_rect(mat, Color("#f5d93a"), false, 1.0)
	var font := ThemeDB.fallback_font
	ci.draw_string(font, Vector2(mat.position.x + 7, mat.position.y + 11), "EXIT", HORIZONTAL_ALIGNMENT_LEFT, -1, 8, Color("#f4f4f8"))


## The boat's side: open sea beyond a railing.
func _draw_rail(ci: CanvasItem, area: Rect2) -> void:
	var rail := Art.texture("tileset_room_rail_market")
	if rail == null:
		ci.draw_rect(Rect2(6, 78, area.size.x, 4), Color("#6b4423"))
		for x in range(10, int(area.end.x), 24):
			ci.draw_rect(Rect2(x, 72, 4, 14), Color("#8a5a32"))
		return
	var base := 86.0
	ci.draw_rect(Rect2(6, 20, area.size.x, base - 22.0), Color("#2f6fd6"))
	for i in 24:
		ci.draw_rect(Rect2(12 + (i * 89) % 296, 24 + (i * 31) % 56, 8, 1), Color("#5a9cf0"))
	ci.draw_texture_rect(rail, Rect2(6, base - rail.get_height(), area.size.x, rail.get_height()), true)


func _draw_wall(ci: CanvasItem, area: Rect2) -> void:
	var ink := Color("#1b1b2f")
	var plaster: Color = Color("#d9b37a") if _finish() == &"shop" else Color("#8f8f9e")
	var wall := Art.texture("tileset_room_wall_%s" % _finish())
	if wall != null:
		ci.draw_texture_rect(wall, Rect2(6, 20, area.size.x, wall.get_height()), true)
		ci.draw_rect(Rect2(6, 76, area.size.x, 10), Color("#3d2618"))  # skirting board
		ci.draw_rect(Rect2(6, 76, area.size.x, 2), Color("#6b4423"))
	else:
		ci.draw_rect(Rect2(6, 20, area.size.x, 62), plaster)
		ci.draw_rect(Rect2(6, 82, area.size.x, 4), plaster.darkened(0.45))
	for x: int in [84, 236]:  # windows
		ci.draw_rect(Rect2(x - 11, 22, 22, 13), Color("#6b4423"))
		ci.draw_rect(Rect2(x - 10, 23, 20, 11), Color("#8fe3f0"))
		ci.draw_rect(Rect2(x - 11, 22, 22, 13), ink, false, 1.0)
		ci.draw_rect(Rect2(x, 23, 1, 11), ink)


## One piece of furniture you can use. Origin is where its feet meet the floor.
class Station extends Node2D:
	var furniture := ""
	var title := ""
	var opens: Variant
	var keeper := ""
	var room: Interior
	var interact_range := 34.0
	var bed := 0  ## which guest bed this is

	func _ready() -> void:
		add_to_group("station")
		if not (opens is StringName and opens == &""):
			add_to_group("interactable")
		var body := StaticBody2D.new()
		var shape := CollisionShape2D.new()
		var box := RectangleShape2D.new()
		box.size = Vector2(62, 14)
		shape.shape = box
		shape.position = Vector2(0, -9)
		body.add_child(shape)
		add_child(body)

	func prompt_text() -> String:
		return "Talk to your neighbour" if furniture == "host" else "Use: %s" % title

	func interact(_player: Node) -> void:
		if room.kind == &"storehouse":
			GameState.storehouse_opened.emit(int(opens))
		elif room.home != null:
			match StringName(opens):
				&"bed", &"desk":
					GameState.home_opened.emit(room.home)
				&"kitchen":
					GameState.kitchen_opened.emit()
				&"store":
					GameState.storehouse_opened.emit(1)
				&"visit":
					GameState.notice.emit("\"%s\"" % Chatter.TIPS[(room.home.plot + GameState.day) % Chatter.TIPS.size()])
		else:
			GameState.shop_opened.emit(room.shop, StringName(opens))

	func _process(_delta: float) -> void:
		queue_redraw()  # water in the tank, keepers breathing

	func _box(rect: Rect2, fill: Color) -> void:
		draw_rect(rect, fill)
		draw_rect(rect, Color("#1b1b2f"), false, 1.0)

	func _art(sprite: String, at: Vector2, side: float) -> void:
		var tex := Art.texture(sprite)
		if tex == null:
			return
		var scale_by := minf(side / tex.get_width(), side / tex.get_height())
		var size := tex.get_size() * minf(scale_by, 1.0)
		draw_texture_rect(tex, Rect2(at - size / 2.0, size), false)

	## The furniture sprite standing on the station's feet; false = draw it in code.
	func _piece(sprite: String) -> bool:
		var tex := Art.texture("furniture_%s" % sprite)
		if tex == null:
			return false
		draw_texture(tex, Vector2(-tex.get_width() / 2.0, -tex.get_height()))
		return true

	func _draw() -> void:
		var wood := Color("#8a5a32")
		var light := Color("#c08a4a")
		var t := Time.get_ticks_msec() / 1000.0
		match furniture:
			"bed", "guestbed":
				_box(Rect2(-18, -40, 36, 8), wood)
				_box(Rect2(-18, -34, 36, 34), light)
				_box(Rect2(-14, -32, 28, 10), Color("#f4f4f8"))  # pillow
				var hour := GameState.hour()
				var taken := furniture == "guestbed" and (hour >= 18.0 or hour < 7.0) \
						and bed < Housing.guests_for(room.home, Housing.night_now())
				if taken:
					var rng := RandomNumberGenerator.new()
					rng.seed = hash("guest/%s/%d/%d" % [room.home.region_id, room.home.plot, bed])
					var face := SpriteLook.frame("player_default_idle_down", 0, Town.look(rng))
					if face != null:
						var w := face.get_width()
						draw_texture_rect_region(face, Rect2(-w / 2.0, -42, w, 22), Rect2(0, 0, w, 22))
					draw_string(ThemeDB.fallback_font, Vector2(10, -34 - fposmod(t * 6.0, 10.0)), "z", HORIZONTAL_ALIGNMENT_LEFT, -1, 8)
				_box(Rect2(-16, -21, 32, 20), Color("#7a3a4a") if furniture == "bed" else Color("#3f6f8a"))
				draw_rect(Rect2(-16, -21, 32, 4), Color("#e8d8a8"))
			"kitchen":
				_box(Rect2(-30, -20, 60, 20), wood)
				_box(Rect2(-32, -24, 64, 6), light)
				_box(Rect2(-22, -34, 16, 11), Color("#4a4a58"))  # pot
				for i in 3:
					var up := fposmod(t * 0.6 + i / 3.0, 1.0)
					draw_circle(Vector2(-14 + sin(up * 7.0) * 2.0, -36 - up * 14.0), 1.5 + up, Color(1, 1, 1, 0.4 * (1.0 - up)))
				_box(Rect2(8, -28, 14, 4), Color("#c8ccd8"))  # pan
			"host":
				var who := Art.texture("bidder_collector")
				if who != null:
					draw_texture(who, Vector2(-who.get_width() / 2.0, -who.get_height() + roundf(sin(t * 2.0) * 0.6)))
			"stall":
				var who := Art.texture(keeper)
				if who != null:
					var bob := roundf(sin(t * 2.0 + position.x) * 0.6)
					draw_texture(who, Vector2(-who.get_width() / 2.0, -who.get_height() - 12 + bob))
				for x: float in [-34.0, 32.0]:
					draw_rect(Rect2(x, -58, 2, 50), Color("#4a2f18"))
				for i in 9:
					draw_rect(Rect2(-36 + i * 8, -68, 8, 10), Color("#e8573a") if i % 2 == 0 else Color("#f4f4f8"))
				draw_rect(Rect2(-36, -68, 72, 10), Color("#1b1b2f"), false, 1.0)
				if not _piece("counter"):
					_box(Rect2(-32, -16, 64, 16), wood)
					_box(Rect2(-34, -20, 68, 6), light)
				var wares: Array = {&"rods": ["rod_bamboo_rod", "rod_steel_rod"], &"bait": ["bait_worm", "bait_shrimp", "bait_glow_bug"],
						&"gear": ["item_bobber", "item_hook"], &"boats": []}[opens]
				for i in wares.size():
					_art(wares[i], Vector2(-18 + i * 18, -23), 14.0)
				if opens == &"boats":
					var hull := Art.frame("boat_skiff_right", 0)
					if hull != null:
						draw_texture_rect(hull, Rect2(-16, -34, 32, 32.0 * hull.get_height() / hull.get_width()), false)
			"stage":
				var stage := Art.texture("building_stage")
				if stage != null:
					draw_texture_rect(stage, Rect2(-32, -44, 64, 44), false)
				else:
					_box(Rect2(-32, -20, 64, 20), wood)
			"tank":
				var glass := _piece("tank")
				if not glass:
					_box(Rect2(-32, -44, 64, 44), Color("#2f6fd6"))
					_box(Rect2(-32, -8, 64, 8), wood)
					draw_rect(Rect2(-31, -43, 62, 3), Color("#8fe3f0"))
				var key: String = room.shop.key() if room.shop != null else Inventory.HOME_TANK
				var fish := Inventory.records_in(key)
				for i in mini(fish.size(), 6):  # your fish, swimming
					var tex := Art.texture("fish_%s_portrait" % fish[i].fish.id)
					var at := Vector2(-18 + (i % 3) * 18 + sin(t + i * 2.0) * 4.0, -33 + (i / 3) * 15)
					if glass:  # one row, inside the sprite's water
						if i >= 3:
							break
						at = Vector2(-17 + i * 17 + sin(t + i * 2.0) * 3.0, -20 + cos(t * 1.3 + i))
					if tex != null:
						FxAnim.swim(self, FishIcon.recolored(tex, FishDatabase.get_variant(fish[i].variant)), Rect2(at - Vector2(8, 8), Vector2(16, 16)), t * 7.0 + i * 2.0, 3.0)
					else:
						draw_rect(Rect2(at - Vector2(5, 3), Vector2(10, 5)), Rarity.color_of(fish[i].fish.rarity))
			"board", "trophies":
				var half := 58.0 if furniture == "trophies" else 32.0
				var cork := furniture == "board" and _piece("board")
				if not cork:
					_box(Rect2(-half, -54, half * 2, 40), Color("#6b4423"))
					draw_rect(Rect2(-half + 4, -50, half * 2 - 8, 32), Color("#e8d8a8") if furniture == "board" else Color("#232646"))
					draw_rect(Rect2(-half + 8, -14, 3, 14), wood)
					draw_rect(Rect2(half - 11, -14, 3, 14), wood)
				if furniture == "board":
					var lift := 3.0 if cork else -4.0  # the sprite's cork sits a little lower
					draw_polyline(PackedVector2Array([Vector2(-18, -22 + lift - 3), Vector2(-8, -32 + lift), Vector2(0, -26 + lift), Vector2(9, -36 + lift), Vector2(19, -32 + lift)]), Color("#e8573a"), 1.0)
				else:
					var shown: Array = GameState.species_caught.keys()
					for i in mini(shown.size(), 5):
						_art("fish_%s_portrait" % shown[i], Vector2(-40 + i * 20, -34), 18.0)
			"bench":
				if not _piece("bench"):
					_box(Rect2(-32, -20, 64, 6), light)
					for x: float in [-28.0, 24.0]:
						_box(Rect2(x, -14, 4, 14), wood)
					_box(Rect2(-22, -28, 8, 8), Color("#8f8f9e"))  # anvil
					_box(Rect2(0, -25, 18, 5), wood)
					_box(Rect2(14, -29, 8, 9), Color("#8f8f9e"))  # hammer
			"desk":
				if keeper != "":
					var clerk := Art.texture(keeper)
					if clerk != null:
						draw_texture(clerk, Vector2(-clerk.get_width() / 2.0, -clerk.get_height() - 12))
				if not _piece("desk"):
					_box(Rect2(-30, -22, 60, 22), wood)
					_box(Rect2(-32, -26, 64, 6), light)
					_box(Rect2(-18, -31, 14, 6), Color("#f4f4f8"))  # ledger
					_box(Rect2(8, -34, 4, 9), Color("#f5d93a"))     # gavel
					_box(Rect2(5, -36, 10, 4), wood)
			"table":
				if not _piece("table"):
					_box(Rect2(-30, -20, 60, 8), light)
					for x: float in [-26.0, 22.0]:
						_box(Rect2(x, -12, 4, 12), wood)
					_box(Rect2(-20, -28, 40, 9), Color("#8fb8f0"))  # blueprint
					draw_rect(Rect2(-14, -26, 12, 5), Color("#f4f4f8"), false, 1.0)
			"rack":
				var pegs := _piece("rack")
				if not pegs:
					_box(Rect2(-32, -52, 64, 6), wood)
					_box(Rect2(-32, -8, 64, 8), wood)
				var owned: Array = GameState.owned_rods
				for i in mini(owned.size(), 4):  # your rods, standing in the rack
					_art("rod_%s" % GameState.rod_for_tier(owned[i]["tier"]).id, Vector2(-9 + i * 6 if pegs else -21 + i * 14, -17 if pegs else -27), 30.0)
			"chest":
				if not _piece("chest"):
					_box(Rect2(-24, -30, 48, 12), light)
					_box(Rect2(-24, -18, 48, 18), wood)
					_box(Rect2(-4, -22, 8, 10), Color("#f5d93a"))
		var font := ThemeDB.fallback_font
		var width := font.get_string_size(title, HORIZONTAL_ALIGNMENT_LEFT, -1, 8).x
		var y := -72.0 if furniture == "stall" else -58.0
		if position.y > Interior.BACK:
			y = 10.0  # out on the floor: underneath, clear of the back row
		draw_string_outline(font, Vector2(-width / 2.0, y), title, HORIZONTAL_ALIGNMENT_LEFT, -1, 8, 3, Color("#1b1b2f"))
		draw_string(font, Vector2(-width / 2.0, y), title, HORIZONTAL_ALIGNMENT_LEFT, -1, 8, Color("#f4f4f8"))
