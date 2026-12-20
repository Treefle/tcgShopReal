# Customer models

Three procedural customer models, built from primitives with three.js. Exported as GLB for Godot 4.

- `index.html`: the builders (`collector`, `kid`, `regular`) and an export hook.
- `export.js`: renders the preview and writes `resources/customers/*.glb`.

To regenerate:

1. `npm install three@0.160.0` in a folder that holds `index.html` and `node_modules/`.
2. Serve that folder over HTTP (for example `python3 -m http.server 8765`).
3. Run `export.js` with Playwright, pointed at the served page.

These are placeholder-quality models. Blender wasn't available here, so they haven't been hand-modeled.

## Blender pass (current)

The GLBs in `resources/customers/` now come from Blender 5.0 via `build_customers.py`:

- Set up a Python 3.11 environment and install `bpy` (Blender as a module).
- `python build_customers.py -- <out_dir> --preview <png>` writes the three GLBs.
- `preview_cycles.py` renders a CPU Cycles preview into `bpyout/preview.png`. The Workbench renderer needs libEGL, which isn't installed here.

Each character is one joined mesh with bevelled edges and per-part materials. About 2.3k–3k faces each.
