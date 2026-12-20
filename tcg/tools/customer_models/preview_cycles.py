import sys, bpy
sys.argv = ["x", "--", "bpyout"]
sys.path.insert(0, __import__("os").path.dirname(__file__))
import build_customers as bc
bc.clear_scene()
pos = {"collector": -1.6, "kid": 0.0, "regular": 1.6}
for name, b in [("collector", bc.character_collector), ("kid", bc.character_kid), ("regular", bc.character_regular)]:
    c = bc.build(name, b, "bpyout")
    c.location.x = pos[name]
scene = bpy.context.scene
scene.render.engine = "CYCLES"
scene.cycles.device = "CPU"
scene.cycles.samples = 24
scene.render.resolution_x = 1280
scene.render.resolution_y = 540
scene.render.filepath = "bpyout/preview.png"
bpy.ops.mesh.primitive_plane_add(size=8, location=(0, 0, 0))
floor = bpy.context.active_object
fm = bc.mat("floor", (0.17, 0.18, 0.2, 1), 0.95)
floor.data.materials.append(fm)
world = bpy.data.worlds.new("w"); scene.world = world; world.use_nodes = True
world.node_tree.nodes["Background"].inputs["Color"].default_value = (0.11, 0.12, 0.14, 1)
bpy.ops.object.light_add(type="SUN", location=(2, -4, 5))
bpy.context.active_object.data.energy = 3.0
cam_data = bpy.data.cameras.new("cam"); cam = bpy.data.objects.new("cam", cam_data)
scene.collection.objects.link(cam)
cam.location = (0, -9.0, 0.95); cam.rotation_euler = (1.5708, 0, 0); cam_data.lens = 50
scene.camera = cam
bpy.ops.render.render(write_still=True)
print("PREVIEW_DONE")
