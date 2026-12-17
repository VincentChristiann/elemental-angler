extends Node
## Autoload: loads every BidderData .tres in res://data/bidders.

const DIR := "res://data/bidders"

var _all: Dictionary = {}  # StringName -> BidderData


func _ready() -> void:
	var dir := DirAccess.open(DIR)
	if dir == null:
		push_error("BidderDatabase: cannot open %s" % DIR)
		return
	for file in dir.get_files():
		var f := file.trim_suffix(".remap")
		if f.ends_with(".tres"):
			var res := load("%s/%s" % [DIR, f])
			if res is BidderData:
				_all[res.id] = res


func get_by_id(id: StringName) -> BidderData:
	return _all.get(id) as BidderData
