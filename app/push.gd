class_name Push
extends RefCounted
## Notices from the server while the app is closed: a friend has come to the
## room, or it is the player's turn. Only phones have them. Setup: docs/PUSH.md.

const ASK := "user://push_ask" ## the iPhone's code (addons/push/push.mm) looks for it
const TOKEN := "user://push_token" ## and writes these two
const ROOM := "user://push_room"

static var _asked := false


static func platform() -> String:
	return "android" if Engine.has_singleton("AndroidRuntime") else "ios" if OS.has_feature("ios") else ""


## The phone's address, or "" while there is none.
static func token() -> String:
	match platform():
		"android": return _java().token(_activity())
		"ios": return FileAccess.get_file_as_string(TOKEN) if FileAccess.file_exists(TOKEN) else ""
	return ""


## Lets the phone ask the player, once a run. A phone that has its answer shows nothing.
static func ask() -> void:
	if _asked or token():
		return
	_asked = true
	match platform():
		"android": _java().ask(_activity())
		"ios": FileAccess.open(ASK, FileAccess.WRITE)


## The room of the notice that was tapped, once.
static func tapped() -> String:
	match platform():
		"android": return _java().tapped(_activity())
		"ios":
			if FileAccess.file_exists(ROOM):
				var code := FileAccess.get_file_as_string(ROOM)
				DirAccess.remove_absolute(ROOM)
				return code
	return ""


static func _java() -> JavaClass:
	return Engine.get_singleton("JavaClassWrapper").wrap("com.berkanyldrim.noobducky.Push")


static func _activity() -> Object:
	return Engine.get_singleton("AndroidRuntime").getActivity()
