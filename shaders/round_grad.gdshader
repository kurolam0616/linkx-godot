shader_type canvas_item;
render_mode blend_mix, unshaded;

uniform vec4 c0 : source_color = vec4(0.2, 0.5, 0.8, 1.0);
uniform vec4 c1 : source_color = vec4(0.3, 0.7, 0.9, 1.0);
uniform vec4 border_color : source_color = vec4(1.0, 1.0, 1.0, 0.0);
uniform float border_w = 0.0;
uniform float radius = 12.0;
uniform vec2 bsize = vec2(100.0, 50.0);
uniform float brightness = 0.0;

void fragment() {
	vec2 p = UV * bsize;
	vec2 half_size = bsize * 0.5;
	vec2 q = abs(p - half_size) - (half_size - vec2(radius));
	float d = length(max(q, vec2(0.0))) + min(max(q.x, q.y), 0.0) - radius;
	float cov = clamp(0.5 - d, 0.0, 1.0);
	float t = clamp(p.x / max(bsize.x, 1.0) * 0.45 + p.y / max(bsize.y, 1.0) * 0.55, 0.0, 1.0);
	vec3 col = mix(c0.rgb, c1.rgb, t) + vec3(brightness);
	if (border_w > 0.0) {
		float inner = clamp(0.5 - (d + border_w), 0.0, 1.0);
		col = mix(border_color.rgb, col, inner);
	}
	COLOR = vec4(col, cov * c0.a);
}
