# Card Data Generator Plugin

An AI-assisted card data generation and batch editing interface for TCG card creation.

## Features

- **Visual Card Editor**: Edit card properties with an intuitive UI
  - Name, Card ID, Type, and Rarity
  - Stats (HP, Attack, Defense, Cost)
  - Card descriptions with AI assistance
  - Foil toggle

- **AI-Powered Description Generation**
  - Generate card descriptions using templates
  - Support for multiple AI providers (local templates, OpenAI coming soon)
  - Customizable prompts for fine-tuned descriptions

- **Card Management**
  - Browse all existing cards
  - Select and edit any card
  - Save changes to card resources
  - Delete cards with confirmation

- **Lorcana-Style Mechanics**
  - Built-in ability templates matching Lorcana rules
  - "Sing" activation costs
  - Quest effects and character abilities
  - Item equip abilities

## How to Use

### Enable the Plugin

1. Go to **Project > Project Settings > Plugins**
2. Search for "Card Data Generator"
3. Click the toggle to enable it
4. A new "Card Data Generator" tab will appear in the bottom dock

### Generate Card Descriptions

1. **Create a new card or select an existing one**
   - Cards are listed on the left panel
   - Enter a card name and select type/rarity

2. **Choose an AI Provider**
   - **Local Generation**: Uses built-in templates (fast, no API required)
   - **OpenAI GPT-4**: Coming soon (requires API key)

3. **Generate Description**
   - Click "🤖 Generate Description"
   - Optionally provide a custom prompt for more control
   - Description appears in the Description field

4. **Customize Stats**
   - Adjust HP, Attack, Defense, and Cost as needed
   - Mark foil cards with the Foil checkbox

5. **Save**
   - Click "💾 Save Card" to save changes
   - Changes are saved to the card's .tres resource file

### Edit Existing Cards

1. Select a card from the list on the left
2. Modify any field (name, description, stats, etc.)
3. Click "💾 Save Card"

### Delete Cards

1. Select the card to delete
2. Click "🗑️ Delete Card"
3. Confirm in the dialog

## Card Type Guidelines

### Character
- Most common card type
- Has HP, Attack, Defense stats
- Usually has active abilities (Sing: ...)
- Can be challenged and deal/take damage

### Spell
- One-time effect cards
- Lower stats, focus on instant effects
- Typical abilities: deal damage, draw cards, destroy creatures

### Item
- Equipment for characters
- Usually have "Equip:" abilities
- Boost character stats or add new abilities

### Energy
- Resource cards
- Minimal stats, mainly for resource generation
- Essential for casting higher-cost cards

## Rarity System

- **Common**: Basic cards, low stat investment
- **Uncommon**: Improved stats and abilities
- **Rare**: Interesting abilities and higher stats
- **Holo Rare**: Visually special, strong effects
- **Ultra Rare**: Powerful cards with unique mechanics
- **Secret Rare**: Rarest cards with game-breaking effects

## File Locations

- Cards are stored in: `res://resources/cards/`
- Each card is a `.tres` resource file
- Naming convention: `[rarity]_[name].tres` or `###_[name].tres`

## Tips

- Use creative descriptions to make cards memorable
- Balance stats across rarities for fair gameplay
- Test card combinations before finalizing
- Save frequently to avoid losing changes
- Use the preview to see how cards appear in packs
