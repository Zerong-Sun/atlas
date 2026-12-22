shader_type canvas_item;

// Keep the image UV separate from the brush mask. A covered landscape can
// sample a crop of its atlas and still feather all four physical edges.
uniform vec2 bounds = vec2(1.0);
uniform vec2 offset = vec2(0.0);
uniform sampler2D ground : source_color, filter_linear;
uniform int layer = 0; // scene, working surface, portrait
varying vec2 page;

void vertex() {
	page = (VERTEX - offset) / max(bounds, vec2(1.0));
}

void fragment() {
	vec2 p = page * 2.0 - 1.0;
	vec2 d = abs(p);
	float fiber = texture(ground, .08 + .84*fract(page * 3.1)).r - 0.95;
	float rag = 0.022 * sin(55.0*p.y + sin(17.0*p.x)) + 0.016 * sin(34.0*p.x + 27.0*p.y);
	float edge = max(d.x,d.y) + rag + fiber*.12;
	if (layer == 1) {
		vec3 paper = texture(ground, .06 + .88*page).rgb;
		// Retain the scene on the edges, with a light pool under play pieces.
		float wash = .24 + .40 * smoothstep(.60, 1.04, max(d.x, d.y));
		wash *= 1.0 - .46*smoothstep(.47,.9,d.y)*(1.0-smoothstep(.56,.89,d.x));
		vec3 paint = mix(paper * vec3(1.0,.963,.886), COLOR.rgb, wash);
		COLOR = vec4(paint, 1.0-smoothstep(.88,1.0,edge));
	} else if (layer == 2) {
		// The unpainted margins of the scanned portrait are warm, pale paper.
		float pigment = 1.0-smoothstep(.56, .83, min(COLOR.r, min(COLOR.g,COLOR.b)));
		float core = 1.0-smoothstep(.35,.73,length(p * vec2(1.26,.73)));
		COLOR.a *= max(core,pigment) * (1.0-smoothstep(.87,1.0,edge));
	} else {
		COLOR.a *= 1.0-smoothstep(.68,1.0,edge + .12*dot(d,d.yx));
	}
}
