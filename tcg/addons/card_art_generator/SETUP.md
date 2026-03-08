# Card Art Generator - Setup Guide

## ⚠️ Prerequisites

**Python must be installed first!**

If you see "Python was not found" error, read **[PYTHON_SETUP.md](../../PYTHON_SETUP.md)** first for detailed Python installation instructions.

Quick check - open PowerShell and run:
```powershell
python --version
```

If this shows `Python 3.x.x`, you're good to go. If not, install Python first.

---

## Quick Setup

1. **Enable the Plugin**:
   - In Godot, go to: Project → Project Settings → Plugins
   - Find "Card Art Generator"
   - Check the "Enable" checkbox
   - A new "Card Art Generator" panel will appear in the top-right dock!

2. **Using the Plugin**:
   - Look for the "Card Art Generator" tab in the right panel (near Inspector/Node tabs)
   - You can now control everything from within Godot!

## Features

### ✅ Start/Stop ComfyUI
- Click "Start ComfyUI" - it will launch ComfyUI automatically
- Status indicator shows when connected
- "Stop ComfyUI" button to shut it down when done

### ✅ View All Cards
- See all your cards in one list
- ✗ = No art yet
- ✓ = Has art
- Click any card to preview

### ✅ Generate Art
- **Generate Selected**: Select cards (Ctrl+Click for multiple) and generate just those
- **Generate All Missing**: Automatically generates art for all cards without images
- Watch real-time progress bar
- Preview shows images as they're created

### ✅ Switch Providers
- Default: Local SD (Free, uses your ComfyUI)
- Can switch to Stability AI or OpenAI if you have API keys

## First Time Use

1. Enable the plugin (see above)
2. Click "Start ComfyUI" 
3. Wait ~30 seconds for ComfyUI to initialize (you'll see a terminal window)
4. Status will change to "Connected ✓"
5. Click "Generate All Missing"
6. Watch the magic happen! 🎨

## Notes

- ComfyUI will open in a separate terminal window - don't close it while generating
- First generation takes longer (loading models)
- Subsequent generations are much faster
- Generated images auto-save to `resources/card_art/`
- Card resources auto-update with new art

## Troubleshooting

**"ComfyUI not running"**:
- Click "Start ComfyUI" first
- Wait for "Status: Connected ✓"

**"Error: ComfyUI not found"**:
- Check the path in `card_art_dock.gd` line 3
- Make sure ComfyUI is at: `C:\Users\zaiah\Desktop\ComfyUI`

**ComfyUI won't connect**:
- Make sure Python is installed
- ComfyUI might need dependencies: run `python -m pip install -r requirements.txt` in the ComfyUI folder
