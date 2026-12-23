class_name Prop
extends Node2D
## A standing decoration (palm, rock, hut). Origin is where it meets the ground,
## so it sorts correctly against the player. Only exists visually (and only
## blocks the way) while its sprite is in use.

var sprite := ""
## Size of the solid part at the base (zero = walk through it).
var solid := Vector2.ZERO

var _shape: CollisionShape2D


func _ready() -> void:
	if solid != Vector2.ZERO:
		add_to_group("solid_prop")
		var body := StaticBody2D.new()
		_shape = CollisionShape2D.new()
		var rect := RectangleShape2D.new()
		rect.size = solid
		_shape.shape = rect
		_shape.position = Vector2(0, -solid.y / 2.0)
		body.add_child(_shape)
		add_child(body)
	Settings.changed.connect(_refresh)
	_refresh()


func footprint() -> Rect2:
	return Rect2(global_position + Vector2(-solid.x / 2.0, -solid.y), solid)


func blocks(p: Vector2) -> bool:
	return visible and solid != Vector2.ZERO and footprint().grow(6.0).has_point(p)


func _refresh() -> void:
	visible = Art.texture(sprite) != null
	if _shape != null:
		_shape.set_deferred("disabled", not visible)
	queue_redraw()


func _draw() -> void:
	var tex := Art.texture(sprite)
	if tex != null:
		draw_texture(tex, Vector2(-tex.get_width() / 2.0, -tex.get_height() + 2.0))
