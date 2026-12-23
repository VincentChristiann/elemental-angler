class_name BidderCard
extends Control
## One bidder on the auction stage: placeholder figure, name, interest hint
## and a bid bubble that pops when they bid.

var bidder: AuctionBidder
var is_leader := false
var is_out := false
var number := 1        ## on the paddle
var _raised := 0.0     ## seconds left of holding the paddle up
var _won := false
var _t := 0.0

var _bubble: Label
var _name: Label
var _hint: Label


func _init(b: AuctionBidder) -> void:
	bidder = b
	custom_minimum_size = Vector2(100, 96)


func _ready() -> void:
	_bubble = Label.new()
	_bubble.text = "..."
	_bubble.position = Vector2(0, 0)
	_bubble.size = Vector2(100, 14)
	_bubble.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	add_child(_bubble)
	_name = Label.new()
	_name.text = bidder.data.display_name
	_name.position = Vector2(0, 70)
	_name.size = Vector2(100, 14)
	_name.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	add_child(_name)
	_name.size = Vector2(100, 14)  # again, now that the theme font applies (long names stay centred)
	_hint = Label.new()
	_hint.text = bidder.interest()
	if GameState.power_active(&"cold_read"):  # Ice power: see each bidder's budget range
		_hint.text += " %s" % _budget_text()
	_hint.position = Vector2(0, 82)
	_hint.size = Vector2(100, 14)
	_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_hint.add_theme_color_override("font_color", Color("#8fe3f0") if bidder.taste >= 1.25 else Color("#9aa0c0"))
	add_child(_hint)
	resized.connect(func() -> void: pivot_offset = size / 2.0)
	pivot_offset = size / 2.0


func _budget_text() -> String:
	var lo := int(bidder.budget * 0.8)
	var hi := int(bidder.budget * 1.2)
	return "(%s-%s)" % [_short(lo), _short(hi)]


static func _short(n: int) -> String:
	return "%.1fk" % (n / 1000.0) if n >= 1000 else str(n)


func _process(delta: float) -> void:
	_t += delta
	_raised = maxf(0.0, _raised - delta)
	queue_redraw()


func set_won() -> void:
	_won = true
	_raised = 999.0


func set_bid(amount: int) -> void:
	_raised = 0.9
	_bubble.text = "%dg" % amount
	scale = Vector2(1.18, 1.18)
	create_tween().tween_property(self, "scale", Vector2.ONE, 0.25).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func set_leader(v: bool) -> void:
	is_leader = v
	_bubble.add_theme_color_override("font_color", Color("#f5d93a") if v else Color("#f4f4f8"))
	queue_redraw()


func set_out() -> void:
	if is_out:
		return
	is_out = true
	_bubble.text = "out"
	modulate = Color(0.55, 0.55, 0.6, 0.8)


func _draw() -> void:
	var cx := size.x / 2.0
	if is_leader:
		draw_rect(Rect2(2, 12, size.x - 4, 60), Color("#f5d93a"), false, 1.0)
	var sprite := Art.texture("bidder_%s" % BidderData.Kind.keys()[bidder.data.kind].to_lower())
	if sprite != null:  # 40x40 frame with the feet on its bottom edge, shown at 1.5x
		var lift := 2.0 if is_leader else 0.0
		var slump := 0.0
		if _won:
			lift = absf(sin(_t * 9.0)) * 9.0
		elif is_out:
			slump = 3.0
		else:  # breathing
			lift += roundf(sin(_t * 2.0 + number * 1.7) * 0.6)
		draw_texture_rect(sprite, Rect2(cx - 30.0, 11.0 - lift + slump, 60, 60.0 - slump), false)
		FxAnim.paddle(self, Vector2(cx + 20.0, 45.0 - lift), 1.0 if _raised > 0.0 else 0.0, number)
		return
	# Figure: the 16x24 placeholder drawn at 2x, feet at the origin.
	draw_set_transform(Vector2(cx, 68.0), 0.0, Vector2(1.8, 1.8))
	var outline := Color("#1b1b2f")
	var coat := bidder.data.color
	draw_rect(Rect2(-4, -7, 3, 7), Color("#3a4470"))
	draw_rect(Rect2(1, -7, 3, 7), Color("#3a4470"))
	draw_rect(Rect2(-5, -16, 10, 10), coat)
	draw_rect(Rect2(-5, -16, 10, 10), outline, false, 0.5)
	draw_rect(Rect2(-4, -24, 8, 8), Color("#f0c8a0"))
	draw_rect(Rect2(-4, -24, 8, 8), outline, false, 0.5)
	draw_rect(Rect2(-2, -20, 1, 2), outline)
	draw_rect(Rect2(1, -20, 1, 2), outline)
	match bidder.data.kind:
		BidderData.Kind.COLLECTOR:   # top hat
			draw_rect(Rect2(-6, -25, 12, 2), Color("#1b1b2f"))
			draw_rect(Rect2(-4, -31, 8, 6), Color("#1b1b2f"))
		BidderData.Kind.CHEF:        # tall white toque
			draw_rect(Rect2(-5, -25, 10, 2), Color("#f4f4f8"))
			draw_rect(Rect2(-4, -32, 8, 7), Color("#f4f4f8"))
		BidderData.Kind.AQUARIUM_OWNER:  # cap
			draw_rect(Rect2(-5, -26, 10, 3), Color("#2fa0a8"))
			draw_rect(Rect2(-6, -24, 12, 1), Color("#2fa0a8"))
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
