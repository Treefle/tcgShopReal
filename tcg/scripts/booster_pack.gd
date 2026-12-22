extends Node
class_name BoosterPack

## Pokemon TCG booster pack rules:
## - 10 cards per pack
## - 6 Common cards (weighted into front/middle slots)
## - 3 Uncommon cards
## - 1 Rare or better (Rare, Holo Rare, Ultra Rare, Secret Rare)
## 
## Pull rates (approximate Pokemon TCG rates):
## - Rare or better slot has weighted chances

## Card pools (set these before opening packs)
var common_cards: Array[CardData] = []
var uncommon_cards: Array[CardData] = []
var rare_cards: Array[CardData] = []
var double_rare_cards: Array[CardData] = []
var art_rare_cards: Array[CardData] = []
var secret_rare_cards: Array[CardData] = []
var secret_art_rare_cards: Array[CardData] = []

## Pull rates for the rare slot (weights)
const RARE_SLOT_WEIGHTS = {
	"rare": 58.0,
	"double_rare": 24.0,
	"art_rare": 12.0,
	"secret_rare": 4.0,
	"secret_art_rare": 2.0
}

func _ready() -> void:
	randomize()

## Load all cards from a directory
func load_cards_from_directory(directory_path: String) -> void:
	var dir = DirAccess.open(directory_path)
	if not dir:
		push_error("Failed to open cards directory: " + directory_path)
		return
	
	dir.list_dir_begin()
	var file_name = dir.get_next()
	
	while file_name != "":
		# Exported builds list each card as "name.tres.remap".
		var resource_name = file_name.trim_suffix(".remap")
		if not dir.current_is_dir() and resource_name.ends_with(".tres"):
			var card_path = directory_path + "/" + resource_name
			var card = load(card_path) as CardData
			if card:
				add_card_to_pool(card)
		file_name = dir.get_next()
	
	dir.list_dir_end()
	print("Loaded cards - Common: %d, Uncommon: %d, Rare: %d, Holo: %d, Ultra: %d, Secret: %d" % [
		common_cards.size(), uncommon_cards.size(), rare_cards.size(),
		double_rare_cards.size(), art_rare_cards.size(), secret_rare_cards.size()
	])

## Add a card to the appropriate pool based on rarity
func add_card_to_pool(card: CardData) -> void:
	match card.rarity:
		CardData.Rarity.COMMON:
			common_cards.append(card)
		CardData.Rarity.UNCOMMON:
			uncommon_cards.append(card)
		CardData.Rarity.RARE:
			rare_cards.append(card)
		CardData.Rarity.DOUBLE_RARE:
			double_rare_cards.append(card)
		CardData.Rarity.ART_RARE:
			art_rare_cards.append(card)
		CardData.Rarity.SECRET_RARE:
			secret_rare_cards.append(card)
		CardData.Rarity.SECRET_ART_RARE:
			secret_art_rare_cards.append(card)

## Open a booster pack and return the cards
func open_pack() -> Array[CardData]:
	var pack: Array[CardData] = []
	
	# Front of pack: mostly commons
	for i in range(4):
		if common_cards.size() > 0:
			pack.append(common_cards.pick_random())
	
	# Middle: uncommons
	for i in range(3):
		if uncommon_cards.size() > 0:
			pack.append(uncommon_cards.pick_random())

	# Back-of-pack filler slots (usually common, sometimes uncommon)
	for i in range(2):
		var mid_card = _pull_mid_slot_card()
		if mid_card:
			pack.append(mid_card)
	
	# Last card in pack: rare slot (towards the back)
	var rare_card = pull_rare_slot()
	if rare_card:
		pack.append(rare_card)
	
	return pack

func _pull_mid_slot_card() -> CardData:
	if common_cards.size() == 0 and uncommon_cards.size() == 0:
		return null
	if common_cards.size() == 0:
		return uncommon_cards.pick_random()
	if uncommon_cards.size() == 0:
		return common_cards.pick_random()
	if randf() < 0.8:
		return common_cards.pick_random()
	return uncommon_cards.pick_random()

## Pull a card from the rare slot with weighted probabilities
func pull_rare_slot() -> CardData:
	var total_weight = 0.0
	for weight in RARE_SLOT_WEIGHTS.values():
		total_weight += weight
	
	var roll = randf() * total_weight
	var cumulative = 0.0
	
	for rarity_key in RARE_SLOT_WEIGHTS.keys():
		cumulative += RARE_SLOT_WEIGHTS[rarity_key]
		if roll <= cumulative:
			return get_card_from_rarity_pool(rarity_key)
	
	# Fallback to rare if something goes wrong
	return get_card_from_rarity_pool("rare")

## Get a random card from a specific rarity pool
func get_card_from_rarity_pool(rarity_key: String) -> CardData:
	match rarity_key:
		"rare":
			if rare_cards.size() > 0:
				return rare_cards.pick_random()
		"double_rare":
			if double_rare_cards.size() > 0:
				return double_rare_cards.pick_random()
		"art_rare":
			if art_rare_cards.size() > 0:
				return art_rare_cards.pick_random()
		"secret_rare":
			if secret_rare_cards.size() > 0:
				return secret_rare_cards.pick_random()
		"secret_art_rare":
			if secret_art_rare_cards.size() > 0:
				return secret_art_rare_cards.pick_random()
	
	# Fallback: try to find any higher rarity card first, then lower tiers
	if secret_art_rare_cards.size() > 0:
		return secret_art_rare_cards.pick_random()
	if secret_rare_cards.size() > 0:
		return secret_rare_cards.pick_random()
	if art_rare_cards.size() > 0:
		return art_rare_cards.pick_random()
	if double_rare_cards.size() > 0:
		return double_rare_cards.pick_random()
	if rare_cards.size() > 0:
		return rare_cards.pick_random()
	elif uncommon_cards.size() > 0:
		return uncommon_cards.pick_random()
	elif common_cards.size() > 0:
		return common_cards.pick_random()
	
	return null

## Manually set card pools (for testing or custom sets)
func set_card_pools(commons: Array[CardData], uncommons: Array[CardData], 
					rares: Array[CardData], double_rares: Array[CardData] = [],
					art_rares: Array[CardData] = [], secret_rares: Array[CardData] = [],
					secret_art_rares: Array[CardData] = []) -> void:
	common_cards = commons
	uncommon_cards = uncommons
	rare_cards = rares
	double_rare_cards = double_rares
	art_rare_cards = art_rares
	secret_rare_cards = secret_rares
	secret_art_rare_cards = secret_art_rares
