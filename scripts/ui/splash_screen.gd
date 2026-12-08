class_name SplashScreen
extends Control

signal splash_completed
signal splash_skipped

enum Phase { NONE, FADE_IN, HOLD, FADE_OUT, FINISHED }

@export var fade_in_duration: float = 0.5
@export var hold_duration: float = 2.0
@export var fade_out_duration: float = 0.5
@export var auto_start: bool = true
@export var allow_skip: bool = true
@export var next_scene_path: String = "res://scenes/main.tscn"

@onready var background: ColorRect = %Background
@onready var splash_art: TextureRect = %SplashArt
@onready var fade_overlay: ColorRect = %FadeOverlay

var _phase: int = Phase.NONE
var _active_tween: Tween = null

func _ready() -> void:
	_ensure_nodes()
	# Ensure initial state: full black overlay covers splash art
	if fade_overlay != null:
		fade_overlay.modulate.a = 1.0
		fade_overlay.visible = true
	
	if auto_start:
		start_splash()

func _ensure_nodes() -> void:
	if background == null:
		background = get_node_or_null("Background") as ColorRect
	if splash_art == null:
		splash_art = get_node_or_null("SplashArt") as TextureRect
	if fade_overlay == null:
		fade_overlay = get_node_or_null("FadeOverlay") as ColorRect

func start_splash() -> void:
	_ensure_nodes()
	if _phase != Phase.NONE:
		return
	_start_fade_in()

func skip() -> void:
	if not allow_skip or _phase == Phase.FINISHED:
		return
	
	splash_skipped.emit()
	if _phase == Phase.FADE_OUT:
		# Already fading out, accelerate slightly
		if _active_tween != null and _active_tween.is_valid():
			_active_tween.set_speed_scale(3.0)
		return
		
	# Skip directly to fade out
	_start_fade_out()

func _start_fade_in() -> void:
	_kill_active_tween()
	_phase = Phase.FADE_IN
	_ensure_nodes()
	
	if fade_overlay == null:
		_start_hold()
		return
		
	fade_overlay.modulate.a = 1.0
	fade_overlay.visible = true
	
	_active_tween = create_tween()
	_active_tween.set_trans(Tween.TRANS_SINE)
	_active_tween.set_ease(Tween.EASE_OUT)
	_active_tween.tween_property(fade_overlay, "modulate:a", 0.0, fade_in_duration)
	_active_tween.finished.connect(_start_hold)

func _start_hold() -> void:
	_kill_active_tween()
	_phase = Phase.HOLD
	_ensure_nodes()
	
	if fade_overlay != null:
		fade_overlay.modulate.a = 0.0
	
	_active_tween = create_tween()
	_active_tween.tween_interval(hold_duration)
	_active_tween.finished.connect(_start_fade_out)

func _start_fade_out() -> void:
	_kill_active_tween()
	_phase = Phase.FADE_OUT
	_ensure_nodes()
	
	if fade_overlay == null:
		_finish_splash()
		return
		
	fade_overlay.visible = true
	_active_tween = create_tween()
	_active_tween.set_trans(Tween.TRANS_SINE)
	_active_tween.set_ease(Tween.EASE_IN)
	_active_tween.tween_property(fade_overlay, "modulate:a", 1.0, fade_out_duration)
	_active_tween.finished.connect(_finish_splash)

func _finish_splash() -> void:
	_kill_active_tween()
	_phase = Phase.FINISHED
	splash_completed.emit()
	
	if next_scene_path.is_empty():
		return
		
	if is_inside_tree():
		var tree := get_tree()
		if tree != null:
			tree.change_scene_to_file(next_scene_path)

func _gui_input(event: InputEvent) -> void:
	if not allow_skip:
		return
	if event is InputEventMouseButton and event.pressed:
		skip()
		accept_event()
	elif event is InputEventScreenTouch and event.pressed:
		skip()
		accept_event()

func _unhandled_input(event: InputEvent) -> void:
	if not allow_skip:
		return
	if event is InputEventKey and event.pressed and not event.is_echo():
		skip()
		get_viewport().set_input_as_handled()

func _kill_active_tween() -> void:
	if _active_tween != null and _active_tween.is_valid():
		_active_tween.kill()
		_active_tween = null

func get_phase() -> int:
	return _phase
