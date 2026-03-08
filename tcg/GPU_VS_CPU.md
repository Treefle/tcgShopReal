# GPU vs CPU Mode for ComfyUI

## The Error You're Seeing

```
AssertionError: Torch not compiled with CUDA enabled
```

This means **you don't have an Nvidia GPU** or CUDA drivers installed. ComfyUI can still work, just in CPU mode!

## Solution: Use CPU Mode

I've added a **CPU Mode checkbox** to the plugin. Here's what to do:

### In Godot (Card Art Generator Plugin):

1. Look at the ComfyUI Controls section
2. You'll see: ☑ **"CPU Mode (no GPU required, slower)"**
3. Make sure it's **CHECKED** (it's checked by default now)
4. Click **"Start ComfyUI"**
5. Wait for "Status: Connected ✓"

### Performance Expectations

**CPU Mode:**
- ✅ Works without GPU
- ✅ No special drivers needed
- ⚠️ **Much slower** (1-5 minutes per image instead of 5-30 seconds)
- ⚠️ Uses more RAM

**GPU Mode (Nvidia only):**
- ✅ Very fast (5-30 seconds per image)
- ❌ Requires Nvidia GPU with CUDA support
- ❌ Requires CUDA drivers

## Do You Have an Nvidia GPU?

If you DO have an Nvidia GPU and want faster generation:

### 1. Check Your GPU
```powershell
nvidia-smi
```

If this shows your GPU info, you have Nvidia hardware.

### 2. Install CUDA Toolkit
- Download from: https://developer.nvidia.com/cuda-downloads
- Install CUDA Toolkit 12.x

### 3. Reinstall PyTorch with CUDA
```powershell
python -m pip uninstall torch torchvision torchaudio
python -m pip install torch torchvision torchaudio --index-url https://download.pytorch.org/whl/cu121
```

### 4. Restart and Uncheck CPU Mode
Then in the plugin, **uncheck** CPU Mode and start ComfyUI.

## For Now: Just Use CPU Mode

For prototyping and testing, CPU mode works fine! Just be patient - generating 10 cards might take 10-30 minutes instead of 2-5 minutes.

You can:
- Generate a few cards at a time (select specific cards)
- Leave it running in the background
- Start small and generate more later

The quality is identical - only the speed differs!
