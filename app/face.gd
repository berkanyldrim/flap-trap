class_name Face
extends Panel
## A round picture of a chicken in its own clothes, for the panels.


@export var yaw := .3
@export var across := 42 ## its size
static var _next := 0 ## the frame that the newest face waits for
var left := -1.0: ## of the time for a move, from 1 to 0; below 0 no clock runs
	set(value):
		if value != left:
			left = value
			$Clock.queue_redraw()


func _ready() -> void:
	$Clock.draw.connect(_draw_clock)
	custom_minimum_size = Vector2(across, across)
	if across > 60:
		$View.size = Vector2i.ONE * 512
		$Disc.offset_left = 5
		$Disc.offset_top = 5
		$Disc.offset_right = -5
		$Disc.offset_bottom = -5


## One face a frame: a whole ranking at once would stop the game for a moment.
func draw_chicken(loadout: Dictionary) -> void:
	_next = maxi(_next, Engine.get_process_frames()) + 1
	var mine := _next
	while Engine.get_process_frames() < mine:
		await get_tree().process_frame
	var view: SubViewport = $View
	for old in view.find_children("*", "Chicken", false, false):
		old.free()
	var chicken := Chicken.new()
	view.add_child(chicken)
	chicken.wear(loadout)
	chicken.rotation.y = yaw
	chicken.facing = yaw
	await get_tree().process_frame # the pose is set
	view.render_target_update_mode = SubViewport.UPDATE_ONCE # a still: free after the first frame
	$Disc/Picture.texture = view.get_texture()
	await RenderingServer.frame_post_draw
	if is_instance_valid(chicken):
		chicken.process_mode = Node.PROCESS_MODE_DISABLED # nobody sees it move


## A ring around the picture that runs out. It turns red for the last 3 seconds.
func _draw_clock() -> void:
	if left < 0:
		return
	var clock: Control = $Clock
	var r := size.x / 2 + 1
	clock.draw_arc(size / 2, r, 0, TAU, 48, Look.color("line"), 8, true)
	if left > 0:
		clock.draw_arc(size / 2, r, -PI / 2, -PI / 2 + TAU * left, 48, Color("ff3b30") if left <= .3 else Color("4be08a"), 5, true)
