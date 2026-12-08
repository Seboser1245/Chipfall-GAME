import bpy
import os
import mathutils

SRC = r"C:\Users\Vincek\Downloads\cheap-black.fbx"
OUT = r"C:\Users\Vincek\Desktop\Safe\Chipfall\_captures\chip_norm.png"

bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.ops.import_scene.fbx(filepath=SRC)

objs = [o for o in bpy.context.scene.objects if o.type == 'MESH']
bpy.ops.object.select_all(action='DESELECT')
for o in objs:
    o.select_set(True)
bpy.context.view_layer.objects.active = objs[0]
bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)
bpy.ops.object.join()
chip = bpy.context.active_object

# centre on origin, sit on z = 0
mn = mathutils.Vector((1e9, 1e9, 1e9))
mx = mathutils.Vector((-1e9, -1e9, -1e9))
for v in chip.data.vertices:
    w = chip.matrix_world @ v.co
    mn = mathutils.Vector((min(mn[i], w[i]) for i in range(3)))
    mx = mathutils.Vector((max(mx[i], w[i]) for i in range(3)))

centre = (mn + mx) * 0.5
size = mx - mn
diameter = max(size.x, size.y)
scale = 1.0 / diameter

for v in chip.data.vertices:
    v.co = (v.co - centre) * scale
    v.co.z += size.z * 0.5 * scale

print("NORMALISED_SIZE", tuple(round(v * scale, 4) for v in size))
print("POLYS", len(chip.data.polygons), "VERTS", len(chip.data.vertices))
print("MATS", len(chip.data.materials))

# studio lighting, grey background so a black chip reads
world = bpy.data.worlds.new("W")
world.use_nodes = True
world.node_tree.nodes["Background"].inputs[0].default_value = (0.28, 0.28, 0.30, 1.0)
world.node_tree.nodes["Background"].inputs[1].default_value = 1.0
bpy.context.scene.world = world

def area(loc, energy, size_):
    bpy.ops.object.light_add(type='AREA', location=loc)
    l = bpy.context.active_object
    l.data.energy = energy
    l.data.size = size_

area((1.6, -1.2, 2.0), 700, 2.5)
area((-1.6, -1.4, 1.2), 400, 2.0)
area((0.0, 2.0, 1.6), 500, 2.0)

bpy.ops.mesh.primitive_plane_add(size=12, location=(0, 0, -0.001))
floor = bpy.context.active_object
m = bpy.data.materials.new("F")
m.use_nodes = True
m.node_tree.nodes["Principled BSDF"].inputs["Base Color"].default_value = (0.35, 0.35, 0.38, 1)
floor.data.materials.append(m)

cam_data = bpy.data.cameras.new("Cam")
cam = bpy.data.objects.new("Cam", cam_data)
bpy.context.collection.objects.link(cam)
cam.location = (1.1, -1.3, 1.0)
cam.data.lens = 70
target = bpy.data.objects.new("T", None)
bpy.context.collection.objects.link(target)
target.location = (0, 0, 0.12)
con = cam.constraints.new('TRACK_TO')
con.target = target
con.track_axis = 'TRACK_NEGATIVE_Z'
con.up_axis = 'UP_Y'
bpy.context.scene.camera = cam

scene = bpy.context.scene
scene.render.engine = 'CYCLES'
scene.cycles.device = 'CPU'
scene.cycles.samples = 64
scene.render.resolution_x = 720
scene.render.resolution_y = 540
scene.render.filepath = OUT
bpy.ops.render.render(write_still=True)
print("RENDERED", OUT)
