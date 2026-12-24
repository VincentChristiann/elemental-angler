class_name TouchControls
extends Control
## On-screen stick (left) and cast/reel button (right) for touch screens.
## Shown when the device has a touch screen (or `force` is set); it feeds the same
## input actions as the keyboard, so nothing else in the game needs to know.

const STICK_CENTER := Vector2(60, 214)
const STICK_RADIUS := 36.0
const BUTTON_CENTER := Vector2(424, 214)
const BUTTON_RADIUS := 26.0

## The small buttons: [name, label, centre, radius, when a menu is open].
## A menu shows only the big close button, in the corner over everything.
const BUTTONS: Array = [
	[&"interact", "F", Vector2(422, 162), 20.0, false],
	[&"ui_cancel", "X", Vector2(465, 14), 12.0, true],
	[&"ui_cancel", "||", Vector2(462, 108), 12.0, false],
	[&"world_map", "MAP", Vector2(462, 136), 13.0, false],
	[&"toggle_catches", "BAG", Vector2(462, 165), 13.0, false],
	[&"more", "MORE", Vector2(422, 120), 14.0, false],
]
## Everything else that has a key on a computer.
const MORE: Array = [
	["Journal", &"journal"], ["Skills", &"skills"], ["Elements", &"attunement"],
	["Collection", &"collection"], ["Change bait", &"cycle_bait"], ["Power", &"power"],
	["Radar size", &"minimap"], ["Hide tips", &""], ["Close", &""],
]
const FULL_TILT := 0.92  ## the stick pushed this far means run

var force := false
var _held: Dictionary = {}  # touch index -> button row
var _running := false
var _more: PanelContainer
var _was_modal := false
var _stick_id := -1
var _button_id := -1
var _stick := Vector2.ZERO


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_preset(Control.PRESET_FULL_RECT)
	visible = force or DisplayServer.is_touchscreen_available()
	if visible:
		Touch.on = true
	_build_more()
	if OS.has_feature("mobile"):
		# A tap also arrives as a mouse click: without this, any tap would cast.
		for event in InputMap.action_get_events(&"action"):
			if event is InputEventMouseButton:
				InputMap.action_erase_event(&"action", event)


func _process(_delta: float) -> void:
	if GameState.modal_open != _was_modal:
		_was_modal = GameState.modal_open
		if _was_modal:
			_let_go()
		queue_redraw()


## A menu has opened: stop walking.
func _let_go() -> void:
	_stick_id = -1
	_set_stick(STICK_CENTER)
	_more.visible = false


func _build_more() -> void:
	_more = PanelContainer.new()
	_more.theme = PixelSkin.theme()
	_more.visible = false
	_more.position = Vector2(250, 24)
	var rows := VBoxContainer.new()
	rows.add_theme_constant_override("separation", 2)
	_more.add_child(rows)
	for entry: Array in MORE:
		var b := Button.new()
		b.text = entry[0]
		b.custom_minimum_size = Vector2(130, 22)
		b.focus_mode = Control.FOCUS_NONE
		b.pressed.connect(_chose.bind(entry[0], entry[1]))
		rows.add_child(b)
	add_child(_more)


func _chose(label: String, action: StringName) -> void:
	_more.visible = false
	if label == "Hide tips":
		GameState.tutorial_step = -1
		GameState.notice.emit("Tips hidden. Turn them back on in the pause menu.")
	elif action != &"":
		# Held for a couple of frames, as a key would be.
		_send(action, true)
		await get_tree().process_frame
		await get_tree().process_frame
		_send(action, false)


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


## The small button under a finger (empty = none). A menu shows only X.
func _button_at(at: Vector2) -> Array:
	for b: Array in BUTTONS:
		if b[4] == GameState.modal_open and at.distance_to(b[2]) <= float(b[3]) * 1.3:
			return b
	return []


func _input(event: InputEvent) -> void:
	if not visible:
		return
	if event is InputEventScreenTouch:
		var t := event as InputEvent as InputEventScreenTouch
		if t.pressed:
			if _more.visible and _more.get_global_rect().has_point(t.position):
				return  # the panel's own buttons take it
			var small := _button_at(t.position)
			if not small.is_empty():
				_held[t.index] = small
				if small[0] == &"more":
					_more.visible = not _more.visible
				else:
					_send(small[0], true)
				queue_redraw()
			elif GameState.modal_open:
				pass
			elif _stick_id == -1 and t.position.distance_to(STICK_CENTER) <= STICK_RADIUS * 1.8:
				_stick_id = t.index
				_set_stick(t.position)
			elif _button_id == -1 and t.position.distance_to(BUTTON_CENTER) <= BUTTON_RADIUS * 1.4:
				_button_id = t.index
				Input.action_press(&"action")
				queue_redraw()
		else:
			if _held.has(t.index):
				if _held[t.index][0] != &"more":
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
	var run := _stick.length() >= FULL_TILT
	if run != _running:
		_running = run
		if run:
			Input.action_press(&"run")
		else:
			Input.action_release(&"run")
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
		if b[4] != GameState.modal_open:
			continue
		var on: bool = _held.values().has(b)
		var fill := Color("#8a2f2f", 0.95) if b[4] else Color(0.1, 0.1, 0.2, 0.55)
		draw_circle(b[2], b[3], Color("#f5d93a", 0.6) if on else fill)
		draw_arc(b[2], b[3], 0.0, TAU, 24, Color(1, 1, 1, 0.7), 1.0)
		var size := 12 if b[0] == &"interact" or b[4] else 7
		draw_string(font, b[2] + Vector2(-b[3], size * 0.4), b[1], HORIZONTAL_ALIGNMENT_CENTER, b[3] * 2.0, size, Color.WHITE)
	if GameState.modal_open:
		return
	draw_circle(STICK_CENTER, STICK_RADIUS, Color(1, 1, 1, 0.12))
	draw_arc(STICK_CENTER, STICK_RADIUS, 0.0, TAU, 32, Color("#f5d93a", 0.8) if _running else Color(1, 1, 1, 0.4), 1.0)
	draw_circle(STICK_CENTER + _stick * STICK_RADIUS * 0.6, 12.0, Color(1, 1, 1, 0.35))
	draw_circle(BUTTON_CENTER, BUTTON_RADIUS, Color("#f5d93a", 0.5 if _button_id != -1 else 0.25))
	draw_arc(BUTTON_CENTER, BUTTON_RADIUS, 0.0, TAU, 32, Color(1, 1, 1, 0.5), 1.0)
	draw_string(font, BUTTON_CENTER + Vector2(-BUTTON_RADIUS, 4), "CAST", HORIZONTAL_ALIGNMENT_CENTER, BUTTON_RADIUS * 2.0, 8, Color.WHITE)
