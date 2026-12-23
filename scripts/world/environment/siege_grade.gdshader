shader_type canvas_item;
render_mode unshaded;

// Color and light the existing art, not a downsample or a replacement sprite.
uniform vec4 source_mid : source_color = vec4(0.62, 0.61, 0.45, 1.0);
uniform vec4 palette_mid : source_color = vec4(0.58, 0.55, 0.35, 1.0);
uniform vec2 extent = vec2(1024.0, 480.0);
uniform bool fortress = false;
varying vec2 art_position;

void vertex() {
	art_position = VERTEX;
}

void fragment() {
	vec4 original = COLOR;
	vec2 pixel = floor(art_position);
	if (fortress) {
		// Existing mortar, stones, roofs, windows and banners retain their
		// original hues and alpha. A cool shadow and warmly lit top add depth.
		float y = clamp(pixel.y / max(extent.y, 1.0), 0.0, 1.0);
		float value = dot(original.rgb, vec3(0.299, 0.587, 0.114));
		vec3 cool = original.rgb * vec3(0.87, 0.98, 1.14);
		vec3 warm = original.rgb * vec3(1.17, 1.10, 0.94);
		vec3 color = mix(cool, warm, clamp(value + (1.0-y)*0.38, 0.0, 1.0));
		color = clamp((color - vec3(0.40)) * 1.16 + vec3(0.40), 0.0, 1.0);
		COLOR = vec4(color, original.a);
	} else {
		// Center-lit arena with pixel-stepped side falloff. Preserve the
		// texture's original local differences: pebbles, grass, cracks, snow.
		float raster_scale = 1.0 / (SCREEN_PIXEL_SIZE.x * max(extent.x,1.0));
		vec2 display_pixel = floor(art_position*raster_scale);
		vec2 p = clamp(floor(display_pixel/4.0)*4.0 / max(extent*raster_scale,vec2(1.0)),vec2(0.0),vec2(1.0));
		float radial = length((p - vec2(0.50,0.56))*vec2(1.65,0.86));
		float focus_light = 1.0 - smoothstep(0.12,0.88,radial);
		float warm_base = smoothstep(0.75,1.0,p.y);
		// Ordered two-by-two transitions are based on the source pixel grid,
		// not a screen-wide blur; the original atlas still uses nearest.
		vec2 pattern = mod(floor(FRAGCOORD.xy),2.0);
		float dither = (pattern.x*2.0 + pattern.y)*0.25;
		float stepped = floor(clamp(focus_light,0.0,1.0)*10.0+dither)/10.0;
		vec3 detail = (original.rgb-source_mid.rgb)*1.23;
		vec3 color = clamp(palette_mid.rgb+detail,0.0,1.0);
		vec3 shaded = color*vec3(0.73,0.84,0.98);
		vec3 lit = color*vec3(1.13,1.10,1.00);
		vec3 result = mix(shaded,lit,stepped);
		result += vec3(0.045,0.025,0.005)*warm_base;
		COLOR = vec4(clamp(result,0.0,1.0),original.a);
	}
}
