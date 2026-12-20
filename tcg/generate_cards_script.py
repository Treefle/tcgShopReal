import os
import random

# Card generation data
card_names = {
    "character": [
        "Flame Dancer", "Frost Mage", "Stone Guardian", "Wind Walker", "Shadow Assassin",
        "Holy Knight", "Druid of the Forest", "Storm Caller", "Void Seeker", "Light Bearer",
        "Plague Doctor", "Sage of Ages", "Beast Tamer", "Moonlight Archer", "Inferno Lord",
        "Crystal Sentinel", "Phantom Rogue", "Nature Warden", "Thunder Wizard", "Twilight Prince",
        "Radiant Phoenix", "Deep Sea Leviathan", "Mountain Giant", "Desert Nomad", "Arctic Wolf",
        "Celestial Angel", "Demonic Lord", "Time Keeper", "Memory Thief", "Wandering Bard",
        "Cursed Soul", "Blessed Healer", "Midnight Rider", "Dawn Singer", "Dusk Wanderer",
        "Star Gazer", "Rift Breaker", "Chain Binder", "Heart Thief", "Soul Warden",
        "Cosmic Explorer", "Ethereal Dancer", "Iron Forge Master", "Sand Sculptor", "Tidal Fury",
        "Blaze Guardian", "Frost Queen", "Earth Shaper", "Sky Lord", "Abyss Walker",
        "Light Sentinel", "Shadow Emperor", "Dream Weaver", "Nightmare King", "Hope Bearer",
        "Despair Reaper", "Wonder Child", "Eternal Guardian", "Lost Wanderer", "Found Champion",
        "Silent Killer", "Loud Thunder", "Dark Whisper", "Bright Beacon", "Twisted Mirror",
        "Pure Mirror", "Chaotic Neutral", "Lawful Judge", "Chromatic Prism", "Gray Sage",
        "Emerald Defender", "Ruby Rage", "Sapphire Seeker", "Gold Giver", "Silver Savior",
        "Bronze Builder", "Diamond Dancer", "Pearl Dreamer", "Obsidian Oath", "Ivory Inquisitor"
    ],
    "spell": [
        "Fireball", "Frostbolt", "Lightning Strike", "Earthquake", "Tornado",
        "Healing Light", "Dark Curse", "Time Warp", "Dimension Rift", "Soul Bind",
        "Mass Confusion", "Divine Protection", "Unholy Ritual", "Nature's Blessing", "Wild Hunt",
        "Arcane Missile", "Pyroclasm", "Glacial Prison", "Wind Gust", "Stone Throw",
        "Recovery Spell", "Death Mark", "Rewind", "Teleport", "Prison Cage",
        "Mind Control", "Protective Aura", "Corruption", "Forest Fury", "Beast Call",
        "Magic Bolt", "Flame Wave", "Ice Storm", "Thunder Rage", "Earth Collapse",
        "Holy Blessing", "Evil Eye", "Temporal Loop", "Portal Open", "Bind Spirit",
        "Distort Mind", "Guard Ward", "Curse Hex", "Growth Spell", "Summon Beast",
        "Essence Drain", "Blazing Inferno", "Blizzard", "Thunderstorm", "Landslide",
        "Resurrection", "Annihilation", "Stasis Field", "Rift Collapse", "Void Seal",
        "Pandemonium", "Sanctuary", "Corruption", "Renewal", "Stampede"
    ],
    "item": [
        "Sword of Fire", "Shield of Ice", "Staff of Thunder", "Bow of Wind", "Dagger of Shadow",
        "Amulet of Protection", "Ring of Power", "Cloak of Invisibility", "Crown of Wisdom", "Gauntlets of Strength",
        "Armor of Light", "Curse Pendant", "Time Hourglass", "Dimensional Mirror", "Soul Gem",
        "Confusing Mask", "Healing Potion", "Dark Elixir", "Spellbook", "Runestone",
        "Holy Relic", "Unholy Idol", "Enchanted Compass", "Portal Key", "Binding Chain",
        "Mind Stone", "Flame Torch", "Frost Orb", "Thunder Orb", "Earth Smith",
        "Life Spring", "Death Scythe", "Time Crystal", "Space Stone", "Void Orb",
        "Chaos Gem", "Order Blade", "Dragon Egg", "Troll Stone", "Elf Bow",
        "Dwarf Hammer", "Orc Axe", "Wizard Hat", "Rogue Dagger", "Paladin Sword",
        "Barbarian Club", "Bard Lute", "Ranger Trap", "Monk Fists", "Cleric Mace"
    ],
    "location": [
        "Volcanic Ridge", "Coral Harbor", "Ancient Grove", "Crimson Canyon", "Tidal Ruins",
        "Mossroot Hollow", "Sunscorch Plateau", "Moonlit Delta", "Stoneheart Citadel", "Mistwood Shrine",
        "Ashen Crater", "Rivergate Outpost", "Rootspire Sanctuary", "Blazing Frontier", "Whispering Wetlands"
    ],
    "energy": [
        "Red Crystal", "Blue Gem", "Green Stone", "Yellow Power", "Purple Energy",
        "White Light", "Black Shadow", "Rainbow Prism", "Neutral Force", "Chaos Energy"
    ]
}

abilities = [
    "Sing: Deal {0} damage to opponent.",
    "Sing: Draw a card if you control a character.",
    "Sing: You may tap 1 resource to reduce opponent's health by {0}.",
    "Sing: Return a card from your discard pile to your hand.",
    "Sing: Create a 1/1 token.",
    "Sing: Reduce cost of your next spell by 1.",
    "Sing: Give a character +1/+1 until end of turn.",
    "Quest: Deal {0} damage whenever opponent plays a spell.",
    "At end of turn: Draw a card if you have less than 3 cards.",
    "Whenever an opponent's character enters: Deal {0} damage to it.",
    "Protect your other characters from the first damage each turn.",
    "Sing: Put a counter on this card.",
    "Sing: Gain {0} life.",
    "Sing: A character gains {0} defense.",
    "Cannot be targeted by opponent's spells.",
]

descriptions_base = {
    "character": [
        "{name} brings {element} power to the battle.",
        "A mighty {element} warrior with ancient powers.",
        "{name}, guardian of {place}.",
        "This {element} being commands great strength.",
        "{name} strikes with {attribute} force.",
    ],
    "spell": [
        "Unleash {name} on your enemies.",
        "Cast {name} to gain the advantage.",
        "{name} reshapes the battlefield.",
        "The power of {name} cannot be denied.",
        "{name} bends reality to your will.",
    ],
    "item": [
        "Equip {name} for power.",
        "This legendary {name} grants strength.",
        "{name} amplifies your magic.",
        "Wield {name} to triumph.",
        "{name} protects the bearer.",
    ]
}

elements = ["fire", "water", "earth", "neutral"]
places = ["the Frozen North", "the Burning South", "the Eastern Peaks", "the Western Seas", "the Void"]
attributes = ["devastating", "precise", "overwhelming", "swift", "unstoppable"]

def generate_card_data(card_id, name, card_type, rarity, element):
    """Generate a single card's data"""
    type_map = {0: "character", 1: "spell", 2: "item", 3: "energy", 4: "location"}
    type_name = type_map.get(card_type, "character")
    
    # Determine stats based on rarity
    rarity_mods = {
        0: {"hp": 40, "atk": 20, "def": 15, "cost": 1, "color": (0.9, 0.9, 0.9, 1)},
        1: {"hp": 60, "atk": 35, "def": 25, "cost": 2, "color": (0.85, 0.92, 1, 1)},
        2: {"hp": 75, "atk": 50, "def": 40, "cost": 3, "color": (1, 0.93, 0.6, 1)},
        3: {"hp": 90, "atk": 65, "def": 55, "cost": 4, "color": (1, 0.85, 1, 1)},
        4: {"hp": 110, "atk": 80, "def": 70, "cost": 5, "color": (1, 0.9, 0.3, 1)},
        5: {"hp": 140, "atk": 100, "def": 85, "cost": 6, "color": (1, 0.7, 0, 1)},
    }
    
    mod = rarity_mods[rarity]
    hp = mod["hp"] + random.randint(-5, 10)
    attack = mod["atk"] + random.randint(-3, 8)
    defense = mod["def"] + random.randint(-3, 8)
    cost = mod["cost"]
    
    # Generate description
    if type_name == "character":
        base_desc = random.choice(descriptions_base["character"])
        desc = base_desc.format(name=name, element=element, place=random.choice(places), attribute=random.choice(attributes))
    elif type_name == "spell":
        base_desc = random.choice(descriptions_base["spell"])
        desc = base_desc.format(name=name)
    elif type_name == "location":
        desc = f"While {name} is in play, your {element} creatures gain +1 attack."
    else:
        base_desc = random.choice(descriptions_base["item"])
        desc = base_desc.format(name=name)
    
    # Add ability
    if random.random() > 0.3 and type_name != "location":  # 70% have special abilities
        dmg = rarity + 1
        ability = random.choice(abilities).format(dmg)
        desc = desc + " " + ability
    
    # Color based on element
    color_map = {
        "fire": (1, 0.4, 0.2),
        "water": (0.35, 0.7, 1),
        "earth": (0.6, 0.4, 0.2),
        "neutral": (0.75, 0.75, 0.75),
    }
    
    color = color_map.get(element, (0.9, 0.9, 0.9))
    
    # Calculate price based on rarity and type with variability
    base_prices = {
        0: 2,      # Common
        1: 5,      # Uncommon
        2: 15,     # Rare
        3: 30,     # Holo Rare
        4: 75,     # Ultra Rare
        5: 150,    # Secret Rare
    }
    
    base_price = base_prices[rarity]
    # Add 20% variability
    price_variance = random.randint(-int(base_price * 0.2), int(base_price * 0.2))
    price = max(1, base_price + price_variance)
    
    can_be_inked = random.random() > 0.12
    location_power_bonus = 1 if type_name == "location" else 0

    return {
        "name": name,
        "id": card_id,
        "desc": desc,
        "type": card_type,
        "rarity": rarity,
        "hp": hp,
        "atk": attack,
        "def": defense,
        "cost": cost,
        "element": element,
        "can_be_inked": can_be_inked,
        "duel_text": desc,
        "location_power_bonus": location_power_bonus,
        "price": price,
        "bg_color": color,
        "frame_color": (color[0] * 0.7, color[1] * 0.7, color[2] * 0.7),
    }

# Generate all cards
cards = []
card_id = 13  # Starting from 013 (since we already have 012)

random.seed(42)  # For consistency

# Generate diverse card mix
for i in range(200):
    # Determine type: 62% characters, 18% spells, 14% items, 6% locations
    rand = random.random()
    if rand < 0.62:
        card_type = 0  # Character
        name = random.choice(card_names["character"])
    elif rand < 0.80:
        card_type = 1  # Spell
        name = random.choice(card_names["spell"])
    elif rand < 0.94:
        card_type = 2  # Item
        name = random.choice(card_names["item"])
    else:
        card_type = 4  # Location
        name = random.choice(card_names["location"])
    
    # Determine rarity: 40% common, 30% uncommon, 15% rare, 10% holo, 4% ultra, 1% secret
    rand = random.random()
    if rand < 0.40:
        rarity = 0  # Common
    elif rand < 0.70:
        rarity = 1  # Uncommon
    elif rand < 0.85:
        rarity = 2  # Rare
    elif rand < 0.95:
        rarity = 3  # Holo Rare
    elif rand < 0.99:
        rarity = 4  # Ultra Rare
    else:
        rarity = 5  # Secret Rare
    
    element = random.choice(elements)
    card_num = str(card_id).zfill(3)
    
    card_data = generate_card_data(card_num, name, card_type, rarity, element)
    cards.append(card_data)
    card_id += 1

print(f"Generated {len(cards)} cards (IDs 013-212)")
print(f"Sample card: {cards[0]}")

# Save to file
import json
with open("card_data_generated.json", "w") as f:
    json.dump(cards, f, indent=2)

print(f"Saved to card_data_generated.json")
