# Automated Card Art Generation

## Quick Start

### Option 1: Stability AI (Recommended for production)
1. Sign up at https://platform.stability.ai (free credits available)
2. Get your API key
3. Set environment variable:
   ```powershell
   $env:STABILITY_API_KEY="your-key-here"
   ```
4. Open Godot, go to Tools > Execute Script
5. Select `tools/generate_card_art.gd`

### Option 2: Local Stable Diffusion (Free, no API needed)
1. Install [Automatic1111](https://github.com/AUTOMATIC1111/stable-diffusion-webui) or [ComfyUI](https://github.com/comfyanonymous/ComfyUI)
2. Start the web UI with `--api` flag
3. In `generate_card_art.gd`, change:
   ```gdscript
   const PROVIDER = AIProvider.LOCAL_SD
   ```
4. Run the script

### Option 3: OpenAI DALL-E
```gdscript
const PROVIDER = AIProvider.OPENAI_DALLE
const API_KEY_ENV_VAR = "OPENAI_API_KEY"
```

## How It Works

1. **Reads CardData**: Script scans all `.tres` files in `resources/cards/`
2. **Builds Smart Prompts**: Combines card name, description, type, and rarity
3. **Generates Images**: Calls AI service with optimized TCG art prompts
4. **Auto-saves**: Images saved to `resources/card_art/` and linked to cards

## Example Generated Prompts

**Thunder Fox (Common)**:
> "Thunder Fox, A swift fox with lightning powers, character portrait, trading card game art, detailed illustration"

**Celestial Dragon (Ultra Rare)**:
> "Celestial Dragon, An ancient dragon that controls the stars, character portrait, epic, legendary, highly detailed, masterpiece, trading card game art"

## Batch Processing

The script automatically:
- Processes only cards without art
- Rate-limits requests (1 second between calls)
- Handles errors gracefully
- Updates card resources with new art

## Cost Estimates

- **Stability AI**: ~$0.002 per image (512x768)
- **OpenAI DALL-E**: ~$0.04 per image  
- **Local SD**: Free (requires GPU)

## Customization

Edit prompts in `build_prompt()` function:
```gdscript
const STYLE_SUFFIX = ", anime style, vibrant colors"  # Your style
```

## Manual Trigger (Runtime)

To generate art during gameplay:

```gdscript
var generator = load("res://tools/generate_card_art.gd").new()
await generator.generate_card_art(my_card, api_key)
```
