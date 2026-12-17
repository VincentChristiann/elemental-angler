class_name AttunementMenu
extends PanelContainer
## The attunement tree: spend essence to unlock each element's three powers,
## pick the (up to) two active elements and, with an Elemental rod, the rod's
## element. Two active elements that form a pair unlock a fusion power.

var _root: VBoxContainer
var _header: Label
var _cols: HBoxContainer
var _fusion: Label
var _page := 0
var _page_btn: Button
const PER_PAGE := 3


func _ready() -> void:
	visible = false
	custom_minimum_size = Vector2(456, 246)
	size = Vector2(456, 246)
	position = Vector2(12, 12)
	clip_contents = true
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color("#14162b")
	sb.border_color = Color("#3a4470")
	sb.set_border_width_all(1)
	sb.set_content_margin_all(6)
	add_theme_stylebox_override("panel", sb)
	_root = VBoxContainer.new()
	_root.add_theme_constant_override("separation", 3)
	add_child(_root)
	var head := HBoxContainer.new()
	_root.add_child(head)
	_header = Label.new()
	_header.custom_minimum_size = Vector2(330, 0)
	head.add_child(_header)
	_page_btn = Button.new()
	_page_btn.focus_mode = Control.FOCUS_NONE
	_page_btn.pressed.connect(func() -> void:
		_page = (_page + 1) % _pages()
		_refresh())
	head.add_child(_page_btn)
	_cols = HBoxContainer.new()
	_cols.add_theme_constant_override("separation", 6)
	_root.add_child(_cols)
	_fusion = Label.new()
	_fusion.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_fusion.custom_minimum_size = Vector2(440, 0)
	_fusion.add_theme_font_size_override("font_size", 8)
	_root.add_child(_fusion)
	GameState.powers_changed.connect(func() -> void:
		if visible:
			_refresh())
	Inventory.essence_changed.connect(func(_e: int, _n: int) -> void:
		if visible:
			_refresh())


func open() -> void:
	GameState.modal_open = true
	visible = true
	_refresh()


func close() -> void:
	visible = false
	GameState.modal_open = false


func _unhandled_input(event: InputEvent) -> void:
	if visible and (event.is_action_pressed("ui_cancel") or event.is_action_pressed("attunement")):
		close()
		get_viewport().set_input_as_handled()


func _pages() -> int:
	return maxi(1, ceili(GameState.tree_elements().size() / float(PER_PAGE)))


func _refresh() -> void:
	var rod := GameState.rod
	var rod_text := "Rod: %s" % rod.display_name
	if rod.element_slots > 0:
		var names: PackedStringArray = []
		for e in GameState.effective_rod_elements():
			names.append(Element.name_of(e))
		rod_text += " (%d slot%s: %s)" % [rod.element_slots, "" if rod.element_slots == 1 else "s", ", ".join(names) if not names.is_empty() else "empty"]
	else:
		rod_text += " (needs Elemental Rod for an element)"
	_header.text = "Attunement ([T] close)  %s" % rod_text

	for c in _cols.get_children():
		c.queue_free()
	var trees := GameState.tree_elements()
	_page = clampi(_page, 0, _pages() - 1)
	for i in range(_page * PER_PAGE, mini(trees.size(), (_page + 1) * PER_PAGE)):
		_cols.add_child(_column(trees[i]))
	_page_btn.visible = _pages() > 1
	_page_btn.text = "More (%d/%d)" % [_page + 1, _pages()]

	var f := GameState.active_fusion()
	if f != null:
		_fusion.text = "Fusion: %s (%s + %s). %s" % [f.display_name, Element.name_of(f.element_a), Element.name_of(f.element_b), f.description]
		_fusion.add_theme_color_override("font_color", Color("#f5d93a"))
	else:
		_fusion.text = "Fusion: switch on two attuned elements to unlock a fusion power."
		_fusion.add_theme_color_override("font_color", Color("#9aa0c0"))


func _column(element: int) -> Control:
	var col := VBoxContainer.new()
	col.custom_minimum_size = Vector2(142, 0)
	col.add_theme_constant_override("separation", 0)
	var title := Label.new()
	title.text = "%s   essence %d" % [Element.name_of(element), Inventory.essence_of(element)]
	title.add_theme_color_override("font_color", Element.color_of(element))
	col.add_child(title)
	for tier in [1, 2, 3]:
		var p := GameState.power_for(element, tier)
		if p == null:
			continue
		var b := Button.new()
		b.focus_mode = Control.FOCUS_NONE
		if GameState.is_unlocked(p.id):
			b.text = "[x] %s" % p.display_name
			b.disabled = true
		else:
			b.text = "%s (%d)" % [p.display_name, p.cost] if p.cost_element < 0 \
					else "%s (%d %s)" % [p.display_name, p.cost, Element.name_of(p.cost_element)]
			b.disabled = not GameState.can_unlock(p) or Inventory.essence_of(p.cost_element_type()) < p.cost
			b.pressed.connect(func() -> void: GameState.unlock_power(p.id))
		col.add_child(b)
		var d := Label.new()
		d.text = "%s: %s%s" % [p.category(), p.description, "" if p.implemented else " [later]"]
		d.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		d.custom_minimum_size = Vector2(138, 0)
		d.add_theme_font_size_override("font_size", 8)
		d.add_theme_color_override("font_color", Color("#9aa0c0"))
		col.add_child(d)
	var row := HBoxContainer.new()
	col.add_child(row)
	var active := CheckBox.new()
	active.text = "Active"
	active.focus_mode = Control.FOCUS_NONE
	active.disabled = not GameState.attuned(element)
	active.button_pressed = element in GameState.active_elements
	active.toggled.connect(func(on: bool) -> void: GameState.set_active(element, on))
	row.add_child(active)
	var rod_cb := CheckBox.new()
	rod_cb.text = "Rod"
	rod_cb.focus_mode = Control.FOCUS_NONE
	rod_cb.disabled = not GameState.rod.element_slot or not GameState.can_load_element(element)
	rod_cb.button_pressed = element in GameState.effective_rod_elements()
	rod_cb.toggled.connect(func(on: bool) -> void: GameState.set_rod_slot(element, on))
	row.add_child(rod_cb)
	return col
