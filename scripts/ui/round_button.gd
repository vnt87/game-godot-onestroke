@tool
class_name RoundButton
extends TextureButton
## Round wooden button with an icon, with a squish on press.

@export var icon: Texture2D:
	set(v):
		icon = v
		if is_node_ready():
			%Icon.texture = v


func _ready() -> void:
	%Icon.texture = icon
	if Engine.is_editor_hint():
		return
	button_down.connect(_squish.bind(0.9, 0.06))
	button_down.connect(func() -> void: Audio.play_sfx("click"))
	button_up.connect(_squish.bind(1.0, 0.18))


func _squish(to: float, t: float) -> void:
	offset_transform_enabled = true   # safe inside Containers
	var tw := create_tween()
	tw.tween_property(self, "offset_transform_scale", Vector2.ONE * to, t).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
