extends RefCounted
class_name CarryStack

## Products the player is carrying. One set at a time (DESIGN.md §25 sourcing).

signal changed

const MAX_CARRY := 12

var items: Array[CardData] = []

func count() -> int:
	return items.size()

func is_empty() -> bool:
	return items.is_empty()

func is_full() -> bool:
	return items.size() >= MAX_CARRY

## Set name of the carried stack, or "" when empty.
func set_name_text() -> String:
	if items.is_empty() or items[0] == null:
		return ""
	return items[0].set_name

func can_take(card: CardData) -> bool:
	if card == null or is_full():
		return false
	return items.is_empty() or items[0].set_name == card.set_name

func take(card: CardData) -> bool:
	if not can_take(card):
		return false
	items.append(card)
	changed.emit()
	return true

func pop() -> CardData:
	if items.is_empty():
		return null
	var card: CardData = items.pop_front()
	changed.emit()
	return card
