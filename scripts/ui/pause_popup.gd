class_name PausePopup
extends ColorRect
## Dims the screen and pauses the tree until Resume is pressed.


func _ready() -> void:
	visible = false
	%Resume.pressed.connect(close)


func open() -> void:
	visible = true
	get_tree().paused = true
	Audio.set_ducked(true)


func close() -> void:
	visible = false
	get_tree().paused = false
	Audio.set_ducked(false)
