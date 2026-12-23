class_name StorehouseMenu
extends PanelContainer
## The storehouse: a board of every fish species, a fish tank shared by all
## islands, your rods and tackle, and a tally of valuables.

const TABS := ["Fish board", "Fish tank", "Rods & tackle", "Vault"]
const DIM := Color("#6a6f8c")

var tab := 0
var _tab_buttons: Array[Button] = []
var _rows: VBoxContainer
var _scroll: ScrollContainer


func _ready() -> void:
	visible = false
	size = Vector2(456, 246)
	position = Vector2(12, 12)
	clip_contents = true
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color("#14162b")
	sb.border_color = Color("#3a4470")
	sb.set_border_width_all(1)
	sb.set_content_margin_all(6)
	add_theme_stylebox_override("panel", sb)
	var root := VBoxContainer.new()
	add_child(root)
	var head := HBoxContainer.new()
	root.add_child(head)
	for i in TABS.size():
		var b := _button(TABS[i], show_tab.bind(i))
		head.add_child(b)
		_tab_buttons.append(b)
	head.add_child(_button("Close", close))
	_scroll = ScrollContainer.new()
	_scroll.custom_minimum_size = Vector2(440, 212)
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	root.add_child(_scroll)
	_rows = VBoxContainer.new()
	_rows.add_theme_constant_override("separation", 2)
	_scroll.add_child(_rows)


func open() -> void:
	GameState.modal_open = true
	visible = true
	show_tab(0)
	_tab_buttons[0].grab_focus()


func close() -> void:
	visible = false
	GameState.modal_open = false


func _unhandled_input(event: InputEvent) -> void:
	if visible and event.is_action_pressed("ui_cancel"):
		close()
		get_viewport().set_input_as_handled()


func show_tab(i: int) -> void:
	tab = i
	for n in _tab_buttons.size():
		_tab_buttons[n].disabled = n == i
	for c in _rows.get_children():
		_rows.remove_child(c)
		c.queue_free()
	_scroll.scroll_vertical = 0
	match i:
		0: _board()
		1: _tank()
		2: _tackle()
		3: _vault()


# --- Fish board ----------------------------------------------------------------

func _board() -> void:
	var all := FishDatabase.all()
	_line("Species caught: %d of %d" % [GameState.species_caught.size(), all.size()])
	var grid := GridContainer.new()
	grid.columns = 5
	grid.add_theme_constant_override("h_separation", 3)
	grid.add_theme_constant_override("v_separation", 3)
	_rows.add_child(grid)
	for f in all:
		var caught := GameState.species_caught.has(f.id)
		var cell := VBoxContainer.new()
		cell.custom_minimum_size = Vector2(83, 0)
		cell.add_theme_constant_override("separation", 0)
		var icon := FishIcon.new()
		icon.custom_minimum_size = Vector2(83, 28)
		icon.set_fish(f)
		if not caught:
			icon.modulate = Color(0.08, 0.08, 0.14)  # silhouette
		cell.add_child(icon)
		var count := int(GameState.catch_counts.get(f.id, 0))
		var name_label := _label(f.display_name if caught else "???", Rarity.color_of(f.rarity) if caught else DIM)
		name_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		name_label.clip_text = true
		cell.add_child(name_label)
		var sub := _label(("x%d  %s" % [count, Element.name_of(f.element)] if count > 0 else Element.name_of(f.element)) if caught
				else Rarity.name_of(f.rarity), DIM)
		sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		cell.add_child(sub)
		grid.add_child(cell)


# --- Fish tank ------------------------------------------------------------------

func _tank() -> void:
	var key := Inventory.HOME_TANK
	_line("Storehouse tank: %d/%d slots   Carried: %d/%d" % [Inventory.tank_used(key), Inventory.tank_capacity(key),
			Inventory.carried_count(), Inventory.carry_capacity])
	_line("Extra space: fish age here as in a basic shop tank (5% a day).", DIM)
	_line("In the tank", DIM)
	var inside := Inventory.records_in(key)
	for r in inside:
		_fish_row(r, "Take out", Inventory.can_carry_more(), Inventory.take_from_shop_tank.bind(r))
	if inside.is_empty():
		_line("  (empty)", DIM)
	_line("Carried", DIM)
	var any := false
	for r in Inventory.catches:
		if r.shop_key == "":
			any = true
			_fish_row(r, "Store", Inventory.tank_free(key) >= r.slots(), Inventory.move_to_shop_tank.bind(r, key))
	if not any:
		_line("  (nothing)", DIM)


func _fish_row(r: CatchRecord, verb: String, enabled: bool, action: Callable) -> void:
	var row := HBoxContainer.new()
	var icon := FishIcon.new()
	icon.custom_minimum_size = Vector2(24, 14)
	icon.set_fish(r.fish)
	row.add_child(icon)
	var l := _label("%s  %d%% fresh  %d slot%s" % [r.title(), roundi(r.freshness() * 100.0), r.slots(),
			"" if r.slots() == 1 else "s"], Rarity.color_of(r.fish.rarity))
	l.custom_minimum_size = Vector2(300, 0)
	row.add_child(l)
	var b := _button(verb, func() -> void:
		action.call()
		show_tab(1))
	b.disabled = not enabled
	row.add_child(b)
	_rows.add_child(row)


# --- Rods and tackle ---------------------------------------------------------

func _tackle() -> void:
	_line("Rods (%d)" % GameState.owned_rods.size(), DIM)
	for o in GameState.owned_rods:
		var tier: int = o["tier"]
		var fam: StringName = o["family"]
		var rod := GameState.rod_for_tier(tier)
		var held := tier == GameState.rod.tier and fam == GameState.rod_family
		_item_row("rod_%s" % rod.id, "%s (%s)  lands up to %s" % [rod.display_name, GameState.FAMILIES[fam]["name"],
				Rarity.name_of(rod.max_rarity)], "In hand" if held else "Equip", not held, func() -> void:
			GameState.equip_rod(tier, fam))
	_line("Bait (attach one for your next cast)", DIM)
	var any := false
	for b in GameState.baits:
		var n := GameState.bait_count(b.id)
		if n <= 0:
			continue
		any = true
		var on := GameState.attached_bait == b.id
		var id := b.id
		_item_row("bait_%s" % id, "%s  x%d" % [b.display_name, n], "Remove" if on else "Attach", true, func() -> void:
			GameState.attach_bait(&"" if on else id))
	if not any:
		_line("  (none: buy bait at a shop's Supplies tab)", DIM)


func _item_row(sprite: String, text: String, verb: String, enabled: bool, action: Callable) -> void:
	var row := HBoxContainer.new()
	var pic := TextureRect.new()
	pic.texture = Art.texture(sprite)
	pic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	pic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	pic.custom_minimum_size = Vector2(20, 14)
	row.add_child(pic)
	var l := _label(text)
	l.custom_minimum_size = Vector2(320, 0)
	row.add_child(l)
	var b := _button(verb, func() -> void:
		action.call()
		show_tab(2))
	b.disabled = not enabled
	row.add_child(b)
	_rows.add_child(row)


# --- Vault ---------------------------------------------------------------------

func _vault() -> void:
	_line("Fish Coins: %d     Gems: %d" % [GameState.gold, GameState.gems])
	_line("Elemental essence", DIM)
	for e in Element.Type.values():
		var crystal := int(GameState.crystals.get(e, 0))
		_line("  %s: %d%s" % [Element.name_of(e), Inventory.essence_of(e),
				"     crystals %d" % crystal if crystal > 0 else ""], Element.color_of(e))
	_line("Crafting materials", DIM)
	for id in GameState.materials:
		_line("  %s: %d" % [Crafting.MATERIALS.get(StringName(id), str(id)), int(GameState.materials[id])])
	if GameState.materials.is_empty():
		_line("  (none yet)", DIM)


# --- Small builders --------------------------------------------------------------

func _label(text: String, color := Color.WHITE) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", 8)
	l.add_theme_color_override("font_color", color)
	return l


func _line(text: String, color := Color.WHITE) -> void:
	_rows.add_child(_label(text, color))


func _button(text: String, cb: Callable) -> Button:
	var b := Button.new()
	b.text = text
	b.add_theme_font_size_override("font_size", 8)
	b.pressed.connect(cb)
	return b
