class_name Hud
extends CanvasLayer
## Top bar (settings, level banner + stars, pause), bottom Undo/Hint/Restart and popups.
## Layout lives in scenes/hud.tscn; this script only wires and animates it.

signal undo_pressed
signal hint_pressed
signal restart_pressed
signal replay_pressed
signal next_pressed

const STAR_ON := preload("res://assets/art/star_on.png")
const STAR_OFF := preload("res://assets/art/star_off.png")

@onready var level_label: Label = %LevelLabel
@onready var hint_label: Label = %HintCount
@onready var hint_badge: Control = %HintBadge
@onready var stars: Array[TextureRect] = [%Star1, %Star2, %Star3]
@onready var toast_label: Label = %Toast
@onready var title_label: Label = %LevelTitle
@onready var top: Control = %Top
@onready var win_popup: WinPopup = %WinPopup
@onready var pause_popup: PausePopup = %PausePopup
@onready var settings_popup: SettingsPopup = %SettingsPopup

var _shown_stars := 3


func _ready() -> void:
	%Undo.pressed.connect(func() -> void: undo_pressed.emit())
	%Hint.pressed.connect(func() -> void: hint_pressed.emit())
	%Restart.pressed.connect(func() -> void: restart_pressed.emit())
	%Settings.pressed.connect(settings_popup.open)
	%Pause.pressed.connect(pause_popup.open)
	win_popup.replay_pressed.connect(func() -> void: replay_pressed.emit())
	win_popup.next_pressed.connect(func() -> void: next_pressed.emit())
	for s in stars:
		s.offset_transform_enabled = true
	top.offset_transform_enabled = true
	hint_badge.pivot_offset_ratio = Vector2(0.5, 0.5)


## New level: the banner swings down from above and the level's name pops up on the lawn.
func announce_level(n: int, title: String) -> void:
	level_label.text = "Level %d" % n
	set_stars(3, false)
	top.offset_transform_position = Vector2(0, -320)
	top.offset_transform_rotation = 0.12
	var tw := create_tween().set_parallel(true)
	tw.tween_property(top, "offset_transform_position", Vector2.ZERO, 0.6).set_trans(Tween.TRANS_BOUNCE).set_ease(Tween.EASE_OUT)
	tw.tween_property(top, "offset_transform_rotation", 0.0, 0.9).set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT)

	title_label.text = title
	title_label.pivot_offset_ratio = Vector2(0.5, 0.5)
	title_label.scale = Vector2.ONE * 0.3
	title_label.modulate.a = 0.0
	var tt := create_tween()
	tt.tween_property(title_label, "modulate:a", 1.0, 0.2)
	tt.parallel().tween_property(title_label, "scale", Vector2.ONE, 0.5).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tt.tween_interval(0.9)
	tt.tween_property(title_label, "modulate:a", 0.0, 0.4)
	tt.parallel().tween_property(title_label, "position:y", title_label.position.y - 40.0, 0.4)
	tt.tween_callback(func() -> void: title_label.position.y += 40.0)


## Updates the live star rating; a lost star shakes, flashes and drops.
func set_stars(n: int, animate: bool = true) -> void:
	for i in stars.size():
		var s := stars[i]
		var on := i < n
		if animate and not on and i < _shown_stars:
			_lose_star(s)
		else:
			s.texture = STAR_ON if on else STAR_OFF
			s.offset_transform_scale = Vector2.ONE
			s.offset_transform_rotation = 0.0
	_shown_stars = n


func _lose_star(s: TextureRect) -> void:
	Audio.play_sfx("star_lost")
	var tw := create_tween()
	tw.tween_property(s, "offset_transform_scale", Vector2.ONE * 1.35, 0.1)
	for r in [0.35, -0.3, 0.2, -0.1]:
		tw.tween_property(s, "offset_transform_rotation", r, 0.05)
	tw.tween_callback(func() -> void: s.texture = STAR_OFF)
	tw.tween_property(s, "offset_transform_rotation", 0.0, 0.1)
	tw.parallel().tween_property(s, "offset_transform_scale", Vector2.ONE, 0.3).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func set_hints(n: int) -> void:
	var changed := hint_label.text != str(n)
	hint_label.text = str(n)
	hint_badge.modulate = Color.WHITE if n > 0 else Color(0.6, 0.6, 0.6, 0.8)
	if changed:
		hint_badge.scale = Vector2.ONE * 1.5
		create_tween().tween_property(hint_badge, "scale", Vector2.ONE, 0.35).set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT)


func toast(msg: String) -> void:
	toast_label.text = msg
	var tw := create_tween()
	tw.tween_property(toast_label, "modulate:a", 1.0, 0.15)
	tw.tween_interval(1.1)
	tw.tween_property(toast_label, "modulate:a", 0.0, 0.3)


func show_win(n: int, level_title: String, is_last: bool) -> void:
	win_popup.show_result(n, level_title, is_last)


func hide_win() -> void:
	win_popup.hide_popup()
