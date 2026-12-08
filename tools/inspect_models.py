"""Inspect the supplied casino models: slot_machine.glb and the roulette .dae."""

import bpy
import mathutils

SLOT = r"C:\Users\Vincek\Downloads\slot_machine.glb"
ROULETTE = r"C:\Users\Vincek\AppData\Local\Temp\opencode\roulette_model\model\model.dae"


def report(label):
    print("=== ", label)
    for o in bpy.context.scene.objects:
        if o.type != 'MESH':
            continue
        mn = mathutils.Vector((1e9, 1e9, 1e9))
        mx = mathutils.Vector((-1e9, -1e9, -1e9))
        for c in o.bound_box:
            w = o.matrix_world @ mathutils.Vector(c)
            mn = mathutils.Vector((min(mn[i], w[i]) for i in range(3)))
            mx = mathutils.Vector((max(mx[i], w[i]) for i in range(3)))
        print("OBJ", o.name, "verts", len(o.data.vertices), "tris",
              len(o.data.loop_triangles) if o.data.loop_triangles else "?",
              "polys", len(o.data.polygons))
        print("   dims", tuple(round(v, 3) for v in o.dimensions))
        print("   min", tuple(round(v, 3) for v in mn), "max", tuple(round(v, 3) for v in mx))
        for m in o.data.materials:
            if m is None:
                print("   MAT None")
                continue
            tex = []
            if m.use_nodes:
                for n in m.node_tree.nodes:
                    if n.type == 'TEX_IMAGE' and n.image:
                        tex.append(n.image.name)
            print("   MAT", m.name, "tex", tex)


bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.ops.import_scene.gltf(filepath=SLOT)
report("SLOT_MACHINE.GLB")

bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.ops.wm.collada_import(filepath=ROULETTE)
report("ROULETTE.DAE")
