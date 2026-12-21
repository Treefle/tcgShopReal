> **Superseded.** These are the old placeholder rules (20 life, ink, elements). The duel now follows `DESIGN.md` §17–§21, §39.6 and §40.

# Duel Rules (Creature-First TCG)

This ruleset is designed to be **easy to execute** but **strategically deep**, with most cards as creatures and a clean elemental triangle.

## Design Pillars

- **Fast turns**: each turn has one ink action, a few plays, then combat.
- **Meaningful deckbuilding**: creature ratios matter.
- **Elemental mind-games**: Fire/Water/Earth creates a rock-paper-scissors layer.
- **Dual-purpose cards**: most cards can become resource ink.

## Match Setup

- 1v1 duel: Human vs Human or Human vs AI.
- Starting life: **20**.
- Deck size: **30 cards**.
- Starting hand: **5 cards**.
- Decide first player randomly.
- First player skips draw on very first turn (recommended balance rule).

## Deckbuilding Rules

- Exactly **30 cards**.
- Max **2 copies** of the same `card_id`.
- At least **18 Creature** cards.
- Up to **8 Support** cards (Items + Spells/Event-like effects).
- Up to **4 Location** cards.
- Recommended element split: 2 primary elements + optional splash.

## Card Types

### 1) Creature (core of the game)
- Uses **Attack / HP / Cost**.
- Enters with summoning sickness (cannot attack the turn played).
- Can attack once per turn after readying.

### 2) Item / Spell (support)
- One-shot tactical effects (damage, buff, utility).
- Simpler than creature text to keep turns readable.

### 3) Location
- Persistent board modifier.
- Each player has one active location slot.
- Replacing a location discards the old one.

## Resource System (Inkwell-Inspired)

- Once per turn, during your main phase, you may place one card from hand into your inkwell if it is `can_be_inked`.
- Ink in the inkwell increases your total available resource by 1.
- Cards in inkwell are not returned to hand.
- Playing cards spends available ink equal to card cost.

## Turn Structure

1. **Ready**: refresh available ink and ready creatures.
2. **Draw**: draw 1 card (except first player's first turn, optional rule).
3. **Main**:
   - Optional: ink 1 card.
   - Play any number of cards you can afford.
4. **Combat**:
   - Each ready creature may attack once.
   - Attack opponent creature or opponent life directly.
5. **End Turn**.

## Elemental Triangle (Rock-Paper-Scissors)

- **Fire > Earth**
- **Earth > Water**
- **Water > Fire**

Combat modifier:
- Advantage: **+1 damage**
- Disadvantage: **-1 damage**
- Neutral/same/neutral element: **0**

This keeps math simple but creates strong tactical incentives in deckbuilding and sequencing.

## Combat Resolution

- Creature vs Creature combat is simultaneous.
- Attacker deals damage to defender.
- Defender deals damage back to attacker.
- Creatures at 0 or less HP are knocked out.

## Win Conditions

A player loses if any of the following is true:
- Their life is reduced to 0.
- They take lethal fatigue from attempting to draw from an empty deck.

## Current Godot Implementation Notes

The first playable duel scene (`scenes/duel_scene.tscn`) currently includes:
- Human vs AI turn flow.
- Inkwell, card play, field, locations, and combat.
- Elemental triangle damage bonuses.
- Simple AI priorities (ink, play best affordable card, attack weakest target).

This is intended as a stable foundation before adding richer card text parsing and advanced board effects.
