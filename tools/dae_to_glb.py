"""Convert the supplied roulette .dae (Collada) to .glb via trimesh/pycollada.

Blender 5.2 no longer ships a Collada importer, so this is the bridge.
"""

import os
import trimesh

DAE = r"C:\Users\Vincek\AppData\Local\Temp\opencode\roulette_model\model\model.dae"
OUT = r"C:\Users\Vincek\Desktop\Safe\Chipfall\_captures\roulette_raw.glb"

scene = trimesh.load(DAE, force='scene')
print("TYPE", type(scene).__name__)

if hasattr(scene, 'geometry'):
    print("GEOMETRIES", len(scene.geometry))
    for name, geom in scene.geometry.items():
        print("GEOM", name, "verts", len(geom.vertices), "faces", len(geom.faces))
        print("   bounds", [round(v, 3) for v in geom.bounds.ravel()])
        print("   visual", type(geom.visual).__name__)
        mat = getattr(geom.visual, 'material', None)
        if mat is not None:
            print("   material", getattr(mat, 'name', '?'),
                  "baseColor", getattr(mat, 'baseColor', None),
                  "image", getattr(mat, 'baseColorTexture', None) is not None)
else:
    print("MESH", len(scene.vertices), len(scene.faces))
    print("bounds", [round(v, 3) for v in scene.bounds.ravel()])

print("EXTENTS", [round(v, 3) for v in scene.extents])
scene.export(OUT)
print("EXPORTED", OUT, os.path.getsize(OUT))
