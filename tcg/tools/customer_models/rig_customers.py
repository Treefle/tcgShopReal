"""Adds a skeleton, skin weights, and four animations to each customer, then exports GLB.

Run with the Python 3.11 bpy environment:
    python rig_customers.py -- <out_dir>

Bones (per character, scaled by the character's s): root, hips, spine, neck, head,
upper/lower arms (L/R), thigh/shin (L/R). Animations: idle, walk, browse, haggle.
Animations are keyed on bone rotations, so they are simple to replace later.
"""
import sys
import math
import bpy
from mathutils import Vector

sys.path.insert(0, __import__("os").path.dirname(__file__))
import build_customers as bc

NECK_EXTRA = bc.NECK_EXTRA


def make_armature(name, bones):
    """bones: list of (name, parent_name or None, head_xyz, tail_xyz)."""
    arm_data = bpy.data.armatures.new(name + "_rig")
    arm = bpy.data.objects.new(name + "_rig", arm_data)
    bpy.context.scene.collection.objects.link(arm)
    bpy.context.view_layer.objects.active = arm
    bpy.ops.object.mode_set(mode="EDIT")
    eb = arm_data.edit_bones
    for bname, parent, head, tail in bones:
        b = eb.new(bname)
        b.head = Vector(head)
        b.tail = Vector(tail)
        if parent:
            b.parent = eb[parent]
            b.use_connect = False
    bpy.ops.object.mode_set(mode="OBJECT")
    return arm


def bone_layout(s):
    e = NECK_EXTRA * s
    sh = 0.22 * s
    bones = [
        ("root", None, (0, 0, 0), (0, 0, 0.1 * s)),
        ("hips", "root", (0, 0, 0.8 * s), (0, 0, 1.0 * s)),
        ("spine", "hips", (0, 0, 1.0 * s), (0, 0, 1.35 * s)),
        ("neck", "spine", (0, 0, 1.4 * s), (0, 0, 1.6 * s + e)),
        ("head", "neck", (0, 0, 1.5 * s + e), (0, 0, 1.9 * s + e)),
    ]
    for side, tag in ((-1, "L"), (1, "R")):
        x = side * 0.12 * s
        bones.append((f"thigh_{tag}", "hips", (x, 0, 0.76 * s), (x, 0, 0.42 * s)))
        bones.append((f"shin_{tag}", f"thigh_{tag}", (x, 0, 0.42 * s), (x, 0, 0.08 * s)))
        ax = side * (sh + 0.02 * s)
        bones.append((f"arm_{tag}", "spine", (ax, 0, 1.36 * s), (ax, 0, 0.86 * s)))
        bones.append((f"hand_{tag}", f"arm_{tag}", (ax, 0, 0.86 * s), (ax, 0, 0.8 * s)))
    return bones


def skin(mesh, arm):
    bpy.ops.object.select_all(action="DESELECT")
    mesh.select_set(True)
    arm.select_set(True)
    bpy.context.view_layer.objects.active = arm
    bpy.ops.object.parent_set(type="ARMATURE_AUTO")


def key(pbone, frame, rot):
    pbone.rotation_mode = "XYZ"
    pbone.rotation_euler = rot
    pbone.keyframe_insert("rotation_euler", frame=frame)


def new_action(arm, name, length):
    if arm.animation_data is None:
        arm.animation_data_create()
    act = bpy.data.actions.new(name)
    arm.animation_data.action = act
    bpy.context.scene.frame_start = 1
    bpy.context.scene.frame_end = length
    return act


def animate(arm, s):
    pb = arm.pose.bones
    rest = lambda n: (0.0, 0.0, 0.0)
    # Idle: breathing, a slight head sway.
    new_action(arm, "idle", 48)
    for f, t in [(1, 0.0), (24, 1.0), (48, 0.0)]:
        key(pb["spine"], f, (0.04 * t, 0, 0))
        key(pb["head"], f, (0.0, 0.0, 0.05 * math.sin(t * math.pi)))
    # Walk: legs and arms swing in counter-phase over 24 frames.
    new_action(arm, "walk", 24)
    for f in (1, 7, 13, 19, 25):
        ph = (f - 1) / 24.0 * 2 * math.pi
        key(pb["thigh_L"], f, (0.45 * math.sin(ph), 0, 0))
        key(pb["thigh_R"], f, (-0.45 * math.sin(ph), 0, 0))
        key(pb["shin_L"], f, (max(0.0, -0.4 * math.sin(ph)), 0, 0))
        key(pb["shin_R"], f, (max(0.0, 0.4 * math.sin(ph)), 0, 0))
        key(pb["arm_L"], f, (-0.3 * math.sin(ph), 0, 0))
        key(pb["arm_R"], f, (0.3 * math.sin(ph), 0, 0))
        key(pb["hips"], f, (0.0, 0.0, 0.0))
    # Browse: look down at the shelf, then left and right.
    new_action(arm, "browse", 96)
    key(pb["neck"], 1, (0.0, 0, 0)); key(pb["neck"], 24, (0.25, 0, 0.0)); key(pb["neck"], 48, (0.25, 0, 0.2)); key(pb["neck"], 72, (0.25, 0, -0.2)); key(pb["neck"], 96, (0.0, 0, 0))
    key(pb["head"], 1, (0.0, 0, 0)); key(pb["head"], 24, (0.3, 0, 0.0)); key(pb["head"], 48, (0.3, 0, 0.25)); key(pb["head"], 72, (0.3, 0, -0.25)); key(pb["head"], 96, (0.0, 0, 0))
    key(pb["arm_R"], 1, (0, 0, 0)); key(pb["arm_R"], 24, (0.2, 0, 0)); key(pb["arm_R"], 96, (0, 0, 0))
    # Haggle: raise the right arm to point at a card, tilt the head, then lower.
    new_action(arm, "haggle", 72)
    key(pb["arm_R"], 1, (0, 0, 0)); key(pb["arm_R"], 18, (-1.1, 0, -0.2)); key(pb["arm_R"], 54, (-1.1, 0, -0.2)); key(pb["arm_R"], 72, (0, 0, 0))
    key(pb["head"], 1, (0, 0, 0)); key(pb["head"], 18, (0.1, 0, 0.2)); key(pb["head"], 54, (0.1, 0, 0.2)); key(pb["head"], 72, (0, 0, 0))
    arm.animation_data.action = None


def rig(name, builder, out_dir):
    # Export includes every action in the file, so clear the previous character's actions first.
    for act in list(bpy.data.actions):
        bpy.data.actions.remove(act)
    parts, s = builder()
    bc.stretch_neck(parts, s)
    bc.bevel_all(parts)
    char = bc.join_all(parts, name)
    bc.bpy.ops.object.shade_smooth()
    arm = make_armature(name, bone_layout(s))
    skin(char, arm)
    animate(arm, s)
    # Export: skinned mesh and rig, all actions.
    bpy.ops.object.select_all(action="DESELECT")
    char.select_set(True)
    arm.select_set(True)
    bpy.context.view_layer.objects.active = arm
    bpy.ops.export_scene.gltf(
        filepath=f"{out_dir}/{name}.glb",
        export_format="GLB",
        use_selection=True,
        export_apply=False,
        export_yup=True,
        export_skins=True,
        export_animations=True,
        export_animation_mode="ACTIONS",
    )
    print(f"{name}: rigged, {len(arm.data.bones)} bones, {len(bpy.data.actions)} actions")


def main():
    argv = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else sys.argv[1:]
    out_dir = argv[0]
    bc.clear_scene()
    builders = [("collector", bc.character_collector, -1.6), ("kid", bc.character_kid, 0.0), ("regular", bc.character_regular, 1.6)]
    for name, builder, x in builders:
        rig(name, builder, out_dir)


if __name__ == "__main__":
    main()
