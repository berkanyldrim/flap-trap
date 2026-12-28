class_name Sound
extends Node
## Everything the game plays. tools/sounds.py makes the files.

const SAVED := "user://sound.cfg"
static var effects := true
static var _me: Sound
static var _files := {} ## so that none is read again in the middle of a move

var _effects := AudioStreamPlayer.new()


func _ready() -> void:
	_me = self
	var saved := ConfigFile.new()
	if not OS.has_environment("ORDEK_FRESH") and saved.load(SAVED) == OK:
		effects = saved.get_value("sound", "effects", true)
	var many := AudioStreamPolyphonic.new()
	many.polyphony = 16
	_effects.stream = many
	add_child(_effects)
	_effects.play()


## vary: how much the pitch may differ, so that steps do not all sound the same.
static func play(called: String, vary := 0.0) -> void:
	if effects and _me:
		if not _files.has(called):
			_files[called] = load("res://sounds/%s.ogg" % called)
		_me._effects.get_stream_playback().play_stream(_files[called], 0, 0, 1 + randf_range(-vary, vary))


static func turn(on: bool) -> void:
	effects = on
	var saved := ConfigFile.new()
	saved.set_value("sound", "effects", on)
	saved.save(SAVED)
