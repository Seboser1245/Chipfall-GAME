"""Build the real casino props from the supplied assets:

  slot_machine.glb            -> slot_a.glb   (embedded textures)
  Slot_Machine_01 - Copy.fbx  -> slot_b.glb   (textures from the pack)
  Slot_Machine_02.fbx         -> slot_c.glb   (textures from the pack)
  roulette model.dae          -> roulette_table.glb (PBR textures)

Run:
  blender --background --factory-startup --python tools/build_real_kit.py
"""

import bpy
import os
import math
import mathutils

DL = r"C:\Users\Vincek\Downloads"
PACK = os.path.join(DL, "Casino_Free_fbx", "Casino_Free_fbx")
TEX = os.path.join(PACK, "textures")
ASSETS = r"C:\Users\Vincek\Desktop\Safe\Chipfall\assets\models"
PREV = r"C:\Users\Vincek\Desktop\Safe\Chipfall\_captures"
ROULETTE_RAW = os.path.join(PREV, "roulette_raw.glb")
ROULETTE_TEX = os.path.join(DL, "roulette-table-2", "textures")

os.makedirs(ASSETS, exist_ok=True)
os.makedirs(PREV, exist_ok=True)


def reset():
    bpy.ops.wm.read_factory_settings(use_empty=True)


def meshes():
    return [o for o in bpy.context.scene.objects if o.type == 'MESH']


def join_all(name):
    objs = meshes()
    bpy.ops.object.select_all(action='DESELECT')
    for o in objs:
        o.select_set(True)
    bpy.context.view_layer.objects.active = objs[0]
    bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)
    if len(objs) > 1:
        bpy.ops.object.join()
    ob = bpy.context.active_object
    ob.name = name
    return ob


def fix_textures():
    fixed = 0
    for img in bpy.data.images:
        if img.source != 'FILE' or not img.filepath:
            continue
        path = bpy.path.abspath(img.filepath)
        if os.path.exists(path):
            continue
        cand = os.path.join(TEX, os.path.basename(img.filepath))
        if os.path.exists(cand):
            img.filepath = cand
            img.reload()
            fixed += 1
    print("TEXTURES_FIXED", fixed)


def bbox(ob):
    mn = mathutils.Vector((1e9, 1e9, 1e9))
    mx = mathutils.Vector((-1e9, -1e9, -1e9))
    for c in ob.bound_box:
        w = ob.matrix_world @ mathutils.Vector(c)
        mn = mathutils.Vector((min(mn[i], w[i]) for i in range(3)))
        mx = mathutils.Vector((max(mx[i], w[i]) for i in range(3)))
    return mn, mx


def normalize(ob, target, axis):
    """Scale so `axis` measures `target` metres, centre X/Y, sit on Z=0."""
    bpy.context.view_layer.update()
    mn, mx = bbox(ob)
    size = mx - mn
    s = target / max(size[axis], 0.0001)
    ob.scale = (s, s, s)
    bpy.ops.object.transform_apply(scale=True)

    mn, mx = bbox(ob)
    c = (mn + mx) * 0.5
    ob.location.x -= c.x
    ob.location.y -= c.y
    ob.location.z -= mn.z
    bpy.ops.object.transform_apply(location=True)
    mn, mx = bbox(ob)
    print("NORMALISED", ob.name, "size", tuple(round(v, 3) for v in (mx - mn)))


def export(ob, name):
    bpy.ops.object.select_all(action='DESELECT')
    ob.select_set(True)
    bpy.context.view_layer.objects.active = ob
    path = os.path.join(ASSETS, name + ".glb")
    bpy.ops.export_scene.gltf(filepath=path, export_format='GLB',
                              use_selection=True, export_apply=True)
    print("EXPORTED", name, os.path.getsize(path))


# ---------------------------------------------------------------- preview ---

def preview(ob, name, cam_dist=None):
    world = bpy.data.worlds.new("W")
    world.use_nodes = True
    world.node_tree.nodes["Background"].inputs[0].default_value = (0.06, 0.055, 0.07, 1.0)
    bpy.context.scene.world = world

    mn, mx = bbox(ob)
    size = mx - mn
    radius = max(size.x, size.y, size.z) * 0.5
    h = size.z

    def area(loc, energy, size_):
        bpy.ops.object.light_add(type='AREA', location=loc)
        l = bpy.context.active_object
        l.data.energy = energy
        l.data.size = size_

    area((radius * 2.0, -radius * 2.4, h + radius * 1.6), 500 * radius * radius + 200, radius * 1.6)
    area((-radius * 2.2, -radius * 1.4, h * 0.9), 260 * radius * radius + 120, radius * 1.4)
    area((0.0, radius * 2.4, h + radius), 300 * radius * radius + 140, radius * 1.4)

    bpy.ops.mesh.primitive_plane_add(size=radius * 24, location=(0, 0, -0.002))
    floor = bpy.context.active_object
    fm = bpy.data.materials.new("floor")
    fm.use_nodes = True
    fm.node_tree.nodes["Principled BSDF"].inputs["Base Color"].default_value = (0.10, 0.09, 0.10, 1)
    fm.node_tree.nodes["Principled BSDF"].inputs["Roughness"].default_value = 0.85
    floor.data.materials.append(fm)

    cam_data = bpy.data.cameras.new("Cam")
    cam = bpy.data.objects.new("Cam", cam_data)
    bpy.context.collection.objects.link(cam)
    d = cam_dist if cam_dist else radius * 3.6
    cam.location = (d * 0.72, -d * 1.05, h + radius * 1.15)
    cam.data.lens = 55
    target = bpy.data.objects.new("T", None)
    bpy.context.collection.objects.link(target)
    target.location = (0, 0, h * 0.45)
    con = cam.constraints.new('TRACK_TO')
    con.target = target
    con.track_axis = 'TRACK_NEGATIVE_Z'
    con.up_axis = 'UP_Y'
    bpy.context.scene.camera = cam

    scene = bpy.context.scene
    scene.render.engine = 'CYCLES'
    scene.cycles.device = 'CPU'
    scene.cycles.samples = 48
    scene.cycles.use_denoising = True
    scene.render.resolution_x = 800
    scene.render.resolution_y = 640
    scene.render.filepath = os.path.join(PREV, "real_" + name + ".png")
    bpy.ops.render.render(write_still=True)
    print("PREVIEW", name)


# ------------------------------------------------------------------ slots ---

def build_slot_glb():
    reset()
    bpy.ops.import_scene.gltf(filepath=os.path.join(DL, "slot_machine.glb"))
    ob = join_all("slot_a")
    fix_textures()
    normalize(ob, 1.75, 2)
    export(ob, "slot_a")
    preview(ob, "slot_a")


def build_slot_fbx(path, name):
    reset()
    bpy.ops.import_scene.fbx(filepath=path)
    ob = join_all(name)
    fix_textures()
    normalize(ob, 1.75, 2)
    export(ob, name)
    preview(ob, name)


# --------------------------------------------------------------- roulette ---

def load_img(path, non_color=False):
    img = bpy.data.images.load(path)
    if non_color:
        img.colorspace_settings.name = 'Non-Color'
    return img


def roulette_material():
    m = bpy.data.materials.new("roulette_pbr")
    m.use_nodes = True
    nt = m.node_tree
    nodes, links = nt.nodes, nt.links
    bsdf = nodes["Principled BSDF"]
    bsdf.inputs["Metallic"].default_value = 0.0
    bsdf.inputs["Roughness"].default_value = 0.45

    albedo = load_img(os.path.join(ROULETTE_TEX, "lambert1_albedo.jpeg"))
    t = nodes.new("ShaderNodeTexImage")
    t.image = albedo
    t.location = (-700, 320)
    links.new(t.outputs["Color"], bsdf.inputs["Base Color"])

    rough = load_img(os.path.join(ROULETTE_TEX, "lambert1_roughness.jpeg"), True)
    tr = nodes.new("ShaderNodeTexImage")
    tr.image = rough
    tr.location = (-700, 20)
    links.new(tr.outputs["Color"], bsdf.inputs["Roughness"])

    nrm = load_img(os.path.join(ROULETTE_TEX, "lambert1_normal.png"), True)
    tn = nodes.new("ShaderNodeTexImage")
    tn.image = nrm
    tn.location = (-700, -280)
    nm = nodes.new("ShaderNodeNormalMap")
    nm.location = (-380, -280)
    links.new(tn.outputs["Color"], nm.inputs["Color"])
    links.new(nm.outputs["Normal"], bsdf.inputs["Normal"])
    return m


def build_roulette():
    reset()
    bpy.ops.import_scene.gltf(filepath=ROULETTE_RAW)
    ob = join_all("roulette_table")

    mn, mx = bbox(ob)
    size = mx - mn
    print("ROULETTE_RAW_SIZE", tuple(round(v, 2) for v in size))

    # Collada was Y-up: lift the model so its height runs along Z.
    if size.y < size.z:
        ob.rotation_euler.x = math.radians(90)
        bpy.ops.object.transform_apply(rotation=True)

    # longest horizontal axis = table length
    mn, mx = bbox(ob)
    size = mx - mn
    long_axis = 0 if size.x >= size.y else 1
    normalize(ob, 2.4, long_axis)

    ob.data.materials.clear()
    ob.data.materials.append(roulette_material())

    export(ob, "roulette_table")
    preview(ob, "roulette_table")


build_slot_glb()
build_slot_fbx(os.path.join(PACK, "Casino_Free_Assets_fbx", "Slot_Machine_01 - Copy.fbx"), "slot_b")
build_slot_fbx(os.path.join(PACK, "Casino_Free_Assets_fbx", "Slot_Machine_02.fbx"), "slot_c")
build_roulette()
print("REAL_KIT_DONE")
