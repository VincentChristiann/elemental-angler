class_name AuctioneerData
extends Resource
## An auctioneer skill tier you can hire. Add one by dropping a .tres into
## res://data/auctioneers/.

@export var id: StringName
@export var display_name: String
@export var hire_cost := 200
## Share of every sale the auctioneer keeps as wages.
@export_range(0.0, 0.5) var wage_cut := 0.15
## Their sale price compared with what you would get running the auction yourself.
@export var price_factor := 0.8
## They never sell a fish above this rarity.
@export var max_rarity := Rarity.Type.UNCOMMON
@export var tier := 1
## Master and Legend smooth out bidder moods; Legend also draws Nobles.
@export var steadies_moods := false
@export var attracts_nobles := false
@export var description := ""
