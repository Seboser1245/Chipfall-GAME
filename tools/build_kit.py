"""Chipfall casino kit — builds the prop set in Blender, exports each as .glb,
and renders a preview contact sheet.

Run:
  blender --background --factory-startup --python tools/build_kit.py
"""

import bpy
import math
import os
from mathutils import Vector

PROJECT = r"C:\Users\Vincek\Desktop\Safe\Chipfall"
OUT = os.path.join(PROJECT, "assets", "models")
PREVIEW = os.path.join(PROJECT, "_captures", "kit_preview.png")

os.makedirs(OUT, exist_ok=True)
os.makedirs(os.path.dirname(PREVIEW), exist_ok=True)

bpy.ops.wm.read_factory_settings(use_empty=True)

MATS = {}


def M(name, color, metallic=0.0, roughness=0.5, emit=None, emit_strength=0.0):
    if name in MATS:
        return MATS[name]
    m = bpy.data.materials.new(name)
    m.use_nodes = True
    b = m.node_tree.nodes["Principled BSDF"]
    b.inputs["Base Color"].default_value = (*color, 1.0)
    b.inputs["Metallic"].default_value = metallic
    b.inputs["Roughness"].default_value = roughness
    if emit is not None:
        b.inputs["Emission Color"].default_value = (*emit, 1.0)
        b.inputs["Emission Strength"].default_value = emit_strength
    MATS[name] = m
    return m


GOLD = M("gold", (0.85, 0.60, 0.16), 1.0, 0.20)
WOOD_DARK = M("wood_dark", (0.13, 0.06, 0.03), 0.05, 0.45)
WOOD_LIGHT = M("wood_light", (0.30, 0.15, 0.07), 0.05, 0.38)
FELT_GREEN = M("felt_green", (0.02, 0.20, 0.09), 0.0, 0.95)
FELT_RED = M("felt_red", (0.28, 0.02, 0.04), 0.0, 0.95)
CHROME = M("chrome", (0.62, 0.64, 0.68), 1.0, 0.16)
BLACK = M("black_gloss", (0.015, 0.015, 0.02), 0.2, 0.18)
MARBLE = M("marble", (0.55, 0.50, 0.45), 0.05, 0.35)
VELVET = M("velvet", (0.24, 0.02, 0.04), 0.0, 0.85)
SCREEN_CYAN = M("screen_cyan", (0.05, 0.3, 0.35), 0.0, 0.3, (0.15, 0.85, 1.0), 6.0)
SCREEN_GOLD = M("screen_gold", (0.4, 0.25, 0.05), 0.0, 0.3, (1.0, 0.7, 0.2), 5.0)
RED_GLOW = M("red_glow", (0.3, 0.02, 0.02), 0.0, 0.3, (1.0, 0.12, 0.08), 4.0)


def _select(objs):
    bpy.ops.object.select_all(action='DESELECT')
    for o in objs:
        o.select_set(True)
    bpy.context.view_layer.objects.active = objs[0]


def _apply_scale(ob):
    _select([ob])
    bpy.ops.object.transform_apply(location=False, rotation=False, scale=True)


def _bevel(ob, width, segments=2):
    m = ob.modifiers.new("bev", 'BEVEL')
    m.width = width
    m.segments = segments
    m.limit_method = 'ANGLE'
    m.angle_limit = math.radians(35)
    _select([ob])
    bpy.ops.object.modifier_apply(modifier=m.name)


def box(size, loc, mat, bevel=0.0, rot=(0, 0, 0)):
    bpy.ops.mesh.primitive_cube_add(size=1, location=loc, rotation=rot)
    ob = bpy.context.active_object
    ob.scale = size
    _apply_scale(ob)
    ob.data.materials.append(mat)
    if bevel > 0:
        _bevel(ob, bevel)
    return ob


def cyl(radius, depth, loc, mat, rot=(0, 0, 0), verts=32):
    bpy.ops.mesh.primitive_cylinder_add(vertices=verts, radius=radius, depth=depth,
                                        location=loc, rotation=rot)
    ob = bpy.context.active_object
    ob.data.materials.append(mat)
    return ob


def torus(major, minor, loc, mat, rot=(0, 0, 0), scale=(1, 1, 1)):
    bpy.ops.mesh.primitive_torus_add(major_radius=major, minor_radius=minor,
                                     major_segments=48, minor_segments=12,
                                     location=loc, rotation=rot)
    ob = bpy.context.active_object
    ob.scale = scale
    _apply_scale(ob)
    ob.data.materials.append(mat)
    return ob


def ball(radius, loc, mat):
    bpy.ops.mesh.primitive_uv_sphere_add(radius=radius, segments=24, ring_count=12, location=loc)
    ob = bpy.context.active_object
    ob.data.materials.append(mat)
    return ob


def join(objs, name):
    _select(objs)
    bpy.ops.object.join()
    ob = bpy.context.active_object
    ob.name = name
    try:
        bpy.ops.object.shade_auto_smooth(angle=math.radians(30))
    except Exception:
        pass
    return ob


def new_prop():
    return []


# ---------------------------------------------------------------- props ----

def slot_machine():
    o = []
    # base cabinet
    o.append(box((0.92, 0.72, 0.95), (0, 0, 0.475), WOOD_DARK, 0.02))
    # mid cabinet
    o.append(box((0.92, 0.55, 0.58), (0, 0.06, 1.22), BLACK, 0.02))
    # top cap
    o.append(box((0.94, 0.44, 0.10), (0, 0.06, 1.75), BLACK, 0.02))
    # reels (protrude slightly through the bezel)
    for x in (-0.19, 0.0, 0.19):
        o.append(cyl(0.10, 0.13, (x, -0.16, 1.22), GOLD, rot=(0, math.radians(90), 0), verts=24))
    # reel bezel frame
    o.append(box((0.70, 0.05, 0.05), (0, -0.28, 1.37), GOLD, 0.0))
    o.append(box((0.70, 0.05, 0.05), (0, -0.28, 1.07), GOLD, 0.0))
    o.append(box((0.05, 0.05, 0.35), (-0.325, -0.28, 1.22), GOLD, 0.0))
    o.append(box((0.05, 0.05, 0.35), (0.325, -0.28, 1.22), GOLD, 0.0))
    # angled marquee
    o.append(box((0.76, 0.05, 0.26), (0, -0.20, 1.66), SCREEN_GOLD, 0.01, rot=(math.radians(-16), 0, 0)))
    # button panel
    o.append(box((0.62, 0.06, 0.14), (0, -0.37, 0.97), BLACK, 0.01))
    for x in (-0.20, -0.07, 0.07, 0.20):
        o.append(cyl(0.035, 0.05, (x, -0.41, 0.97), RED_GLOW, rot=(math.radians(90), 0, 0), verts=16))
    # coin tray
    o.append(box((0.56, 0.20, 0.12), (0, -0.34, 0.42), CHROME, 0.01))
    # gold trim
    o.append(box((0.94, 0.06, 0.03), (0, -0.34, 0.90), GOLD, 0.0))
    o.append(box((0.03, 0.54, 0.92), (-0.46, 0.0, 0.47), GOLD, 0.0))
    o.append(box((0.03, 0.54, 0.92), (0.46, 0.0, 0.47), GOLD, 0.0))
    # lever
    o.append(cyl(0.022, 0.42, (0.54, 0.06, 1.18), CHROME, rot=(0, math.radians(12), 0), verts=12))
    o.append(ball(0.05, (0.59, 0.06, 1.40), RED_GLOW))
    return join(o, "slot_machine")


def roulette_table():
    o = []
    o.append(box((0.55, 0.75, 0.55), (0, 0, 0.28), WOOD_DARK, 0.02))
    o.append(box((0.85, 1.10, 0.10), (0, 0, 0.62), WOOD_LIGHT, 0.02))
    top = cyl(0.62, 0.12, (0, 0, 0.75), WOOD_LIGHT)
    top.scale = (1.0, 1.55, 1.0)
    _apply_scale(top)
    o.append(top)
    felt = cyl(0.56, 0.03, (0, 0, 0.815), FELT_GREEN)
    felt.scale = (1.0, 1.55, 1.0)
    _apply_scale(felt)
    o.append(felt)
    o.append(torus(0.61, 0.045, (0, 0, 0.78), GOLD, scale=(1.0, 1.55, 1.0)))
    # wheel
    o.append(cyl(0.30, 0.10, (0, -0.52, 0.86), WOOD_DARK))
    o.append(cyl(0.26, 0.04, (0, -0.52, 0.92), BLACK))
    o.append(cyl(0.06, 0.06, (0, -0.52, 0.96), GOLD))
    for k in range(6):
        a = k * math.pi / 3
        o.append(box((0.02, 0.22, 0.02), (0.11 * math.cos(a), -0.52 + 0.11 * math.sin(a), 0.94),
                     GOLD, 0.0, rot=(0, 0, a)))
    # chip stacks on the felt
    for i, (cx, cy) in enumerate(((-0.30, 0.45), (-0.18, 0.45), (0.18, 0.45), (0.30, 0.45))):
        color = FELT_RED if i % 2 == 0 else GOLD
        for s in range(4):
            o.append(cyl(0.05, 0.022, (cx, cy, 0.85 + s * 0.024), color, verts=16))
    return join(o, "roulette_table")


def card_table():
    o = []
    o.append(box((0.50, 0.50, 0.78), (0, 0, 0.39), WOOD_DARK, 0.02))
    o.append(cyl(0.95, 0.10, (0, 0, 0.83), WOOD_LIGHT))
    o.append(cyl(0.88, 0.03, (0, 0, 0.895), FELT_GREEN))
    o.append(torus(0.94, 0.045, (0, 0, 0.86), GOLD))
    # card shoe + dealer chip tray
    o.append(box((0.22, 0.30, 0.10), (0.0, -0.62, 0.95), BLACK, 0.01))
    o.append(box((0.55, 0.14, 0.07), (0.0, 0.62, 0.95), GOLD, 0.01))
    for i, x in enumerate((-0.22, -0.11, 0.0, 0.11, 0.22)):
        o.append(cyl(0.045, 0.05, (x, 0.62, 0.99), FELT_RED if i % 2 else GOLD, verts=12))
    return join(o, "card_table")


def bar_counter():
    o = []
    o.append(box((7.0, 0.90, 1.02), (0, 0, 0.51), WOOD_DARK, 0.02))
    o.append(box((7.2, 1.15, 0.09), (0, 0, 1.06), WOOD_LIGHT, 0.02))
    o.append(box((7.0, 0.03, 0.10), (0, -0.46, 0.60), GOLD, 0.0))
    o.append(box((7.0, 0.03, 0.10), (0, -0.46, 0.95), GOLD, 0.0))
    o.append(cyl(0.03, 7.0, (0, -0.60, 0.22), GOLD, rot=(0, math.radians(90), 0), verts=12))
    # back shelf
    o.append(box((7.0, 0.35, 2.10), (0, 0.85, 1.05), WOOD_DARK, 0.02))
    o.append(box((7.05, 0.40, 0.06), (0, 0.85, 2.12), GOLD, 0.0))
    for layer in (1.36, 1.76):
        o.append(box((6.9, 0.32, 0.04), (0, 0.80, layer), WOOD_LIGHT, 0.0))
    # bottles standing on the shelves
    shelf_bottles = [
        (1.36, [(-2.8, 0.09, 0.42), (-2.1, 0.07, 0.34), (-1.2, 0.10, 0.46), (0.4, 0.08, 0.38), (1.9, 0.09, 0.44)]),
        (1.76, [(-2.4, 0.07, 0.30), (-0.9, 0.08, 0.36), (0.9, 0.07, 0.32), (2.4, 0.09, 0.40)]),
    ]
    for layer, items in shelf_bottles:
        for bx, r, h in items:
            o.append(cyl(r, h, (bx, 0.72, layer + h * 0.5), CHROME, verts=14))
            o.append(cyl(r * 0.45, 0.09, (bx, 0.72, layer + h + 0.045), CHROME, verts=12))
    return join(o, "bar_counter")


def bar_stool():
    o = []
    o.append(cyl(0.26, 0.05, (0, 0, 0.03), CHROME))
    o.append(cyl(0.045, 0.74, (0, 0, 0.40), CHROME, verts=16))
    o.append(cyl(0.22, 0.10, (0, 0, 0.80), VELVET))
    o.append(torus(0.20, 0.02, (0, 0, 0.85), GOLD))
    return join(o, "bar_stool")


def chandelier():
    o = []
    o.append(cyl(0.04, 0.90, (0, 0, 0.45), GOLD, verts=12))
    o.append(torus(0.70, 0.045, (0, 0, 0.0), GOLD))
    o.append(torus(0.40, 0.035, (0, 0, 0.22), GOLD))
    for k in range(8):
        a = k * math.tau / 8
        x = 0.70 * math.cos(a)
        y = 0.70 * math.sin(a)
        o.append(cyl(0.018, 0.34, (0.5 * math.cos(a), 0.5 * math.sin(a), 0.12),
                     GOLD, rot=(0, math.radians(58), a), verts=8))
        o.append(ball(0.065, (x, y, 0.10), SCREEN_GOLD))
        for d in range(3):
            o.append(cyl(0.02, 0.14, (x, y, -0.10 - d * 0.10), CHROME, verts=6))
    return join(o, "chandelier")


def elevator_doors():
    o = []
    o.append(box((2.70, 0.22, 2.95), (0, 0, 1.475), GOLD, 0.02))
    o.append(box((1.10, 0.10, 2.55), (-0.57, -0.10, 1.28), CHROME, 0.01))
    o.append(box((1.10, 0.10, 2.55), (0.57, -0.10, 1.28), CHROME, 0.01))
    o.append(box((0.10, 0.12, 2.55), (0, -0.12, 1.28), GOLD, 0.0))
    o.append(box((0.66, 0.10, 0.26), (0, -0.16, 2.78), BLACK, 0.01))
    o.append(box((0.50, 0.04, 0.13), (0, -0.20, 2.78), SCREEN_CYAN, 0.0))
    o.append(cyl(0.045, 0.05, (0.95, -0.20, 1.30), RED_GLOW, rot=(math.radians(90), 0, 0), verts=12))
    return join(o, "elevator_doors")


def pillar():
    o = []
    o.append(box((1.10, 1.10, 0.34), (0, 0, 0.17), MARBLE, 0.02))
    o.append(cyl(0.42, 4.90, (0, 0, 2.75), MARBLE, verts=40))
    o.append(box((1.10, 1.10, 0.30), (0, 0, 5.35), MARBLE, 0.02))
    o.append(torus(0.44, 0.035, (0, 0, 0.40), GOLD))
    o.append(torus(0.44, 0.035, (0, 0, 5.10), GOLD))
    return join(o, "pillar")


BUILDERS = [
    ("slot_machine", slot_machine),
    ("roulette_table", roulette_table),
    ("card_table", card_table),
    ("bar_counter", bar_counter),
    ("bar_stool", bar_stool),
    ("chandelier", chandelier),
    ("elevator_doors", elevator_doors),
    ("pillar", pillar),
]


props = {}
for name, fn in BUILDERS:
    ob = fn()
    props[name] = ob
    _select([ob])
    path = os.path.join(OUT, name + ".glb")
    bpy.ops.export_scene.gltf(filepath=path, export_format='GLB',
                              use_selection=True, export_apply=True)
    print("EXPORTED", name, os.path.getsize(path))

# --------------------------------------------------------------- preview ----

layout = {
    "slot_machine": (-6.2, -1.5, 0),
    "roulette_table": (-2.6, -2.6, 0),
    "card_table": (1.4, -2.4, 0),
    "bar_counter": (-1.0, 2.6, 0),
    "bar_stool": (-4.6, 2.2, 0),
    "elevator_doors": (5.6, 1.6, 0),
    "pillar": (-7.6, 2.4, 0),
    "chandelier": (1.2, 1.2, 4.2),
}
for name, offset in layout.items():
    for ob in [props[name]]:
        ob.location = Vector(offset)

# second slot machine row
extra = props["slot_machine"].copy()
bpy.ops.object.select_all(action='DESELECT')
src = props["slot_machine"]
dup = src.copy()
dup.data = src.data.copy()
bpy.context.collection.objects.link(dup)
dup.location = Vector((-4.9, -1.5, 0))
props["slot_machine_2"] = dup

# floor
bpy.ops.mesh.primitive_plane_add(size=40, location=(0, 0, 0))
floor = bpy.context.active_object
floor.data.materials.append(M("preview_floor", (0.10, 0.08, 0.09), 0.0, 0.7))

# lights
def area(loc, energy, size):
    bpy.ops.object.light_add(type='AREA', location=loc)
    l = bpy.context.active_object
    l.data.energy = energy
    l.data.size = size
    return l

area((6, -8, 9), 3000, 8)
area((-8, -3, 6), 1400, 7)
area((0, 8, 7), 1800, 8)

world = bpy.data.worlds.new("PreviewWorld")
world.use_nodes = True
world.node_tree.nodes["Background"].inputs[0].default_value = (0.07, 0.06, 0.08, 1.0)
world.node_tree.nodes["Background"].inputs[1].default_value = 1.0
bpy.context.scene.world = world

cam_data = bpy.data.cameras.new("PreviewCam")
cam = bpy.data.objects.new("PreviewCam", cam_data)
bpy.context.collection.objects.link(cam)
cam.location = (0.0, -19.0, 8.6)
cam.data.lens = 46
target = bpy.data.objects.new("PreviewTarget", None)
bpy.context.collection.objects.link(target)
target.location = (0, 0, 1.6)
con = cam.constraints.new('TRACK_TO')
con.target = target
con.track_axis = 'TRACK_NEGATIVE_Z'
con.up_axis = 'UP_Y'
bpy.context.scene.camera = cam

scene = bpy.context.scene
scene.render.engine = 'CYCLES'
scene.cycles.device = 'CPU'
scene.cycles.samples = 64
scene.cycles.use_denoising = True
scene.render.resolution_x = 1280
scene.render.resolution_y = 720
scene.render.filepath = PREVIEW
bpy.ops.render.render(write_still=True)
print("PREVIEW_DONE", PREVIEW)

# close-up of the hero prop
cam.location = (-3.2, -5.2, 2.1)
cam.data.lens = 62
target.location = (-6.2, -1.5, 1.0)
scene.render.filepath = os.path.join(os.path.dirname(PREVIEW), "kit_slot.png")
bpy.ops.render.render(write_still=True)
print("SLOT_PREVIEW_DONE")
