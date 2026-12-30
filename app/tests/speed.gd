extends SceneTree
## godot --headless --path app -s tests/speed.gd
## A phone that cannot keep up draws less, step by step.

var main: Node
var failed := 0


func _initialize() -> void:
	run()


func feed(rate: float, seconds: float) -> void:
	for i in int(rate * seconds):
		main.keep_up(1 / rate)


func want(slow: int, what: String) -> void:
	if main._slow != slow:
		failed += 1
		printerr("FAIL: %s (step %d)" % [what, main._slow])


func run() -> void:
	OS.set_environment("ORDEK_FRESH", "1")
	await process_frame
	main = load("res://main.tscn").instantiate()
	root.add_child(main)
	main.set_process(false)
	feed(20, 30)
	want(0, "nothing counts before boot.gd is done")
	main._kept.append(PackedScene.new())
	feed(60, 10)
	want(0, "60 keeps everything")
	feed(50, 30)
	want(1, "50 loses the effects, not the resolution")
	feed(35, 40)
	want(3, "35 loses resolution, not the shadows")
	feed(20, 60)
	want(4, "20 loses the shadows, and there it stops")
	main._slow = 0
	feed(15, 6.5)
	want(2, "15 takes two steps at once")
	DirAccess.remove_absolute(main.SPEED)
	print("failed: %d" % failed if failed else "ok")
	quit(mini(failed, 1))
