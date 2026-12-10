class_name TownPortal
extends Node2D
## O portal: um vortice de energia que gira. Azul vai para a vila; verde e a saida das DGs.
## A arte vem do ChatGPT (ferramentas/recortar_vortice.py).

const SIZE := Vector2(40.0, 54.0)       # em pixels do mundo
const LIFT := 28.0                      # altura do centro

const SHADER := """
shader_type canvas_item;
render_mode unshaded;

uniform bool green = false;

// O desenho girado em torno do meio do oval; a borda ondula um pouco.
vec4 turned(sampler2D art, vec2 p, float angle) {
	float s = sin(angle);
	float c = cos(angle);
	vec2 q = mat2(vec2(c, s), vec2(-s, c)) * p;
	vec2 uv = q * 0.5 + 0.5;
	float inside = step(0.0, uv.x) * step(uv.x, 1.0) * step(0.0, uv.y) * step(uv.y, 1.0);
	return texture(art, uv) * inside;
}

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float r = length(p);
	float wave = sin(r * 9.0 - TIME * 3.2) * 0.14 * smoothstep(0.05, 0.6, r);
	vec4 body = turned(TEXTURE, p, TIME * 1.1 + wave);
	// uma segunda camada, menor e mais rapida, da profundidade ao miolo
	vec4 core = turned(TEXTURE, p * 1.7, TIME * 2.3 - wave);
	vec3 color = body.rgb + core.rgb * core.a * 0.35 * (1.0 - smoothstep(0.2, 0.6, r));
	color *= 1.0 + 0.08 * sin(TIME * 2.6);
	if (green) color = color.rbg;
	COLOR = vec4(color, body.a);
}
"""

var green := false                      # definir antes de entrar na cena

var _clock := 0.0
var _sparks := Node2D.new()


func _ready() -> void:
	var tone := Color(0.3, 1.0, 0.6) if green else Color(0.3, 0.6, 1.0)
	scale = Vector2(0.1, 0.1)
	create_tween().tween_property(self, "scale", Vector2.ONE, 0.35).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	var glow := Sprite2D.new()           # a luz derramada no chao
	glow.texture = Iso.spot(44, 18, Color(tone, 0.55), 10)
	glow.material = Iso.additive()
	add_child(glow)
	var swirl := Sprite2D.new()
	swirl.texture = load("res://assets/cenario/vortice.png")
	swirl.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	swirl.position = Vector2(0, -LIFT)
	swirl.scale = SIZE / swirl.texture.get_size()
	var shader := Shader.new()
	shader.code = SHADER
	var material := ShaderMaterial.new()
	material.shader = shader
	material.set_shader_parameter("green", green)
	swirl.material = material
	add_child(swirl)
	_sparks.material = Iso.additive()
	_sparks.draw.connect(func():
		for i in 10:
			var rise := fposmod(_clock * 0.4 + i * 0.1, 1.0)
			var at := Vector2(sin(i * 2.4 + _clock) * (SIZE.x * 0.45), -rise * (LIFT + SIZE.y * 0.55))
			_sparks.draw_rect(Rect2(at.round(), Vector2.ONE), Color(tone.lightened(0.5), sin(rise * PI))))
	add_child(_sparks)


func _process(delta: float) -> void:
	_clock += delta
	_sparks.queue_redraw()
