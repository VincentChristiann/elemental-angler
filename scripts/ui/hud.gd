class_name Hud
extends CanvasLayer
## Gold/day readout, prompts, catch popup and the catch list (Tab / I).

const VIEW := Vector2(480, 270)
const POPUP_TIME := 3.5

var _fisher: FishingController
var _player: Player
var _shop_menu: ShopMenu
var _travel_menu: TravelMenu
var _pause_menu: PauseMenu
var _attune_menu: AttunementMenu
var _collection_menu: CollectionMenu
var _storehouse_menu: StorehouseMenu
var _npc_auction: NpcAuctionMenu
var _camp_menu: CampMenu
var _talk_menu: TalkMenu
var _home_menu: HomeMenu
var _skill_menu: SkillMenu
var _quest_menu: QuestMenu
var _options_menu: OptionsMenu
var _help_menu: HelpMenu
var _last_state := -1
var _map_menu: WorldMapMenu
var _world_label: Label
var _tutorial: Tutorial
var _root: Control
var _top_label: Label
var _prompt: Label
const PROMPT_BOTTOM := 262.0
var _notice: Label
var _minimap: Minimap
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
	_world_label = _label(Vector2(6, 14))
	_world_label.add_theme_font_size_override("font_size", 8)
	# Full-width labels with centred text: robust at the fixed 480x270 viewport.
	_prompt = _label(Vector2(0, 244))
	_prompt.custom_minimum_size = Vector2(VIEW.x, 14)
	_prompt.size = Vector2(VIEW.x, 14)
	_prompt.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_prompt.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART  # one hint too long for a line by itself
	_notice = _label(Vector2(20, 24))
	_notice.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART  # long tips wrap instead of running off screen
	_notice.custom_minimum_size = Vector2(VIEW.x - 40.0, 14)
	_notice.size = Vector2(VIEW.x - 40.0, 14)
	_notice.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_notice.add_theme_color_override("font_color", Color("#ffd27a"))

	_build_popup()
	_build_list()
	_minimap = Minimap.new()
	_root.add_child(_minimap)
	_shop_menu = ShopMenu.new()
	_root.add_child(_shop_menu)
	_travel_menu = TravelMenu.new()
	_root.add_child(_travel_menu)
	_root.add_child(SeaEventDialog.new())
	_pause_menu = PauseMenu.new()
	_root.add_child(_pause_menu)
	_options_menu = OptionsMenu.new()
	_root.add_child(_options_menu)
	_help_menu = HelpMenu.new()
	_root.add_child(_help_menu)
	_pause_menu.options_requested.connect(func() -> void:
		_pause_menu.close()
		_options_menu.open())
	_pause_menu.help_requested.connect(func() -> void:
		_pause_menu.close()
		_help_menu.open())
	_attune_menu = AttunementMenu.new()
	_root.add_child(_attune_menu)
	_collection_menu = CollectionMenu.new()
	_root.add_child(_collection_menu)
	_storehouse_menu = StorehouseMenu.new()
	_root.add_child(_storehouse_menu)
	_npc_auction = NpcAuctionMenu.new()
	_root.add_child(_npc_auction)
	_camp_menu = CampMenu.new()
	_root.add_child(_camp_menu)
	_talk_menu = TalkMenu.new()
	_root.add_child(_talk_menu)
	_home_menu = HomeMenu.new()
	_root.add_child(_home_menu)
	_skill_menu = SkillMenu.new()
	_root.add_child(_skill_menu)
	_quest_menu = QuestMenu.new()
	_root.add_child(_quest_menu)
	_root.add_child(QuestDialog.new())
	_tutorial = Tutorial.new()
	_tutorial._hud = self
	_root.add_child(_tutorial)
	var thumbs := CanvasLayer.new()  # over every menu, so Back is always there
	thumbs.layer = 15
	add_child(thumbs)
	thumbs.add_child(TouchControls.new())
	_map_menu = WorldMapMenu.new()
	_root.add_child(_map_menu)
	var badges := ElementBadges.new()
	badges.set_anchors_preset(Control.PRESET_FULL_RECT)
	badges.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(badges)
	GameState.notice.connect(show_notice)
	GameState.travel_opened.connect(func(boat: Node) -> void:
		_travel_menu.open(boat)
		tip_once("boat"))
	GameState.storehouse_opened.connect(_storehouse_menu.open)
	GameState.npc_auction_opened.connect(_npc_auction.open)
	GameState.camp_opened.connect(_camp_menu.open)
	GameState.kitchen_opened.connect(_camp_menu.open.bind(true))
	GameState.talk_opened.connect(_talk_menu.open)
	var story_box := StoryBox.new()
	_root.add_child(story_box)
	GameState.story_opened.connect(story_box.open)
	GameState.villager_opened.connect(func(v: Node) -> void: StoryTalk.villager((v as Villager).id))
	_camp_menu.slept.connect(_wake_up)
	GameState.home_opened.connect(_home_menu.open)
	_home_menu.slept.connect(_wake_up)
	GameState.shop_opened.connect(func(shop: Node, section: StringName) -> void:
		if shop == null:
			_shop_menu.open_stall(section)
		else:
			_shop_menu.open_view(shop as Shop, section)
		# Each visit teaches the next shop lesson until all have been shown.
		for id in ["shop", "auction", "care", "hire"]:
			if tip_once(id):
				break)
	GameState.fish_caught.connect(func(f: FishData) -> void:
		if not tip_once("tank") and f.rarity >= Rarity.Type.UNCOMMON:
			tip_once("elements"))
	Settings.changed.connect(_apply_text_scale)
	_apply_text_scale()

	GameState.gold_changed.connect(func(_g: int) -> void: _refresh_top())
	GameState.auction_finished.connect(func(sale: AuctionSale) -> void:
		if sale.sold:
			float_text("+%d Fish Coins" % sale.net, Vector2(6, 26), Color("#f5d93a")))
	GameState.day_changed.connect(func(_d: int) -> void: _refresh_top())
	_refresh_top()


## A short-lived label that rises and fades (gold earned, essence gained...).
func float_text(text: String, pos: Vector2, color: Color) -> void:
	var l := _label(pos)
	l.text = text
	l.add_theme_color_override("font_color", color)
	var tw := create_tween().set_parallel(true)
	tw.tween_property(l, "position:y", pos.y - 26.0, 1.2).set_ease(Tween.EASE_OUT)
	tw.tween_property(l, "modulate:a", 0.0, 1.2).set_delay(0.5)
	tw.chain().tween_callback(l.queue_free)


## Shows a first-use tip once per save (when tips are on). True if it was shown.
func tip_once(id: String) -> bool:
	if GameState.tutorial_step < 0 or id in GameState.tips_seen or not HelpMenu.TIPS.has(id):
		return false
	GameState.tips_seen.append(id)
	show_notice("Tip - %s: %s" % [HelpMenu.TIPS[id][0], Touch.text(HelpMenu.TIPS[id][1])])
	_notice_t = 6.0
	return true


## Text size option: scales the on-screen prompts and popups (the compact status lines stay as they are).
func _apply_text_scale() -> void:
	var s := Settings.text_scale()
	for l in [_prompt, _notice, _popup_name, _popup_info, _popup_price, _popup_essence]:
		(l as Label).add_theme_font_size_override("font_size", roundi(10.0 * s))
	_notice.custom_minimum_size.y = 14.0 * s


## Full-screen colour flash (legendary catches). Skipped in no-flash mode.
func flash(color: Color, strength: float) -> void:
	if Settings.no_flash:
		return
	var r := ColorRect.new()
	r.color = Color(color, strength)
	r.size = VIEW
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(r)
	var tw := create_tween()
	tw.tween_property(r, "color:a", 0.0, 0.5)
	tw.tween_callback(r.queue_free)


func bind(player: Player) -> void:
	_player = player
	var fisher := player.fishing
	_fisher = fisher
	_minimap.player = player
	_tutorial.bind(player)
	_meters.fisher = fisher
	fisher.notice.connect(show_notice)
	fisher.fish_lost.connect(show_notice)
	fisher.fish_landed.connect(_show_catch)


func _unhandled_input(event: InputEvent) -> void:
	if OS.is_debug_build() and event is InputEventKey and event.pressed and not event.echo \
			and (event as InputEventKey).keycode == KEY_F10:
		Settings.placeholder_art = not Settings.placeholder_art
		Settings.changed.emit()
		show_notice("Art: %s" % ("placeholders" if Settings.placeholder_art else "sprites"))
	# Menus handle (and consume) Esc themselves; this opens the pause menu.
	if event.is_action_pressed("ui_cancel") and not GameState.modal_open and not _list.visible \
			and _fisher != null and _fisher.state == FishingController.State.IDLE:
		_pause_menu.open()
		get_viewport().set_input_as_handled()


func show_notice(text: String) -> void:
	_notice.text = Touch.text(text)
	_notice.modulate.a = 1.0
	_notice_t = 2.2


func _process(delta: float) -> void:
	_refresh_top()
	if _fisher != null and _fisher.state != _last_state:
		_last_state = _fisher.state
		if _last_state == FishingController.State.CHARGING:
			tip_once("cast")
		elif _last_state == FishingController.State.REELING:
			tip_once("reel")
	if Input.is_action_just_pressed("attunement") and not GameState.modal_open \
			and _fisher != null and _fisher.state == FishingController.State.IDLE:
		_attune_menu.open()
	if Input.is_action_just_pressed("cycle_bait") and not GameState.modal_open \
			and _fisher != null and _fisher.state == FishingController.State.IDLE:
		GameState.cycle_bait()
		show_notice("Bait: %s" % GameState.bait_text())
		tip_once("bait")
	if Input.is_action_just_pressed("collection") and not GameState.modal_open \
			and _fisher != null and _fisher.state == FishingController.State.IDLE:
		_collection_menu.open()
	if Input.is_action_just_pressed("journal") and not GameState.modal_open \
			and _fisher != null and _fisher.state == FishingController.State.IDLE:
		_quest_menu.open()
		tip_once("journal")
	if Input.is_action_just_pressed("skills") and not GameState.modal_open \
			and _fisher != null and _fisher.state == FishingController.State.IDLE:
		_skill_menu.open()
		tip_once("skills")
	if Input.is_action_just_pressed("world_map") and not GameState.modal_open \
			and _fisher != null and _fisher.state == FishingController.State.IDLE:
		_map_menu.open()
	if Input.is_action_just_pressed("toggle_catches") and not GameState.modal_open:
		_toggle_list()
	if _notice_t > 0.0:
		_notice_t -= delta
		_notice.modulate.a = clampf(_notice_t / 0.6, 0.0, 1.0)
	if _popup.visible:
		_popup_t -= delta
		if _popup_t <= 0.0:
			_popup.visible = false
	if _fisher != null:
		_set_prompt(_prompt_text())
		_fisher.input_locked = _list.visible or GameState.modal_open or _player.indoors != null
		# The reel bars, the tank list and the catch popup share the radar's space.
		_minimap.blocked = _list.visible or _popup.visible or _fisher.state == FishingController.State.REELING


func _prompt_text() -> String:
	match _fisher.state:
		FishingController.State.IDLE:
			var use := _player.interact_prompt() if _player != null else ""
			if _player != null and _player.indoors != null:
				return "[F] %s" % use if use != "" else "Walk up to a counter and press [F]  |  Leave by the door"
			if use != "":
				return "[F] %s" % use
			return "Hold [Space] to cast  |  [Tab] catches  |  [M] map"
		FishingController.State.CHARGING:
			return "Release to cast!"
		FishingController.State.WAITING:
			return "Wait for a bite..."
		FishingController.State.BITE:
			return "Wait for a bite..." if _fisher.cue_hidden() else "!! HOOK IT NOW [Space] !!"
		FishingController.State.REELING:
			return "Hold [Space] to raise tension. Keep the marker in the zone!"
	return ""


## Breaks a long hint between its "|" parts and keeps its foot in place, so
## larger text grows upward instead of running off the screen.
func _set_prompt(text: String) -> void:
	text = Touch.text(text)
	var font := _prompt.get_theme_font("font")
	var font_size := _prompt.get_theme_font_size("font_size")
	var lines := PackedStringArray()
	for part in text.split("  |  "):
		var joined := part if lines.is_empty() else lines[-1] + "  |  " + part
		if not lines.is_empty() and font.get_string_size(joined, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x <= VIEW.x - 12.0:
			lines[-1] = joined
		else:
			lines.append(part)
	_prompt.text = "\n".join(lines)
	_prompt.size = Vector2(VIEW.x, 0)  # shrink back to the text's own height
	_prompt.position.y = PROMPT_BOTTOM - _prompt.size.y


## Where the controls hint starts; things above it stack from here.
func prompt_top() -> float:
	return _prompt.position.y


# --- Top bar -----------------------------------------------------------------

func _refresh_top() -> void:
	var region := GameState.current_region.display_name if GameState.current_region else ""
	var region_id := GameState.current_region.id if GameState.current_region else &""
	var has_icons := Art.texture("icon_coin") != null
	var coins := (CurrencyIcons.GAP if has_icons else "Coins ") + "%d  " % GameState.gold
	_top_label.text = coins + (CurrencyIcons.GAP if has_icons else "Gems ") + "%d   Day %d  %s   Fish %d/%d" % [
		GameState.gems, GameState.day, GameState.clock_text(), Inventory.carried_count(), Inventory.carry_capacity]
	CurrencyIcons.place(_top_label, "", coins)
	# Only what matters right now; the forecast and demand are on the world map.
	var parts: PackedStringArray = [region, WorldState.weather_name(), GameState.rod.display_name]
	if GameState.bait_text() != "no bait":
		parts.append(GameState.bait_text())
	if _player != null and _player.aboard != null:
		parts.append("Fuel %d/%d" % [GameState.fuel, GameState.fuel_capacity()])
	if _fisher != null and _fisher.state != FishingController.State.IDLE and _spot_text() != "":
		parts.append(_spot_text())
	parts.append("Energy %d%s" % [roundi(GameState.energy), " (tired!)" if Needs.tired() else ""])
	if _player != null and _player.aboard != null and _player.global_position.distance_to(SeaChart.centre()) > 640.0:
		parts.append(SeaChart.ahead(_player.global_position, _player.facing))
	var ev := WorldState.active_event(region_id)
	if WorldState.prism_tide_active():
		parts.append("PRISM TIDE!")
	elif ev != null:
		parts.append(ev.display_name)
	_world_label.text = "  -  ".join(parts)


## "Spot: Kelp Drop-off [Heavy current]" for the water you are aiming at.
func _spot_text() -> String:
	if _player != null and _player.indoors != null:
		return ""
	if _fisher == null or not is_inside_tree() or _fisher.get_parent() == null:
		return ""
	var spot := _fisher.aim_spot()
	if spot == null:
		return ""
	var t := "Spot: %s" % spot.display_name
	if spot.has_debuff():
		var d := SpotDatabase.get_debuff(spot.debuff)
		t += " [%s%s]" % [d.display_name, " - cleared" if GameState.debuff_countered(spot.debuff) else ""]
	return t


## Black, then fade back in on the new morning.
func _wake_up(night: bool) -> void:
	var dark := ColorRect.new()
	dark.color = Color(0.03, 0.04, 0.1, 1.0 if night else 0.7)
	dark.size = VIEW
	dark.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(dark)
	var zzz := _label(Vector2(0, 120))
	zzz.text = "Z z z ..."
	zzz.size = Vector2(VIEW.x, 20)
	zzz.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	zzz.reparent(dark)
	var t := create_tween()
	t.tween_interval(0.7 if night else 0.3)
	t.tween_property(dark, "modulate:a", 0.0, 0.8)
	t.tween_callback(dark.queue_free)


# --- Catch popup -------------------------------------------------------------

func _build_popup() -> void:
	_popup = PanelContainer.new()
	_popup.visible = false
	_root.add_child(_popup)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	_popup.add_child(row)
	_popup_icon = FishIcon.new()
	_popup_icon.custom_minimum_size = Vector2(48, 48)
	_popup_icon.swimming = true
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
	var vd := FishDatabase.get_variant(_fisher.current_variant)
	_popup_icon.set_fish(fish, vd.id, _fisher.current_extra)
	_popup_name.text = "Caught: %s%s!" % ["" if vd.id == &"standard" else vd.display_name + " ", fish.display_name]
	_popup_name.add_theme_color_override("font_color", Rarity.color_of(fish.rarity))
	var weighed := "" if Inventory.catches.is_empty() else "  -  %.1f kg" % (Inventory.catches.back() as CatchRecord).weight_kg()
	_popup_info.text = "%s  -  %s%s" % [Rarity.name_of(fish.rarity), fish.element_text(), weighed]
	_popup_price.text = "Base price: %d Fish Coins%s" % [roundi(fish.base_price * vd.price_mult), "" if vd.id == &"standard" else "  (%s x%s)" % [vd.display_name, str(vd.price_mult)]]
	_popup_essence.text = "+%d %s essence" % [fish.essence_value(), fish.element_text()]
	if GameState.origin() == &"scholar" and not GameState.species_caught.has(fish.id):
		var weak: PackedStringArray = []  # Scholar: first catches reveal the element weakness
		for e in fish.elements():
			for w in Element.weaknesses_of(e):
				if Element.name_of(w) not in weak:
					weak.append(Element.name_of(w))
		_popup_essence.text += "\nWeak to: %s" % (", ".join(weak) if not weak.is_empty() else "nothing (Void)")
	_popup.visible = true
	_place(_popup, 50.0)
	_popup_t = POPUP_TIME
	# Juice: the popup bounces in; rarer catches flash the screen.
	_popup.pivot_offset = _popup.size / 2.0
	_popup.scale = Vector2(0.6, 0.6)
	create_tween().tween_property(_popup, "scale", Vector2.ONE, 0.35).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	if fish.rarity >= Rarity.Type.EPIC:
		flash(Rarity.color_of(fish.rarity), 0.35 if fish.rarity >= Rarity.Type.LEGENDARY else 0.2)


# --- Catch list --------------------------------------------------------------

func _build_list() -> void:
	_list = PanelContainer.new()
	_list.visible = false
	_root.add_child(_list)
	var col := VBoxContainer.new()
	_list.add_child(col)
	var title := Label.new()
	title.text = Touch.text("Tank  ([Tab] to close)")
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
		_tutorial.note_list_opened()
		_refresh_list()
		_place(_list, 40.0)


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
		icon.set_fish(rec.fish, rec.variant, rec.extra_element)
		row.add_child(icon)
		var l := Label.new()
		l.text = "%s  %dg  fresh %d%%" % [rec.title(), rec.base_value(),
				roundi(rec.freshness() * 100.0)]
		l.add_theme_color_override("font_color", Rarity.color_of(rec.fish.rarity))
		row.add_child(l)
		_list_rows.add_child(row)
	var parts: PackedStringArray = []
	for e in Element.NAMES.size():
		if Inventory.essence_of(e) > 0:
			parts.append("%s %d" % [Element.name_of(e), Inventory.essence_of(e)])
	_list_essence.text = "Essence: " + (", ".join(parts) if not parts.is_empty() else "none")


# --- Helpers -----------------------------------------------------------------

## Centre a panel horizontally at the given y, sized to its content.
func _place(panel: Control, y: float) -> void:
	panel.size = panel.get_combined_minimum_size()
	panel.position = Vector2((VIEW.x - panel.size.x) / 2.0, y)


func _label(pos: Vector2) -> Label:
	var l := Label.new()
	l.position = pos
	_root.add_child(l)
	return l


func _make_theme() -> Theme:
	var t := PixelSkin.theme(10)
	t.set_color("font_color", "Label", Color("#f4f4f8"))
	t.set_color("font_outline_color", "Label", PixelSkin.INK)
	t.set_constant("outline_size", "Label", 3)
	return t
