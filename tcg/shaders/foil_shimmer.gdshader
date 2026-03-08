shader_type canvas_item;

uniform float shimmer_offset : hint_range(0.0, 10.0) = 0.0;
uniform float shimmer_speed : hint_range(0.0, 5.0) = 1.0;
uniform float shimmer_width : hint_range(0.1, 2.0) = 0.5;
uniform vec4 shimmer_color1 : source_color = vec4(1.0, 0.8, 0.9, 0.6);
uniform vec4 shimmer_color2 : source_color = vec4(0.8, 0.9, 1.0, 0.6);
uniform vec4 shimmer_color3 : source_color = vec4(0.9, 1.0, 0.8, 0.6);

void fragment() {
	vec2 uv = UV;
	
	// Create diagonal shimmer pattern
	float diagonal = (uv.x + uv.y) * 2.0;
	float shimmer = diagonal + shimmer_offset * shimmer_speed;
	
	// Create multiple shimmer bands
	float band1 = sin(shimmer * 3.0) * 0.5 + 0.5;
	float band2 = sin(shimmer * 5.0 + 1.0) * 0.5 + 0.5;
	float band3 = sin(shimmer * 7.0 + 2.0) * 0.5 + 0.5;
	
	// Smooth bands
	band1 = smoothstep(0.3, 0.7, band1);
	band2 = smoothstep(0.3, 0.7, band2);
	band3 = smoothstep(0.3, 0.7, band3);
	
	// Combine colors
	vec4 shimmer_col = shimmer_color1 * band1 + shimmer_color2 * band2 + shimmer_color3 * band3;
	
	// Add sparkle effect
	float sparkle = fract(sin(dot(uv * 100.0, vec2(12.9898, 78.233))) * 43758.5453);
	sparkle = step(0.98, sparkle) * sin(shimmer_offset * 10.0) * 0.5 + 0.5;
	
	COLOR = vec4(shimmer_col.rgb + vec3(sparkle * 0.5), shimmer_col.a);
}
