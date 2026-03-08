# Python Setup for Card Art Generator

## The Problem

You're seeing this error:
```
Python was not found; run without arguments to install from the Microsoft Store
```

This means Python is not installed or not in your system PATH.

## Solution: Install Python

### Method 1: Python.org (Recommended)

1. **Download Python**:
   - Go to: https://www.python.org/downloads/
   - Click "Download Python 3.12.x" (or latest version)

2. **Install Python**:
   - Run the installer
   - ⚠️ **CRITICAL**: Check the box "Add Python to PATH" at the bottom!
   - Click "Install Now"
   - Wait for installation to complete

3. **Verify Installation**:
   - Open PowerShell or Command Prompt
   - Type: `python --version`
   - Should show: `Python 3.12.x`

4. **Restart Godot** completely after Python installation

### Method 2: Microsoft Store (Easier but slower)

1. Open Microsoft Store
2. Search for "Python"
3. Install "Python 3.12" (or latest)
4. Restart Godot

## After Installing Python

### Install ComfyUI Dependencies

Open PowerShell and run:
```powershell
cd C:\Users\zaiah\Desktop\ComfyUI
python -m pip install -r requirements.txt
```

This will take 10-20 minutes on first run to download:
- PyTorch (AI framework)
- Stable Diffusion models
- Other dependencies

### Download a Model (if ComfyUI is fresh install)

ComfyUI needs at least one checkpoint model:

1. Download a model (e.g., Stable Diffusion 1.5):
   - https://huggingface.co/runwayml/stable-diffusion-v1-5
   
2. Place it in: `C:\Users\zaiah\Desktop\ComfyUI\models\checkpoints\`

Or use a different model like:
- SDXL: https://huggingface.co/stabilityai/stable-diffusion-xl-base-1.0
- Anime: https://civitai.com/ (various anime models)

## Testing ComfyUI Manually

Before using the Godot plugin, test ComfyUI works:

```powershell
cd C:\Users\zaiah\Desktop\ComfyUI
python main.py --listen 127.0.0.1 --port 7860
```

You should see:
```
Starting server...
To see the GUI go to: http://127.0.0.1:7860
```

Open that URL in your browser - if you see the ComfyUI interface, it's working!

## Then Use the Godot Plugin

1. In Godot: Project > Project Settings > Plugins
2. Enable "Card Art Generator"
3. Find the plugin tab in the top-right dock
4. Click "Start ComfyUI"
5. Wait for "Status: Connected ✓"
6. Generate art!

## Troubleshooting

**"Python was not found" after installing**:
- Restart your computer
- Make sure you checked "Add Python to PATH" during install
- Reinstall Python with that option checked

**"No module named 'torch'"**:
- Run: `cd C:\Users\zaiah\Desktop\ComfyUI && python -m pip install -r requirements.txt`

**ComfyUI starts but won't connect**:
- Wait longer (first startup takes 1-2 minutes)
- Check the terminal window for errors
- Make sure port 7860 isn't used by another program

**Out of memory errors**:
- You need a GPU with at least 4GB VRAM
- Or use CPU mode (much slower): `python main.py --cpu`
