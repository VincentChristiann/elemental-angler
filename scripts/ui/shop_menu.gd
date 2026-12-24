class_name ShopMenu
extends PanelContainer
## Everything you do at a counter. Inside your building each station opens one
## section (auction stage, tank, workbench...), and the stalls on the market
## boat sell rods, bait, gear and boats. Starting an auction switches to the
## live AUCTION view and then the RESULT view.

const TITLES := {
	&"auction": "Auction stage", &"tank": "Fish tank", &"workbench": "Workbench", &"market": "Market board",
	&"auctioneer": "Auctioneer's desk", &"builder": "Builder's table",
	&"rods": "Rod maker", &"bait": "Bait seller", &"gear": "Outfitter", &"boats": "Boatwright",
}

## Which section is open (a key of TITLES).
var view: StringName = &"auction"
var _shop: Shop
var _mgr: AuctionManager
var _crowd := 0
var _records: Array[CatchRecord] = []
var _selected: CatchRecord

# Header + Upgrades view
var _header: HBoxContainer
var _heading: Label
var _upgrades_view: VBoxContainer
var _craft_view: VBoxContainer
var _craft_rows: VBoxContainer
var _craft_status: Label
var _craft_result: Label
var _slot_kind: Array[OptionButton] = []
var _slot_amt: Array[SpinBox] = []
var _break_btn: Button
var _market_view: VBoxContainer
var _market_rows: VBoxContainer
var _format_opt: OptionButton
var _ship_fish_opt: OptionButton
var _ship_dest_opt: OptionButton
var _ship_info: Label
var _supplies_view: VBoxContainer
var _supplies_rows: VBoxContainer
var _staff_view: VBoxContainer
var _staff_rows: VBoxContainer
var _specialty := 0
var _gold_label: Label
var _upgrade_rows: VBoxContainer

# List view
var _list_view: VBoxContainer
var _tank_label: Label
var _item_list: ItemList
var _detail: Label
var _open_spin: SpinBox
var _reserve_spin: SpinBox
var _live_check: CheckBox
var _store_btn: Button
var _sleep_btn: Button
var _start_btn: Button
var _cook_btn: Button

# Auction view
var _auction_view: VBoxContainer
var _title: Label
var _price: Label
var _round_label: Label
var _timer_bar: ProgressBar
var _cards_row: HBoxContainer
var _cards: Dictionary = {}  # AuctionBidder -> BidderCard
var _hype_btns: Array[Button] = []
var _gavel_btn: Button
var _phantom_btn: Button
var _log: Label
var _log_lines: Array[String] = []

# Result view
var _result_view: VBoxContainer
var _result_head: Label
var _result_body: Label


func _ready() -> void:
	visible = false
	# Fixed rect inside the 480x270 viewport.
	custom_minimum_size = Vector2(456, 246)
	size = Vector2(456, 246)
	position = Vector2(12, 12)
	clip_contents = true
	var root := VBoxContainer.new()
	add_child(root)
	_build_header(root)
	_build_list_view(root)
	_build_upgrades_view(root)
	_build_staff_view(root)
	_build_supplies_view(root)
	_build_market_view(root)
	_build_craft_view(root)
	_build_auction_view(root)
	_build_result_view(root)

	_mgr = AuctionManager.new()
	add_child(_mgr)
	_mgr.bidder_arrived.connect(_on_arrived)
	_mgr.round_started.connect(_on_round_started)
	_mgr.bid_placed.connect(_on_bid)
	_mgr.bidder_dropped.connect(_on_dropped)
	_mgr.hype_used.connect(func(_k: int, text: String) -> void:
		Audio.play(&"hype")
		_add_log(text))
	_mgr.gavel_struck.connect(func() -> void: Audio.play(&"gavel"))
	_mgr.phantom_placed.connect(func(_a: int) -> void: Audio.play(&"bid", 0.7))
	_mgr.auction_finished.connect(_on_finished)
	_mgr.bidder_arrived.connect(func(_b: AuctionBidder) -> void: _crowd += 1; Audio.set_crowd(_crowd))
	_mgr.bidder_dropped.connect(func(_b: AuctionBidder) -> void: _crowd = maxi(0, _crowd - 1); Audio.set_crowd(_crowd))


# --- Open / close ------------------------------------------------------------

## A station inside your building.
func open_view(shop: Shop, section: StringName) -> void:
	_shop = shop
	_open(section)


## A stall on the market boat (no building involved).
func open_stall(section: StringName) -> void:
	_shop = null
	_open(section)


func _open(section: StringName) -> void:
	view = section
	_heading.text = TITLES[section]
	GameState.modal_open = true
	visible = true
	match section:
		&"auction":
			_show_view(_list_view)
			_selected = null
			_refresh()
		&"workbench":
			_show_view(_craft_view)
		&"market":
			_show_view(_market_view)
		&"auctioneer":
			_show_view(_staff_view)
		&"tank", &"bait":
			_show_view(_supplies_view)
		_:
			_show_view(_upgrades_view)


func close() -> void:
	visible = false
	GameState.modal_open = false
	Audio.set_snoring(false)
	_crowd = 0
	Audio.set_crowd(0)


func _unhandled_input(event: InputEvent) -> void:
	if not visible:
		return
	if event.is_action_pressed("ui_cancel") and (_list_view.visible or _upgrades_view.visible or _staff_view.visible or _supplies_view.visible or _market_view.visible or _craft_view.visible):
		close()
		get_viewport().set_input_as_handled()
	elif _auction_view.visible and event is InputEventKey and event.pressed and not event.echo:
		var k := (event as InputEventKey).keycode
		if k >= KEY_1 and k <= KEY_3:
			_mgr.use_hype(k - KEY_1)
		elif k == KEY_4:
			_mgr.quick_gavel()
		elif k == KEY_5:
			_mgr.phantom_bid()


func _show_view(v: Control) -> void:
	_header.visible = v != _auction_view and v != _result_view
	_craft_view.visible = v == _craft_view
	if v == _craft_view:
		_refresh_craft()
	_market_view.visible = v == _market_view
	if v == _market_view:
		_refresh_market()
	_supplies_view.visible = v == _supplies_view
	if v == _supplies_view:
		_refresh_supplies()
	if v == _upgrades_view:
		_refresh_upgrades()
	if v == _staff_view:
		_refresh_staff()
	_staff_view.visible = v == _staff_view
	_list_view.visible = v == _list_view
	_upgrades_view.visible = v == _upgrades_view
	_auction_view.visible = v == _auction_view
	_result_view.visible = v == _result_view
	Audio.set_snoring(visible and _shop != null and v != _auction_view and Auctioneers.status(_shop.state()) == &"sleeping")


# --- Header --------------------------------------------------------------------

func _build_header(root: Control) -> void:
	_header = HBoxContainer.new()
	_header.add_theme_constant_override("separation", 10)
	root.add_child(_header)
	_heading = Label.new()
	_heading.add_theme_color_override("font_color", PixelSkin.GOLD)
	_heading.custom_minimum_size = Vector2(340, 0)
	_header.add_child(_heading)
	var shut := Button.new()
	shut.text = Touch.text("Close [Esc]")
	shut.add_theme_font_size_override("font_size", 8)
	shut.pressed.connect(close)
	_header.add_child(shut)


func _build_supplies_view(root: Control) -> void:
	_supplies_view = VBoxContainer.new()
	_supplies_view.visible = false
	root.add_child(_supplies_view)
	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(440, 190)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_supplies_view.add_child(scroll)
	_supplies_rows = VBoxContainer.new()
	_supplies_rows.add_theme_constant_override("separation", 2)
	scroll.add_child(_supplies_rows)


## The bait seller's stock, or the fish tank in your building.
func _refresh_supplies() -> void:
	for c in _supplies_rows.get_children():
		c.queue_free()
	if view == &"tank":
		_fill_tank()
		return
	_supplies_rows.add_child(_label("Coins: %d   Gems: %d   Hold: %d / %d slots   Equipped: %s" % [
			GameState.gold, GameState.gems, GameState.cargo_used(), GameState.cargo_capacity(), GameState.bait_text()], Color("#f5d93a"), 8))
	for b in GameState.baits:
		if not b.buyable or not GameState.bait_for_sale(b.id):
			continue
		var row := HBoxContainer.new()
		_supplies_rows.add_child(row)
		var weak := GameState.rod.rank() < b.rank_req
		_add_icon(row, "bait_%s" % b.id)
		row.add_child(_label("%s (%d)  %s%s" % [b.display_name, GameState.bait_count(b.id), b.description, "  [half effect: needs a Rank %d rod]" % b.rank_req if weak else ""],
				Color("#9aa0c0") if weak else Color.WHITE, 8, 270))
		for n in [1, 10]:
			var btn := Button.new()
			btn.add_theme_font_size_override("font_size", 8)
			btn.text = "+%d %s" % [n, "%dg" % (b.cost * n) if b.cost_gems == 0 else "%d gems" % (b.cost_gems * n)]
			btn.disabled = GameState.gold < b.cost * n or GameState.gems < b.cost_gems * n or GameState.bait_count(b.id) + n > b.stack_max \
					or (GameState.bait_count(b.id) == 0 and GameState.cargo_free() <= 0)
			btn.pressed.connect(func() -> void:
				GameState.buy_bait(b.id, n)
				_refresh_supplies())
			row.add_child(btn)
		var eq := Button.new()
		eq.add_theme_font_size_override("font_size", 8)
		eq.text = "Use"
		eq.disabled = GameState.bait_count(b.id) == 0 or GameState.attached_bait == b.id
		eq.pressed.connect(func() -> void:
			GameState.attach_bait(b.id)
			_refresh_supplies())
		row.add_child(eq)
	for i in GameState.lures.size():
		var l: Dictionary = GameState.lures[i]
		var lrow := HBoxContainer.new()
		_supplies_rows.add_child(lrow)
		lrow.add_child(_label("%s lure: %d casts left" % [GameState.bait_data(StringName(l["bait"])).display_name, int(l["casts"])], Color("#8fe3f0"), 8, 270))
		var use := Button.new()
		use.add_theme_font_size_override("font_size", 8)
		use.text = "Use"
		use.disabled = GameState.attached_lure == i
		use.pressed.connect(func() -> void:
			GameState.attach_lure(i)
			_refresh_supplies())
		lrow.add_child(use)


## Feed the tank and move fish between it and your hands.
func _fill_tank() -> void:
	var key := _shop.key()
	var inside := Inventory.records_in(key)
	_supplies_rows.add_child(_label("Tank %d/%d slots   Carried %d/%d   Coins %d" % [Inventory.tank_used(key),
			Inventory.tank_capacity(key), Inventory.carried_count(), Inventory.carry_capacity, GameState.gold], Color("#f5d93a"), 8))
	var fed := HBoxContainer.new()
	_supplies_rows.add_child(fed)
	fed.add_child(_label("Fish care: %d fish in this tank, food stored %d (auctioneers use it)" % [inside.size(), _shop.state().food], Color("#8fe3f0"), 8, 270))
	var feed_btn := Button.new()
	feed_btn.add_theme_font_size_override("font_size", 8)
	feed_btn.text = "Feed all (%dg)" % (FishCare.FEED_COST * inside.size())
	feed_btn.disabled = inside.is_empty() or GameState.gold < FishCare.FEED_COST
	feed_btn.pressed.connect(func() -> void:
		GameState.feed_tank(key)
		_refresh_supplies())
	fed.add_child(feed_btn)
	var food_btn := Button.new()
	food_btn.add_theme_font_size_override("font_size", 8)
	food_btn.text = "+10 food (%dg)" % (FishCare.FEED_COST * 10)
	food_btn.disabled = GameState.gold < FishCare.FEED_COST * 10
	food_btn.pressed.connect(func() -> void:
		GameState.buy_food(_shop.state(), 10)
		_refresh_supplies())
	fed.add_child(food_btn)
	_supplies_rows.add_child(_label("In the tank", Color("#9aa0c0"), 8))
	for r in inside:
		_tank_row(r, "Take out", Inventory.can_carry_more() and not r.is_shipping(), Inventory.take_from_shop_tank.bind(r))
	if inside.is_empty():
		_supplies_rows.add_child(_label("  (empty)", Color("#9aa0c0"), 8))
	_supplies_rows.add_child(_label("Carried", Color("#9aa0c0"), 8))
	for r in Inventory.catches:
		if r.shop_key == "":
			_tank_row(r, "Put in", Inventory.tank_free(key) >= r.slots(), Inventory.move_to_shop_tank.bind(r, key))


func _tank_row(r: CatchRecord, verb: String, enabled: bool, action: Callable) -> void:
	var row := HBoxContainer.new()
	_supplies_rows.add_child(row)
	var icon := FishIcon.new()
	icon.custom_minimum_size = Vector2(24, 14)
	icon.set_fish(r.fish, r.variant)
	row.add_child(icon)
	row.add_child(_label("%s  %d%% fresh" % [r.title(), roundi(r.freshness() * 100.0)], Rarity.color_of(r.fish.rarity), 8, 300))
	var b := Button.new()
	b.add_theme_font_size_override("font_size", 8)
	b.text = verb
	b.disabled = not enabled
	b.pressed.connect(func() -> void:
		action.call()
		_refresh_supplies())
	row.add_child(b)


func _build_staff_view(root: Control) -> void:
	_staff_view = VBoxContainer.new()
	_staff_view.visible = false
	root.add_child(_staff_view)
	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(440, 190)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_staff_view.add_child(scroll)
	_staff_rows = VBoxContainer.new()
	_staff_rows.add_theme_constant_override("separation", 4)
	scroll.add_child(_staff_rows)


## A small sprite in a row (nothing is added while there is no art for it).
func _add_icon(row: Control, sprite: String, side := 16) -> void:
	var tex := Art.texture(sprite)
	if tex == null:
		return
	var icon := TextureRect.new()
	icon.texture = tex
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	icon.custom_minimum_size = Vector2(side, side)
	row.add_child(icon)


func _label(text: String, color := Color.WHITE, size := 0, width := 430) -> Label:
	var l := Label.new()
	l.text = text
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.custom_minimum_size = Vector2(width, 0)
	l.add_theme_color_override("font_color", color)
	if size > 0:
		l.add_theme_font_size_override("font_size", size)
	return l


## Hire and manage this shop's auctioneer (they sell fish from this shop's tank while you are away).
func _refresh_staff() -> void:
	for c in _staff_rows.get_children():
		c.queue_free()
	var st := _shop.state()
	_staff_rows.add_child(_label("Coins: %d   Vault: %d / %d" % [GameState.gold, st.vault, st.vault_capacity()], Color("#f5d93a")))
	if st.vault > 0:
		var collect := Button.new()
		collect.text = "Collect %d Fish Coins" % st.vault
		collect.pressed.connect(func() -> void:
			Auctioneers.collect(st)
			_refresh_staff())
		_staff_rows.add_child(collect)
	if not Auctioneers.has_auctioneer(st):
		_staff_rows.add_child(_label("Hire an auctioneer to sell this shop's tank fish while you fish elsewhere. They only sell fish stored in this shop's tank.", Color("#9aa0c0"), 8))
		var spec := OptionButton.new()
		for n in Auctioneers.specialty_names():
			spec.add_item("Specialty: %s" % n.replace("_", " "))
		spec.select(_specialty)
		spec.item_selected.connect(func(i: int) -> void: _specialty = i)
		_staff_rows.add_child(spec)
		for t in Auctioneers.tiers:
			var b := Button.new()
			b.text = "%s - %dg  (wage %d%%, %d%% of your price, up to %s)" % [t.display_name, t.hire_cost, roundi(t.wage_cut * 100.0), roundi(t.price_factor * 100.0), Rarity.name_of(t.max_rarity)]
			b.add_theme_font_size_override("font_size", 8)
			b.disabled = GameState.gold < t.hire_cost
			b.icon = Art.texture("auctioneer_%s" % t.id)
			b.pressed.connect(func() -> void:
				Auctioneers.hire(st, t.id, Auctioneers.specialty_names()[_specialty])
				_refresh_staff())
			_staff_rows.add_child(b)
		return
	var t := Auctioneers.tier_of(st)
	var a := st.auctioneer
	var portrait := Art.texture("auctioneer_%s" % t.id)
	if portrait != null:
		var face := TextureRect.new()
		face.texture = portrait
		face.stretch_mode = TextureRect.STRETCH_KEEP
		face.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
		_staff_rows.add_child(face)
	_staff_rows.add_child(_label("%s auctioneer, level %d (%d/%d xp), specialty %s (+10%% from that bidder)" % [
			t.display_name, Auctioneers.level_of(st), int(a["xp"]), Auctioneers.level_of(st) * Auctioneers.XP_PER_LEVEL, str(a["specialty"]).replace("_", " ")]))
	var status := Auctioneers.status(st)
	_staff_rows.add_child(_label("%s   Sold %d fish   Price %d%% of yours" % [Auctioneers.status_text(st), int(a["sold"]), roundi(Auctioneers.price_factor(st) * 100.0)],
			Color("#6cc060") if status == &"working" else Color("#9aa0c0")))
	var row := HBoxContainer.new()
	_staff_rows.add_child(row)
	row.add_child(_label("Reserve (% of base):", Color.WHITE, 8, 110))
	var res := SpinBox.new()
	res.min_value = 20
	res.max_value = 150
	res.step = 5
	res.value = roundi(float(a["reserve_pct"]) * 100.0)
	row.add_child(res)
	row.add_child(_label("Sell up to:", Color.WHITE, 8, 60))
	var cap := OptionButton.new()
	for r in range(0, t.max_rarity + 1):
		cap.add_item(Rarity.name_of(r), r)
	cap.select(clampi(int(a["max_rarity"]), 0, t.max_rarity))
	row.add_child(cap)
	var row2 := HBoxContainer.new()
	_staff_rows.add_child(row2)
	row2.add_child(_label("Wage cut (%):", Color.WHITE, 8, 110))
	var wage := SpinBox.new()
	wage.min_value = t.wage_cut * Auctioneers.WAGE_MIN_MULT * 100.0
	wage.max_value = t.wage_cut * Auctioneers.WAGE_MAX_MULT * 100.0
	wage.step = 1
	wage.value = roundf(float(a["wage_cut"]) * 100.0)
	row2.add_child(wage)
	row2.add_child(_label("Format:", Color.WHITE, 8, 40))
	var fmt_opt := OptionButton.new()
	var allowed: Array[int] = [AuctionManager.Format.OPEN, AuctionManager.Format.RESERVE_ONLY]
	if t.id != &"apprentice":
		allowed = [AuctionManager.Format.OPEN, AuctionManager.Format.SEALED, AuctionManager.Format.FALLING, AuctionManager.Format.RESERVE_ONLY]
	for f in allowed:
		fmt_opt.add_item(AuctionManager.FORMAT_NAMES[f], f)
	fmt_opt.select(maxi(0, allowed.find(Auctioneers.format_of(st))))
	fmt_opt.item_selected.connect(func(i: int) -> void: Auctioneers.set_format(st, fmt_opt.get_item_id(i)))
	row2.add_child(fmt_opt)
	var apply := Button.new()
	apply.text = "Apply instructions"
	apply.pressed.connect(func() -> void:
		Auctioneers.set_instructions(st, res.value / 100.0, cap.get_selected_id(), wage.value / 100.0)
		_refresh_staff())
	row2.add_child(apply)
	_staff_rows.add_child(_label("A wage offer far below the going rate, or a poor shop reputation, makes them leave for a rival shop.", Color("#9aa0c0"), 8))
	var fire := Button.new()
	fire.text = "Let them go"
	fire.pressed.connect(func() -> void:
		Auctioneers.fire(st)
		_refresh_staff())
	_staff_rows.add_child(fire)


func _build_upgrades_view(root: Control) -> void:
	_upgrades_view = VBoxContainer.new()
	_upgrades_view.visible = false
	root.add_child(_upgrades_view)
	_gold_label = Label.new()
	_gold_label.add_theme_color_override("font_color", Color("#f5d93a"))
	_upgrades_view.add_child(_gold_label)
	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(440, 170)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_upgrades_view.add_child(scroll)
	_upgrade_rows = VBoxContainer.new()
	_upgrade_rows.add_theme_constant_override("separation", 6)
	scroll.add_child(_upgrade_rows)


func _refresh_upgrades() -> void:
	var has_icons := Art.texture("icon_coin") != null
	var coins := (CurrencyIcons.GAP if has_icons else "Coins: ") + "%d   " % GameState.gold
	_gold_label.text = coins + (CurrencyIcons.GAP if has_icons else "Gems: ") + "%d" % GameState.gems
	CurrencyIcons.place(_gold_label, "", coins)
	for c in _upgrade_rows.get_children():
		c.queue_free()
	match view:
		&"builder":
			_upgrade_rows.add_child(_shop_panel())
			_note("Shops owned: %d.  Your next shop costs %dg: build it on a\n\"for sale\" plot (sail to another island from your boat)." % [
					GameState.owned_shops.size(), GameState.next_shop_cost()])
		&"rods":
			_upgrade_rows.add_child(_rod_panel())
		&"gear":
			_upgrade_rows.add_child(_gear_panel())
			_upgrade_rows.add_child(_materials_panel())
		&"boats":
			_boat_rows()


func _note(text: String) -> void:
	var l := Label.new()
	l.text = text
	l.add_theme_color_override("font_color", Color("#8fe3f0"))
	_upgrade_rows.add_child(l)


func _boat_rows() -> void:
	var boat := GameState.boat
	var next_boat := GameState.next_boat()
	_upgrade_row("Boat: %s (%d fish slots, %d cargo, fuel %d)" % [boat.display_name, GameState.carry_capacity(),
			GameState.cargo_capacity(), GameState.fuel_capacity()],
			"" if next_boat == null else "Next: %s - %s" % [next_boat.display_name, next_boat.description],
			"" if next_boat == null else "Buy %s - %dg" % [next_boat.display_name, next_boat.cost],
			0 if next_boat == null else next_boat.cost, GameState.buy_next_boat)
	for kind: StringName in GameState.BOAT_UPGRADES:
		var info: Dictionary = GameState.BOAT_UPGRADES[kind]
		var c := GameState.boat_upgrade_cost(kind)
		_upgrade_row("%s lv %d/3" % [info["name"], GameState.boat_upgrade(kind)],
				"" if c < 0 else "Next level: %s" % info["per_level"],
				"" if c < 0 else "Upgrade %s - %dg" % [info["name"], c], maxi(c, 0),
				func() -> void: GameState.buy_boat_upgrade(kind))


## Raw materials for the workbench.
func _materials_panel() -> Control:
	var box := VBoxContainer.new()
	var t := Label.new()
	t.text = "Materials for your workbench:"
	t.add_theme_font_size_override("font_size", 8)
	box.add_child(t)
	var row := HBoxContainer.new()
	box.add_child(row)
	for id: StringName in Crafting.SHOP_PRICES:
		var b := Button.new()
		b.add_theme_font_size_override("font_size", 8)
		var cost := 5 * int(Crafting.SHOP_PRICES[id])
		b.text = "+5 %s (%dg)  have %d" % [Crafting.MATERIALS[id].to_lower(), cost, Crafting.count_of(String(id))]
		b.disabled = GameState.gold < cost
		b.pressed.connect(func() -> void:
			Crafting.buy_material(id, 5)
			_refresh_upgrades())
		row.add_child(b)
	return box


## This shop's tank level, extra slots and building level.
func _shop_panel() -> Control:
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 1)
	var st := _shop.state()
	var t := Label.new()
	t.text = "This shop (plot %d): tank level %d (%s), %d/%d slots used   Building level %d (%d bidder slots, vault %d)" % [
			_shop.slot + 1, st.tank_level, FishCare.TANK_NAMES[st.tank_type] + (" - " + Element.name_of(st.tank_element) if st.tank_type == 3 else ""),
			Inventory.tank_used(_shop.key()), st.tank_capacity(), st.building_level,
			st.bidder_slots(), st.vault_capacity()]
	t.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	t.custom_minimum_size = Vector2(430, 0)
	t.add_theme_font_size_override("font_size", 8)
	box.add_child(t)
	var row := HBoxContainer.new()
	box.add_child(row)
	if st.tank_level < ShopState.TANK_SLOTS.size():
		var nxt := st.tank_level + 1
		var b := Button.new()
		var tank_cost := GameState.upgrade_cost(st, int(ShopState.TANK_COINS[nxt - 1]))
		b.text = "Tank L%d (%d slots) - %dg" % [nxt, ShopState.TANK_SLOTS[nxt - 1], tank_cost]
		b.disabled = GameState.gold < tank_cost
		b.pressed.connect(func() -> void:
			GameState.upgrade_tank(st)
			_refresh_upgrades())
		row.add_child(b)
		if nxt == 4:
			var g := Button.new()
			g.text = "or %d Gems" % ShopState.TANK_GEMS_LEVEL4
			g.disabled = GameState.gems < ShopState.TANK_GEMS_LEVEL4
			g.pressed.connect(func() -> void:
				GameState.upgrade_tank(st, true)
				_refresh_upgrades())
			row.add_child(g)
	elif st.bonus_slots < ShopState.MAX_BONUS_SLOTS:
		var s := Button.new()
		s.text = "+1 slot - %d Gems (%d/%d)" % [ShopState.BONUS_SLOT_GEMS, st.bonus_slots, ShopState.MAX_BONUS_SLOTS]
		s.disabled = GameState.gems < ShopState.BONUS_SLOT_GEMS
		s.pressed.connect(func() -> void:
			GameState.buy_bonus_slot(st)
			_refresh_upgrades())
		row.add_child(s)
	if st.tank_type + 1 < FishCare.TANK_COSTS.size():
		var nt := st.tank_type + 1
		var tb := Button.new()
		var type_cost := GameState.upgrade_cost(st, FishCare.TANK_COSTS[nt])
		tb.text = "%s - %dg" % [FishCare.TANK_NAMES[nt], type_cost]
		tb.tooltip_text = "Fish lose %s%% freshness a day" % ("%.1f" % (FishCare.TANK_RATES[nt] * 100.0))
		tb.disabled = GameState.gold < type_cost
		var elem_pick: OptionButton = null
		if nt == 3:
			elem_pick = OptionButton.new()
			for en in Element.NAMES:
				elem_pick.add_item(en)
			row.add_child(elem_pick)
		tb.pressed.connect(func() -> void:
			GameState.upgrade_tank_type(st, elem_pick.selected if elem_pick != null else -1)
			_refresh_upgrades())
		row.add_child(tb)
	if st.next_building_cost() >= 0:
		var bb := Button.new()
		var build_cost := GameState.upgrade_cost(st, st.next_building_cost())
		bb.text = "Building L%d - %dg" % [st.building_level + 1, build_cost]
		bb.tooltip_text = "+%d tank slots, +1 bidder slot, more vault space" % ShopState.BUILDING_TANK_BONUS
		bb.disabled = GameState.gold < build_cost
		bb.pressed.connect(func() -> void:
			GameState.upgrade_building(st)
			_refresh_upgrades())
		row.add_child(bb)
	return box


## Spot gear: one-off charms that clear the debuffs of harder fishing spots.
func _gear_panel() -> Control:
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 1)
	var t := Label.new()
	t.text = "Spot gear (clears a debuff for good):"
	t.add_theme_font_size_override("font_size", 8)
	box.add_child(t)
	var grid := GridContainer.new()
	grid.columns = 4
	box.add_child(grid)
	for id: StringName in GameState.GEAR:
		var g: Dictionary = GameState.GEAR[id]
		var b := Button.new()
		b.add_theme_font_size_override("font_size", 8)
		b.text = "%s %s" % [g["name"], "(owned)" if GameState.gear.has(id) else "%dg" % int(g["cost"])]
		b.tooltip_text = "Counters: %s" % g["counters"]
		b.disabled = GameState.gear.has(id) or GameState.gold < int(g["cost"])
		b.pressed.connect(func() -> void:
			GameState.buy_gear(id)
			_refresh_upgrades())
		grid.add_child(b)
	return box


## Rod rack: equip any rod you own, or buy the next rank in any style.
func _rod_panel() -> Control:
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 1)
	var rod := GameState.rod
	var t := Label.new()
	t.text = "Rod: %s (%s)  Rank %d, lands up to %s   Line %d%%  Reel %d%%  Luck +%d%%  Slots %d" % [
			rod.display_name, GameState.FAMILIES[GameState.rod_family]["name"], rod.rank(), Rarity.name_of(rod.max_rarity),
			roundi(GameState.line_strength() * 100.0), roundi(GameState.reel_speed() * 100.0), roundi(GameState.luck() * 100.0), rod.element_slots]
	t.add_theme_font_size_override("font_size", 8)
	var head := HBoxContainer.new()
	box.add_child(head)
	_add_icon(head, "rod_%s" % rod.id, 24)
	head.add_child(t)
	var row := HBoxContainer.new()
	box.add_child(row)
	for o in GameState.owned_rods:  # the rack
		var tier: int = o["tier"]
		var fam: StringName = o["family"]
		var b := Button.new()
		b.text = "%s %s" % [GameState.rod_for_tier(tier).display_name.replace(" Rod", ""), String(GameState.FAMILIES[fam]["name"]).left(1)]
		b.disabled = tier == rod.tier and fam == GameState.rod_family
		b.tooltip_text = "Equip"
		b.pressed.connect(func() -> void:
			GameState.equip_rod(tier, fam)
			_refresh_upgrades())
		row.add_child(b)
	var next_rod := GameState.next_rod()
	if next_rod == null:
		var m := Label.new()
		m.text = "No better rod for sale."
		m.add_theme_color_override("font_color", Color("#6cc060"))
		box.add_child(m)
		return box
	var n := Label.new()
	n.text = "Next: %s - %s" % [next_rod.display_name, next_rod.description]
	n.add_theme_font_size_override("font_size", 8)
	n.add_theme_color_override("font_color", Color("#9aa0c0"))
	box.add_child(n)
	var buy := HBoxContainer.new()
	box.add_child(buy)
	var fams: Array = [&"balanced"] if next_rod.tier == 0 else [&"balanced", &"heavy", &"light"]
	for fam: StringName in fams:
		var b := Button.new()
		b.text = "Buy %s %s - %dg" % [next_rod.display_name.replace(" Rod", ""), GameState.FAMILIES[fam]["name"], next_rod.cost]
		b.disabled = GameState.gold < next_rod.cost
		b.pressed.connect(func() -> void:
			GameState.buy_rod(next_rod.tier, fam)
			_refresh_upgrades())
		buy.add_child(b)
	return box


func _upgrade_row(title: String, next_text: String, button_text: String, cost: int, buy: Callable) -> void:
	var box := VBoxContainer.new()
	_upgrade_rows.add_child(box)
	var t := Label.new()
	t.text = title
	box.add_child(t)
	if next_text == "":
		var maxed := Label.new()
		maxed.text = "Fully upgraded!"
		maxed.add_theme_color_override("font_color", Color("#6cc060"))
		box.add_child(maxed)
		return
	var n := Label.new()
	n.text = next_text
	n.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	n.custom_minimum_size = Vector2(430, 0)
	n.add_theme_color_override("font_color", Color("#9aa0c0"))
	box.add_child(n)
	var b := Button.new()
	b.text = button_text
	b.disabled = GameState.gold < cost
	b.pressed.connect(func() -> void:
		buy.call()
		_refresh_upgrades())
	box.add_child(b)


# --- List view ---------------------------------------------------------------

func _build_list_view(root: Control) -> void:
	_list_view = VBoxContainer.new()
	root.add_child(_list_view)
	_tank_label = Label.new()
	_tank_label.add_theme_color_override("font_color", Color("#8fe3f0"))
	_list_view.add_child(_tank_label)

	var cols := HBoxContainer.new()
	cols.add_theme_constant_override("separation", 10)
	_list_view.add_child(cols)
	_item_list = ItemList.new()
	_item_list.fixed_icon_size = Vector2i(16, 16)
	_item_list.custom_minimum_size = Vector2(200, 170)
	_item_list.item_selected.connect(_on_item_selected)
	cols.add_child(_item_list)

	var right := VBoxContainer.new()
	right.custom_minimum_size = Vector2(230, 0)
	cols.add_child(right)
	_detail = Label.new()
	_detail.custom_minimum_size = Vector2(230, 62)
	right.add_child(_detail)
	_open_spin = _spin_row(right, "Opening price")
	_reserve_spin = _spin_row(right, "Reserve (min. you accept)")
	_open_spin.value_changed.connect(func(v: float) -> void:
		if _format_opt != null and _format_opt.selected == AuctionManager.Format.FALLING:
			return  # falling price: the reserve is the floor and may be below the start
		_reserve_spin.min_value = v
		if _reserve_spin.value < v:
			_reserve_spin.value = v)
	var opt_row := HBoxContainer.new()
	right.add_child(opt_row)
	_live_check = CheckBox.new()
	_live_check.text = "Live"
	_live_check.tooltip_text = "List as a live specimen"
	opt_row.add_child(_live_check)
	_format_opt = OptionButton.new()
	for n in AuctionManager.FORMAT_NAMES:
		_format_opt.add_item(n)
	_format_opt.tooltip_text = "Auction format"
	_format_opt.custom_minimum_size = Vector2(120, 0)
	_format_opt.item_selected.connect(func(_i: int) -> void:
		if _selected != null:
			_select(_records.find(_selected), true)
		_update_detail())
	opt_row.add_child(_format_opt)
	var btn_row := HBoxContainer.new()
	right.add_child(btn_row)
	_store_btn = Button.new()
	_store_btn.pressed.connect(_on_store_pressed)
	btn_row.add_child(_store_btn)
	_break_btn = Button.new()
	_break_btn.text = "Break down"
	_break_btn.tooltip_text = "Break the fish into scales, shells and more (forfeits its sale)"
	_break_btn.pressed.connect(func() -> void:
		if _selected != null:
			GameState.notice.emit(Crafting.break_down(_selected))
			_refresh())
	btn_row.add_child(_break_btn)
	_cook_btn = Button.new()
	_cook_btn.text = "Cook"
	_cook_btn.tooltip_text = "Flash-cook (Steam Cast)"
	_cook_btn.pressed.connect(_on_cook_pressed)
	btn_row.add_child(_cook_btn)
	var go_row := HBoxContainer.new()
	right.add_child(go_row)
	_start_btn = Button.new()
	_start_btn.text = "Start auction"
	_start_btn.pressed.connect(_on_start_pressed)
	go_row.add_child(_start_btn)
	_sleep_btn = Button.new()
	_sleep_btn.pressed.connect(func() -> void:
		TimeManager.sleep_to_next_period()
		_refresh())
	go_row.add_child(_sleep_btn)


func _spin_row(parent: Control, text: String) -> SpinBox:
	var row := HBoxContainer.new()
	parent.add_child(row)
	var l := Label.new()
	l.text = text
	l.custom_minimum_size = Vector2(120, 0)
	row.add_child(l)
	var s := SpinBox.new()
	s.min_value = 1
	s.max_value = 99999
	s.step = 1
	s.value = 1
	row.add_child(s)
	return s


func _refresh() -> void:
	_records.clear()
	for r in Inventory.catches:  # carried fish, plus what sits in this shop's own tank
		if r.shop_key == "" or r.shop_key == _shop.key():
			_records.append(r)
	_item_list.clear()
	for r in _records:
		var idx := _item_list.add_item("%s%s  %dg  %d%%%s" % ["Steamed " if r.cooked else "", r.title(), r.base_value(),
				roundi(r.freshness() * 100.0), "  [shop tank]" if r.in_good_tank else ""])
		_item_list.set_item_custom_fg_color(idx, Rarity.color_of(r.fish.rarity))
		var portrait := Art.texture("fish_%s_portrait" % r.fish.id)
		if portrait != null:
			_item_list.set_item_icon(idx, FishIcon.recolored(portrait, FishDatabase.get_variant(r.variant)))
	_sleep_btn.text = "Sleep until %s" % TimeManager.next_period_name().to_lower()
	_tank_label.text = "Carried %d/%d   Shop tank %d/%d slots   Demand x%.2f" % [
		Inventory.carried_count(), Inventory.carry_capacity,
		Inventory.tank_used(_shop.key()), Inventory.tank_capacity(_shop.key()),
		GameState.demand_for(_shop.region_id)]
	if _records.is_empty():
		_selected = null
	else:
		var i := _records.find(_selected)
		_select(maxi(i, 0), i < 0)
	_update_detail()


func _select(idx: int, reset_prices: bool) -> void:
	_item_list.select(idx)
	_selected = _records[idx]
	if reset_prices:
		var base := _selected.base_value()
		match _format_opt.selected:
			AuctionManager.Format.FALLING:
				_reserve_spin.min_value = 1
				_reserve_spin.value = maxi(1, roundi(base * 0.5))
				_open_spin.value = maxi(1, roundi(base * 1.5))
			AuctionManager.Format.RESERVE_ONLY:
				_open_spin.value = maxi(1, roundi(base * 0.4))
				_reserve_spin.min_value = _open_spin.value
				_reserve_spin.value = maxi(int(_open_spin.value), roundi(base * 0.8))
			_:
				_open_spin.value = maxi(1, roundi(base * 0.4))
				_reserve_spin.min_value = _open_spin.value
				_reserve_spin.value = maxi(int(_open_spin.value), roundi(base * 0.5))
		_live_check.button_pressed = false


func _on_item_selected(idx: int) -> void:
	_select(idx, true)
	_update_detail()


func _update_detail() -> void:
	var has := _selected != null
	_format_opt.tooltip_text = AuctionManager.FORMAT_HINTS[_format_opt.selected]
	_start_btn.disabled = not has
	_break_btn.disabled = not has or _selected.is_shipping()
	_store_btn.disabled = not has
	_open_spin.editable = has
	_reserve_spin.editable = has
	_live_check.disabled = not has or (has and _selected.cooked)
	_cook_btn.visible = GameState.fusion_active(&"steam_cast")
	_cook_btn.disabled = not has or (has and _selected.cooked)
	if not has:
		_detail.text = "No fish to sell.\nCatch some first!"
		_store_btn.text = "Move to shop tank"
		return
	var f := _selected.fish
	var est := _selected.base_value() * _selected.freshness() * Market.demand_for(_shop.region_id, _selected.fish.id)
	_detail.text = "%s\n%s - %s\nBase %dg   Fresh %d%%\nEst. market value ~%dg" % [
		_selected.title(), Rarity.name_of(f.rarity), f.element_text() + (" + " + Element.name_of(_selected.extra_element) if _selected.extra_element >= 0 else ""),
		_selected.base_value(), roundi(_selected.freshness() * 100.0), roundi(est)]
	_detail.add_theme_color_override("font_color", Rarity.color_of(f.rarity))
	if _selected.cooked:
		_detail.text += "\nSteamed: Chefs love it. Never goes stale."
	_store_btn.text = "Take out of shop tank" if _selected.in_good_tank else "Move to shop tank (%d slot%s)" % [_selected.slots(), "" if _selected.slots() == 1 else "s"]


# --- Workbench ---------------------------------------------------------------------

func _build_craft_view(root: Control) -> void:
	_craft_view = VBoxContainer.new()
	_craft_view.visible = false
	root.add_child(_craft_view)
	_craft_status = Label.new()
	_craft_status.add_theme_color_override("font_color", Color("#8fe3f0"))
	_craft_status.add_theme_font_size_override("font_size", 8)
	_craft_view.add_child(_craft_status)
	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(440, 84)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_craft_view.add_child(scroll)
	_craft_rows = VBoxContainer.new()
	_craft_rows.add_theme_constant_override("separation", 1)
	scroll.add_child(_craft_rows)
	var exp := Label.new()
	exp.text = "Experiment: drop 2-4 materials in the slots. A real recipe works; a wrong mix wastes half."
	exp.add_theme_font_size_override("font_size", 8)
	exp.add_theme_color_override("font_color", Color("#f5d93a"))
	_craft_view.add_child(exp)
	_slot_kind.clear()
	_slot_amt.clear()
	for r in 2:
		var row := HBoxContainer.new()
		_craft_view.add_child(row)
		for c in 2:
			var kind := OptionButton.new()
			kind.custom_minimum_size = Vector2(120, 0)
			kind.add_theme_font_size_override("font_size", 8)
			row.add_child(kind)
			var amt := SpinBox.new()
			amt.min_value = 1
			amt.max_value = 40
			amt.value = 1
			amt.custom_minimum_size = Vector2(60, 0)
			row.add_child(amt)
			_slot_kind.append(kind)
			_slot_amt.append(amt)
	var go := HBoxContainer.new()
	_craft_view.add_child(go)
	var try := Button.new()
	try.text = "Experiment"
	try.pressed.connect(_on_experiment)
	go.add_child(try)
	var where := Label.new()
	where.text = "   Driftwood and rope: the outfitter on the market boat."
	where.add_theme_font_size_override("font_size", 8)
	where.add_theme_color_override("font_color", Color("#9aa0c0"))
	go.add_child(where)
	_craft_result = Label.new()
	_craft_result.add_theme_font_size_override("font_size", 8)
	_craft_result.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_craft_result.custom_minimum_size = Vector2(430, 0)
	_craft_view.add_child(_craft_result)


func _craft_target(rec: Dictionary) -> String:
	return _shop.key() if rec.get("category") == &"module" else ""


func _refresh_craft() -> void:
	if Crafting.job.is_empty():
		_craft_status.text = "Workbench idle.   Hold %d/%d slots   Known recipes: %d/%d" % [GameState.cargo_used(), GameState.cargo_capacity(),
				Crafting.known.size(), Crafting.recipes.size()]
	else:
		_craft_status.text = "Crafting %s... %d s left (speed up: %d Gems)" % [Crafting.recipe(StringName(Crafting.job["id"]))["name"],
				int(Crafting.seconds_left()), Crafting.gem_cost()]
	for c in _craft_rows.get_children():
		c.queue_free()
	if not Crafting.job.is_empty():
		var sp := Button.new()
		sp.add_theme_font_size_override("font_size", 8)
		sp.text = "Speed up (%d Gems)" % Crafting.gem_cost()
		sp.disabled = GameState.gems < Crafting.gem_cost()
		sp.pressed.connect(func() -> void:
			Crafting.speed_up()
			_refresh_craft())
		_craft_rows.add_child(sp)
	for r in Crafting.recipes:
		var rid: StringName = r["id"]
		var row := HBoxContainer.new()
		_craft_rows.add_child(row)
		var l := Label.new()
		l.add_theme_font_size_override("font_size", 8)
		l.custom_minimum_size = Vector2(330, 0)
		if rid in Crafting.known:
			l.text = "%s: %s" % [r["name"], Crafting.ingredient_text(rid)]
			var b := Button.new()
			b.add_theme_font_size_override("font_size", 8)
			b.text = "Craft"
			b.disabled = not Crafting.job.is_empty() or not Crafting.can_afford(rid)
			b.pressed.connect(func() -> void:
				var res := Crafting.start_craft(rid, _craft_target(r))
				_craft_result.text = res["text"]
				_refresh_craft())
			row.add_child(l)
			row.add_child(b)
		else:
			l.text = "??? (%s)%s" % [Crafting.CATEGORY_NAMES[r["category"]], "   hint: " + Crafting.hint_text(rid) if rid in Crafting.hinted else ""]
			l.add_theme_color_override("font_color", Color("#6a6f8c"))
			row.add_child(l)
	var keys: Array[String] = []
	for id: StringName in Crafting.MATERIALS:
		if Crafting.count_of(String(id)) > 0:
			keys.append(String(id))
	for e in Element.NAMES:
		if Crafting.count_of("essence:" + e.to_lower()) > 0:
			keys.append("essence:" + e.to_lower())
	for k in _slot_kind.size():
		var kind := _slot_kind[k]
		kind.clear()
		kind.add_item("(empty)")
		kind.set_item_metadata(0, "")
		for key in keys:
			kind.add_item("%s (%d)" % [Crafting.name_of(key), Crafting.count_of(key)])
			kind.set_item_metadata(kind.item_count - 1, key)


func _on_experiment() -> void:
	var slots: Array = []
	for k in _slot_kind.size():
		var key: String = _slot_kind[k].get_item_metadata(_slot_kind[k].selected) if _slot_kind[k].item_count > 0 else ""
		if key != "":
			slots.append([key, int(_slot_amt[k].value)])
	var res := Crafting.experiment(slots, _shop.key())
	_craft_result.text = res["text"]
	_craft_result.add_theme_color_override("font_color", Color("#6cc060") if res["ok"] else Color("#e8573a"))
	_refresh_craft()


# --- Market board and shipping -------------------------------------------------

func _build_market_view(root: Control) -> void:
	_market_view = VBoxContainer.new()
	_market_view.visible = false
	root.add_child(_market_view)
	var head := Label.new()
	head.text = "Market board: demand, last price and the 7-day trend per species"
	head.add_theme_color_override("font_color", Color("#8fe3f0"))
	_market_view.add_child(head)
	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(440, 112)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_market_view.add_child(scroll)
	_market_rows = VBoxContainer.new()
	_market_rows.add_theme_constant_override("separation", 1)
	scroll.add_child(_market_rows)
	var ship_row := HBoxContainer.new()
	_market_view.add_child(ship_row)
	_ship_fish_opt = OptionButton.new()
	_ship_fish_opt.custom_minimum_size = Vector2(150, 0)
	ship_row.add_child(_ship_fish_opt)
	_ship_dest_opt = OptionButton.new()
	_ship_dest_opt.custom_minimum_size = Vector2(170, 0)
	ship_row.add_child(_ship_dest_opt)
	var ship := Button.new()
	ship.text = "Ship"
	ship.pressed.connect(_on_ship_pressed)
	ship_row.add_child(ship)
	_ship_info = Label.new()
	_ship_info.add_theme_font_size_override("font_size", 8)
	_ship_info.add_theme_color_override("font_color", Color("#9aa0c0"))
	_ship_info.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_ship_info.custom_minimum_size = Vector2(430, 0)
	_market_view.add_child(_ship_info)


func _refresh_market() -> void:
	for c in _market_rows.get_children():
		c.queue_free()
	var rid := _shop.region_id
	var species := Market.species_sold(rid)
	if species.is_empty():
		var l := Label.new()
		l.text = "Nothing sold here yet. Sales build the price history."
		l.add_theme_color_override("font_color", Color("#9aa0c0"))
		_market_rows.add_child(l)
	for sid in species:
		var f := FishDatabase.get_by_id(sid)
		if f == null:
			continue
		var row := HBoxContainer.new()
		_market_rows.add_child(row)
		var n := Label.new()
		n.text = f.display_name
		n.custom_minimum_size = Vector2(130, 0)
		n.add_theme_color_override("font_color", Rarity.color_of(f.rarity))
		row.add_child(n)
		var d := Label.new()
		var dv := Market.demand_for(rid, sid)
		d.text = "x%.2f" % dv
		d.custom_minimum_size = Vector2(44, 0)
		d.add_theme_color_override("font_color", Color("#6cc060") if dv >= 1.05 else Color("#e8573a") if dv < 0.95 else Color.WHITE)
		row.add_child(d)
		var p := Label.new()
		p.text = "last %dg" % Market.last_price(rid, sid)
		p.custom_minimum_size = Vector2(70, 0)
		row.add_child(p)
		var g := PriceGraph.new()
		for h: Array in Market.history_of(rid, sid):
			g.values.append(int(h[1]))
		row.add_child(g)
	# Shipping: fish in this shop's tank -> another of your shops.
	_ship_fish_opt.clear()
	_ship_dest_opt.clear()
	var here := _shop.key()
	for r in Inventory.records_in(here):
		_ship_fish_opt.add_item("%s %d%%" % [r.title(), roundi(r.freshness() * 100.0)])
		_ship_fish_opt.set_item_metadata(_ship_fish_opt.item_count - 1, r)
	for st in GameState.all_shop_states():
		if st.key() == here:
			continue
		var reg: RegionData = GameState.regions[st.region_id]
		_ship_dest_opt.add_item("%s #%d  (x%.2f, %.1f d)" % [reg.display_name, st.slot + 1, GameState.demand_for(st.region_id),
				Market.ship_days(st.region_id) if st.region_id != _shop.region_id else 0.1])
		_ship_dest_opt.set_item_metadata(_ship_dest_opt.item_count - 1, st.key())
	var transit := 0
	for r in Inventory.catches:
		if r.is_shipping():
			transit += 1
	_ship_info.text = "Shipping costs %d coins per tank slot and costs freshness. Fish in transit: %d. Sell where demand is highest." % [
			Market.SHIP_FEE_PER_SLOT, transit]


func _on_ship_pressed() -> void:
	if _ship_fish_opt.item_count == 0 or _ship_dest_opt.item_count == 0:
		GameState.notice.emit("Put a fish in this shop's tank, and own a second shop, to ship.")
		return
	var rec: CatchRecord = _ship_fish_opt.get_item_metadata(_ship_fish_opt.selected)
	var dest: String = _ship_dest_opt.get_item_metadata(_ship_dest_opt.selected)
	var err := Market.ship_fish(rec, dest)
	GameState.notice.emit("Shipping the %s." % rec.fish.display_name if err == "" else err)
	_refresh_market()


func _on_cook_pressed() -> void:
	if _selected == null or _selected.cooked:
		return
	_selected.cooked = true
	_live_check.button_pressed = false
	Inventory.tanks_changed.emit()
	GameState.notice.emit("Flash-cooked the %s!" % _selected.fish.display_name)
	_refresh()


func _on_store_pressed() -> void:
	if _selected == null:
		return
	var ok := Inventory.take_from_shop_tank(_selected) if _selected.in_good_tank \
			else Inventory.move_to_shop_tank(_selected, _shop.key())
	if not ok:
		GameState.notice.emit("No room in that tank (%d slots needed, %d free)." % [_selected.slots(), Inventory.tank_free(_shop.key())])
	_refresh()


func _on_start_pressed() -> void:
	if _selected == null:
		return
	var fmt: int = _format_opt.selected
	var opening := int(_open_spin.value)
	var reserve := int(_reserve_spin.value)
	if fmt == AuctionManager.Format.FALLING:
		opening = maxi(opening, reserve)
	else:
		reserve = maxi(reserve, opening)
	_clear_cards()
	_log_lines.clear()
	_log.text = ""
	_title.text = "%s: %s  (%s)" % [AuctionManager.FORMAT_NAMES[fmt], _selected.fish.display_name,
			"fixed price %dg" % reserve if fmt == AuctionManager.Format.RESERVE_ONLY else
			"start %dg, floor %dg" % [opening, reserve] if fmt == AuctionManager.Format.FALLING else
			"opening %dg, reserve %dg" % [opening, reserve]]
	_price.text = "Opening: %dg" % opening
	_round_label.text = "Bidders are arriving..."
	_timer_bar.value = 0
	_mgr.start(_selected, opening, reserve, _live_check.button_pressed, _shop.region_id, _shop.bidder_slots(), fmt)
	_show_view(_auction_view)


# --- Auction view ------------------------------------------------------------

func _build_auction_view(root: Control) -> void:
	_auction_view = VBoxContainer.new()
	_auction_view.visible = false
	_auction_view.add_theme_constant_override("separation", 1)
	root.add_child(_auction_view)
	_title = Label.new()
	_auction_view.add_child(_title)
	_price = Label.new()
	_price.add_theme_font_size_override("font_size", 20)
	_price.add_theme_color_override("font_color", Color("#f5d93a"))
	_price.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_price.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var price_row := HBoxContainer.new()
	_auction_view.add_child(price_row)
	var stage := TextureRect.new()
	stage.texture = Art.texture("building_stage")
	stage.stretch_mode = TextureRect.STRETCH_KEEP_CENTERED
	stage.custom_minimum_size = Vector2(64, 32)
	price_row.add_child(stage)
	price_row.add_child(_price)
	var balance := Control.new()  # keeps the price centred opposite the stage
	balance.custom_minimum_size = Vector2(64, 0)
	price_row.add_child(balance)
	_round_label = Label.new()
	_round_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_auction_view.add_child(_round_label)
	_timer_bar = ProgressBar.new()
	_timer_bar.max_value = 1.0
	_timer_bar.show_percentage = false
	_timer_bar.custom_minimum_size = Vector2(0, 6)
	_auction_view.add_child(_timer_bar)
	_cards_row = HBoxContainer.new()
	_cards_row.alignment = BoxContainer.ALIGNMENT_CENTER
	_cards_row.custom_minimum_size = Vector2(0, 96)
	_auction_view.add_child(_cards_row)
	var hype_row := HBoxContainer.new()
	hype_row.alignment = BoxContainer.ALIGNMENT_CENTER
	_auction_view.add_child(hype_row)
	for k in AuctionManager.HYPE_NAMES.size():
		var b := Button.new()
		b.text = "[%d] %s" % [k + 1, AuctionManager.HYPE_NAMES[k]]
		b.focus_mode = Control.FOCUS_NONE
		b.pressed.connect(func() -> void: _mgr.use_hype(k))
		hype_row.add_child(b)
		_hype_btns.append(b)
	_gavel_btn = Button.new()
	_gavel_btn.text = Touch.text("[4] Quick Gavel")
	_gavel_btn.focus_mode = Control.FOCUS_NONE
	_gavel_btn.pressed.connect(func() -> void: _mgr.quick_gavel())
	hype_row.add_child(_gavel_btn)
	_phantom_btn = Button.new()
	_phantom_btn.text = "[5] Phantom Bid"
	_phantom_btn.focus_mode = Control.FOCUS_NONE
	_phantom_btn.pressed.connect(func() -> void: _mgr.phantom_bid())
	hype_row.add_child(_phantom_btn)
	_log = Label.new()
	_log.custom_minimum_size = Vector2(0, 34)
	_log.add_theme_font_size_override("font_size", 8)
	_log.add_theme_color_override("font_color", Color("#9aa0c0"))
	_auction_view.add_child(_log)


func _clear_cards() -> void:
	for c in _cards_row.get_children():
		c.queue_free()
	_cards.clear()


func _add_log(text: String) -> void:
	_log_lines.append(text)
	while _log_lines.size() > 3:
		_log_lines.pop_front()
	_log.text = "\n".join(_log_lines)


func _process(_delta: float) -> void:
	if not _auction_view.visible:
		return
	_timer_bar.value = _mgr.round_progress()
	for k in _hype_btns.size():
		_hype_btns[k].disabled = not _mgr.hype_available(k)
	_gavel_btn.visible = GameState.power_active(&"quick_gavel")
	_gavel_btn.disabled = not _mgr.gavel_available()
	_phantom_btn.visible = GameState.power_active(&"phantom_bidder")
	_phantom_btn.disabled = not _mgr.phantom_available()
	_gavel_btn.text = Touch.text("[4] Quick Gavel (%dg)" % _mgr.gavel_price() if _mgr.leader != null else "[4] Quick Gavel")


func _on_arrived(b: AuctionBidder) -> void:
	var card := BidderCard.new(b)
	card.number = _cards.size() + 1
	_cards[b] = card
	_cards_row.add_child(card)
	card.modulate.a = 0.0
	create_tween().tween_property(card, "modulate:a", 1.0, 0.4)
	_add_log("%s arrives (%s)." % [b.data.display_name, b.interest().to_lower()])


func _on_round_started(i: int, total: int) -> void:
	_round_label.text = "Round %d / %d%s" % [i, total, "   FINAL ROUND" if i == total else "   (hype before the final round!)"]


func _on_bid(b: AuctionBidder, amount: int) -> void:
	Audio.play(&"bid", clampf(0.8 + float(amount) / maxf(float(_mgr.opening) * 6.0, 1.0), 0.8, 1.8))
	for other: AuctionBidder in _cards:
		(_cards[other] as BidderCard).set_leader(other == b)
	(_cards[b] as BidderCard).set_bid(amount)
	_price.text = "%dg" % amount
	_price.modulate = Color(1, 1, 0.5)
	create_tween().tween_property(_price, "modulate", Color.WHITE, 0.3)
	_add_log("%s bids %dg" % [b.data.display_name, amount])


func _on_dropped(b: AuctionBidder) -> void:
	if _cards.has(b):
		(_cards[b] as BidderCard).set_out()
		_add_log("%s drops out." % b.data.display_name)


# --- Result view -------------------------------------------------------------

func _build_result_view(root: Control) -> void:
	_result_view = VBoxContainer.new()
	_result_view.visible = false
	_result_view.alignment = BoxContainer.ALIGNMENT_CENTER
	_result_view.custom_minimum_size = Vector2(0, 220)
	root.add_child(_result_view)
	_result_head = Label.new()
	_result_head.add_theme_font_size_override("font_size", 24)
	_result_head.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_result_view.add_child(_result_head)
	_result_body = Label.new()
	_result_body.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_result_view.add_child(_result_body)
	var btn := Button.new()
	btn.text = "Continue"
	btn.pressed.connect(func() -> void:
		_show_view(_list_view)
		_refresh())
	_result_view.add_child(btn)


func _on_finished(sale: AuctionSale) -> void:
	_crowd = 0
	Audio.set_crowd(0)
	Audio.play(&"gavel")
	if sale.sold:
		Audio.play(&"sold")
		Audio.coin()
	else:
		Audio.play(&"unsold")
	if sale.sold:
		if _cards.has(sale.winner):
			(_cards[sale.winner] as BidderCard).set_won()
		_result_head.text = "SOLD!"
		_result_head.add_theme_color_override("font_color", Color("#f5d93a"))
		_result_body.text = "%s sold to the %s for %dg\nListing fee (5%%): -%dg\nYou earn %dg\n\nCoins: %d" % [
			sale.fish.display_name, sale.winner.data.display_name, sale.price, sale.fee, sale.net, GameState.gold]
	else:
		_result_head.text = "Unsold"
		_result_head.add_theme_color_override("font_color", Color("#e8573a"))
		if sale.winner == null:
			_result_body.text = "Nobody bid on the %s.\nIt goes back in your tank." % sale.fish.display_name
		else:
			_result_body.text = "Top bid %dg was below your reserve (%dg).\nThe %s goes back in your tank." % [
				sale.price, sale.reserve, sale.fish.display_name]
	_result_head.scale = Vector2(1.4, 1.4)
	_result_head.pivot_offset = _result_head.size / 2.0
	create_tween().tween_property(_result_head, "scale", Vector2.ONE, 0.4).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_show_view(_result_view)
