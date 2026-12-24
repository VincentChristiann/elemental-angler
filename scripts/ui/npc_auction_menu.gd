class_name NpcAuctionMenu
extends PanelContainer
## The island auction. Bid against islanders on today's fish, or put one of your
## own up for them to fight over (the house keeps 15%).

const COUNTDOWN := 5.0          # seconds after the last bid before the hammer falls

var _faces: Dictionary = {}  # rival name -> portrait
var region_id: StringName
var lot: CatchRecord
var selling := false
var price := 0
var leader := ""                # "" = nobody yet, "You", or an islander's name
var rivals: Array[Dictionary] = []

var _lot_index := -1
var _left := 0.0
var _think := 0.0
var _heading: Label
var _rows: VBoxContainer
var _status: Label
var _bid: Button
var _jump: Button
var _close: Button


func _ready() -> void:
	visible = false
	size = Vector2(456, 246)
	position = Vector2(12, 12)
	clip_contents = true
	var root := VBoxContainer.new()
	root.add_theme_constant_override("separation", 3)
	add_child(root)
	var head := HBoxContainer.new()
	root.add_child(head)
	_heading = _label("", PixelSkin.GOLD)
	_heading.custom_minimum_size = Vector2(368, 0)
	head.add_child(_heading)
	_close = _button(Touch.text("Leave [Esc]"), close)
	head.add_child(_close)
	_rows = VBoxContainer.new()
	_rows.add_theme_constant_override("separation", 2)
	root.add_child(_rows)


func open(p_region: StringName) -> void:
	region_id = p_region
	GameState.modal_open = true
	visible = true
	show_list()
	_close.grab_focus()


func close() -> void:
	if lot != null:  # walking out mid-lot: the islanders finish without you
		_settle(true)
	visible = false
	GameState.modal_open = false


func _unhandled_input(event: InputEvent) -> void:
	if visible and event.is_action_pressed("ui_cancel"):
		close()
		get_viewport().set_input_as_handled()


func _sold(i: int) -> bool:
	return (GameState.town_today()["sold"] as Array).has("%s#%d" % [region_id, i])


func _clear() -> void:
	for c in _rows.get_children():
		_rows.remove_child(c)
		c.queue_free()


# --- The list --------------------------------------------------------------------

func show_list() -> void:
	lot = null
	_status = null
	_clear()
	var region: RegionData = GameState.regions[region_id]
	_heading.text = "%s auction  -  you have %d coins" % [region.display_name, GameState.gold]
	_rows.add_child(_label("Today's fish (a fresh batch every day)", Color("#8fe3f0")))
	var lots := Town.lots(region_id)
	for i in lots.size():
		var rec := lots[i]
		var line := "%s  (%s, %d%% fresh)" % [rec.title(), Rarity.name_of(rec.fish.rarity), roundi(rec.freshness() * 100.0)]
		if _sold(i):
			_add_row(rec, line + "  -  sold", "", Callable())
		else:
			_add_row(rec, line + "  -  from %d" % opening(rec), "Join", start_lot.bind(i))
	_rows.add_child(_label("Sell one of yours (the house keeps 15%)", Color("#8fe3f0")))
	var mine := Inventory.catches.filter(func(r: CatchRecord) -> bool: return r.shop_key == "")
	if mine.is_empty():
		_rows.add_child(_label("You aren't carrying any fish.", Color("#8a8fa8")))
	for rec: CatchRecord in mine.slice(0, 3):
		_add_row(rec, "%s  -  opens at %d" % [rec.title(), opening(rec)], "Sell", start_sale.bind(rec))


func _add_row(rec: CatchRecord, text: String, action: String, on_press: Callable) -> void:
	var row := HBoxContainer.new()
	_rows.add_child(row)
	var icon := FishIcon.new()
	icon.custom_minimum_size = Vector2(26, 18)
	icon.set_fish(rec.fish, rec.variant)
	row.add_child(icon)
	var l := _label(text, Color.WHITE)
	l.custom_minimum_size = Vector2(346, 0)
	row.add_child(l)
	if action != "":
		row.add_child(_button(action, on_press))


static func opening(rec: CatchRecord) -> int:
	return maxi(5, roundi(rec.base_value() * rec.freshness() * Town.OPENING))


# --- One lot -----------------------------------------------------------------------

func start_lot(i: int) -> void:
	_lot_index = i
	selling = false
	_start(Town.lots(region_id)[i])


func start_sale(rec: CatchRecord) -> void:
	selling = true
	_start(rec)


func _start(rec: CatchRecord) -> void:
	lot = rec
	rivals = Town.rivals(region_id, rec)
	price = opening(rec)
	leader = ""
	_left = COUNTDOWN
	_think = randf_range(1.0, 2.0)
	_clear()
	_faces.clear()
	_heading.text = ("Selling your %s" if selling else "Bidding on %s") % rec.title()
	var icon := FishIcon.new()
	icon.custom_minimum_size = Vector2(64, 40)
	icon.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	icon.swimming = true
	icon.set_fish(rec.fish, rec.variant)
	_rows.add_child(icon)
	var faces := HBoxContainer.new()
	faces.alignment = BoxContainer.ALIGNMENT_CENTER
	faces.add_theme_constant_override("separation", 10)
	_rows.add_child(faces)
	for r in rivals:
		var box := VBoxContainer.new()
		box.custom_minimum_size = Vector2(134, 0)
		faces.add_child(box)
		var portrait := TextureRect.new()
		portrait.texture = Art.texture("bidder_%s" % BidderData.Kind.keys()[(r["data"] as BidderData).kind].to_lower())
		portrait.custom_minimum_size = Vector2(134, 44)
		portrait.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		portrait.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		box.add_child(portrait)
		_faces[r["name"]] = portrait
		var n := _label(r["name"], Color("#c0c0c8"))
		n.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		n.custom_minimum_size = Vector2(134, 0)
		box.add_child(n)
	_status = _label("", Color.WHITE)
	_status.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_status.custom_minimum_size = Vector2(432, 30)
	_rows.add_child(_status)
	var buttons := HBoxContainer.new()
	buttons.alignment = BoxContainer.ALIGNMENT_CENTER
	_rows.add_child(buttons)
	_bid = _button("", player_bid.bind(1))
	_jump = _button("", player_bid.bind(4))
	if not selling:
		buttons.add_child(_bid)
		buttons.add_child(_jump)
		_bid.grab_focus()
	_refresh()


## What a bid of `steps` raises would be.
func next_bid(steps: int) -> int:
	if leader == "" and steps == 1:
		return price
	return price + Town.step_for(price) * steps


func can_bid(steps: int) -> bool:
	return lot != null and not selling and leader != "You" and GameState.gold >= next_bid(steps) \
			and Inventory.can_carry_more()


func player_bid(steps: int) -> void:
	if not can_bid(steps):
		return
	price = next_bid(steps)
	leader = "You"
	_left = COUNTDOWN
	_think = randf_range(0.7, 2.2)
	Audio.play(&"bid")
	_refresh()


## One islander raises if anyone still wants it at that price.
func rival_bid() -> bool:
	var amount := next_bid(1)
	var keen := rivals.filter(func(r: Dictionary) -> bool: return r["name"] != leader and int(r["limit"]) >= amount)
	if keen.is_empty():
		return false
	price = amount
	leader = keen.pick_random()["name"]
	_left = COUNTDOWN
	Audio.play(&"bid")
	_hop(leader)
	return true


## The one who just bid bounces in their seat.
func _hop(who: String) -> void:
	var face := _faces.get(who) as TextureRect
	if face == null or not is_instance_valid(face):
		return
	face.pivot_offset = face.size / 2.0
	face.scale = Vector2(1.3, 1.3)
	create_tween().tween_property(face, "scale", Vector2.ONE, 0.3).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func _process(delta: float) -> void:
	if not visible or lot == null:
		return
	_left -= delta
	_think -= delta
	if _think <= 0.0:
		_think = randf_range(0.9, 2.6)
		rival_bid()
	if _left <= 0.0:
		_settle(false)
	else:
		_refresh()


func _refresh() -> void:
	if _status == null:
		return
	var call := "Going once..." if _left < 2.6 else ""
	if _left < 1.3:
		call = "Going twice..."
	var who := "No bids yet" if leader == "" else "You lead" if leader == "You" else "%s leads" % leader
	_status.text = "%s at %d coins\n%s" % [who, price, call]
	if selling:
		return
	_bid.text = "Bid %d" % next_bid(1)
	_jump.text = "Jump to %d" % next_bid(4)
	_bid.disabled = not can_bid(1)
	_jump.disabled = not can_bid(4)


## The hammer falls (`left_early`: you walked out, so you cannot be the winner
## of anything you have not bid on, and rivals finish among themselves).
func _settle(left_early: bool) -> void:
	if left_early:
		for i in 30:
			if not rival_bid():
				break
	var rec := lot
	lot = null
	var text := ""
	if selling:
		if leader == "":
			text = "Nobody wanted the %s. You keep it." % rec.title()
		else:
			var net := price - roundi(price * Town.HOUSE_FEE)
			Inventory.remove_catch(rec)
			GameState.gold += net
			text = "Sold to %s for %d. You get %d." % [leader, price, net]
			Audio.play(&"sold")
	else:
		if leader != "":
			(GameState.town_today()["sold"] as Array).append("%s#%d" % [region_id, _lot_index])
		if leader == "You":
			GameState.gold -= price
			Inventory.add_record(rec)
			text = "Yours! The %s for %d coins." % [rec.title(), price]
			Audio.play(&"sold")
		elif leader != "":
			text = "%s takes the %s for %d." % [leader, rec.title(), price]
			Audio.play(&"gavel")
		else:
			text = "No bids. It stays for later."
	SaveSystem.request_save()
	if left_early:
		GameState.notice.emit(text)
		return
	show_list()
	var done := _label(text, PixelSkin.GOLD)
	_rows.add_child(done)
	_rows.move_child(done, 0)
	_close.grab_focus()


func _label(text: String, color: Color) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_color_override("font_color", color)
	l.clip_text = true
	return l


func _button(text: String, on_press: Callable) -> Button:
	var b := Button.new()
	b.text = text
	b.pressed.connect(on_press)
	return b
