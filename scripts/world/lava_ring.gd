class_name LavaRing
extends Node2D
## A ring of flowing lava on the Ember Coast around a cache that refills daily.
## Only someone with Lava Step can cross it. [F] opens the cache.

const REGION := &"ember_coast"
const INNER := 14.0
const OUTER := 25.0

var player: Player
var interact_range := 16.0

var _shape: CollisionPolygon2D
var _t := 0.0


## Finds open ground for the ring (null if the island has none).
static func place(map: IslandMap, p: Player) -> LavaRing:
	var taken: Array[Vector2] = [map.spawn_position, map.storehouse_position]
	for s in map.shop_positions:
		taken.append(s + Vector2(0, -16))
	var blocked := map.blocked_rects()
	for d: Dictionary in map.decorations():  # and clear of tall drawings, not just their bases
		var tex := Art.texture(d["sprite"])
		if tex != null and not bool(d["flat"]):
			var at: Vector2 = d["position"]
			blocked.append(Rect2(at - Vector2(tex.get_width() / 2.0, tex.get_height()), tex.get_size()))
	var best := Vector2.INF
	var best_clear := -INF
	for y in range(0, IslandMap.MAP_SIZE.y, 2):
		for x in range(0, IslandMap.MAP_SIZE.x, 2):
			var at := Vector2(x, y) * IslandMap.TILE + Vector2(8, 8)
			var free := true
			for i in 12:
				var edge := at + Vector2.from_angle(TAU * i / 12.0) * (OUTER + 2.0)
				free = free and map.depth_at(edge) == -1
			var ground := Rect2(at - Vector2(OUTER, OUTER), Vector2(OUTER, OUTER) * 2.0).grow(1.0)
			for r in blocked:  # never over a building or a big prop
				free = free and not ground.intersects(r)
			if not free:
				continue
			var clear := INF
			for t in taken:
				clear = minf(clear, at.distance_to(t))
			for r in blocked:
				clear = minf(clear, at.distance_to(r.get_center()))
			if clear > best_clear:
				best_clear = clear
				best = at
	if best == Vector2.INF:
		return null
	var ring := LavaRing.new()
	ring.player = p
	ring.position = best
	map.extra_blocked.append(Rect2(best - Vector2(OUTER, OUTER), Vector2(OUTER, OUTER) * 2.0))
	return ring


func _ready() -> void:
	add_to_group("interactable")
	add_to_group("lava_ring")
	var body := StaticBody2D.new()
	_shape = CollisionPolygon2D.new()
	_shape.build_mode = CollisionPolygon2D.BUILD_SEGMENTS
	var points := PackedVector2Array()
	for i in 24:
		points.append(Vector2.from_angle(TAU * i / 24.0) * OUTER)
	_shape.polygon = points
	body.add_child(_shape)
	add_child(body)


## You can cross with Lava Step; anyone already inside can always walk out.
func passable() -> bool:
	return GameState.power_active(&"lava_step") or player.global_position.distance_to(global_position) < OUTER


func looted() -> bool:
	return (GameState.town_today()["robbed"] as Array).has("lava_cache")


func prompt_text() -> String:
	return "The cache is empty until tomorrow" if looted() else "Open the ember cache"


func interact(_p: Node) -> void:
	if looted():
		return
	(GameState.town_today()["robbed"] as Array).append("lava_cache")
	var coins := randi_range(150, 300)
	GameState.gold += coins
	Inventory._add_essence(Element.Type.FIRE, 10.0)
	Audio.play(&"coin")
	GameState.notice.emit("The ember cache holds %d coins and 10 Fire essence." % coins)


func _process(delta: float) -> void:
	_t += delta
	_shape.disabled = passable()
	queue_redraw()


func _draw() -> void:
	var mid := (INNER + OUTER) / 2.0
	draw_arc(Vector2.ZERO, mid, 0.0, TAU, 40, Color("#3a1c14"), OUTER - INNER + 4.0)
	draw_arc(Vector2.ZERO, mid, 0.0, TAU, 40, Color("#e8573a"), OUTER - INNER - 2.0)
	for i in 14:
		var a := TAU * i / 14.0 + _t * 0.35
		var r := mid + sin(_t * 2.0 + i) * 3.0
		draw_rect(Rect2(Vector2.from_angle(a) * r - Vector2(2, 2), Vector2(4, 4)),
				Color("#ffd27a") if i % 2 == 0 else Color("#ff8a3a"))
	# The chest in the middle.
	var chest := Rect2(-7, -8, 14, 11)
	draw_rect(chest.grow(1), Color("#1b1b2f"))
	draw_rect(chest, Color("#8a5a32"))
	draw_rect(Rect2(-7, -8, 14, 4), Color("#5a3a20") if looted() else Color("#c08a4a"))
	draw_rect(Rect2(-1, -4, 3, 4), Color("#f5d93a"))
