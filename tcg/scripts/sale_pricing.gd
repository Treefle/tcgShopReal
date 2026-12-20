extends RefCounted
class_name SalePricing

## Pricing, negotiation, and condition-dispute rules from DESIGN.md §25 and §3.
## Pure logic, no scene dependencies, so it can be called from the shop, the
## customer, or a test. All multipliers are placeholders for the balance pass.

enum ConditionBand { NM, LP, MP, HP, DMG }

## Customer's choice when they disagree with the written sticker.
enum DisputeChoice { CUSTOMER_CLAIM, PLAYER_RATING }

## Chance a card at checkout is challenged by the customer.
const DISPUTE_CHANCE := 0.05

## Claim distribution around the true band (DESIGN.md §34).
## 40% exact, 25% one band better, 25% one band worse, 10% random outlier.
const CLAIM_EXACT_CHANCE := 0.40
const CLAIM_ONE_STEP_CHANCE := 0.25

## Chance a customer lowballs instead of a normal offer.
const LOWBALL_CHANCE := 0.25

## Customer's claimed band. Enum order is best (NM) to worst (DMG).
static func customer_claim(true_band: ConditionBand) -> ConditionBand:
	var roll := randf()
	var true_index := int(true_band)
	var last_index := ConditionBand.size() - 1
	if roll < CLAIM_EXACT_CHANCE:
		return true_band
	if roll < CLAIM_EXACT_CHANCE + CLAIM_ONE_STEP_CHANCE:
		# One band better (toward NM); at the top edge, fall back to one band worse.
		return ConditionBand.values()[maxi(0, true_index - 1)] if true_index > 0 else ConditionBand.values()[mini(last_index, true_index + 1)]
	if roll < CLAIM_EXACT_CHANCE + CLAIM_ONE_STEP_CHANCE * 2.0:
		# One band worse (toward DMG); at the bottom edge, fall back to one band better.
		return ConditionBand.values()[mini(last_index, true_index + 1)] if true_index < last_index else ConditionBand.values()[maxi(0, true_index - 1)]
	return randi() % ConditionBand.size() as ConditionBand

## Display text for a customer's assessment. The "?" marks it as uncertain.
static func format_claim(band: ConditionBand) -> String:
	return "%s?" % band_name(band)

static func roll_dispute() -> bool:
	return randf() < DISPUTE_CHANCE

## Price at a specific band, for a card instance.
static func price_at_band(card: CardData, band: ConditionBand) -> int:
	if card == null:
		return 0
	return base_price(card.price, band, card.grade)

## Customer's offer. Customers always want less than the sticker price.
## Normal offers are 90–99% of the price; lowballs are 70–89%.
static func random_offer(price: int) -> int:
	var fraction: float
	if randf() < LOWBALL_CHANCE:
		fraction = randf_range(0.70, 0.89)
	else:
		fraction = randf_range(0.90, 0.99)
	return maxi(1, floori(price * fraction))

## Price a card instance sells for at checkout. Unassigned condition uses the list price.
static func sale_price(card: CardData) -> int:
	if card == null:
		return 0
	if card.condition_score <= 0:
		return card.price
	var band := band_from_score(card.condition_score)
	return base_price(card.price, band, card.grade)

## Negotiation band is ±10% of the price (§25).
const NEGOTIATION_MARGIN := 0.10

## Placeholder condition multipliers, per band (balance pass).
const CONDITION_MULTIPLIER := {
	ConditionBand.NM: 1.00,
	ConditionBand.LP: 0.85,
	ConditionBand.MP: 0.70,
	ConditionBand.HP: 0.50,
	ConditionBand.DMG: 0.25,
}

## Maps the secret 1–100 condition score to a written band (§3, even steps of 20).
static func band_from_score(score: int) -> ConditionBand:
	var clamped := clampi(score, 1, 100)
	if clamped >= 81:
		return ConditionBand.NM
	if clamped >= 61:
		return ConditionBand.LP
	if clamped >= 41:
		return ConditionBand.MP
	if clamped >= 21:
		return ConditionBand.HP
	return ConditionBand.DMG

static func band_name(band: ConditionBand) -> String:
	return ConditionBand.keys()[band]

## Grade multiplier. Ungraded is 1.0 (grade 0). Placeholder: +5% per grade point.
static func grade_multiplier(grade: float) -> float:
	if grade <= 0.0:
		return 1.0
	return 1.0 + 0.05 * grade

## Base sale price: card value × condition band × grade (§25).
static func base_price(card_value: int, band: ConditionBand, grade: float = 0.0) -> int:
	var multiplier: float = CONDITION_MULTIPLIER[band]
	var value: float = float(card_value) * multiplier * grade_multiplier(grade)
	return maxi(1, roundi(value))

## Negotiation range around a price: ±10%. Returns Vector2i(low, high).
static func negotiation_range(price: int) -> Vector2i:
	var low := maxi(1, floori(price * (1.0 - NEGOTIATION_MARGIN)))
	var high := maxi(low, ceili(price * (1.0 + NEGOTIATION_MARGIN)))
	return Vector2i(low, high)

## Clamps an offer into the negotiation range.
static func clamp_offer(price: int, offer: int) -> int:
	var r := negotiation_range(price)
	return clampi(offer, r.x, r.y)

## Resolves a condition dispute (§25).
## Returns a Dictionary:
##   band: the band the sale is priced at
##   customer_walks: true when the player keeps their own rating
##   show_customer_right: true when the "the customer was right" feedback shows
static func resolve_dispute(player_band: ConditionBand, customer_band: ConditionBand, choice: DisputeChoice) -> Dictionary:
	match choice:
		DisputeChoice.CUSTOMER_CLAIM:
			return {
				"band": customer_band,
				"customer_walks": false,
				"show_customer_right": false,
			}
		DisputeChoice.PLAYER_RATING:
			var disagrees := customer_band != player_band
			return {
				"band": player_band,
				"customer_walks": true,
				"show_customer_right": disagrees,
			}
	return {"band": player_band, "customer_walks": false, "show_customer_right": false}
