# Trading Card Game Prototype

A Pokemon/One Piece TCG-inspired card game prototype built in Godot 4.6.

## Features

### Card System
- **CardData Resource**: Godot's Resource system (similar to Unity's ScriptableObjects) stores card data
- **Shared Card Scene**: Single reusable scene for consistent card styling and behavior
- **Card Properties**:
  - Name, ID, Description
  - Type (Character, Spell, Item, Energy)
  - Rarity (Common, Uncommon, Rare, Holo Rare, Ultra Rare, Secret Rare)
  - Stats (HP, Attack, Defense, Energy Cost)
  - Visual customization (art, colors, foil effects)

### Booster Pack System
Following **Pokemon TCG rules**:
- **10 cards per pack**:
  - 6 Common cards
  - 3 Uncommon cards
  - 1 Rare or better card
- **Weighted pull rates for rare slot**:
  - 70% Rare
  - 20% Holo Rare
  - 8% Ultra Rare
  - 2% Secret Rare

### Card Visual Features
- Hover animation (cards scale up on mouse over)
- Rarity color coding
- Foil effect for special cards
- Consistent styling through shared prefab/scene
- Stat display for character cards

### Duel Prototype (New)
- Playable duel scene: `scenes/duel_scene.tscn`
- Human vs AI, simultaneous turns: both plan in secret, then reveal together. 30 hero life, energy +1 per turn
- Keywords (Taunt, Haste, Ward, Lifelink, Fortify), DEF, triggers, equipment and death triggers
- Rules engine in `scripts/duel/`; rules in `DESIGN.md` §17–§21, §39.6 and §40
- Headless checks: `godot --headless --path . -s tools/test_duel_engine.gd`

## Project Structure

```
tcg/
├── scripts/
│   ├── card_data.gd         # Card resource definition
│   ├── card.gd              # Card visual component
│   ├── booster_pack.gd      # Pack opening logic
│   └── main.gd              # Main scene controller
├── scenes/
│   ├── card.tscn            # Shared card scene (prefab)
│   └── main.tscn            # Test/demo scene
└── resources/
	└── cards/               # Card data files (.tres)
		├── common_*.tres
		├── uncommon_*.tres
		├── rare_*.tres
		└── etc.
```

## How to Use

1. Open the project in Godot 4.6+
2. **Enable the Card Art Generator Plugin** (for AI art generation):
   - Go to: Project > Project Settings > Plugins
   - Enable "Card Art Generator"
   - **Note**: Requires Python installed - see [PYTHON_SETUP.md](PYTHON_SETUP.md)
3. Run the `main.tscn` scene
4. Click "Open Booster Pack" to open a pack
4. Hover over cards to see them enlarge
5. View the pack summary showing rarity distribution

## Creating New Cards

1. In Godot, create a new Resource
2. Set the script to `card_data.gd`
3. Fill in the card properties in the inspector
4. Save as `.tres` file in `resources/cards/`
5. The booster pack system will automatically load it

## Next Steps for Development

- Add card collection/inventory system
- Implement deck building
- Create card shop interface
- Add card battles/gameplay
- Implement trading system
- Add animations for pack opening
- Create more card sets
- Add card search and filtering

## Technical Notes

- Uses Godot's Resource system for data-driven design
- Scene instancing provides consistent card visuals
- Booster pack uses weighted random selection
- Hot-reload friendly - add cards without recompiling
