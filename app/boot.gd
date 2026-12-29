extends CanvasLayer
## The first screen. It prepares everything the game draws, a little every frame,
## behind the name of the game and a bar. An old phone needs half a minute for
## it after an install or an update; later it is quick, because the phone keeps
## the result.

const MAIN := "res://main.tscn"
const LOAD := 8 ## steps of the bar for the scene itself
const PATIENCE := 4000 ## ms after which it says why

var _step := 0


func _ready() -> void:
	%Bar.max_value = Paints.KINDS.size() * 2 + LOAD + 2 # main.gd takes a step for each kind and two more
	await get_tree().process_frame
	await get_tree().process_frame # the cover is on the screen
	for i in Paints.KINDS.size():
		Paints.one(i)
		await get_tree().process_frame
		step()
	ResourceLoader.load_threaded_request(MAIN)
	var before := _step
	var part := []
	while ResourceLoader.load_threaded_get_status(MAIN, part) == ResourceLoader.THREAD_LOAD_IN_PROGRESS:
		%Bar.value = before + part[0] * LOAD
		await get_tree().process_frame
	_step = before + LOAD - 1
	step()
	await get_tree().process_frame
	var main: Node = ResourceLoader.load_threaded_get(MAIN).instantiate()
	get_tree().root.add_child(main)
	get_tree().current_scene = main
	await main.prepare(step)
	queue_free()


func step() -> void:
	_step += 1
	%Bar.value = _step
	%Why.visible = Time.get_ticks_msec() > PATIENCE
