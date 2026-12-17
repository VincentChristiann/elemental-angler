class_name Hud
extends CanvasLayer
## Gold/day readout, prompts, catch popup and the catch list (Tab / I).

const VIEW := Vector2(480, 270)
const POPUP_TIME := 3.5

var _fisher: FishingController
var _root: Control
var _top_label: Label
var _prompt: Label
var _notice: Label
var _notice_t := 0.0
var _meters: FishingMeters

var _popup: PanelContainer
var _popup_icon: FishIcon
var _popup_name: Label
var _popup_info: Label
var _popup_price: Label
var _popup_essence: Label
var _popup_t := 0.0

var _list: PanelContainer
var _list_rows: VBoxContainer
var _list_essence: Label


func _ready() -> void:
	layer = 10
	_root = Control.new()
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.theme = _make_theme()
	add_child(_root)

	_meters = FishingMeters.new()
	_meters.set_anchors_preset(Control.PRESET_FULL_RECT)
	_meters.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(_meters)

	_top_label = _label(Vector2(6, 4))
	_prompt = _label(Vector2(0, 236))
	_prompt.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	_prompt.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_prompt.offset_top = -36
	_prompt.offset_bottom = -22
	_prompt.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_notice = _label(Vector2(0, 24))
	_notice.set_anchors_preset(Control.PRESET_CENTER_TOP)
	_notice.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_notice.offset_top = 24
	_notice.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_notice.add_theme_color_override("font_color", Color("#ffd27a"))

	_build_popup()
	_build_list()

	GameState.gold_changed.connect(func(_g: int) -> void: _refresh_top())
	GameState.day_changed.connect(func(_d: int) -> void: _refresh_top())
	_refresh_top()


func bind(fisher: FishingController) -> void:
	_fisher = fisher
	_meters.fisher = fisher
	fisher.notice.connect(show_notice)
	fisher.fish_lost.connect(show_notice)
	fisher.fish_landed.connect(_show_catch)


func show_notice(text: String) -> void:
	_notice.text = text
	_notice.modulate.a = 1.0
	_notice_t = 2.2


func _process(delta: float) -> void:
	if Input.is_action_just_pressed("toggle_catches"):
		_toggle_list()
	if _notice_t > 0.0:
		_notice_t -= delta
		_notice.modulate.a = clampf(_notice_t / 0.6, 0.0, 1.0)
	if _popup.visible:
		_popup_t -= delta
		if _popup_t <= 0.0:
			_popup.visible = false
	if _fisher != null:
		_prompt.text = _prompt_text()
		_fisher.input_locked = _list.visible


func _prompt_text() -> String:
	match _fisher.state:
		FishingController.State.IDLE:
			return "Face the water and hold [Space] to cast   |   [Tab] catches"
		FishingController.State.CHARGING:
			return "Release to cast!"
		FishingController.State.WAITING:
			return "Wait for a bite..."
		FishingController.State.BITE:
			return "!! HOOK IT NOW [Space] !!"
		FishingController.State.REELING:
			return "Hold [Space] to raise tension. Keep the marker in the zone!"
	return ""


# --- Top bar -----------------------------------------------------------------

func _refresh_top() -> void:
	var region := GameState.current_region.display_name if GameState.current_region else ""
	_top_label.text = "%s   Gold: %d   Day %d" % [region, GameState.gold, GameState.day]


# --- Catch popup -------------------------------------------------------------

func _build_popup() -> void:
	_popup = PanelContainer.new()
	_popup.visible = false
	_popup.set_anchors_preset(Control.PRESET_CENTER_TOP)
	_popup.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_popup.offset_top = 50
	_root.add_child(_popup)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	_popup.add_child(row)
	_popup_icon = FishIcon.new()
	_popup_icon.custom_minimum_size = Vector2(48, 48)
	row.add_child(_popup_icon)
	var col := VBoxContainer.new()
	row.add_child(col)
	_popup_name = Label.new()
	_popup_info = Label.new()
	_popup_price = Label.new()
	_popup_essence = Label.new()
	for l in [_popup_name, _popup_info, _popup_price, _popup_essence]:
		col.add_child(l)


func _show_catch(fish: FishData) -> void:
	_popup_icon.set_fish(fish)
	_popup_name.text = "Caught: %s!" % fish.display_name
	_popup_name.add_theme_color_override("font_color", Rarity.color_of(fish.rarity))
	_popup_info.text = "%s  -  %s" % [Rarity.name_of(fish.rarity), Element.name_of(fish.element)]
	_popup_price.text = "Base price: %d gold" % fish.base_price
	_popup_essence.text = "+%d %s essence" % [fish.essence_value(), Element.name_of(fish.element)]
	_popup.reset_size()
	_popup.visible = true
	_popup_t = POPUP_TIME


# --- Catch list --------------------------------------------------------------

func _build_list() -> void:
	_list = PanelContainer.new()
	_list.visible = false
	_list.set_anchors_preset(Control.PRESET_CENTER)
	_list.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_list.grow_vertical = Control.GROW_DIRECTION_BOTH
	_root.add_child(_list)
	var col := VBoxContainer.new()
	_list.add_child(col)
	var title := Label.new()
	title.text = "Tank  ([Tab] to close)"
	col.add_child(title)
	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(250, 130)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	col.add_child(scroll)
	_list_rows = VBoxContainer.new()
	scroll.add_child(_list_rows)
	_list_essence = Label.new()
	_list_essence.add_theme_color_override("font_color", Color("#8fe3f0"))
	col.add_child(_list_essence)


func _toggle_list() -> void:
	_list.visible = not _list.visible
	if _list.visible:
		_refresh_list()


func _refresh_list() -> void:
	for c in _list_rows.get_children():
		c.queue_free()
	if Inventory.catches.is_empty():
		var empty := Label.new()
		empty.text = "No catches yet. Cast a line!"
		_list_rows.add_child(empty)
	for i in range(Inventory.catches.size() - 1, -1, -1):
		var rec := Inventory.catches[i]
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 6)
		var icon := FishIcon.new()
		icon.custom_minimum_size = Vector2(22, 14)
		icon.set_fish(rec.fish)
		row.add_child(icon)
		var l := Label.new()
		l.text = "%s  %dg  fresh %d%%" % [rec.fish.display_name, rec.fish.base_price,
				roundi(rec.freshness(GameState.day) * 100.0)]
		l.add_theme_color_override("font_color", Rarity.color_of(rec.fish.rarity))
		row.add_child(l)
		_list_rows.add_child(row)
	var parts: PackedStringArray = []
	for e in Element.NAMES.size():
		if Inventory.essence_of(e) > 0:
			parts.append("%s %d" % [Element.name_of(e), Inventory.essence_of(e)])
	_list_essence.text = "Essence: " + (", ".join(parts) if not parts.is_empty() else "none")


# --- Helpers -----------------------------------------------------------------

func _label(pos: Vector2) -> Label:
	var l := Label.new()
	l.position = pos
	_root.add_child(l)
	return l


func _make_theme() -> Theme:
	var t := Theme.new()
	t.default_font_size = 10
	t.set_color("font_color", "Label", Color("#f4f4f8"))
	t.set_color("font_outline_color", "Label", Color("#1b1b2f"))
	t.set_constant("outline_size", "Label", 3)
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.08, 0.09, 0.17, 0.94)
	sb.border_color = Color("#3a4470")
	sb.set_border_width_all(1)
	sb.set_content_margin_all(6)
	t.set_stylebox("panel", "PanelContainer", sb)
	return t
