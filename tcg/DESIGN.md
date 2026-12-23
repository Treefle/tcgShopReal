# Design Document

Central design reference for the Godot TCG shop sim. Build from this document. Update it when decisions change.

## 1. Current state (as of this document)

- Shop, shelves, booster packs, store clock, and daily report exist (see `STORE_SYSTEM.md`).
- **Duel rules engine exists** (`scripts/duel/`, §40). The duel screen is still the plain text-and-dropdown layout.
- Card is a flat quad (0.064 × 0.089 m, already real-size) textured from a SubViewport render of a 2D card UI. Hover scales the whole card up. This is being replaced.
- `CardData` has: name, id, description, type, rarity, HP/ATK/DEF/energy cost, art, colors, price, set name/number, foil. No condition or grade fields yet.
- Shelves are built from boxes plus `ShelfSlot3D` areas. No stands yet.
- Shelves cost 50 to buy and sell for 25.
- No grails, bulk, graded, or slab systems yet.

## 2. Card

### 2.1 Physical spec
- Size: 63 × 89 mm (standard TCG size).
- Depth: **3 mm** (a card in a sleeve, stacked slightly thick).
- Mesh: a thin box, not a quad, so edges and depth read correctly.

### 2.2 Card face
- Layout: art and text balanced on the face.
- Rarity is shown on the card.
- Stats (HP / ATK / DEF / energy cost) and the card text stay on the face.
- **Price, condition, and grade do not appear on the card face.** Condition is written on the sleeve sticker (see §3). Price and grade appear on the slab or listing.
- Placeholder art: use the existing `resources/card_art/*.png` where a card has one. Use a generic placeholder otherwise.

### 2.3 Card redesign
- This is a whole redesign of the card layout and fields, not a patch.
- Card data keeps the existing stats as fields and redesigns the layout around them.

## 3. Condition (sticker on sleeve)

Condition is stored **on the card instance**, not on the card definition. Two copies of the same card can have different conditions.

### 3.1 Sticker
- Every card in a sleeve has a **sticker centered on the top edge of the sleeve**.
- The sticker is a writable spot. The player writes the condition on it (for example NM, LP, MP, HP, or DMG).
- An unwritten sticker is blank. A blank card is treated as unassessed.
- Condition scale: **NM / LP / MP / HP / DMG** (near mint, lightly played, moderately played, heavily played, damaged).
- The written condition is **player-managed**. The player decides and writes it. This is the condition minigame and is built after the store (see §10).

### 3.2 Data
- Every card starts **ungraded and unconditioned**: the sticker is blank and the card has no grade.
- Each card instance stores:
  - `condition_written` (string or enum; blank until written). **Visible to customers** on the sticker.
  - `condition_score` (integer 1–100; secret, data-driven; never shown in the UI). This is the real condition used for pricing.
- Pricing uses `condition_score`. The written sticker may differ, and that gap is the minigame.
- Score-to-band mapping (even steps, 20 points each):

| Score | Band |
|---|---|
| 81–100 | NM |
| 61–80 | LP |
| 41–60 | MP |
| 21–40 | HP |
| 1–20 | DMG |

### 3.3 Customer disputes
- Customers can see the sticker and may **debate the written condition**. Eagle-eyed customers may notice a mismatch with the card's true condition.
- A dispute forces the player to **re-decide** the condition: rewrite the sticker, and the true value does not change.
- Dispute outcomes (accepted, rejected, or penalized) are a later design step. Record them when the minigame is designed.

## 4. Storage rules (ungraded, by price)

| Card value | Storage |
|---|---|
| Under $1 | No sleeve |
| $1 and above | Penny sleeve |
| Over $100 | Top loader |

Penny sleeves carry the condition sticker (§3). Top loaders also carry a sticker on the top edge.

## 5. Shelves and stands

- Each card slot has a **small stand baked into the shelf mesh**, about 12° back.
- Stands hold a card upright at real size.
- Slot positions are **fixed**. Cards snap to preset slots.

## 6. Inspect mode

- Clicking a card on the shelf lifts it to about **0.5 m** in front of the camera so text is readable.
- Click again to return it.
- Hover shows a small preview. Click opens the full inspect view.

## 7. Store layout

Reference: a **local card shop**. Small and busy: display cases, bins, a counter, a wall.

### 7.1 Sections
- **Grails:** the top graded cards. Most grails are graded. Grails sit in a locked glass case.
- **Bulk:** ungraded cards in bins, sorted by price tier (§4).
- **Graded wall:** slabs.
- **Mid tier ($50–$500):** at least **33% of mid-tier cards are graded**.

### 7.2 Fixtures
- Glass case (grails).
- Bins (bulk).
- Wall (graded).
- Shelves (general stock, §5).

## 8. Graded slabs

- Company: **CGA** (fake name). Do not use lookalikes of real grading companies.
- Shared **slab prefab**. Each slab varies only the label, grade, and cert number.
- Grade scale: **1–10 with half points**.
- Slab shows: card name, set, grade, cert number, and CGA label.

## 9. Duel (placeholder)

- Style: Hearthstone-style board (hero life, hand, mana, minions).
- Camera: angled table view.
- Opponent: AI.
- Decks: built from the player's shop collection.
- Card rules keep HP / ATK / DEF / energy cost as fields.
- Rules engine built (§40). The angled table view and real card visuals aren't built yet.

## 10. Build order

1. **This doc** (done).
2. **Card panel:** two 2D mockup designs for the click/hover panel. Pick one.
3. **Card redesign and 3 mm mesh.**
4. **Shelf stands and fixed slots.**
5. **Inspect mode** (lift to 0.5 m).
6. **Store layout:** sections, bins, glass case, graded wall, CGA slab prefab.
7. **Condition minigame** (sticker writing, true vs. written condition).
8. **Duel.** Last.

## 11. Open questions

- Card rules questions from the balance pass are listed in §39.6.


## 12. Card panel: chosen direction (hybrid of A and B)

Based on mockup A (split panel), with elements from B.

- **Layout:** split, close to 50/50. Card image on the left, info on the right.
- **Stats:** shown as pills (HP / ATK / DEF). Stats can be hidden or collapsed.
- **Description:** always shown. Never removed.
- **Title:** the gold title font lives in the panel. On the card itself the title is **hidden in inspect mode**.
- **Title plate (3D):** the card's top title is an opaque 3D plate. On hover it rises and grows to barely overlap the top edge of the card.
- **Rarity:** one fixed gem symbol. Same shape, size, and color on every card.
- **Set number:** small font, bottom-right corner (for example `001 · 117/210`).
- **Price, condition, grade:** on the info side, not the card face.
- **Sticker:** condition sticker on the sleeve, centered on the top edge (§3).

## 13. Card states

Each card has three states. The same card face is used in all three.

- **Idle (on shelf):** the complete card, like mockup B. All info is on the face: opaque gold title plate flat on the card, stats pills, full description, rarity gem, and set number in the bottom-right corner. Condition sticker on the sleeve top.
- **Hover (on shelf):** the title plate rises in 3D and grows to barely overlap the top edge of the card. Nothing else changes.
- **Inspect (lifted to about 0.5 m):** the card's own title is hidden. The split panel from §12 shows the title, stats, description, and price.

## 14. Rarity presentation (locked)

- **Rarity gem:** bottom-left corner of the card face. 30% smaller than the earlier top-right placement. Same shape and color on every card for a given rarity. Shapes are distinct for the first four tiers (circle, triangle, square, star). Ultra Rare and Secret Rare share the diamond, told apart by color.
- **Set number:** bottom-right corner, small type (for example `001 · 117/210`).
- **Rarity art frame:** a frame around the **art only**, not the description. The frame has **beveled (chamfered) corners**. The art **extends to the frame edges**, and the rarity frame **overlaps the gold card border**. The card border stays neutral (gold). One frame color per tier, identical across all cards.

| Rarity | Frame | Gem |
|---|---|---|
| Common | Warm gray | Gray circle |
| Uncommon | Silver | Silver triangle |
| Rare | Gold | Gold square |
| Holo Rare | Blue | Light blue star |
| Ultra Rare | Violet | Violet diamond |
| Secret Rare | Rainbow foil | Rainbow foil diamond |

Colors are placeholders until the frame art is made.

## 15. Card finish (mockup)

- **Bottom border:** thinned to 2 px. Side and top borders stay at 5 px.
- **Drop shadow:** cheap offset shadow under the card (0 4 px blur 6 px, 35% black) for depth. In Godot this will be a simple blob or offset quad, not a real-time shadow.

- **Art frame rim:** all four sides of the rarity frame are equal, about 3 px at mockup scale. The frame's top edge sits flush with the bottom of the title banner. Thinned from the earlier thicker bottom.
- **Art:** inset slightly inside the rarity frame (about 3 px smaller per side at mockup scale), so the frame rim is a little wider. Drop shadow to the bottom and right (3 px offset, 4 px blur, 45% black).

- **Gem outlines:** every rarity symbol has a stroke. The Holo Rare star is an SVG shape with a stroke, not a CSS clip-path, so the outline renders.

## 16. Build status (Godot)

- **Built:** 3 mm card body. `scenes/card_3d.tscn` has a `CardBody` box (63 × 89 × 3 mm, cream stock) behind the printed face. The face plane sits 1.6 mm in front, so the edges read as card stock. `scripts/card_3d.gd` applies the body material in `_setup_body()`.
- **Not built yet:** the 2D card face redesign (title plate, stat pills, rarity frame, gem, set number), hover lift, and inspect mode. The face is still the old layout in `scenes/card.tscn`.
- **Not verified:** Godot is not installed in the build environment, so the scenes haven't been opened or run. Open the project in Godot 4.6 to check the body and face alignment.

## 17. Game rules (duel, decided)

- **Win condition:** reduce the opponent's hero life to 0.
- **Hero life:** 30 each.
- **Energy:** +1 per turn, no maximum.
- **Hand:** no size limit.
- **Turns:** simultaneous.
- **Board:** 7 character slots per side.
- **Combat:** the attacker picks the target. The defender strikes back.
- **Stats:** DEF reduces incoming damage. Damage taken = max(0, attack − defense).
- **Stat display:** only character cards show HP, ATK, and DEF pills. Spells, items, and energy cards hide stats.
- **Keywords:** a few core keywords, shown as card text. Starting set: **Taunt**, **Haste**, and one keyword still to name (chosen "Other").
- **Condition and grade:** shop only. They don't change duel stats.

## 18. Foil

- Foil shimmer applies to **Holo Rare and Secret Rare**.
- Build two holo pattern options to compare: **Rainbow sweep** and **Prism facets**.

## 19. Deck and opening

- **Deck size:** 30 cards.
- **Opening hand:** draw 5.
- **Draw:** 1 card per turn.

## 20. Keywords (locked)

Five keywords, each shown as card text:
- **Taunt:** enemies must attack this character first.
- **Haste:** can attack the turn it's played.
- **Ward:** the first damage or spell that targets this character is blocked.
- **Lifelink:** when this character deals damage, you gain that much hero life.
- **Fortify:** this character gains +1 DEF at the start of each of your turns, up to a cap of **+10 DEF** (experimental; tune after playtesting).

## 21. Triggers and allowed effects

Every special effect is written as **Trigger: Effect.** A card with no trigger has only a keyword or a static line.

**Triggers**
- **On play:** when the card is played.
- **On attack:** when this character attacks.
- **At end of turn:** at the end of your turn.
- **Whenever an opponent's character enters:** when an enemy character enters play.
- **Whenever an opponent plays a spell:** when an enemy plays a spell.
- **When this dies:** when this character is knocked out (characters only). It resolves after the card is in the discard pile, so "Return a card from your discard pile to your hand" can return the card itself.

**Allowed effects**
- Deal N damage to opponent's hero.
- Deal N damage to target character. Used by the "that character" trigger on entry.
- Draw a card. Optional condition: "if you control a character" or "if you have less than 3 cards."
- Gain N life.
- Give a character +X/+Y until end of turn.
- Give a character +X/+Y permanently. Items only. This makes the item **equipment**: the bonus stays on that character until it leaves play.
- Give a character +N DEF until end of turn.
- Create a 1/1 token.
- Return a card from your discard pile to your hand.
- Reduce the cost of your next spell by 1.
- Give a character Ward, or give your other characters Ward.
- **Paralyze target character:** the target can't attack during its controller's next turn.
- Put a counter on this card. Counters are tracked as data on the card instance, not as physical tokens. Each counter adds +1/+1.

## 22. Description rewrite (done)

- **Scope:** 133 card descriptions rewritten in `resources/cards/*.tres` and `card_data_generated.json`. The rewrite script is in the session scratchpad, not committed.
- **Trigger changes:** Sing → On play. Quest → On attack. "Quest: Deal N damage whenever opponent plays a spell" → "Whenever an opponent plays a spell: Deal N damage to opponent's hero."
- **Effect changes:** "Deal N damage to opponent" → "opponent's hero." "A character gains N defense" → "Give a character +N DEF until end of turn."
- **Dropped:** "Unleash X on your enemies." That template had no mechanic, so the flavor line is gone. Cards with nothing else left now read only "Ward." (for example Frostbolt).
- **Converted, to confirm:**
  - Counters: kept as "Put a counter on this card" (reverted from an earlier +1/+1 conversion). Counters are data, not physical tokens.
  - "You may tap N resources to…" → the effect with no cost. Resources aren't defined.
  - "Cannot be targeted by opponent's spells" → **Ward**. Close, not exact: Ward blocks the first hit, not every spell.
  - "Protect your other characters from the first damage each turn" → "Give your other characters Ward."
- **Not converted:** one card still reads "When it attacks, it can paralyze the opponent." Paralyze isn't in the list, so it needs a decision.
- **Not updated:** the card generator in `addons/card_data_generator/` still writes the old wording.

## 23. Experiments

- Fortify cap: +10 DEF (experimental).
- Counters: kept as a data-driven mechanic. Each counter is +1/+1 on the card instance.

## 24. Decisions (from questions)

- **Paralyze:** added as an allowed effect. The target can't attack during its controller's next turn. The one card with paralyze keeps it.
- **Resources:** same as energy. Spent from the energy pool.
- **Counters:** no cap per card. Data-driven, +1/+1 each.
- **Card generator:** `addons/card_data_generator/card_generator.gd` ability templates now use the allowed trigger and effect list. Not run or tested in Godot here.

## 25. Shop gameplay (design in progress)

Decided so far:
- **Core loop:** buy, stock, sell, review.
- **Customers:** each customer has a want list (specific cards or a price tier). They buy if it's in stock at a fair price.
- **Price:** base value × condition × grade (secret condition score and grade), then a ±10% negotiation margin.
- **Condition disputes:** the customer states the condition they think the card is in. The player chooses to sell at the customer's condition or their own.
  - If the player keeps their own rating and the customer walks, the prompt "the customer was right" appears.
- **Writer:** the player writes the condition on the sticker.
- **Sourcing:** packs, and booster boxes of 20 packs. Customers sell singles or trade toward more expensive cards.
- **Trade-in:** both cash and trade-up are allowed.
- **Boxes:** bought whole at a fixed wholesale cost, opened into 20 packs.
- **Grading:** send out, return a CGA slab after a set number of in-game days.
- **End-of-day review:** sales, margins, and dispute outcomes.

Resolved:
- **"The customer was right":** shown as feedback only. No score change, no sale penalty.
- **Cash vs. trade-up:** the customer chooses.
- **Box wholesale cost:** set in the balance pass, not now.
- **Box sale price:** about 5% less than its 20 packs bought singly ($95 at $5 a pack).
- **Grading turnaround:** 1 in-game day.

Open: none for this section.

## 26. Shop gameplay implementation status

- **Built:** `scripts/sale_pricing.gd` (class `SalePricing`). Pure logic, no scene dependencies:
  - `band_from_score`: maps the 1–100 score to NM / LP / MP / HP / DMG.
  - `base_price`: card value × condition multiplier × grade multiplier.
  - `negotiation_range` / `clamp_offer`: ±10% band.
  - `resolve_dispute`: customer claim or player rating, with "the customer was right" feedback when the player keeps their own rating.
  - Multipliers are placeholders for the balance pass.
- **Not wired yet:** checkout still uses the static `CardData.price` in `customer_3d.gd`. Per-card condition score and grade need instance data first. Negotiation and dispute UI, the "the customer was right" text, and the end-of-day review are also not built.
- **Not verified:** Godot isn't available here, so the file hasn't been loaded.

## 27. Carrying and shelf motion (built, not verified)

- **Carry:** Q takes up to 12 products from inventory, one set at a time. R drops them back. The carried set is in `scripts/carry_stack.gd`.
- **HUD:** top-right corner panel shows the set name and count (`scripts/carry_hud.gd`).
- **Carry model:** one product model in the bottom-right of the first-person camera. Box if carrying boxes, pack otherwise.
- **Loading:** left-click fill places carried products on the aimed shelf, staggered by 0.07 s per slot. With nothing carried, the old inventory fill runs, now staggered too.
- **Unloading:** right-click collect removes shelf stock in a staggered shrink-out and banks it to inventory.
- **Not verified:** Godot isn't available here. The model scale (0.5) and carry offset are guesses to tune in the editor.

## 28. Player pack opening, singles, and sorting (decided)

- **Opening for yourself:** anywhere, with F (existing open key). No dedicated table.
- **Cost:** you pay the shop price for sealed product you open.
- **Pulled singles:** go to your personal collection.
- **Reselling singles:** put them on the shelves for display. Customers can add them to their want lists, including cards the shop doesn't have yet, and ask for them.
- **Sorting:** three methods, per shelf for now: **rarity**, **value**, and **alphabetical**. Cross-shelf sorting across a collection of shelves is pinned for later.
- **Shelf contents UI:** the existing overview of all shelf cards was too messy. Rework it before reuse.

## 29. New ideas (accepted)

- **Reputation:** each sale, dispute, and walk-out changes a shop reputation score. High reputation unlocks the best rewards: better customers, bigger want lists, and top-tier grading. "The customer was right" lowers it.
- **Shelf price tags:** every shelf shows a visible digital price display, like a modern shelf screen. It shows the price you set, which carries the ±10% negotiation margin, and customers react to it.
- **Restock orders:** a supplier screen takes orders for packs, boxes, and singles. Orders arrive the next morning, so buying costs a day of planning.
- **Want-list board (4):** a simple wall where customers pin the cards they want. Shows demand; stock to it.
- **Grading (5):** no added risk. The grade always reflects the card's hidden condition score.
- **Shop upgrades (6):** a big part of the game. Shelves, cases, and a grading station unlock over time. Newer equipment improves quality of life.
- **End-of-day screen (7):** a Stardew Valley-style summary of the day: sales, negotiations, disputes, walk-outs, and revenue.
- **Upgrade unlocks:** each upgrade needs cash and a reputation threshold.

## 30. End-of-day screen (built, not verified)

- **Built:** `GameStateManager` tracks the day's haggles (accepted and countered), condition disputes (and "customer right"), and walk-outs. `record_negotiation`, `record_dispute`, and `record_walkout` feed the tallies, and `end_day` resets them. `DailyReportUI` shows them and fades and slides the panel in (Stardew-style).
- **Not wired yet:** the haggle, dispute, and walk-out hooks aren't called from the checkout flow yet, so those counts stay at 0 until `SalePricing` is wired into checkout.
- **Not built:** the reputation line (reputation isn't built yet), and the per-item stagger that counts up each section.
- **Not verified:** Godot isn't available here.

## 31. Pricing wired into checkout (built, not verified)

- **Per-instance condition:** `CardData` has `condition_score` (1–100) and `grade`. Each stocked card gets its own copy with a random score when placed on a shelf, so the shared resource is never changed.
- **Checkout price:** `SalePricing.sale_price` gives base value × condition band × grade. Cards without a score use the list price. Checkout totals, the customer's price label, and the sales record all use it.
- **Not yet wired:** haggling (±10% offer), the condition dispute prompt, and the walk-out and "the customer was right" tallies. Their hooks in the end-of-day screen stay at 0 until those are built.
- **Random score:** a stocked card's condition is random 1–100 for now. Stocking and grading should set it later.
- **Not verified:** Godot isn't available here.

## 32. Haggling and condition assessment (decided)

- **Dispute trigger:** a chance on checkout (`SalePricing.DISPUTE_CHANCE`, 15% placeholder).
- **Customer claim:** a random band.
- **Unassessed card:** if the sticker is blank (`written_band` is -1), the customer's claim becomes an assessment. The player assesses the card on the spot, choosing a band, then the sticker is written. It's an assessment, not a dispute.
- **Sale band:** after the assessment, the player chooses to sell at the customer's band or their own. The sale price uses that band (interpretation: the chosen band replaces the hidden score for this sale).
- **Walk-out:** keeping their own rating loses the sale and shows "the customer was right" as feedback.
- **Haggling:** the customer's offer is random within ±10% of the price.

**Built:** the logic in `SalePricing` (`random_claim`, `roll_dispute`, `price_at_band`, `random_offer`) and `CardData.written_band`.

**Not built:** the prompt UI, and the async checkout flow that waits on player choices. Both need a Godot run to check.

## 33. Disputes, claims, and offers (revised)

- **Dispute chance:** 5% per card at checkout.
- **Customer claim:** 40% the true band, 25% one band better, 25% one band worse, 10% a random outlier band. Claims display with a "?" (for example "LP?") to show uncertainty. At the NM or DMG edge, the missing side falls back to the one band that exists.
- **Sale band:** the band the sale is priced at. The player picks it: the customer's claim or the player's own rating. The price is base value × that band × grade, so the chosen band replaces the hidden score for that sale.
- **Offers:** customers always offer less than the sticker price. Normal offers are 90–99% of the price. About 25% of offers are lowballs at 70–89%.

## 34. Customer models (first pass)

- **Three customers:** Collector (tall, charcoal coat, round glasses, satchel), Kid (short, orange hoodie, blue backpack, backwards cap), Regular (stocky, mustard cardigan, bun, cream tote).
- **Files:** `resources/customers/collector.glb`, `kid.glb`, `regular.glb`. Source and export script in `tools/customer_models/`.
- **Blender pass:** the GLBs now come from Blender 5.0 (`tools/customer_models/build_customers.py`): one joined, bevelled mesh per customer, about 2.3k–3k faces, per-part materials.
- **Not done:** still primitive-built, not sculpted or retopologised. No rig or animation yet. Not wired into `customer_3d.tscn`, which still uses a capsule.
- **Goofy pass:** longer necks (`NECK_EXTRA` +0.16 m), bigger heads (r 0.145), bigger hands (r 0.075), and bigger shoes. Head-level parts move up with the neck.

## 35. Rigged customers (first pass)

- **Rig:** 13 bones per customer (root, hips, spine, neck, head, thighs and shins, arms and hands). Automatic skin weights on the joined mesh.
- **Animations:** idle, walk, browse, haggle. Each GLB has all four, plus one skin.
- **Files:** `resources/customers/*.glb`, built by `tools/customer_models/rig_customers.py`.
- **Known issue:** automatic weights pull the torso when the arm raises. Needs manual weight painting.
- **Not from Mixamo:** Mixamo needs an Adobe login, which isn't available here, so the rig and animations are built in Blender.

## 36. Animated customers in the shop

- **Model:** `customer_3d.tscn` swaps the capsule for a `ModelRoot` node. `customer_3d.gd` loads one of `resources/customers/{collector,kid,regular}.glb` by `customer_index` (modulo 3) and rotates it to face the walk direction.
- **Animation mapping:** walking to a shelf or checkout plays `walk`. Arriving at the shelf plays `browse`. Waiting and done play `idle`. `haggle` is in the model but not yet triggered, since the haggle prompt UI isn't built.
- **Not verified in Godot:** no Godot binary in this container. The model's forward axis (`rotation.y = PI`) is an assumption to check on first run. The raised-arm weight issue from §35 still applies.

## 37. Walkable map, build mode, supply terminal

- **Walkable map:** `scripts/shop_grid.gd` is a 0.5 m grid over the 21 m floor. Shelves, counters and blocking props stamp their footprint in. Each cell is padded by 0.45 m so customers keep off furniture and don't slide along it. Customers path with A* (`find_path`) and re-route when the layout changes.
- **Ground:** customers are pinned to floor height (`GROUND_Y` 0.1). The collision capsule sits above the feet, matching the model.
- **Build mode (B):** hotbar keys 1–9 pick shelf, checkout, self-checkout, display table, bench, plant, rug, binder case and lamp. A snapped ghost turns red when placement is invalid. Invalid includes overlap, going off the walkable area, no stock or cash, and any placement that cuts a shelf, counter or the terminal off from the customer door. X rotates 90°. LMB places, RMB sells. Shelves and counters cost cash as before; props use stock. Sales refund half the price.
- **Supply terminal:** a fixture at the back wall. E opens it while aimed. It unlocks tiers (tier 1 costs $300) and orders stock. Orders arrive at the start of the next day. Esc closes it. The game pauses while it's open.
- **Style:** floor is warm wood and walls are cream, from the character palette. Shelves, counters and lighting are not restyled yet.
- **Not verified in Godot.** Pending a play test.

## 38. Shelf sockets

- Each shelf has 36 sockets: 3 rows of 12, generated in `shelf_3d.gd`. Columns are 0.15 m apart, which fits one real 63 mm card with a gap. Rows stay at the existing board heights.
- Card scale is unchanged (63 × 89 mm). The art-to-frame proportion is a layout question in `scenes/card.tscn` and is still open.

## 39. Card balance pass (Dec 20, 2026; not playtested)

All 213 cards in `resources/cards` were rewritten to use the keywords in §20 and the triggers and effects in §21, and their cost and stats were rebalanced. The full before-and-after list is in `CARD_BALANCE.md`. `tools/check_card_balance.py` checks every card against the rules below.

### 39.1 Stat scale
- The old stats (HP 35–180, ATK 17–120, DEF 12–80) didn't fit 30 hero life, damage = ATK − DEF, or effects like "Gain 1 life" and "+1/+1". Stats are now on a small scale: ATK 1–5, HP 1–6, DEF 0–1 before Fortify.
- **Stat value** of a character = ATK + HP + 2 × DEF. DEF counts double because it cuts every hit.
- **Character budget** = 2 × cost + 2, plus 1 for Rare and Holo Rare and 2 for Ultra Rare, minus the value of its text. A vanilla 1-cost is 2/2, a vanilla 3-cost is 4/4.
- **Spell and Item budget** = 2 × cost + 1, plus the same rarity bonus, spent on effects (within 1).
- Spells, items and energy cards have no HP, ATK or DEF (all 0), matching §17's stat display rule.

### 39.2 Text values (in stat points)
| Text | Value |
|---|---|
| Taunt / Ward / Lifelink | 1 each |
| Haste / Fortify | 2 each |
| Deal N damage to opponent's hero | N |
| Deal N damage to target character | 1.5 × N, rounded up |
| Draw a card | 3 (2 with a condition) |
| Gain N life | N ÷ 2, rounded up |
| Give a character +X/+Y until end of turn | (X + Y) ÷ 2, rounded down, min 1 |
| Give a character +X/+Y permanently (equipment) | X + Y |
| Give a character +N DEF until end of turn | N ÷ 2, rounded up |
| Create a 1/1 token / Return a card from your discard pile / Paralyze target character / Put a counter on this card | 2 each |
| Reduce the cost of your next spell by 1 / Give a character Ward | 1 each |
| Give your other characters Ward | 3 |

Trigger multipliers: On play × 1, When this dies × 1, On attack × 1.5, At end of turn × 2, Whenever an opponent's character enters × 1.5, Whenever an opponent plays a spell × 1.5.

### 39.3 Writing rules used
- Card text is rules text only: keywords first ("Taunt. Fortify."), then "Trigger: Effect." in the exact §21 wording. The old filler lines ("guardian of the Western Seas", "strikes with unstoppable force") are gone.
- Four vanilla characters keep one short flavor line, since §12 says the description is always shown: Cursed Soul (064), Twilight Prince (106), Rift Breaker (157), Ruby Rage (202).
- Keywords go on characters only. Spells and items use **On play** only: they are one-time effects (decided in §39.6). Old persistent triggers and counters on those cards became one-shot On play effects.
- "Give your other characters Ward" now has an On play trigger, as §21 requires.
- "Reduce cost of your next spell by 1" now reads "Reduce the cost of your next spell by 1", as in §21.
- Repeating draw ("At end of turn: Draw a card if you have less than 3 cards") stays on two characters only: Diamond Dancer (127, cost 5) and Time Keeper (128, cost 3). Cheap cards that had it now use Ward, Lifelink, Taunt or a one-time draw.
- Keyword spread: Haste 19, Ward 19, Taunt 14, Lifelink 14, Fortify 5.

### 39.4 Cost changes
- Abyssal Demon (013): 2 → 5. It was an Ultra Rare placeholder ("New card - add description"); now 5/6 Haste, Lifelink.
- Holy Blessing (024): 4 → 3.
- Monk Fists (029): 3 → 2.
- Binding Chain (066): 4 → 3.
- Every other card keeps its cost.

### 39.5 Watch in playtest
- Three 1-cost characters with "Whenever an opponent's character enters: Deal 1 damage to that character" (039, 103, 161) are 1/1, one point over budget.
- Equipment (§39.6): a permanent +3 ATK on this scale is large. Watch Flame Torch, Sword of Fire and Order Blade.
- Fortify's +10 DEF cap (§23) is very strong with damage = ATK − DEF on this scale. Rock Golem (002) and Earth Shaper (136) have Taunt and Fortify.
- Tokens are 1/1 with 0 DEF, so any DEF 1 character ignores them.

### 39.6 Decisions on the open questions (Buddy, Dec 20, 2026)
1. **Items and locations:** items are one-time effects. Locations stay in play as persistent buffs. No location cards exist yet, so this changes no current card.
2. **Energy cards:** removed. All 13 energy cards are deleted. Energy still goes up by 1 each turn on its own. `CardType.ENERGY` stays in the code for now.
3. **DEF:** reduces combat damage only. Spell and effect damage ignores DEF.
4. **Paralyze and damage on one card:** both hit the same target.
5. **Equipment:** added. "Give a character +X/+Y permanently" is a new item effect (§21). Six items are now equipment: Monk Fists, Flame Torch, Sword of Fire, Cleric Mace, Order Blade and Elf Bow.
6. **Death triggers:** added. "When this dies" is a new character trigger (§21). Phoenix King now reads "Lifelink. When this dies: Return a card from your discard pile to your hand.", so it can return itself.
7. **Repeated names:** combined. Each name is now one card, keeping the best art, stats and behavior from its versions (§39.7). The id clash at 013 is fixed: Frostbolt is now 141, and Abyssal Demon keeps 013.

Still open:
- `card_data_generated.json` is an older generated set of 200 cards that reuses ids 013–212 with different names. Running the importer could bring back cards that were deleted or combined.
- The element field and the elemental triangle in `DUEL_RULES.md` aren't used by any card, and the duel no longer uses them (§40). `DUEL_RULES.md` (20 life, ink) is older than §17 and is marked superseded.
- Done: the duel code now follows §17–§21 and these decisions (§40).

### 39.7 Combine pass (Dec 20, 2026)
- 47 names had more than one card (3 more were energy cards, removed in §39.6). Each is now one card: 213 → 131 cards (114 characters before, now 72; spells 60 → 37; items 26 → 22).
- **Rule used:** the version with the highest rarity (then highest cost) sets the card's cost and rarity, which keeps the card's power on budget. Its text is the strongest or most fitting behavior among the versions, and its stats are set to the §39.1 budget. The art is the cleanest full illustration of the set, avoiding art with a printed card frame or text baked in.
- Rarity spread after: 45 Common, 33 Uncommon, 28 Rare, 17 Holo Rare, 8 Ultra Rare.
- Two over-budget 1-cost pingers (Rift Breaker 154, Wind Walker 110) were folded into other versions. Three remain (039, 103, 161).
- The art files of removed versions are left in `resources/card_art` and are no longer used by any card.
- The full list of what each combined card kept is in `CARD_BALANCE.md`.

## 40. Duel rules as built (Dec 21, 2026; rule checks pass in Godot 4.8, not playtested)

The duel now follows §17–§21 and the §39.6 decisions for all 131 cards.

**Files**
- `scripts/duel/card_rules.gd` (`CardRules`): reads card text into keywords and "Trigger: Effect" abilities.
- `scripts/duel/duel_engine.gd` (`DuelEngine`): the rules and the AI, with no scene dependencies.
- `scripts/duel_scene.gd`: shows the duel, asks the player for targets, runs the AI turn. The Play Ink button is gone.
- `tools/test_duel_engine.gd`: headless rule checks plus 200 AI-vs-AI games. From the `tcg` folder: `godot --headless --path . --import` once, then `godot --headless --path . -s tools/test_duel_engine.gd`.
- `tools/check_duel_text.py`: checks every card's text is something the engine runs.

### 40.1 Rules followed
- 30 hero life, energy +1 per turn with no maximum, no hand limit, 7 board slots, 30-card deck, opening hand of 5, draw 1 a turn (§17, §19).
- The attacker picks the target and the defender strikes back. Combat damage = max(0, ATK − DEF). Spell and effect damage ignores DEF (§39.6 #3).
- Taunt, Haste, Ward, Lifelink and Fortify (+1 DEF at the start of your turns, cap +10) (§20, §23).
- All six triggers and every allowed effect in §21. Death triggers resolve after the card is in the discard pile, so Phoenix King can return itself.
- Spells and items are one-time. Equipment bonuses stay until the character leaves play. Locations stay in play (§39.6 #1, #5).
- Paralyze and damage on one card hit the same target (§39.6 #4).
- Ink, the inkwell and the elemental triangle are gone, since §17 replaced them. Any old energy card in a deck is skipped.

### 40.2 Calls made where the doc doesn't say
1. Energy refills each turn to your turn count (Hearthstone-style, §9). Unspent energy doesn't carry over.
2. Turns are simultaneous, played as plan, then reveal (Buddy's choice, Dec 20; see §40.4).
3. Both sides draw at the start of every turn, the first turn included. The player has initiative on turn 1.
4. Each character attacks once per turn. A paralyzed character still strikes back and still counts as Taunt.
5. Ward blocks the first damage from any source, or the first paralyze from the opponent. A buff from its own side doesn't use it up, and neither does 0 damage after DEF. A buff or Ward from the other side does use it up and is blocked. When Ward blocks part of a card, it blocks that card's other effects on the same character too (Frostbolt's damage and paralyze both).
6. Lifelink counts strike-back damage and damage to the hero.
7. "Target character" and "a character" can be any character on either side. On one card, every "target character" effect shares one target, and every "Give a character" effect shares one character (Cleric Mace gives +2/+3 and Ward to the same one). A card with both makes two picks (Elf Bow buffs yours and hits theirs).
8. A character's On play resolves before the opponent's "Whenever an opponent's character enters" triggers. Tokens count as entering.
9. Tokens are 1/1 with no text and don't go to the discard pile.
10. "Reduce the cost of your next spell" works on spell cards only (not items), stacks, and is used up by the next spell.
11. "Draw a card if you control a character" counts the character that's playing it.
12. When a temporary +HP ends, the character drops to at least 1 HP and isn't knocked out by it.
13. An empty deck deals 1 fatigue damage per missed draw (kept from the old code).
14. Both heroes reaching 0 at once is a draw. It's saved as a draw in the shop stats, not a loss, and leaves the win streak as it was.
15. Locations: one per side, a new one replaces the old, and `location_power_bonus` adds ATK to your characters. No location cards exist yet.
16. Picks during a death trigger or a reaction are automatic (the highest-cost card from the discard pile). The player picks targets and the returned card when they play a card or attack.
17. Decks keep the old limit of 2 copies per card. The player's deck comes only from their own collection (§9); with fewer than 30 playable cards there's no duel.

### 40.3 Open
- Not run in Godot yet. The scripts were syntax-checked with gdtoolkit only.

### 40.4 Simultaneous turns: plan, then reveal (Buddy, Dec 20, 2026)
Both sides take each turn at the same time.
1. **Start of turn (both sides):** energy refills to the turn count, each side draws 1, Fortify ticks, and characters get ready unless paralyzed.
2. **Plan (in secret):** each side picks cards and attacks, then locks in. A planned card costs its energy right away and leaves the hand, but enters play only at the reveal. Attacks can come from ready characters or from a Haste character planned this turn. Targets can only be what's on the board now, since the other side's plans are hidden. While the AI plans, its panel shows its hand size and spell discount as they were at the start of the turn. The AI plans as soon as the turn starts, from what it can see then. Clear Plan takes everything back.
3. **Reveal:** all plays resolve first, then all attacks. Each alternates between the sides, one at a time, starting with the side that has **initiative**. The player has initiative on turn 1, and it passes to the other side every turn.
4. **End of turn (both sides):** "At end of turn" triggers for both sides, then "until end of turn" effects end.

Calls made for the reveal:
- If a card's chosen target is gone when it resolves, a new target is picked automatically (an enemy for damage and paralyze, your own character for buffs).
- If an attack's target is gone, the attack is lost. If the other side revealed a Taunt character, the attack goes to that Taunt instead (the one with the least HP).
- A planned attacker that died before attacks resolve loses its attack.
- If a planned character would overfill the board at the reveal, it goes back to hand.
- "Reduce the cost of your next spell" counts as soon as the card is planned, so the next spell you plan that turn gets it.
- Paralyze revealed this turn stops attacks on the controller's next turn, not attacks already planned this turn.
- Cards drawn or returned during the reveal can be played next turn.
