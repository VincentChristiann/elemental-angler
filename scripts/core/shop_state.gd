class_name ShopState
extends RefCounted
## One built shop: which plot it is on, its tank level and its building level.
## Up to 4 per region (slots 0-1 cost Fish Coins, 2-3 cost Gems).

const TANK_SLOTS := [10, 20, 35, 50]
## Upgrade costs: level 2, level 3, level 4 (Fish Coins); level 4 can be bought with Gems instead.
const TANK_COINS := [0, 1500, 8000, 30000]
const TANK_GEMS_LEVEL4 := 120
const MAX_BONUS_SLOTS := 10
const BONUS_SLOT_GEMS := 10
## Building upgrades: each adds tank slots, a bidder slot and vault space. Steeply priced.
const BUILDING_COSTS := [1000, 3000, 9000, 27000, 81000]
const BUILDING_TANK_BONUS := 3
const BASE_BIDDER_SLOTS := 3
const MAX_BIDDER_SLOTS := 8
const VAULT_BASE := 2000
const VAULT_PER_LEVEL := 3000

var region_id: StringName
var slot := 0
var tank_level := 1
## Extra slots bought with Gems on top of tank level 4 (0..10).
var bonus_slots := 0
var building_level := 0
## Coins paid for this shop (the second shop in a region costs 1.5x the first).
var paid := 0
## Hired auctioneer data (see Addendum 1: Auctioneer working and sleeping).
var auctioneer: Dictionary = {}
## Tank type (0 basic, 1 aerated, 2 temperature-controlled, 3 element) and its element.
var tank_type := 0
var tank_element := -1
## Fish food in store: an auctioneer feeds the tank automatically while it lasts.
var food := 0
## Slots added by crafted tank modules.
var module_slots := 0
## Earnings from unattended auctions waiting to be collected (limited by vault space).
var vault := 0


func _init(p_region: StringName = &"", p_slot := 0) -> void:
	region_id = p_region
	slot = p_slot


func key() -> String:
	return make_key(region_id, slot)


static func make_key(rid: StringName, s: int) -> String:
	return "%s#%d" % [rid, s]


func tank_capacity() -> int:
	return int(TANK_SLOTS[tank_level - 1]) + bonus_slots + building_level * BUILDING_TANK_BONUS + module_slots


func bidder_slots() -> int:
	return mini(BASE_BIDDER_SLOTS + building_level, MAX_BIDDER_SLOTS)


func vault_capacity() -> int:
	return VAULT_BASE + building_level * VAULT_PER_LEVEL


func next_building_cost() -> int:
	return -1 if building_level >= BUILDING_COSTS.size() else int(BUILDING_COSTS[building_level])
