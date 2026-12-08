import bpy, os, math

print("BLENDER_VERSION", bpy.app.version_string)

bpy.ops.wm.read_factory_settings(use_empty=True)

bpy.ops.mesh.primitive_cube_add(size=1, location=(0, 0, 0.5))
cube = bpy.context.active_object

mat = bpy.data.materials.new("Gold")
mat.use_nodes = True
bsdf = mat.node_tree.nodes["Principled BSDF"]
bsdf.inputs["Base Color"].default_value = (0.85, 0.62, 0.18, 1.0)
bsdf.inputs["Metallic"].default_value = 1.0
bsdf.inputs["Roughness"].default_value = 0.3
cube.data.materials.append(mat)

bpy.ops.object.light_add(type='AREA', location=(3, -3, 4))
bpy.context.active_object.data.energy = 900
bpy.context.active_object.data.size = 5

cam_data = bpy.data.cameras.new("Cam")
cam = bpy.data.objects.new("Cam", cam_data)
bpy.context.collection.objects.link(cam)
cam.location = (4.0, -4.0, 3.2)
target = bpy.data.objects.new("Target", None)
bpy.context.collection.objects.link(target)
target.location = (0, 0, 0.5)
con = cam.constraints.new('TRACK_TO')
con.target = target
con.track_axis = 'TRACK_NEGATIVE_Z'
con.up_axis = 'UP_Y'
bpy.context.scene.camera = cam

scene = bpy.context.scene
scene.render.engine = 'CYCLES'
scene.cycles.device = 'CPU'
scene.cycles.samples = 24
scene.render.resolution_x = 640
scene.render.resolution_y = 360
scene.render.film_transparent = False
scene.world = bpy.data.worlds.new("W")
scene.world.use_nodes = True
scene.world.node_tree.nodes["Background"].inputs[0].default_value = (0.05, 0.05, 0.07, 1)

out_dir = r"C:\Users\Vincek\Desktop\Safe\Chipfall\_captures"
os.makedirs(out_dir, exist_ok=True)
scene.render.filepath = os.path.join(out_dir, "blender_test.png")
bpy.ops.render.render(write_still=True)

glb = r"C:\Users\Vincek\Desktop\Safe\Chipfall\_captures\blender_test.glb"
bpy.ops.export_scene.gltf(filepath=glb, export_format='GLB', use_selection=False)
print("SMOKE_DONE", os.path.exists(glb))
