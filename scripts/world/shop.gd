class_name Shop
extends Node2D
## A shop plot. Unbuilt: a "for sale" sign. Built: a 48x48 placeholder building
## with a stage. Origin is the bottom centre of the building footprint.
## Interact with [F] to buy it, then to walk in.

@export var region_id: StringName = &"coral_isles"
## Plot number in the region: 0-1 cost Fish Coins, 2-3 cost Gems.
@export var slot := 0

var interact_range := 40.0
var _body: StaticBody2D


func _ready() -> void:
	add_to_group("interactable")
	GameState.shops_changed.connect(_refresh)
	GameState.gems_changed.connect(func(_g: int) -> void: _refresh())
	Settings.changed.connect(_refresh)
	set_process(true)
	_refresh()


func _process(_delta: float) -> void:
	if is_built() and Auctioneers.has_auctioneer(state()):
		if Screen.sees(self):
			queue_redraw()  # the auctioneer's Zzz / gavel animation


func is_built() -> bool:
	return GameState.has_shop(region_id, slot)


func state() -> ShopState:
	return GameState.shop_state(region_id, slot)


func key() -> String:
	return ShopState.make_key(region_id, slot)


## Bidder slots: 3, plus one per building upgrade (up to 8).
func bidder_slots() -> int:
	return state().bidder_slots() if is_built() else ShopState.BASE_BIDDER_SLOTS


func prompt_text() -> String:
	if is_built():
		return "Enter your shop"
	return "Build shop %d (%s)" % [slot + 1, GameState.shop_price_text(region_id, slot)]


func interact(_player: Node) -> void:
	if is_built():
		GameState.interior_requested.emit(&"shop", self)
	else:
		GameState.buy_shop(region_id, slot)


func _refresh() -> void:
	# A gem plot is only staked out once you have a gem to think about it with.
	visible = slot < 2 or is_built() or GameState.gems > 0
	if visible:
		add_to_group("interactable")
	else:
		remove_from_group("interactable")
	if is_built() and _body == null:
		_body = StaticBody2D.new()
		var shape := CollisionShape2D.new()
		var rect := RectangleShape2D.new()
		rect.size = Vector2(40, 10)
		shape.shape = rect
		shape.position = Vector2(0, -5)
		_body.add_child(shape)
		add_child(_body)
	if _body != null:  # the sprite building is wider than the placeholder
		var shape := _body.get_child(0) as CollisionShape2D
		var big := building_sprite() != null
		(shape.shape as RectangleShape2D).size = Vector2(52, 14) if big else Vector2(40, 10)
		shape.position = Vector2(0, -7 if big else -5)
	queue_redraw()


## Building art grows with its upgrades: levels 0-1, 2-3 and 4-5.
func building_sprite() -> Texture2D:
	return null if not is_built() else Art.texture("building_shop_%d" % mini(1 + state().building_level / 2, 3))


func _draw() -> void:
	var outline := Color("#1b1b2f")
	var font := ThemeDB.fallback_font
	if not is_built():
		var gem := slot >= 2
		var sign_art := Art.texture("building_sign_gem" if gem else "building_sign_sale")
		if sign_art != null:
			draw_texture(sign_art, Vector2(-20, -30))
			var words := "GEM PLOT" if gem else "FOR SALE"
			var size := 6 if gem else 7
			var width := font.get_string_size(words, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
			draw_string(font, Vector2(-width / 2.0, -15), words, HORIZONTAL_ALIGNMENT_LEFT, -1, size,
					Color("#f5d93a") if gem else outline)
			return
		draw_rect(Rect2(-1, -16, 2, 16), Color("#6b4423"))
		draw_rect(Rect2(-17, -28, 34, 13), Color("#a8743c"))
		draw_rect(Rect2(-17, -28, 34, 13), outline, false, 1.0)
		draw_string(font, Vector2(-15, -18), "FOR SALE" if slot < 2 else "GEM PLOT", HORIZONTAL_ALIGNMENT_LEFT, -1, 6 if slot >= 2 else 7, outline)
		return
	var sprite := building_sprite()
	if sprite != null:
		draw_texture(sprite, Vector2(-sprite.get_width() / 2.0, -sprite.get_height() + 2.0))
		_draw_auctioneer(font, outline)
		return
	# Stage platform in front.
	draw_rect(Rect2(-24, -4, 48, 4), Color("#8b5a2b"))
	draw_rect(Rect2(-24, -4, 48, 4), outline, false, 1.0)
	# Walls
	draw_rect(Rect2(-20, -30, 40, 27), Color("#d9b37a"))
	draw_rect(Rect2(-20, -30, 40, 27), outline, false, 1.0)
	# Door and window
	draw_rect(Rect2(-5, -16, 10, 13), Color("#5e3b1b"))
	draw_rect(Rect2(10, -24, 7, 7), Color("#8fe3f0"))
	draw_rect(Rect2(-17, -24, 7, 7), Color("#8fe3f0"))
	# Striped awning
	for i in 8:
		draw_rect(Rect2(-24 + i * 6, -40, 6, 10), Color("#e8573a") if i % 2 == 0 else Color("#f4f4f8"))
	draw_rect(Rect2(-24, -40, 48, 10), outline, false, 1.0)
	draw_string(font, Vector2(-17, -43), "AUCTION", HORIZONTAL_ALIGNMENT_LEFT, -1, 8, Color("#f5d93a"), 2)
	_draw_auctioneer(font, outline)


## A little figure on the stage: standing with a gavel while working, curled up with Zzz while sleeping.
func _draw_auctioneer(font: Font, outline: Color) -> void:
	var st := state()
	if not Auctioneers.has_auctioneer(st):
		return
	var t := Time.get_ticks_msec() / 1000.0
	var status := Auctioneers.status(st)
	var sprite := Art.texture("auctioneer_%s" % Auctioneers.tier_of(st).id)
	if sprite != null:  # stands beside the building; dims and dozes when idle
		var working := status == &"working"
		var bob := absf(sin(t * 5.0)) * 2.0 if working else 0.0
		draw_texture(sprite, Vector2(24, -38 - bob), Color.WHITE if working else Color(0.6, 0.6, 0.75))
		if working:
			FxAnim.gavel(self, Vector2(44, -16 - bob), t * 1.2)
		if not working:
			var z := fmod(t, 3.0) / 3.0
			draw_string(font, Vector2(52 + z * 6.0, -32 - z * 10.0), "Z", HORIZONTAL_ALIGNMENT_LEFT, -1, 8, Color(1, 1, 1, 1.0 - z))
	elif status == &"working":
		draw_rect(Rect2(-3, -14, 6, 10), Color("#3a4470"))   # body
		draw_circle(Vector2(0, -17), 3.0, Color("#f0c9a0"))  # head
		var swing := sin(t * 6.0) * 3.0
		draw_line(Vector2(3, -12), Vector2(7, -16 + swing), Color("#8b5a2b"), 1.0)  # gavel arm
		draw_rect(Rect2(6, -19 + swing, 4, 3), Color("#6b4423"))
	else:
		draw_rect(Rect2(-6, -7, 12, 4), Color("#3a4470"))    # lying down
		draw_circle(Vector2(-8, -6), 3.0, Color("#f0c9a0"))
		var zt := fmod(t, 3.0) / 3.0
		draw_string(font, Vector2(2 + zt * 6.0, -14 - zt * 10.0), "z", HORIZONTAL_ALIGNMENT_LEFT, -1, 6, Color(1, 1, 1, 1.0 - zt))
		draw_string(font, Vector2(8 + zt * 5.0, -20 - zt * 8.0), "Z", HORIZONTAL_ALIGNMENT_LEFT, -1, 8, Color(1, 1, 1, 1.0 - zt))
	if status == &"vault_full":
		draw_string(font, Vector2(-14, -46), "VAULT FULL", HORIZONTAL_ALIGNMENT_LEFT, -1, 6, Color("#f5d93a"))
	elif st.vault > 0:
		draw_string(font, Vector2(-12, -46), "%dg" % st.vault, HORIZONTAL_ALIGNMENT_LEFT, -1, 6, Color("#f5d93a"))
