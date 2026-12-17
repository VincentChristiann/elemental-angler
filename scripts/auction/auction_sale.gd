class_name AuctionSale
extends RefCounted
## The outcome of one auction.

var fish: FishData
var record: CatchRecord
var sold := false
var winner: AuctionBidder
var price := 0     # winning bid (0 if no bids)
var fee := 0       # 5% listing fee on the final sale price
var net := 0       # gold paid to the player
var opening := 0
var reserve := 0
var rounds := 0
