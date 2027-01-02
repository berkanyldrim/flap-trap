extends CanvasLayer
## The first screen. It prepares everything the game draws, a little every frame,
## behind the name of the game and a bar. An old phone needs half a minute for
## it after an install or an update; later it is quick, because the phone keeps
## the result. An iPhone keeps nothing, so there what only a match shows waits
## for the first VS screen.

const MAIN := "res://main.tscn"
const LOAD := 4 ## steps of the bar for the scene itself
const PATIENCE := 4000 ## ms after which it says why

var _step := 0


func _ready() -> void:
	var iphone := OS.has_feature("ios")
	var all: bool = not iphone or not Online.taught # the lesson has no VS screen
	%Bar.max_value = LOAD + 2 + Paints.KINDS.size() + (2 if all else -Paints.LATE.size()) # the steps of prepare and arm in main.gd
	if iphone:
		%Why.text = "Oyun telefonuna hazırlanıyor."
	await get_tree().process_frame
	await get_tree().process_frame # the cover is on the screen
	ResourceLoader.load_threaded_request(MAIN)
	var part := []
	while ResourceLoader.load_threaded_get_status(MAIN, part) == ResourceLoader.THREAD_LOAD_IN_PROGRESS:
		%Bar.value = part[0] * LOAD
		await get_tree().process_frame
	_step = LOAD - 1
	step()
	await get_tree().process_frame
	var main: Node = ResourceLoader.load_threaded_get(MAIN).instantiate()
	get_tree().root.add_child(main)
	get_tree().current_scene = main
	await main.prepare(step)
	if all:
		await main.arm(step)
	main.welcome()
	queue_free()


func step() -> void:
	_step += 1
	%Bar.value = _step
	%Why.visible = Time.get_ticks_msec() > PATIENCE
