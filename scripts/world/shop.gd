class_name Shop
extends Node2D
## A shop plot. Unbuilt: a "for sale" sign. Built: a 48x48 placeholder building
## with a stage. Origin is the bottom centre of the building footprint.
## Interact with [F] to buy it, then to open the auction menu.

@export var region_id: StringName = &"coral_isles"

var interact_range := 40.0
var _body: StaticBody2D


func _ready() -> void:
	add_to_group("interactable")
	GameState.shops_changed.connect(_refresh)
	_refresh()


func is_built() -> bool:
	return region_id in GameState.owned_shops


## Bidder slots: 3 at Shop 1 (upgrades raise this to 8 later).
func bidder_slots() -> int:
	return 3


func prompt_text() -> String:
	if is_built():
		return "Open shop"
	return "Build shop (%d Fish Coins)" % GameState.next_shop_cost()


func interact(_player: Node) -> void:
	if is_built():
		GameState.shop_opened.emit(self)
	else:
		GameState.buy_shop(region_id)


func _refresh() -> void:
	if is_built() and _body == null:
		_body = StaticBody2D.new()
		var shape := CollisionShape2D.new()
		var rect := RectangleShape2D.new()
		rect.size = Vector2(40, 10)
		shape.shape = rect
		shape.position = Vector2(0, -5)
		_body.add_child(shape)
		add_child(_body)
	queue_redraw()


func _draw() -> void:
	var outline := Color("#1b1b2f")
	var font := ThemeDB.fallback_font
	if not is_built():
		draw_rect(Rect2(-1, -16, 2, 16), Color("#6b4423"))
		draw_rect(Rect2(-17, -28, 34, 13), Color("#a8743c"))
		draw_rect(Rect2(-17, -28, 34, 13), outline, false, 1.0)
		draw_string(font, Vector2(-15, -18), "FOR SALE", HORIZONTAL_ALIGNMENT_LEFT, -1, 7, outline)
		return
	# Stage platform in front.
	draw_rect(Rect2(-24, -4, 48, 4), Color("#8b5a2b"))
	draw_rect(Rect2(-24, -4, 48, 4), outline, false, 1.0)
	# Walls
	draw_rect(Rect2(-20, -30, 40, 27), Color("#d9b37a"))
	draw_rect(Rect2(-20, -30, 40, 27), outline, false, 1.0)
	# Door and window
	draw_rect(Rect2(-5, -16, 10, 13), Color("#5e3b1b"))
	draw_rect(Rect2(10, -24, 7, 7), Color("#8fe3f0"))
	draw_rect(Rect2(-17, -24, 7, 7), Color("#8fe3f0"))
	# Striped awning
	for i in 8:
		draw_rect(Rect2(-24 + i * 6, -40, 6, 10), Color("#e8573a") if i % 2 == 0 else Color("#f4f4f8"))
	draw_rect(Rect2(-24, -40, 48, 10), outline, false, 1.0)
	draw_string(font, Vector2(-17, -43), "AUCTION", HORIZONTAL_ALIGNMENT_LEFT, -1, 8, Color("#f5d93a"), 2)
