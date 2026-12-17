class_name CatchRecord
extends RefCounted
## One landed fish sitting in a tank.

const FRESHNESS_LOSS_PER_DAY := 0.05

var fish: FishData
var day_caught: int
## True while the fish sits in a good (shop) tank: no freshness decay.
var in_good_tank := false
## In-game days spent outside a good tank.
var days_outside := 0
## Flash-cooked with Steam Cast: Chefs love it, Aquarium Owners don't, and it
## never goes stale again.
var cooked := false


func _init(p_fish: FishData, p_day: int) -> void:
	fish = p_fish
	day_caught = p_day


## 1.0 at catch, minus 5% per in-game day outside a good tank.
func freshness() -> float:
	return maxf(0.0, 1.0 - FRESHNESS_LOSS_PER_DAY * float(days_outside))
