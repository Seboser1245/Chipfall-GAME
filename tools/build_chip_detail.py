"""Export the high-detail hero chip (the one you actually look at) from the
supplied FBX. Same normalisation as the field chip so the two are
interchangeable at runtime.

Run:
  blender --background --factory-startup --python tools/build_chip_detail.py
"""

import bpy
import os
import mathutils

SRC = r"C:\Users\Vincek\Downloads\cheap-black.fbx"
OUT = r"C:\Users\Vincek\Desktop\Safe\Chipfall\assets\models\chip_detail.glb"
PREVIEW = r"C:\Users\Vincek\Desktop\Safe\Chipfall\_captures\chip_detail.png"

DIAMETER = 0.22
HERO_TRIS = 60000

bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.ops.import_scene.fbx(filepath=SRC)

meshes = [o for o in bpy.context.scene.objects if o.type == 'MESH']
bpy.ops.object.select_all(action='DESELECT')
for o in meshes:
    o.select_set(True)
bpy.context.view_layer.objects.active = meshes[0]
bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)
bpy.ops.object.join()
chip = bpy.context.active_object
chip.name = "chip_detail"

mn = mathutils.Vector((1e9, 1e9, 1e9))
mx = mathutils.Vector((-1e9, -1e9, -1e9))
for v in chip.data.vertices:
    w = chip.matrix_world @ v.co
    mn = mathutils.Vector((min(mn[i], w[i]) for i in range(3)))
    mx = mathutils.Vector((max(mx[i], w[i]) for i in range(3)))

centre = (mn + mx) * 0.5
size = mx - mn
scale = DIAMETER / max(size.x, size.y)

for v in chip.data.vertices:
    v.co = (v.co - centre) * scale
    v.co.z += (size.z * 0.5) * scale

print("SOURCE_TRIS", len(chip.data.polygons))

mod = chip.modifiers.new("dec", 'DECIMATE')
mod.decimate_type = 'COLLAPSE'
mod.ratio = (HERO_TRIS / 2.0) / max(len(chip.data.polygons), 1)
mod.use_collapse_triangulate = True
bpy.context.view_layer.objects.active = chip
bpy.ops.object.modifier_apply(modifier=mod.name)
print("HERO_TRIS", len(chip.data.polygons), "MATS", len(chip.data.materials))

bpy.ops.object.select_all(action='DESELECT')
chip.select_set(True)
bpy.context.view_layer.objects.active = chip
bpy.ops.export_scene.gltf(filepath=OUT, export_format='GLB',
                          use_selection=True, export_apply=True)
print("EXPORTED", OUT, os.path.getsize(OUT))

# ---- preview -----------------------------------------------------------
world = bpy.data.worlds.new("W")
world.use_nodes = True
world.node_tree.nodes["Background"].inputs[0].default_value = (0.16, 0.15, 0.18, 1.0)
bpy.context.scene.world = world


def area(loc, energy, size_):
    bpy.ops.object.light_add(type='AREA', location=loc)
    l = bpy.context.active_object
    l.data.energy = energy
    l.data.size = size_


area((0.9, -1.0, 1.4), 420, 1.8)
area((-1.1, -0.7, 0.9), 240, 1.5)
area((0.0, 1.4, 1.2), 300, 1.5)

bpy.ops.mesh.primitive_plane_add(size=8, location=(0, 0, -0.001))
floor = bpy.context.active_object
fm = bpy.data.materials.new("F")
fm.use_nodes = True
fm.node_tree.nodes["Principled BSDF"].inputs["Base Color"].default_value = (0.28, 0.27, 0.30, 1)
floor.data.materials.append(fm)

cam_data = bpy.data.cameras.new("Cam")
cam = bpy.data.objects.new("Cam", cam_data)
bpy.context.collection.objects.link(cam)
cam.location = (0.40, -0.48, 0.36)
cam.data.lens = 68
target = bpy.data.objects.new("T", None)
bpy.context.collection.objects.link(target)
target.location = (0, 0, 0.035)
con = cam.constraints.new('TRACK_TO')
con.target = target
con.track_axis = 'TRACK_NEGATIVE_Z'
con.up_axis = 'UP_Y'
bpy.context.scene.camera = cam

scene = bpy.context.scene
scene.render.engine = 'CYCLES'
scene.cycles.device = 'CPU'
scene.cycles.samples = 96
scene.render.resolution_x = 900
scene.render.resolution_y = 675
scene.render.filepath = PREVIEW
bpy.ops.render.render(write_still=True)
print("PREVIEW_DONE", PREVIEW)
