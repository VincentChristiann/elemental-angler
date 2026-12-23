class_name TouchControls
extends Control
## On-screen stick (left) and cast/reel button (right) for touch screens.
## Shown when the device has a touch screen (or `force` is set); it feeds the same
## input actions as the keyboard, so nothing else in the game needs to know.

const STICK_CENTER := Vector2(60, 214)
const STICK_RADIUS := 36.0
const BUTTON_CENTER := Vector2(424, 214)
const BUTTON_RADIUS := 26.0

## The small buttons: [action, label, centre, radius, also shown over menus].
const BUTTONS: Array = [
	[&"interact", "F", Vector2(422, 162), 18.0, false],
	[&"ui_cancel", "X", Vector2(462, 106), 12.0, true],
	[&"world_map", "MAP", Vector2(462, 134), 12.0, false],
	[&"toggle_catches", "BAG", Vector2(462, 162), 12.0, false],
	[&"run", "RUN", Vector2(28, 148), 14.0, false],
]

var force := false
var _held: Dictionary = {}  # touch index -> button row
var _running := false
var _was_modal := false
var _stick_id := -1
var _button_id := -1
var _stick := Vector2.ZERO


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_preset(Control.PRESET_FULL_RECT)
	visible = force or DisplayServer.is_touchscreen_available()
	if OS.has_feature("mobile"):
		# A tap also arrives as a mouse click: without this, any tap would cast.
		for event in InputMap.action_get_events(&"action"):
			if event is InputEventMouseButton:
				InputMap.action_erase_event(&"action", event)


func _process(_delta: float) -> void:
	if GameState.modal_open != _was_modal:
		_was_modal = GameState.modal_open
		queue_redraw()


## Android's back button closes the open menu, or opens the pause menu.
func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_GO_BACK_REQUEST:
		_send(&"ui_cancel", true)
		_send(&"ui_cancel", false)


func _send(action: StringName, pressed: bool) -> void:
	var event := InputEventAction.new()
	event.action = action
	event.pressed = pressed
	Input.parse_input_event(event)


## The small button under a finger (empty = none). Menus hide all but Back.
func _button_at(at: Vector2) -> Array:
	for b: Array in BUTTONS:
		if (b[4] or not GameState.modal_open) and at.distance_to(b[2]) <= float(b[3]) * 1.3:
			return b
	return []


func _input(event: InputEvent) -> void:
	if not visible:
		return
	if event is InputEventScreenTouch:
		var t := event as InputEvent as InputEventScreenTouch
		if t.pressed:
			var small := _button_at(t.position)
			if not small.is_empty():
				_held[t.index] = small
				if small[0] == &"run":  # a switch, so one thumb can still steer
					_running = not _running
					_send(&"run", _running)
				else:
					_send(small[0], true)
				queue_redraw()
			elif GameState.modal_open:
				pass
			elif _stick_id == -1 and t.position.distance_to(STICK_CENTER) <= STICK_RADIUS * 1.6:
				_stick_id = t.index
				_set_stick(t.position)
			elif _button_id == -1 and t.position.distance_to(BUTTON_CENTER) <= BUTTON_RADIUS * 1.4:
				_button_id = t.index
				Input.action_press(&"action")
				queue_redraw()
		else:
			if _held.has(t.index):
				if _held[t.index][0] != &"run":
					_send(_held[t.index][0], false)
				_held.erase(t.index)
				queue_redraw()
			elif t.index == _stick_id:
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
	var font := ThemeDB.fallback_font
	for b: Array in BUTTONS:
		if GameState.modal_open and not b[4]:
			continue
		var on: bool = (b[0] == &"run" and _running) or _held.values().has(b)
		draw_circle(b[2], b[3], Color(0.1, 0.1, 0.2, 0.55) if not on else Color("#f5d93a", 0.6))
		draw_arc(b[2], b[3], 0.0, TAU, 24, Color(1, 1, 1, 0.55), 1.0)
		var size := 12 if b[0] == &"interact" else 7
		draw_string(font, b[2] + Vector2(-b[3], size * 0.4), b[1], HORIZONTAL_ALIGNMENT_CENTER, b[3] * 2.0, size, Color.WHITE)
	if GameState.modal_open:
		return
	draw_circle(STICK_CENTER, STICK_RADIUS, Color(1, 1, 1, 0.12))
	draw_arc(STICK_CENTER, STICK_RADIUS, 0.0, TAU, 32, Color(1, 1, 1, 0.4), 1.0)
	draw_circle(STICK_CENTER + _stick * STICK_RADIUS * 0.6, 12.0, Color(1, 1, 1, 0.35))
	draw_circle(BUTTON_CENTER, BUTTON_RADIUS, Color("#f5d93a", 0.5 if _button_id != -1 else 0.25))
	draw_arc(BUTTON_CENTER, BUTTON_RADIUS, 0.0, TAU, 32, Color(1, 1, 1, 0.5), 1.0)
	draw_string(ThemeDB.fallback_font, BUTTON_CENTER + Vector2(-14, 4), "CAST", HORIZONTAL_ALIGNMENT_LEFT, 28, 8, Color(1, 1, 1, 0.8))
