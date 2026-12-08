shader_type spatial;
// Minecraft-style selection box: each face of the box keeps only its border,
// so the 12 edges read as a single wireframe. One instance, only on the chip
// currently under the crosshair.
render_mode unshaded, cull_disabled, depth_test_disabled;

uniform vec3 line_color : source_color = vec3(1.0, 0.9, 0.5);
uniform float thickness = 0.055;

void fragment() {
    float edge = min(min(UV.x, 1.0 - UV.x), min(UV.y, 1.0 - UV.y));
    if (edge > thickness) {
        discard;
    }
    ALBEDO = line_color;
}
