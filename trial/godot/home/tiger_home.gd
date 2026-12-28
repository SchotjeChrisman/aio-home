extends Node3D
## The tiger on the home screen. The app around it says when it talks and which
## colour is behind it, and hears back how smoothly it is drawn.

## The app's side of the conversation, a Kotlin class.
const APP_NAME := "AioHome"
const FUR_SHELLS := 6
const FUZZ_SHELLS := 3
const SECONDS_TO_SLEEP := 20.0
const TAP_DISTANCE := 12.0
const COUNTING_SECONDS := 0.5
## Of what the camera sees at its near side, in metres.
const VIEW_WIDTH := 0.5
## One after the other, so it never sits still while that is measured.
const BUSY_GESTURES: Array[StringName] = [&"celebrate", &"wave", &"wiggle", &"hop", &"stretch"]

var _life := Life.new(Time.get_ticks_usec())
var _reactions := Reactions.new(_life)
var _app: Object = null
var _finger := Vector2.INF
var _pressed_at := Vector2.INF
var _seconds_since_touch := 0.0
## The mood the conversation asks for, or empty.
var _asked_mood := &""
var _mouth_opening := 0.0
var _is_kept_moving := false
var _gesture_count := 0
var _counted_since := Time.get_ticks_usec()
var _frames_before := 0

@onready var _tiger: PlushTiger = $Tiger
@onready var _camera: Camera3D = $Camera
@onready var _environment: Environment = ($WorldEnvironment as WorldEnvironment).environment


func _ready() -> void:
	get_window().content_scale_factor = DisplayServer.screen_get_dpi() / 160.0 if OS.has_feature("android") else 1.0
	get_viewport().size_changed.connect(_fit_width)
	_fit_width()
	_tiger.fur_shells = FUR_SHELLS
	_tiger.fuzz_shells = FUZZ_SHELLS
	_tiger.grow_fur()
	if Engine.has_singleton(APP_NAME):
		_listen_to(Engine.get_singleton(APP_NAME))


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_RESUMED and is_node_ready():
		_wake()
		# Godot forgets the wanted rate after a pause unless it is set again.
		Engine.max_fps = 0
		_tell_when_drawn()


## Godot 4.8 draws by keep_aspect, but unproject_position() forgets it for a
## frustum and always keeps the height. So the height follows from the width here.
func _fit_width() -> void:
	_camera.size = VIEW_WIDTH / get_viewport().get_visible_rect().size.aspect()


func _process(delta: float) -> void:
	_seconds_since_touch += delta
	var middle := _camera.unproject_position(_tiger.global_position + _tiger.MIDDLE)
	_reactions.advance(delta, _finger.distance_to(middle), _is_left_alone())
	var reaction := _reactions.mood()
	_life.mood = _asked_mood if _asked_mood else reaction if reaction else Mood.CALM
	_life.look(Attention.gaze_towards(_finger, _camera.unproject_position(_tiger.eyes_place()), _seconds_since_touch))
	if _mouth_opening > 0.0:
		_life.speak(_mouth_opening)
	if _is_kept_moving and not _life.is_playing():
		_life.play(Gesture.all[BUSY_GESTURES[_gesture_count % BUSY_GESTURES.size()]])
		_gesture_count += 1
	_tiger.apply(_life.advance(delta))
	if _life.mood == Mood.ASLEEP:
		FrameRate.set_hidden()
	else:
		FrameRate.set_lively(_is_kept_moving or _mouth_opening > 0.0 or _life.is_lively())
	_count_frames()


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventScreenTouch:
		_on_touch(event as InputEventScreenTouch)
	elif event is InputEventScreenDrag:
		var drag := event as InputEventScreenDrag
		_follow_finger(drag.position)
		_reactions.stroke(drag.relative)


func _listen_to(app: Object) -> void:
	_app = app
	_app.connect(&"background_changed", _on_background_changed)
	_app.connect(&"mood_asked", _on_mood_asked)
	_app.connect(&"mouth_moved", _on_mouth_moved)
	_app.connect(&"moving_asked", _on_moving_asked)
	_app.call(&"onTigerReady")
	_tell_when_drawn()


func _tell_when_drawn() -> void:
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	if _app:
		_app.call(&"onTigerDrawn")


## The reactions take their own time to doze off.
func _is_left_alone() -> bool:
	var is_busy := _is_kept_moving or not _asked_mood.is_empty() or _mouth_opening > 0.0
	return not is_busy and _seconds_since_touch > SECONDS_TO_SLEEP - Reactions.DROWSY_SECONDS


func _wake() -> void:
	_seconds_since_touch = 0.0


func _on_touch(touch: InputEventScreenTouch) -> void:
	if touch.canceled: # It became a swipe.
		_pressed_at = Vector2.INF
		return
	_follow_finger(touch.position)
	if touch.pressed:
		_pressed_at = touch.position
	elif touch.position.distance_to(_pressed_at) < TAP_DISTANCE:
		var spot := _tiger.spot_at(touch.position, _camera)
		if spot:
			_reactions.poke(spot)


func _follow_finger(place: Vector2) -> void:
	_finger = place
	_wake()


func _on_background_changed(colour: String) -> void:
	_environment.background_color = Color.html(colour)


func _on_mood_asked(mood: String) -> void:
	_asked_mood = StringName(mood)
	_wake()


func _on_mouth_moved(opening: float) -> void:
	_mouth_opening = opening
	_wake()


func _on_moving_asked(is_moving: bool) -> void:
	_is_kept_moving = is_moving
	_wake()


func _count_frames() -> void:
	var seconds := (Time.get_ticks_usec() - _counted_since) / 1e6
	if seconds < COUNTING_SECONDS:
		return
	if _app:
		_app.call(&"onFramesCounted", (Engine.get_frames_drawn() - _frames_before) / seconds)
	_counted_since = Time.get_ticks_usec()
	_frames_before = Engine.get_frames_drawn()
