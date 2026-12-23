class_name Title
extends Node2D
## The first screen: Continue, New game, Options, Credits and Quit over a live view of
## the starter island. Nothing is saved or ticks while it is up.

const GAME := "res://scenes/main.tscn"
const FISH := ["ripple_guppy", "reef_wrasse", "pearl_octopus", "tidecaller_turtle"]

var continue_btn: Button
var new_btn: Button
var options: OptionsMenu
var credits: CreditsMenu

var _menu: VBoxContainer
var _camera: Camera2D
var _centre := Vector2.ZERO
var _confirm_t := 0.0
var _t := 0.0
var _saving := true


func _ready() -> void:
	# No autosave and no clock while the menu is up, and a clean slate for loading.
	_saving = SaveSystem.enabled
	SaveSystem.enabled = false
	SaveSystem.loaded_player_pos = Vector2.INF
	SaveSystem.offline_seconds = 0.0
	GameState.reset()
	Inventory.reset()
	WorldState.reset()
	WorldState.set_weather(&"clear", 24.0)
	GameState.modal_open = true
	_build_backdrop()
	_build_menu()


func _build_backdrop() -> void:
	var map := IslandMap.new()
	map.region = GameState.regions[&"coral_isles"]
	map.z_index = -1
	add_child(map)
	var sea := Sea.new()
	sea.map = map
	add_child(sea)
	for d: Dictionary in map.decorations():
		if not d["flat"]:
			var prop := Prop.new()
			prop.sprite = d["sprite"]
			prop.solid = d["solid"]
			prop.position = d["position"]
			add_child(prop)
	for i in 34:
		var fish := Wildlife.Swimmer.new()
		fish.sprite = "fish_%s_portrait" % FISH[i % FISH.size()]
		fish.is_fish = true
		fish.map = map
		fish.around = map.spawn_position + Vector2(0, -50)
		fish.reach = Vector2(240, 150)
		add_child(fish)
	_centre = map.spawn_position + Vector2(0, -30)
	_camera = Camera2D.new()
	_camera.position = _centre
	add_child(_camera)
	_camera.make_current()


func _build_menu() -> void:
	var layer := CanvasLayer.new()
	add_child(layer)
	var root := Control.new()
	root.size = Vector2(480, 270)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(root)
	var shade := ColorRect.new()
	shade.color = Color(0.05, 0.06, 0.14, 0.35)
	shade.size = root.size
	shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(shade)

	var title := Label.new()
	title.text = "Elemental Angler"
	title.position = Vector2(0, 24)
	title.size = Vector2(480, 44)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 34)
	title.add_theme_color_override("font_color", PixelSkin.GOLD)
	title.add_theme_color_override("font_outline_color", Color("#1b1b2f"))
	title.add_theme_constant_override("outline_size", 8)
	root.add_child(title)

	_menu = VBoxContainer.new()
	_menu.position = Vector2(170, 84)
	_menu.size = Vector2(140, 0)
	_menu.add_theme_constant_override("separation", 4)
	root.add_child(_menu)
	continue_btn = _button("Continue", start_game)
	continue_btn.visible = SaveSystem.has_save()
	new_btn = _button("New game", new_game)
	_button("Options", func() -> void:
		_menu.visible = false
		options.open())
	_button("Credits", func() -> void:
		_menu.visible = false
		credits.open())
	_button("Quit", func() -> void: get_tree().quit())

	var version := Label.new()
	version.text = "v%s" % ProjectSettings.get_setting("application/config/version", "")
	version.position = Vector2(6, 254)
	version.add_theme_font_size_override("font_size", 8)
	root.add_child(version)

	options = OptionsMenu.new()
	root.add_child(options)
	options.visibility_changed.connect(func() -> void:
		_menu.visible = not options.visible
		if not options.visible:
			GameState.set_deferred("modal_open", true)  # close() restarts the clock after this
			_focus())
	credits = CreditsMenu.new()
	root.add_child(credits)
	credits.visibility_changed.connect(func() -> void:
		_menu.visible = not credits.visible
		title.visible = not credits.visible
		if not credits.visible:
			_focus())
	title.visible = true
	_focus()


func _button(text: String, cb: Callable) -> Button:
	var b := Button.new()
	b.text = text
	b.pressed.connect(cb)
	_menu.add_child(b)
	return b


## Keyboard and gamepad start on the most likely choice.
func _focus() -> void:
	(continue_btn if continue_btn.visible else new_btn).grab_focus()


## Loads the save if there is one; otherwise the game opens the character creator.
func start_game() -> void:
	SaveSystem.enabled = _saving
	GameState.modal_open = false
	get_tree().change_scene_to_file(GAME)


## A second press is needed when it would erase a save.
func new_game() -> void:
	if SaveSystem.has_save() and _saving:
		if _confirm_t <= 0.0:
			_confirm_t = 3.0
			new_btn.text = "Erase your save?"
			return
		SaveSystem.delete_save()
	start_game()


func _process(delta: float) -> void:
	_t += delta
	_camera.position = _centre + Vector2(sin(_t * 0.12) * 40.0, cos(_t * 0.17) * 10.0)
	if _confirm_t > 0.0:
		_confirm_t -= delta
		if _confirm_t <= 0.0:
			new_btn.text = "New game"
