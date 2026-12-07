class_name Mascot
extends Sprite2D
## Idle bob plus small reactions, all done with Tweens.

@export var target_width: float = 400.0
@export var bob_height: float = 8.0
@export var bob_time: float = 1.2
@export var hop_every: float = 0.0   # seconds between idle hops; 0 = never

var _base_pos: Vector2
var _base_scale: Vector2
var _idle: Tween


func _ready() -> void:
	if texture == null:
		visible = false
		return
	scale = Vector2.ONE * (target_width / float(texture.get_width()))
	_base_pos = position
	_base_scale = scale
	_start_idle()
	if hop_every > 0.0:
		_hop_loop()


func _start_idle() -> void:
	if _idle:
		_idle.kill()
	_idle = create_tween().set_loops()
	_idle.tween_property(self, "position:y", _base_pos.y - bob_height, bob_time).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	_idle.tween_property(self, "position:y", _base_pos.y, bob_time).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)


## Little squash, for each node reached.
func react() -> void:
	if not visible:
		return
	var tw := create_tween()
	tw.tween_property(self, "scale", Vector2(_base_scale.x * 1.06, _base_scale.y * 0.94), 0.07)
	tw.tween_property(self, "scale", _base_scale, 0.2).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


## Excited jumps, for a win.
func cheer() -> void:
	if not visible:
		return
	if _idle:
		_idle.kill()
	position = _base_pos
	var tw := create_tween()
	for i in 3:
		tw.tween_property(self, "position:y", _base_pos.y - 60.0, 0.18).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		tw.parallel().tween_property(self, "rotation", 0.08 * (1 if i % 2 == 0 else -1), 0.18)
		tw.tween_property(self, "position:y", _base_pos.y, 0.16).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw.tween_property(self, "rotation", 0.0, 0.1)
	tw.tween_callback(_start_idle)


func _hop_loop() -> void:
	while is_inside_tree():
		await get_tree().create_timer(hop_every + randf() * 1.5).timeout
		if not is_inside_tree():
			return
		var tw := create_tween()
		tw.tween_property(self, "offset:y", -40.0 / _base_scale.y, 0.14).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		tw.tween_property(self, "offset:y", 0.0, 0.14).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		tw.tween_property(self, "offset:y", -25.0 / _base_scale.y, 0.1)
		tw.tween_property(self, "offset:y", 0.0, 0.1)
