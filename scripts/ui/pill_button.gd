@tool
class_name PillButton
extends TextureButton
## Candy pill button: background art + icon + label, with a squish on press.

@export var text: String = "Button":
	set(v):
		text = v
		if is_node_ready():
			%Label.text = v
@export var icon: Texture2D:
	set(v):
		icon = v
		if is_node_ready():
			%Icon.texture = v
@export var outline_color: Color = Color(0.3, 0.2, 0.35, 0.9):
	set(v):
		outline_color = v
		if is_node_ready():
			%Label.add_theme_color_override("font_outline_color", v)


func _ready() -> void:
	%Label.text = text
	%Icon.texture = icon
	%Label.add_theme_color_override("font_outline_color", outline_color)
	if Engine.is_editor_hint():
		return
	button_down.connect(_squish.bind(0.92, 0.06))
	button_down.connect(func() -> void: Audio.play_sfx("click"))
	button_up.connect(_squish.bind(1.0, 0.18))


func _squish(to: float, t: float) -> void:
	offset_transform_enabled = true   # safe inside Containers
	var tw := create_tween()
	tw.tween_property(self, "offset_transform_scale", Vector2.ONE * to, t).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
