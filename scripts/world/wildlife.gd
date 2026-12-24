class_name Wildlife
extends Node
## The living things around an island: fish and sea animals in the water, small
## and medium animals on land, birds and insects overhead. Decoration only.
## Each shows only while its sprite is in use.

## Per region: land animals, sea animals, flyers by day and by night.
const ROSTER := {
	&"coral_isles": {"land": ["crab", "crab", "crab", "rabbit", "rabbit", "boar"],
			"sea": ["turtle", "turtle", "dolphin", "jellyfish", "leap"],
			"day": ["seagull", "seagull", "parrot", "butterfly", "butterfly"], "night": ["bat", "bat", "owl"]},
	&"ember_coast": {"land": ["lizard", "lizard", "lizard", "goat", "crab"],
			"sea": ["manta", "fin", "turtle"],
			"day": ["raven", "raven", "seagull", "dragonfly"], "night": ["bat", "bat", "bat"]},
	&"mangrove_delta": {"land": ["frog", "frog", "frog", "crab", "boar"],
			"sea": ["turtle", "jellyfish", "jellyfish"],
			"day": ["dragonfly", "dragonfly", "parrot", "butterfly"], "night": ["bat", "bat", "owl"]},
	&"storm_archipelago": {"land": ["goat", "goat", "crab", "crab"],
			"sea": ["fin", "shark", "dolphin", "leap", "whale"],
			"day": ["seagull", "seagull", "pelican", "raven"], "night": ["raven", "bat"]},
	&"glacier_shelf": {"land": ["penguin", "penguin", "penguin", "fox", "rabbit", "seal"],
			"sea": ["whale", "seal", "seal"],
			"day": ["seagull", "seagull", "pelican"], "night": ["owl", "owl"]},
	&"midnight_trench": {"land": ["crab", "crab", "lizard", "frog"],
			"sea": ["jellyfish", "jellyfish", "jellyfish", "manta", "shark"],
			"day": ["raven", "bat", "bat"], "night": ["bat", "bat", "owl"]},
}
const FISH_COUNT := 30
const LAND_KINDS := 4             ## this many kinds at most...
const LAND_EACH := 4              ## ...and this many of each, all over the island
const SEA_KINDS := 2
const AIR_KINDS := 2
const JUMP_TIME := 0.85          ## seconds a fish is out of the water
const JUMP_WAIT := Vector2(2.0, 8.0)  ## seconds between one fish's jumps
const SMALL_LAND: Array[String] = ["crab", "frog", "lizard", "rabbit"]

var map: IslandMap
var player: Player


## Creates the critters. They join `world` (the y-sorted scene root), and are
## returned so the caller can free them when the region changes.
func populate(world: Node) -> Array[Node]:
	var made: Array[Node] = []
	var roster: Dictionary = ROSTER.get(map.region.id, ROSTER[&"coral_isles"])
	var species := _school(FISH_COUNT)
	var near := FISH_COUNT * 2 / 3
	for i in FISH_COUNT:
		if i >= species.size():
			break
		var fish := Swimmer.new()
		fish.species = species[i]
		fish.sprite = "fish_%s_portrait" % species[i].id
		fish.is_fish = true
		# Most stay around the island, the rest are out at sea.
		fish.around = map.spawn_position + Vector2(0, -60)
		fish.reach = Vector2(520, 500) if i < near else Vector2(1000, 800)
		made.append(fish)
	for n: String in _kinds(roster["sea"], SEA_KINDS):
		var beast := Swimmer.new()
		beast.sprite = "world_sea_%s" % n
		beast.kind = StringName(n)
		beast.around = map.spawn_position + Vector2(0, -60)
		beast.reach = Vector2(330, 270)
		made.append(beast)
	var herds: Array = []
	for n: String in _kinds(roster["land"], LAND_KINDS):
		for i in LAND_EACH:
			herds.append([n, i])
	for herd: Array in herds:
		var n: String = herd[0]
		var animal := LandAnimal.new()
		animal.wild = herd[1] > 0  # the first of each keeps near the village
		animal.sprite = "world_sea_seal" if n == "seal" else "world_land_%s" % n
		animal.small = n in SMALL_LAND
		animal.beach = n in ["crab", "seal", "penguin"]
		made.append(animal)
	for when: String in ["day", "night"]:
		for n: String in _kinds(roster[when], AIR_KINDS):
			var bird := Flyer.new()
			bird.sprite = "world_air_%s" % n
			bird.insect = n in ["butterfly", "dragonfly"]
			bird.night = when == "night"
			made.append(bird)
	# Land animals walk round trees, rocks and buildings.
	var blocked := map.blocked_rects()
	for c: Node in made:
		if c is LandAnimal:
			(c as LandAnimal).blocked = blocked
		c.set("map", map)
		c.set("player", player)
		world.add_child(c)
	return made


static func _kinds(names: Array, limit: int) -> Array:
	var out: Array = []
	for n: String in names:
		if n not in out and out.size() < limit:
			out.append(n)
	return out


## Which fish are in the water: one of every species of this region, and the
## rest drawn by rarity, so the rare ones stay a sight worth chasing.
func _school(count: int) -> Array[FishData]:
	var pool: Array[FishData] = []
	var per_rarity := {}
	for f in FishDatabase.all():
		if map.region.id in f.region_ids and f.rarity < Rarity.Type.MYTHIC:
			pool.append(f)
			per_rarity[f.rarity] = int(per_rarity.get(f.rarity, 0)) + 1
	var out: Array[FishData] = []
	if pool.is_empty():
		return out
	out.assign(pool)
	var share: Array[float] = [60.0, 26.0, 9.0, 4.0, 1.5]
	var total := 0.0
	for f in pool:
		total += share[f.rarity] / per_rarity[f.rarity]
	while out.size() < count:
		var roll := randf() * total
		for f in pool:
			roll -= share[f.rarity] / per_rarity[f.rarity]
			if roll <= 0.0:
				out.append(f)
				break
	out.shuffle()
	return out


## Shared by the three kinds: a two-frame sprite that shows only when in use.
class Critter extends Node2D:
	var map: IslandMap
	var player: Player
	var sprite := ""
	var _t := randf() * 10.0
	var _face := 1.0

	func art(index: int) -> Texture2D:
		if Art.frame_count(sprite) > 1:
			return Art.frame(sprite, index)
		return Art.texture(sprite)

	func stamp(tex: Texture2D, at: Vector2, scale_by: float, tint := Color.WHITE, turn := 0.0, faces := 1.0) -> void:
		draw_set_transform(at, turn, Vector2(scale_by * _face * faces, scale_by))
		draw_texture(tex, -tex.get_size() / 2.0, tint)
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


## A fish or sea animal. It stays in the water and turns back from the shore.
class Swimmer extends Critter:
	var kind: StringName
	var is_fish := false
	var species: FishData  ## what you would be casting at
	var around := Vector2.ZERO
	var reach := Vector2(300, 200)
	var _vel := Vector2.ZERO
	var _placed := false
	var _leap := 0.0        ## > 0 while out of the water
	var _next_leap := randf_range(3.0, 9.0)
	var _jump := 0.0        ## > 0 while a fish is in the air
	var _next_jump := randf_range(0.5, JUMP_WAIT.y)
	var _ripple := 0.0      ## rings left where it went in or came out
	var _ripple_at := Vector2.ZERO

	func _ready() -> void:
		z_index = -1  # above the sea, below boats and the player
		if is_fish:
			add_to_group("sea_fish")
		_vel = Vector2.from_angle(randf() * TAU) * _speed()
		for i in 60:
			position = around + Vector2(randf_range(-reach.x, reach.x), randf_range(-reach.y, reach.y))
			if _wet(position):
				_placed = true
				break
		visible = _placed

	func _speed() -> float:
		if kind == &"jellyfish":
			return 4.0
		if kind == &"whale":
			return 8.0
		return 26.0 if kind == &"fin" or kind == &"leap" else 16.0

	func _wet(at: Vector2) -> bool:
		var side := 18.0 if kind == &"whale" else 10.0
		return map.depth_at(at) >= 0 and map.depth_at(at + Vector2(side, 0)) >= 0 \
				and map.depth_at(at - Vector2(side, 0)) >= 0 and map.depth_at(at + Vector2(0, 8)) >= 0

	func _process(delta: float) -> void:
		if not _placed:
			return
		_t += delta
		# Fish dart away from your bobber's side of the boat or dock.
		var hurry := 1.0
		if is_fish:
			_update_jump(delta)
		if is_fish and _jump <= 0.0 and player != null and position.distance_to(player.global_position) < 26.0:
			hurry = 2.4
		if _jump > 0.0:
			hurry = 2.2  # a leap carries it forward
		var next := position + _vel * hurry * delta
		if _wet(next + _vel.normalized() * 8.0):
			position = next
		else:
			_vel = _vel.rotated(PI + randf_range(-0.7, 0.7))
		_vel = _vel.rotated(sin(_t * 0.7) * 0.4 * delta)
		if absf(_vel.x) > 1.0:
			_face = signf(_vel.x)
		if kind == &"leap":
			_next_leap -= delta
			if _next_leap <= 0.0:
				_leap = 0.9
				_next_leap = randf_range(5.0, 12.0)
			_leap = maxf(0.0, _leap - delta)
		if Screen.sees(self):
			queue_redraw()

	## Leaps only when the water ahead has room to land in.
	func _update_jump(delta: float) -> void:
		_ripple = maxf(0.0, _ripple - delta)
		if _jump > 0.0:
			_jump -= delta
			if _jump <= 0.0:
				_splash()
				z_index = -1
			return
		_next_jump -= delta
		if _next_jump > 0.0:
			return
		var carry := _vel * 2.2 * JUMP_TIME
		if _wet(position + carry * 0.5) and _wet(position + carry):
			_jump = JUMP_TIME
			z_index = 0
			_splash()
			_next_jump = randf_range(JUMP_WAIT.x, JUMP_WAIT.y)
		else:
			_next_jump = 0.5  # try again once it has turned

	func _splash() -> void:
		_ripple = 0.6
		_ripple_at = position

	## Spray where it broke the surface and rings spreading from that spot.
	func _draw_splash() -> void:
		if _ripple <= 0.0:
			return
		var age := 1.0 - _ripple / 0.6
		var at := _ripple_at - position
		for ring: float in [1.0, 0.55]:
			draw_set_transform(at, 0.0, Vector2(1.0, 0.45))
			draw_arc(Vector2.ZERO, (3.0 + age * 13.0) * ring, 0.0, TAU, 16, Color(1, 1, 1, (1.0 - age) * 0.85), 1.0)
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
		if age < 0.7:
			var splash := Art.frame("effect_splash", mini(int(age / 0.7 * 4.0), 3))
			if splash != null:
				var size := splash.get_size() * 0.8
				draw_texture_rect(splash, Rect2(at - Vector2(size.x / 2.0, size.y - 6.0), size), false)

	func _draw() -> void:
		var tex := art(int(_t * 2.5) % 2)
		if tex == null:
			return
		var wiggle := sin(_t * 7.0) * 0.12
		var ride := Sea.bob(position)
		if is_fish:  # portraits face left
			_draw_splash()
			if _jump > 0.0:  # nose up on the way out, nose down on the way back in
				var p := 1.0 - _jump / JUMP_TIME
				draw_set_transform(Vector2(0, -sin(p * PI) * 24.0), (p - 0.5) * 2.2 * _face, Vector2(-0.8 * _face, 0.8))
				FxAnim.swim(self, tex, Rect2(-tex.get_size() / 2.0, tex.get_size()), _t * 18.0, 4.0)
			else:  # just under the surface
				draw_set_transform(Vector2(0, ride * 0.5), wiggle * 0.4 * _face, Vector2(-0.72 * _face, 0.72))
				FxAnim.swim(self, tex, Rect2(-tex.get_size() / 2.0, tex.get_size()), _t * 9.0, 4.0, Color(0.85, 0.94, 1.0, 0.92))
			draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
			return
		match kind:
			&"fin":
				stamp(tex, Vector2(0, ride), 1.0)
			&"leap":
				if _leap <= 0.0:  # a shadow until it jumps
					stamp(tex, Vector2.ZERO, 0.8, Color(0.2, 0.35, 0.7, 0.55))
					return
				var p := 1.0 - _leap / 0.9
				stamp(tex, Vector2(0, -sin(p * PI) * 22.0), 1.0, Color.WHITE, (p - 0.5) * 1.6 * _face)
				if p < 0.25 or p > 0.75:
					var splash := Art.frame("effect_splash", int(fmod(p * 4.0, 1.0) * 4.0))
					if splash != null:
						draw_texture(splash, Vector2(-splash.get_width() / 2.0, -splash.get_height() + 6.0))
			&"seal":
				stamp(tex, Vector2(0, ride), 0.9, Color(0.8, 0.9, 1.0, 0.95))
			&"whale":
				stamp(tex, Vector2.ZERO, 1.8, Color(0.6, 0.75, 1.0, 0.75))
			_:
				var deep := Color(0.65, 0.82, 1.0, 0.8)
				stamp(tex, Vector2(0, sin(_t * 2.0) * 1.5 + ride * 0.6), 1.0, deep)


## Wanders about on land, pausing often, and hops away when you come close.
class LandAnimal extends Critter:
	var small := false
	var wild := false  ## roams far from the village
	var beach := false  ## stays on the sand near the water
	var blocked: Array[Rect2] = []  ## ground taken up by solid things
	var _home := Vector2.ZERO
	var _goal := Vector2.ZERO
	var _rest := randf_range(0.5, 3.0)
	var _placed := false

	func _ready() -> void:
		for i in 300:
			var at := map.spawn_position + Vector2(randf_range(-190, 190), randf_range(-230, 10))
			if wild:
				at = map.pixel_rect.get_center() + Vector2(randf_range(-520, 520), randf_range(-390, 390))
			if _dry(at) and (not beach or _near_water(at)):
				_home = at
				_placed = true
				break
		position = _home
		_goal = _home
		visible = _placed

	func _near_water(at: Vector2) -> bool:
		for d: Vector2 in [Vector2(40, 0), Vector2(-40, 0), Vector2(0, 40), Vector2(0, -40)]:
			if map.depth_at(at + d) >= 0:
				return true
		return false

	func _dry(at: Vector2) -> bool:
		for r in blocked:
			if r.has_point(at):
				return false
		return map.depth_at(at) == -1 and map.depth_at(at + Vector2(10, 4)) == -1 \
				and map.depth_at(at + Vector2(-10, 4)) == -1 and absf(at.x - map.spawn_position.x) > 22.0

	func _process(delta: float) -> void:
		if not _placed:
			return
		_t += delta
		var near := position.distance_to(player.global_position)
		var speed := 14.0
		if near < 30.0:
			# Straight away if it can, otherwise along the shore.
			var from := (position - player.global_position).normalized()
			for turn: float in [0.0, 0.9, -0.9, 1.7, -1.7]:
				var away := position + from.rotated(turn) * 34.0
				if _dry(away) and _dry(position.move_toward(away, 6.0)):
					_goal = away
					_rest = 0.0
					break
			speed = 48.0
		if _rest > 0.0:
			_rest -= delta
		elif position.distance_to(_goal) < 1.5:
			_rest = randf_range(1.0, 4.0)
			for i in 8:
				var at := _home + Vector2(randf_range(-44, 44), randf_range(-30, 30))
				if _dry(at):
					_goal = at
					break
		else:
			var next := position.move_toward(_goal, speed * delta)
			if absf(next.x - position.x) > 0.01:
				_face = signf(next.x - position.x)
			if _dry(next):
				position = next
			else:
				_goal = position
		if Screen.sees(self):
			queue_redraw()

	func _draw() -> void:
		var moving := _rest <= 0.0
		var tex := art(int(_t * 6.0) % 2 if moving else 0)
		if tex == null:
			return
		var k := 0.75 if small else 1.0
		draw_circle(Vector2(0, -1), 5.0 * k, Color(0, 0, 0, 0.18))
		stamp(tex, Vector2(0, -tex.get_height() * k / 2.0 + (1.0 if moving else 0.0)), k)


## A bird, bat or insect. Crosses the sky near you, with its shadow below.
class Flyer extends Critter:
	var insect := false
	var night := false
	var _vel := Vector2.ZERO
	var _ground := Vector2.ZERO
	var _high := 30.0

	func _ready() -> void:
		z_index = 5
		_high = 14.0 if insect else randf_range(34.0, 60.0)
		_start(true)

	func _start(anywhere: bool) -> void:
		var side := -1.0 if randf() < 0.5 else 1.0
		var speed := randf_range(10.0, 18.0) if insect else randf_range(28.0, 46.0)
		var from_x := randf_range(-240, 240) if anywhere else -side * randf_range(280, 420)
		var centre := map.spawn_position + Vector2(0, -60) if anywhere else player.global_position
		_ground = centre + Vector2(from_x, randf_range(-130, 130))
		_vel = Vector2(side * speed, randf_range(-6, 6))

	func _process(delta: float) -> void:
		_t += delta
		var out := TimeManager.period() == TimeManager.Period.NIGHT
		visible = out == night and not (insect and WorldState.weather in [&"rain", &"storm"])
		if not visible:
			return
		_ground += _vel * delta
		if insect:  # flits about
			_ground += Vector2(sin(_t * 2.3), cos(_t * 3.1)) * 14.0 * delta
		_face = signf(_vel.x)
		var d := _ground - player.global_position
		if absf(d.x) > 440.0 or absf(d.y) > 300.0:
			_start(false)
		position = _ground
		if Screen.sees(self):
			queue_redraw()

	func _draw() -> void:
		var tex := art(int(_t * (9.0 if insect else 5.0)) % 2)
		if tex == null:
			return
		var k := 0.5 if insect else 0.75
		draw_circle(Vector2.ZERO, 3.0 * k + 1.0, Color(0, 0, 0, 0.14))
		stamp(tex, Vector2(0, -_high + sin(_t * 3.0) * 3.0), k)
