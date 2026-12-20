class_name ShopCatalog
extends RefCounted

## Everything the player can build or order. Colours are taken from the customer palette
## (navy, orange, mustard, cream) so the shop reads as the same world as the characters.

const SHELF_SIZE := Vector2(2.0, 0.5)
const CHECKOUT_SIZE := Vector2(2.6, 0.8)
const BUILD_LIMIT := 9.5          # furniture centres must stay inside this box

const WOOD_FLOOR := Color(0.62, 0.45, 0.3)
const WALL := Color(0.93, 0.9, 0.84)

## Cash needed to unlock each tier at the supply terminal.
const TIER_UNLOCK_COST := {1: 300}

## Build-mode hotbar. Keys 1-9 pick these in order.
const HOTBAR := ["shelf", "checkout", "self_checkout", "display_table", "bench", "plant", "rug", "card_binder_case", "lamp"]

## kind: "shelf" | "checkout" | "prop" | "fixture"
## cost: cash for shelf/checkout, order price at the terminal for props.
const ENTRIES := {
	"shelf": {"name": "Card Shelf", "kind": "shelf", "size": Vector2(2.0, 0.5), "height": 2.0, "color": Color(0.16, 0.19, 0.27), "blocks": true, "cost": 50, "tier": 0},
	"checkout": {"name": "Checkout Counter", "kind": "checkout", "size": Vector2(2.6, 0.8), "height": 1.0, "color": Color(0.16, 0.19, 0.27), "blocks": true, "cost": 120, "tier": 0},
	"self_checkout": {"name": "Self-Checkout", "kind": "checkout", "size": Vector2(2.6, 0.8), "height": 1.0, "color": Color(0.91, 0.44, 0.16), "blocks": true, "cost": 160, "tier": 0},
	"display_table": {"name": "Display Table", "kind": "prop", "size": Vector2(1.6, 0.8), "height": 0.9, "color": Color(0.62, 0.45, 0.3), "blocks": true, "cost": 90, "tier": 0},
	"bench": {"name": "Waiting Bench", "kind": "prop", "size": Vector2(1.8, 0.5), "height": 0.5, "color": Color(0.16, 0.19, 0.27), "blocks": true, "cost": 70, "tier": 0},
	"plant": {"name": "Potted Plant", "kind": "prop", "size": Vector2(0.5, 0.5), "height": 0.35, "color": Color(0.55, 0.36, 0.25), "blocks": true, "cost": 25, "tier": 0},
	"rug": {"name": "Rug", "kind": "prop", "size": Vector2(2.4, 1.6), "height": 0.02, "color": Color(0.91, 0.44, 0.16), "blocks": false, "cost": 40, "tier": 0},
	"card_binder_case": {"name": "Binder Case", "kind": "prop", "size": Vector2(2.0, 0.7), "height": 1.1, "color": Color(0.16, 0.19, 0.27), "blocks": true, "cost": 260, "tier": 1},
	"lamp": {"name": "Floor Lamp", "kind": "prop", "size": Vector2(0.5, 0.5), "height": 1.8, "color": Color(0.79, 0.6, 0.18), "blocks": true, "cost": 45, "tier": 1},
	"terminal": {"name": "Supply Terminal", "kind": "fixture", "size": Vector2(0.9, 0.5), "height": 1.3, "color": Color(0.16, 0.19, 0.27), "blocks": true, "cost": 0, "tier": 0},
}


## Returns a copy of the entry with its id filled in.
static func entry(id: String) -> Dictionary:
	var e: Dictionary = ENTRIES[id].duplicate()
	e["id"] = id
	return e


## Half the purchase price comes back when a piece is sold.
static func refund(id: String) -> int:
	return int(ENTRIES[id]["cost"]) / 2
