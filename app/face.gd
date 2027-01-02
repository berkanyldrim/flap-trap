class_name Face
extends Panel
## A round picture of a chicken in its own clothes, for the panels.


@export var yaw := .3
@export var across := 42 ## its size
## Where the camera stands to show an item: its height and distance. Others show the head.
const VIEWS := {"chicken": Vector2(.92, 4.2), "face": Vector2(.96, 2.75), "hat": Vector2(1.24, 3.2), "neck": Vector2(.78, 2.7)}
static var _drawn := {} ## pictures by what they show, so that a shelf opened again costs nothing
static var _next := 0 ## the frame that the newest face waits for
var _wanted := "" ## the picture asked for last
var left := -1.0: ## of the time for a move, from 1 to 0; below 0 no clock runs
	set(value):
		if value != left:
			left = value
			$Clock.queue_redraw()


func _ready() -> void:
	$Clock.draw.connect(_draw_clock)
	custom_minimum_size = Vector2(across, across)
	if across > 60:
		$View.size = Vector2i.ONE * (512 if across > 100 else 256)
		$Disc.offset_left = 5
		$Disc.offset_top = 5
		$Disc.offset_right = -5
		$Disc.offset_bottom = -5


## Turns and frames the picture so that an item of this slot can be seen well.
func aim(slot: String) -> void:
	if VIEWS.has(slot):
		$View/Camera.position = Vector3(0, VIEWS[slot].x, VIEWS[slot].y)
	if slot == "chicken":
		yaw = .75 # the tail shows
	elif slot == "face":
		yaw = .12


## One face a frame: a whole ranking at once would stop the game for a moment.
func draw_chicken(loadout: Dictionary) -> void:
	var wanted := str([Chicken.outfit(loadout), Look.current, yaw, $View/Camera.position, $View.size])
	_wanted = wanted
	if _drawn.has(wanted):
		$Disc/Picture.texture = _drawn[wanted]
		return
	_next = maxi(_next, Engine.get_process_frames()) + 1
	var mine := _next
	while Engine.get_process_frames() < mine:
		await get_tree().process_frame
	if _wanted != wanted:
		return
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
	var still := view.get_texture().get_image() if _wanted == wanted else null
	if still and not still.is_empty(): # nothing is drawn without a display
		if _drawn.size() > 150:
			_drawn.clear()
		_drawn[wanted] = ImageTexture.create_from_image(still)
		$Disc/Picture.texture = _drawn[wanted]
	if is_instance_valid(chicken):
		chicken.queue_free() # the picture stays; a shelf full of chickens would weigh on the phone


## A ring around the picture that runs out. It turns red for the last 3 seconds.
func _draw_clock() -> void:
	if left < 0:
		return
	var clock: Control = $Clock
	var r := size.x / 2 + 1
	clock.draw_arc(size / 2, r, 0, TAU, 48, Look.color("line"), 8, true)
	if left > 0:
		clock.draw_arc(size / 2, r, -PI / 2, -PI / 2 + TAU * left, 48, Color("ff3b30") if left <= .3 else Color("4be08a"), 5, true)
