shader_type canvas_item;
render_mode unshaded;

uniform vec4 ink : source_color;

void fragment() {
	COLOR = vec4(ink.rgb, texture(TEXTURE, UV).a * ink.a);
}
