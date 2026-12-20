"""Builds the three customer characters in Blender and exports GLB for Godot.

Run with a Python 3.11 environment that has the bpy module installed:
    python build_customers.py <output_dir> [--preview <png>]

Conventions: 1 unit = 1 m, feet at y=0, facing -Y in Blender (+Z up), exported Y-up by the
glTF exporter. Each character is one joined mesh with bevelled edges and one material per
clothing colour, so it stays cheap to draw.
"""
import sys
import math
import bpy
from mathutils import Vector

SKIN = (0.88, 0.69, 0.56, 1.0)
DARK = (0.08, 0.08, 0.09, 1.0)

# Goofy proportions: extra neck length (added above the torso), bigger head and hands.
NECK_EXTRA = 0.16
HEAD_R = 0.145
HAND_R = 0.075


def clear_scene():
    bpy.ops.wm.read_factory_settings(use_empty=True)


def mat(name, rgba, rough=0.7, metal=0.0):
    m = bpy.data.materials.new(name)
    m.use_nodes = True
    bsdf = m.node_tree.nodes["Principled BSDF"]
    bsdf.inputs["Base Color"].default_value = rgba
    bsdf.inputs["Roughness"].default_value = rough
    bsdf.inputs["Metallic"].default_value = metal
    return m


def add(kind, name, loc=(0, 0, 0), scale=(1, 1, 1), rot=(0, 0, 0), material=None, **kw):
    if kind == "cube":
        bpy.ops.mesh.primitive_cube_add(size=1, location=loc, rotation=rot)
    elif kind == "cyl":
        bpy.ops.mesh.primitive_cylinder_add(vertices=kw.get("verts", 12), radius=kw.get("r", 0.5), depth=kw.get("depth", 1), location=loc, rotation=rot)
    elif kind == "uvsphere":
        bpy.ops.mesh.primitive_uv_sphere_add(segments=kw.get("seg", 12), ring_count=kw.get("rings", 8), radius=kw.get("r", 0.5), location=loc, rotation=rot)
    elif kind == "torus":
        bpy.ops.mesh.primitive_torus_add(major_radius=kw.get("R", 0.1), minor_radius=kw.get("r", 0.01), major_segments=12, minor_segments=6, location=loc, rotation=rot)
    o = bpy.context.active_object
    o.name = name
    o.scale = scale
    bpy.ops.object.transform_apply(scale=True)
    if material:
        o.data.materials.append(material)
    return o


def bevel(o, width=0.012, segments=2):
    mod = o.modifiers.new("Bevel", "BEVEL")
    mod.width = width
    mod.segments = segments
    mod.limit_method = "ANGLE"
    bpy.context.view_layer.objects.active = o
    bpy.ops.object.modifier_apply(modifier=mod.name)


def join_all(objs, name):
    bpy.ops.object.select_all(action="DESELECT")
    for o in objs:
        o.select_set(True)
    bpy.context.view_layer.objects.active = objs[0]
    bpy.ops.object.join()
    j = bpy.context.active_object
    j.name = name
    return j


def common_body(prefix, s, p):
    """Legs, shoes, torso, arms, hands, neck, head, face. Returns a list of parts."""
    parts = []
    skin = mat(prefix + "_skin", SKIN, 0.55)
    pants = mat(prefix + "_pants", p["pants"], 0.85)
    shoes = mat(prefix + "_shoes", p["shoes"], 0.6)
    top = mat(prefix + "_top", p["top"], 0.8)
    dark = mat(prefix + "_dark", DARK, 0.4)
    hair = mat(prefix + "_hair", p["hair_color"], 0.9)

    for side in (-1, 1):
        x = side * 0.12 * s
        parts.append(add("cyl", "leg", (x, 0, 0.42 * s), (1, 1, 1), material=pants, r=0.09 * s, depth=0.7 * s, verts=10))
        parts.append(add("cube", "shoe", (x, -0.02 * s, 0.07 * s), (0.18 * s, 0.31 * s, 0.14 * s), material=shoes))
        parts.append(add("cyl", "arm", (side * (p["shoulder"] + 0.02) * s, 0, 1.12 * s), (1, 1, 1), material=top, r=0.065 * s, depth=0.52 * s, verts=10))
        parts.append(add("uvsphere", "hand", (side * (p["shoulder"] + 0.02) * s, 0, 0.84 * s), material=skin, r=HAND_R * s, seg=10, rings=6))

    parts.append(add("cyl", "torso", (0, 0, 0.8 * s + p["torso_h"] * s / 2), material=top, r=p["shoulder"] * s, depth=p["torso_h"] * s, verts=14))
    parts.append(add("cyl", "neck", (0, 0, 1.5 * s + NECK_EXTRA * s / 2), material=skin, r=0.045 * s, depth=(0.2 + NECK_EXTRA) * s, verts=10))
    parts.append(add("uvsphere", "head", (0, 0, 1.66 * s), material=skin, r=HEAD_R * s, seg=16, rings=12))

    # eyes
    for side in (-1, 1):
        parts.append(add("uvsphere", "eye", (side * 0.045 * s, -(HEAD_R + 0.006) * s, 1.67 * s), material=dark, r=0.02 * s, seg=6, rings=4))
    return parts, {"hair": hair, "dark": dark, "top": top, "skin": skin, "pants": pants, "shoes": shoes}


def character_collector():
    p = dict(pants=(0.18, 0.2, 0.25, 1), shoes=(0.22, 0.15, 0.1, 1), top=(0.13, 0.14, 0.17, 1),
             hair_color=(0.6, 0.57, 0.55, 1), shoulder=0.2, torso_h=0.62)
    s = 1.08
    parts, m = common_body("collector", s, p)
    # swept-back grey hair
    parts.append(add("uvsphere", "hair", (0, 0.01 * s, 1.7 * s), material=m["hair"], r=0.145 * s, seg=16, rings=10))
    # long coat tail
    parts.append(add("cyl", "coat_tail", (0, 0.02 * s, 0.5 * s), material=m["top"], r=0.23 * s, depth=0.55 * s, verts=14))
    # round glasses
    for side in (-1, 1):
        parts.append(add("torus", "glasses", (side * 0.045 * s, -0.135 * s, 1.67 * s), (1, 1, 1), material=m["dark"], R=0.03 * s, r=0.005 * s))
    # brown satchel with strap
    satchel_mat = mat("collector_satchel", (0.42, 0.29, 0.18, 1), 0.9)
    parts.append(add("cube", "satchel", (0.27 * s, 0.0, 0.9 * s), (0.18 * s, 0.09 * s, 0.2 * s), material=satchel_mat))
    return parts, s


def character_kid():
    p = dict(pants=(0.24, 0.29, 0.4, 1), shoes=(0.95, 0.95, 0.95, 1), top=(0.91, 0.44, 0.16, 1),
             hair_color=(0.42, 0.26, 0.15, 1), shoulder=0.2, torso_h=0.56)
    s = 0.82
    parts, m = common_body("kid", s, p)
    parts.append(add("uvsphere", "hair", (0, 0.01 * s, 1.72 * s), material=m["hair"], r=0.145 * s, seg=16, rings=10))
    # green backwards cap
    cap = mat("kid_cap", (0.18, 0.55, 0.31, 1), 0.7)
    parts.append(add("uvsphere", "cap", (0, 0.0, 1.73 * s), material=cap, r=0.15 * s, seg=16, rings=8))
    parts.append(add("cube", "cap_brim", (0, 0.13 * s, 1.72 * s), (0.13 * s, 0.1 * s, 0.02 * s), material=cap))
    # hood at the nape
    parts.append(add("torus", "hood", (0, 0.07 * s, 1.56 * s), (1, 1, 1), material=m["top"], R=0.11 * s, r=0.035 * s))
    # front pouch
    parts.append(add("cube", "pouch", (0, -0.2 * s, 1.0 * s), (0.22 * s, 0.04 * s, 0.12 * s), material=m["top"]))
    # blue backpack
    bag = mat("kid_bag", (0.18, 0.44, 0.82, 1), 0.7)
    parts.append(add("cube", "backpack", (0, 0.2 * s, 1.22 * s), (0.26 * s, 0.14 * s, 0.34 * s), material=bag))
    return parts, s


def character_regular():
    p = dict(pants=(0.29, 0.36, 0.28, 1), shoes=(0.36, 0.25, 0.18, 1), top=(0.79, 0.6, 0.18, 1),
             hair_color=(0.23, 0.16, 0.12, 1), shoulder=0.23, torso_h=0.6)
    s = 1.0
    parts, m = common_body("regular", s, p)
    parts.append(add("uvsphere", "hair", (0, 0.01 * s, 1.7 * s), material=m["hair"], r=0.14 * s, seg=16, rings=10))
    parts.append(add("uvsphere", "bun", (0, 0.1 * s, 1.84 * s), material=m["hair"], r=0.075 * s, seg=12, rings=8))
    # cream tote
    cream = mat("regular_tote", (0.93, 0.89, 0.77, 1), 0.95)
    parts.append(add("cube", "tote", (-0.27 * s, 0.0, 0.82 * s), (0.2 * s, 0.05 * s, 0.24 * s), material=cream))
    parts.append(add("torus", "tote_handle", (-0.27 * s, 0.0, 0.98 * s), (1, 1, 1), material=cream, R=0.07 * s, r=0.012 * s))
    # cardigan buttons
    btn = mat("regular_btn", (0.95, 0.92, 0.82, 1), 0.5)
    for i in range(3):
        parts.append(add("uvsphere", "button", (0, -0.2 * s, (1.2 - i * 0.14) * s), material=btn, r=0.014 * s, seg=8, rings=5))
    return parts, s


def stretch_neck(parts, s):
    """Moves head-level parts up by NECK_EXTRA. The neck itself was already lengthened."""
    for o in parts:
        if o.name in ("neck", "torso", "arm", "hand", "leg", "shoe", "coat_tail", "satchel", "tote", "tote_handle", "pouch", "backpack"):
            continue
        if o.location.z > 1.42 * s:
            o.location.z += NECK_EXTRA * s


def bevel_all(objs):
    for o in objs:
        if o.type == "MESH":
            bevel(o, width=0.008, segments=2)


def build(name, builder, out_dir):
    parts, s = builder()
    stretch_neck(parts, s)
    for o in parts:
        o.select_set(False)
    bevel_all(parts)
    char = join_all(parts, name)
    # Tidy: one smooth shading, origin at the feet, centred on the floor plane
    bpy.ops.object.shade_smooth()
    tris = sum(len(p.data.polygons) for p in [char])
    print(f"{name}: {tris} faces, {len(char.data.materials)} materials")
    bpy.ops.object.select_all(action="DESELECT")
    char.select_set(True)
    bpy.context.view_layer.objects.active = char
    bpy.ops.export_scene.gltf(
        filepath=f"{out_dir}/{name}.glb",
        export_format="GLB",
        use_selection=True,
        export_apply=True,
        export_yup=True,
    )
    return char


def render_preview(path):
    scene = bpy.context.scene
    scene.render.engine = "BLENDER_WORKBENCH"
    scene.display.shading.light = "STUDIO"
    scene.display.shading.color_type = "MATERIAL"
    scene.render.resolution_x = 1280
    scene.render.resolution_y = 540
    scene.render.filepath = path
    cam_data = bpy.data.cameras.new("cam")
    cam = bpy.data.objects.new("cam", cam_data)
    scene.collection.objects.link(cam)
    cam.location = (0, -5.6, 1.05)
    cam.rotation_euler = (math.radians(88), 0, 0)
    scene.camera = cam
    cam_data.lens = 45
    bpy.ops.render.render(write_still=True)


def main():
    argv = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else sys.argv[1:]
    out_dir = argv[0]
    preview = argv[argv.index("--preview") + 1] if "--preview" in argv else None
    clear_scene()
    positions = {"collector": -1.6, "kid": 0.0, "regular": 1.6}
    for name, builder in [("collector", character_collector), ("kid", character_kid), ("regular", character_regular)]:
        char = build(name, builder, out_dir)
        char.location.x = positions[name]
    if preview:
        render_preview(preview)


if __name__ == "__main__":
    main()
