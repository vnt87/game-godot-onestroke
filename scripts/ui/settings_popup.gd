class_name SettingsPopup
extends ColorRect
## Music and sound volume sliders. Pauses the game while open, like the pause popup.
## Volumes are saved when the popup closes.


func _ready() -> void:
	visible = false
	%MusicSlider.value_changed.connect(Audio.set_music_volume)
	%SfxSlider.value_changed.connect(Audio.set_sfx_volume)
	# A short tick after the sound slider is let go, so the player hears the new level.
	%SfxSlider.drag_ended.connect(func(_changed: bool) -> void: Audio.play_sfx("tick"))
	%Close.pressed.connect(close)


func open() -> void:
	%MusicSlider.set_value_no_signal(Audio.music_volume)
	%SfxSlider.set_value_no_signal(Audio.sfx_volume)
	visible = true
	get_tree().paused = true
	Audio.set_ducked(true)


func close() -> void:
	visible = false
	get_tree().paused = false
	Audio.set_ducked(false)
	Audio.save_settings()
