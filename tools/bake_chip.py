"""Bake the supplied high-poly chip down to a game-ready asset WITHOUT losing
detail: colour + normal are baked from the 178k-tri original onto a ~1.5k-tri
shell with a single 1k material.

Run:
  blender --background --factory-startup --python tools/bake_chip.py
"""

import bpy
import os
import mathutils

PROJECT = r"C:\Users\Vincek\Desktop\Safe\Chipfall"
SRC = r"C:\Users\Vincek\Downloads\cheap-black.fbx"
TEX_DIR = os.path.join(PROJECT, "assets", "textures")
OUT = os.path.join(PROJECT, "assets", "models", "chip.glb")
PREVIEW = os.path.join(PROJECT, "_captures", "chip_baked.png")

os.makedirs(TEX_DIR, exist_ok=True)
os.makedirs(os.path.dirname(PREVIEW), exist_ok=True)

DIAMETER = 0.22
LOW_FACES = 700          # decimate target (quads) -> ~1.4k tris
RES = 1024

bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.ops.import_scene.fbx(filepath=SRC)

meshes = [o for o in bpy.context.scene.objects if o.type == 'MESH']
bpy.ops.object.select_all(action='DESELECT')
for o in meshes:
    o.select_set(True)
bpy.context.view_layer.objects.active = meshes[0]
bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)
bpy.ops.object.join()
high = bpy.context.active_object
high.name = "chip_high"

# ---- normalise: centre on origin, sit on z=0, diameter = DIAMETER ----------
mn = mathutils.Vector((1e9, 1e9, 1e9))
mx = mathutils.Vector((-1e9, -1e9, -1e9))
for v in high.data.vertices:
    w = high.matrix_world @ v.co
    mn = mathutils.Vector((min(mn[i], w[i]) for i in range(3)))
    mx = mathutils.Vector((max(mx[i], w[i]) for i in range(3)))

centre = (mn + mx) * 0.5
size = mx - mn
scale = DIAMETER / max(size.x, size.y)

for v in high.data.vertices:
    v.co = (v.co - centre) * scale
    v.co.z += (size.z * 0.5) * scale

print("HIGH_POLYS", len(high.data.polygons), "MATS", len(high.data.materials))

# ---- low-poly shell -------------------------------------------------------
low = high.copy()
low.data = high.data.copy()
bpy.context.collection.objects.link(low)
low.name = "chip"

bpy.ops.object.select_all(action='DESELECT')
low.select_set(True)
bpy.context.view_layer.objects.active = low

mod = low.modifiers.new("dec", 'DECIMATE')
mod.decimate_type = 'COLLAPSE'
mod.ratio = LOW_FACES / max(len(low.data.polygons), 1)
mod.use_collapse_triangulate = True
bpy.ops.object.modifier_apply(modifier=mod.name)
print("LOW_POLYS", len(low.data.polygons))

# ---- UVs ----------------------------------------------------------------
bpy.ops.object.mode_set(mode='EDIT')
bpy.ops.mesh.select_all(action='SELECT')
bpy.ops.uv.smart_project(angle_limit=1.15, island_margin=0.01)
bpy.ops.object.mode_set(mode='OBJECT')

# ---- bake targets --------------------------------------------------------
img_col = bpy.data.images.new("chip_color", RES, RES, alpha=False)
img_nrm = bpy.data.images.new("chip_normal", RES, RES, alpha=False)
img_nrm.colorspace_settings.name = 'Non-Color'

mat = bpy.data.materials.new("chip_baked")
mat.use_nodes = True
nt = mat.node_tree
nodes, links = nt.nodes, nt.links
bsdf = nodes["Principled BSDF"]

tex_col = nodes.new("ShaderNodeTexImage")
tex_col.image = img_col
tex_col.location = (-700, 300)

tex_nrm = nodes.new("ShaderNodeTexImage")
tex_nrm.image = img_nrm
tex_nrm.location = (-700, -150)

nmap = nodes.new("ShaderNodeNormalMap")
nmap.location = (-380, -150)

links.new(tex_nrm.outputs["Color"], nmap.inputs["Color"])
links.new(nmap.outputs["Normal"], bsdf.inputs["Normal"])
links.new(tex_col.outputs["Color"], bsdf.inputs["Base Color"])
bsdf.inputs["Metallic"].default_value = 0.0
bsdf.inputs["Roughness"].default_value = 0.34

low.data.materials.clear()
low.data.materials.append(mat)

# ---- bake ---------------------------------------------------------------
scene = bpy.context.scene
scene.render.engine = 'CYCLES'
scene.cycles.device = 'CPU'
scene.cycles.samples = 4
scene.cycles.use_denoising = False
scene.render.bake.margin = 16
scene.render.bake.use_clear = True
scene.render.bake.use_selected_to_active = True
scene.render.bake.cage_extrusion = 0.01
scene.render.bake.use_cage = True

bpy.ops.object.select_all(action='DESELECT')
high.select_set(True)
low.select_set(True)
bpy.context.view_layer.objects.active = low

nodes.active = tex_col
tex_col.select = True
tex_nrm.select = False
print("BAKE_COLOR_START")
bpy.ops.object.bake(type='DIFFUSE', pass_filter={'COLOR'})
print("BAKE_COLOR_DONE")

nodes.active = tex_nrm
tex_nrm.select = True
tex_col.select = False
print("BAKE_NORMAL_START")
bpy.ops.object.bake(type='NORMAL', normal_space='TANGENT')
print("BAKE_NORMAL_DONE")

# ---- save textures -------------------------------------------------------
col_path = os.path.join(TEX_DIR, "chip_color.png")
nrm_path = os.path.join(TEX_DIR, "chip_normal.png")
img_col.filepath_raw = col_path
img_col.file_format = 'PNG'
img_col.save()
img_nrm.filepath_raw = nrm_path
img_nrm.file_format = 'PNG'
img_nrm.save()
print("TEXTURES_SAVED", os.path.getsize(col_path), os.path.getsize(nrm_path))

# ---- export -------------------------------------------------------------
bpy.ops.object.select_all(action='DESELECT')
low.select_set(True)
bpy.context.view_layer.objects.active = low
bpy.ops.export_scene.gltf(filepath=OUT, export_format='GLB',
                          use_selection=True, export_apply=True)
print("EXPORTED", OUT, os.path.getsize(OUT))

# ---- preview ------------------------------------------------------------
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
cam.location = (0.52, -0.62, 0.46)
cam.data.lens = 68
target = bpy.data.objects.new("T", None)
bpy.context.collection.objects.link(target)
target.location = (0, 0, 0.045)
con = cam.constraints.new('TRACK_TO')
con.target = target
con.track_axis = 'TRACK_NEGATIVE_Z'
con.up_axis = 'UP_Y'
bpy.context.scene.camera = cam

scene.cycles.samples = 96
scene.render.resolution_x = 900
scene.render.resolution_y = 675
scene.render.filepath = PREVIEW
bpy.ops.render.render(write_still=True)
print("PREVIEW_DONE", PREVIEW)
