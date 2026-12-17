class_name VariantData
extends Resource
## One fish variant (Runt, Giant, Golden...). Variants are rolled after a species is
## hooked; they reuse the species art, recoloured and scaled. Add one by dropping a
## .tres into res://data/variants/.

@export var id: StringName
@export var display_name: String
## Base roll chance (Standard takes the remainder).
@export_range(0.0, 1.0) var chance := 0.0
@export var price_mult := 1.0
## Multiplies the reel progress rate (Runt easier, Giant longer).
@export var reel_mult := 1.0
@export var size_scale := 1.0
## Blended into the fish sprite (alpha = strength); Prismatic cycles through hues instead.
@export var tint := Color(1, 1, 1, 0)
@export var essence_mult := 1.0
@export var night_only := false
## Giant and Primal fish take one extra tank slot.
@export var extra_slots := 0
@export var description := ""
