class_name WinPopup
extends ColorRect
## "Purr-fect!" card: stars fly in and burst, then Next pulses to invite the tap.

signal replay_pressed
signal next_pressed

const STAR_ON := preload("res://assets/art/star_on.png")
const STAR_OFF := preload("res://assets/art/star_off.png")

@onready var card: Control = %Card
@onready var stars: Array[TextureRect] = [%Star1, %Star2, %Star3]
@onready var subtitle: Label = %Subtitle
@onready var next_button: PillButton = %Next
@onready var star_burst: CPUParticles2D = %StarBurst

var _pulse: Tween


func _ready() -> void:
	visible = false
	%Replay.pressed.connect(func() -> void: replay_pressed.emit())
	next_button.pressed.connect(func() -> void: next_pressed.emit())
	for s in stars:
		s.offset_transform_enabled = true


func show_result(n: int, level_title: String, is_last: bool) -> void:
	visible = true
	modulate.a = 0.0
	subtitle.text = "You finished every garden!" if is_last else level_title
	next_button.text = "From Start" if is_last else "Next"
	card.offset_transform_enabled = true
	card.offset_transform_scale = Vector2.ONE * 0.5
	card.offset_transform_rotation = -0.08
	for s in stars:
		s.texture = STAR_OFF
		s.offset_transform_scale = Vector2.ONE
		s.offset_transform_rotation = 0.0
		s.offset_transform_position = Vector2.ZERO
	next_button.offset_transform_enabled = true
	next_button.offset_transform_scale = Vector2.ONE
	if _pulse:
		_pulse.kill()

	var tw := create_tween()
	tw.tween_property(self, "modulate:a", 1.0, 0.2)
	tw.parallel().tween_property(card, "offset_transform_scale", Vector2.ONE, 0.5).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.parallel().tween_property(card, "offset_transform_rotation", 0.0, 0.5).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	for i in n:
		var s := stars[i]
		tw.tween_callback(_fly_in.bind(s))
		tw.tween_interval(0.28)
	tw.tween_callback(_start_pulse)


## Star swoops down from above, spinning, lands big and settles with a sparkle burst.
func _fly_in(s: TextureRect) -> void:
	s.texture = STAR_ON
	s.offset_transform_position = Vector2(0, -260)
	s.offset_transform_scale = Vector2.ONE * 2.2
	s.offset_transform_rotation = -PI
	var tw := create_tween().set_parallel(true)
	tw.tween_property(s, "offset_transform_position", Vector2.ZERO, 0.32).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw.tween_property(s, "offset_transform_rotation", 0.0, 0.32).set_ease(Tween.EASE_OUT)
	tw.tween_property(s, "offset_transform_scale", Vector2.ONE * 0.85, 0.32).set_ease(Tween.EASE_IN)
	tw.chain().tween_property(s, "offset_transform_scale", Vector2.ONE, 0.25).set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT)
	tw.parallel().tween_callback(func() -> void:
		star_burst.global_position = s.get_global_rect().get_center()
		star_burst.restart()
		# Each star chimes a little higher than the one before.
		Audio.play_sfx("star", 1.0 + 0.15 * stars.find(s)))


func _start_pulse() -> void:
	_pulse = create_tween().set_loops()
	_pulse.tween_property(next_button, "offset_transform_scale", Vector2.ONE * 1.07, 0.45).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	_pulse.tween_property(next_button, "offset_transform_scale", Vector2.ONE, 0.45).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)


func hide_popup() -> void:
	if _pulse:
		_pulse.kill()
	visible = false
