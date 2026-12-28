class_name Toy
extends StyleBox
## A button like a toy block: an outline, a face with a gleam along its top, and
## a lip below it that sinks in while a finger presses.

const LINE := 2.5
const LIP := 6.0
const DOWN := 4.0 ## how far a press moves the face

var _body := StyleBoxFlat.new() ## the outline and the lip
var _face := StyleBoxFlat.new()
var _gleam := StyleBoxFlat.new()
var _sunk := 0.0


## corners: one for each corner, from the top left.
static func block(face: Color, lip: Color, line: Color, corners: Array, pressed := false) -> Toy:
	var toy := Toy.new()
	toy._body.bg_color = lip
	toy._body.border_color = line
	toy._body.set_border_width_all(ceili(LINE))
	toy._face.bg_color = face
	toy._gleam.bg_color = Color(1, 1, 1, .3)
	toy._gleam.set_corner_radius_all(2)
	for i in 4:
		toy._body.set_corner_radius(i, corners[i])
		toy._face.set_corner_radius(i, maxi(2, corners[i] - 3))
	for flat in [toy._body, toy._face, toy._gleam]:
		flat.corner_detail = 10
	toy._sunk = DOWN if pressed else 0.0
	toy.content_margin_left = 14
	toy.content_margin_right = 14
	toy.content_margin_top = 5 + toy._sunk
	toy.content_margin_bottom = 5 + LIP - toy._sunk
	return toy


func _draw(to: RID, rect: Rect2) -> void:
	rect = rect.grow_side(SIDE_TOP, -_sunk)
	_body.draw(to, rect)
	var face := rect.grow(-LINE).grow_side(SIDE_BOTTOM, -(LIP - _sunk))
	_face.draw(to, face)
	var from := minf(14, face.size.x * .22)
	_gleam.draw(to, Rect2(face.position + Vector2(from, 3), Vector2(face.size.x - 2 * from, 3)))
