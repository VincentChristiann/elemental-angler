class_name CatchRecord
extends RefCounted
## One landed fish sitting in a tank.

const FRESHNESS_LOSS_PER_DAY := 0.05

var fish: FishData
var day_caught: int
var in_good_tank := false


func _init(p_fish: FishData, p_day: int) -> void:
	fish = p_fish
	day_caught = p_day


## 1.0 at catch, minus 5% per in-game day outside a good tank.
func freshness(current_day: int) -> float:
	if in_good_tank:
		return 1.0
	return maxf(0.0, 1.0 - FRESHNESS_LOSS_PER_DAY * float(current_day - day_caught))
