shader_type canvas_item;
// The painted warning ring, bent along the ellipse where the blow really counts. The painted line is one ellipse (art_centre,
// art_half, in the picture's pixels), the ground is another (half_size, in the world's pixels). Every point keeps its distance from the
// line, so the flames stay as they were painted however wide or deep the ground is.
uniform vec2 art_centre = vec2(157.3, 169.8);
uniform vec2 art_half = vec2(102.0, 37.4);
uniform vec2 half_size = vec2(230.0, 150.0);
uniform vec2 sheet = vec2(300.0, 220.0);   // half of the square this is drawn on
uniform float show_from = -100000.0;       // nothing above this height is drawn (from the middle, down)

varying vec4 tint;

void vertex() {
	tint = COLOR;
}

void fragment() {
	vec2 p = (UV - 0.5) * 2.0 * sheet;
	vec2 n = p / half_size;
	float l = length(n);
	vec4 c = vec4(0.0);
	if (l > 0.05 && p.y >= show_from) {
		vec2 u = n / l;
		vec2 on_line = u * art_half;
		vec2 at = on_line + (p - u * half_size) * (art_half.x / half_size.x);
		vec2 px = (art_centre + at) * TEXTURE_PIXEL_SIZE;
		if (dot(at, on_line) > 0.0 && px.x > 0.0 && px.y > 0.0 && px.x < 1.0 && px.y < 1.0) {
			c = textureLod(TEXTURE, px, 0.0);
		}
	}
	COLOR = c * tint;
}
