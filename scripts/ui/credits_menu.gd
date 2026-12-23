class_name CreditsMenu
extends PanelContainer
## Who and what made the game, with the licence notices that must ship with it.

## The maker's name for the first line of the credits (left out while empty).
const AUTHOR := ""
const FONT_LICENSE := "res://assets/fonts/OFL.txt"

var _scroll: ScrollContainer
var _back: Button
var _text: Label


func _ready() -> void:
	visible = false
	size = Vector2(440, 246)
	position = Vector2(20, 12)
	clip_contents = true
	var root := VBoxContainer.new()
	add_child(root)
	var title := Label.new()
	title.text = "Credits"
	title.add_theme_color_override("font_color", PixelSkin.GOLD)
	root.add_child(title)
	_scroll = ScrollContainer.new()
	_scroll.custom_minimum_size = Vector2(424, 186)
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	root.add_child(_scroll)
	_text = Label.new()
	_text.custom_minimum_size = Vector2(412, 0)
	_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_text.add_theme_font_size_override("font_size", 8)
	_text.text = text()
	_scroll.add_child(_text)
	_back = Button.new()
	_back.text = "Back"
	_back.pressed.connect(close)
	root.add_child(_back)


static func text() -> String:
	var lines := PackedStringArray(["ELEMENTAL ANGLER", ""])
	if AUTHOR != "":
		lines.append_array(["Game design", AUTHOR, ""])
	lines.append_array([
		"Programming", "Built with Claude Code", "",
		"Pixel art", "Characters, fish, scenery and icons made with SpriteCook",
		"Boats modelled and rendered in Blender", "",
		"Sound and music", "Made by the game's own code", "",
		"Engine", "Godot Engine (godotengine.org)", "",
		"Font", "Pixelify Sans, SIL Open Font License 1.1", "",
		"----- Godot Engine licence -----", "", Engine.get_license_text(), "",
		"Portions of this software are copyright (c) 2025 The FreeType Project (www.freetype.org). All rights reserved.", "",
		"ENet: copyright (c) 2002-2024 Lee Salzman (MIT licence, terms as above).",
		"Mbed TLS: copyright The Mbed TLS Contributors (Apache License 2.0).", "",
		"----- Pixelify Sans licence -----", "", FileAccess.get_file_as_string(FONT_LICENSE),
	])
	return "\n".join(lines)


func open() -> void:
	visible = true
	_scroll.scroll_vertical = 0
	_back.grab_focus()


func close() -> void:
	visible = false


## Up and down scroll, so a keyboard or gamepad can read it all.
func _process(delta: float) -> void:
	if not visible:
		return
	var way := Input.get_axis("ui_up", "ui_down")
	if way != 0.0:
		_scroll.scroll_vertical += roundi(way * 160.0 * delta)


func _unhandled_input(event: InputEvent) -> void:
	if visible and event.is_action_pressed("ui_cancel"):
		close()
		get_viewport().set_input_as_handled()
