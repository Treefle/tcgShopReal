# Customer models

Three procedural customer models, built from primitives with three.js. Exported as GLB for Godot 4.

- `index.html`: the builders (`collector`, `kid`, `regular`) and an export hook.
- `export.js`: renders the preview and writes `resources/customers/*.glb`.

To regenerate:

1. `npm install three@0.160.0` in a folder that holds `index.html` and `node_modules/`.
2. Serve that folder over HTTP (for example `python3 -m http.server 8765`).
3. Run `export.js` with Playwright, pointed at the served page.

These are placeholder-quality models. Blender wasn't available here, so they haven't been hand-modeled.
