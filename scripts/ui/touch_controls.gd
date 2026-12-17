class_name TouchControls
extends Control
## On-screen stick (left) and cast/reel button (right) for touch screens.
## Shown when the device has a touch screen (or `force` is set); it feeds the same
## input actions as the keyboard, so nothing else in the game needs to know.

const STICK_CENTER := Vector2(60, 214)
const STICK_RADIUS := 36.0
const BUTTON_CENTER := Vector2(424, 214)
const BUTTON_RADIUS := 26.0

var force := false
var _stick_id := -1
var _button_id := -1
var _stick := Vector2.ZERO


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_preset(Control.PRESET_FULL_RECT)
	visible = force or DisplayServer.is_touchscreen_available()


func _input(event: InputEvent) -> void:
	if not visible:
		return
	if event is InputEventScreenTouch:
		var t := event as InputEvent as InputEventScreenTouch
		if t.pressed:
			if _stick_id == -1 and t.position.distance_to(STICK_CENTER) <= STICK_RADIUS * 1.6:
				_stick_id = t.index
				_set_stick(t.position)
			elif _button_id == -1 and t.position.distance_to(BUTTON_CENTER) <= BUTTON_RADIUS * 1.4:
				_button_id = t.index
				Input.action_press(&"action")
				queue_redraw()
		else:
			if t.index == _stick_id:
				_stick_id = -1
				_set_stick(STICK_CENTER)
			elif t.index == _button_id:
				_button_id = -1
				Input.action_release(&"action")
				queue_redraw()
	elif event is InputEventScreenDrag and (event as InputEventScreenDrag).index == _stick_id:
		_set_stick((event as InputEventScreenDrag).position)


func _set_stick(pos: Vector2) -> void:
	_stick = ((pos - STICK_CENTER) / STICK_RADIUS).limit_length(1.0)
	if _stick_id == -1:
		_stick = Vector2.ZERO
	_axis(&"move_left", &"move_right", _stick.x)
	_axis(&"move_up", &"move_down", _stick.y)
	queue_redraw()


func _axis(neg: StringName, pos: StringName, v: float) -> void:
	if v < -0.25:
		Input.action_press(neg, -v)
		Input.action_release(pos)
	elif v > 0.25:
		Input.action_press(pos, v)
		Input.action_release(neg)
	else:
		Input.action_release(neg)
		Input.action_release(pos)


func _draw() -> void:
	draw_circle(STICK_CENTER, STICK_RADIUS, Color(1, 1, 1, 0.12))
	draw_arc(STICK_CENTER, STICK_RADIUS, 0.0, TAU, 32, Color(1, 1, 1, 0.4), 1.0)
	draw_circle(STICK_CENTER + _stick * STICK_RADIUS * 0.6, 12.0, Color(1, 1, 1, 0.35))
	draw_circle(BUTTON_CENTER, BUTTON_RADIUS, Color("#f5d93a", 0.5 if _button_id != -1 else 0.25))
	draw_arc(BUTTON_CENTER, BUTTON_RADIUS, 0.0, TAU, 32, Color(1, 1, 1, 0.5), 1.0)
	draw_string(ThemeDB.fallback_font, BUTTON_CENTER + Vector2(-14, 4), "CAST", HORIZONTAL_ALIGNMENT_LEFT, 28, 8, Color(1, 1, 1, 0.8))
