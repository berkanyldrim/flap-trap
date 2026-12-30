class_name Look
## The game's themes: the colours of the screens, of the board and of the garden.
## A theme is one entry here and its line in cosmetics.json.

## What the screens are made of. Only colours differ from theme to theme: places,
## sizes and fonts are the same everywhere, so that a player never has to look
## for a button again.
## card, raised: a panel and what lies on it. line: outlines. ink, soft: texts.
## go: the one thing to do. second: other buttons. off: cannot be tapped. dark: bars and hints.
const THEMES := {
	"sun": {
		"card": "fffdf7", "raised": "e8f3f4", "line": "163f56", "ink": "13384d", "soft": "4a6878", "good": "1c8a57",
		"go": "ffc929", "go_lip": "d49300", "on_go": "13384d", "second": "dff2f9", "second_lip": "a9d0e0",
		"off": "dce4e8", "off_lip": "bac6cc", "dark": "163f56", "disc": "8fd6f2",
		"title": ["ffffff", "163f56"], "swatch": ["8fd6f2", "ffc929", "fffdf7", "163f56"],
		"tiles": ["93cfba", "438f80"], "sky": "79c3e6", "fog": "a9d6a4", "low": Vector3(.05, .17, .03), "high": Vector3(.14, .30, .05),
		"leaves": ["7cc043", "4fa53c", "98cf4c"], "stones": ["cfc8b8", "bdbab2", "d8cdb4"], "flowers": ["ffffff", "ffd84a", "ff8fa8"], "grass": ["8fce4c", "7cc043"],
		"wall": "f7ae4c", "roof": "e2442f", "sun": Color(1, .95, .84), "light": .33, "ambient": .15, "beams": ["fff0b8", .15], "plumage": ["fbeee2", "fffff7"],
	},
	"night": {
		"card": "232059", "raised": "2f2b73", "line": "4e48a3", "ink": "f4f2ff", "soft": "aea9db", "good": "34d399",
		"go": "ffa73b", "go_lip": "cc6d14", "on_go": "1e1638", "second": "393585", "second_lip": "262361",
		"off": "33315c", "off_lip": "252346", "dark": "120f38", "disc": "413d9a",
		"title": ["f4f2ff", "1d1a52"], "swatch": ["1d1a52", "ffa73b", "2b2870", "ffb3e6"],
		"tiles": ["7681dc", "363d8a"], "sky": "1d1a52", "fog": "2b2a70", "low": Vector3(.03, .10, .13), "high": Vector3(.04, .14, .17),
		"leaves": ["2f5f86", "274b7a", "3b7390"], "stones": ["8f92c8"], "flowers": ["ffc6f0", "c7b6ff", "ffffff"], "grass": ["2f7a78", "2f5f86"],
		"wall": "d9a87a", "roof": "b8456b", "sun": Color(.62, .68, 1), "light": .3, "ambient": .1, "beams": ["8fa8ff", .13], "plumage": ["d2d2f4", "eceeff"],
		"extra": "res://models/lanterns.tscn",
	},
	"lotus": {
		"card": "fff9fb", "raised": "fce6ee", "line": "5c2a44", "ink": "2a3b38", "soft": "5c6b67", "good": "1c8a57",
		"go": "d1336c", "go_lip": "991d4b", "on_go": "ffffff", "second": "d7f2e7", "second_lip": "9fd6bf",
		"off": "e8dfe3", "off_lip": "cbbfc5", "dark": "5c2a44", "disc": "c9f2e4",
		"title": ["ffffff", "8a1f4c"], "swatch": ["ffd9e6", "d1336c", "c9f2e4", "ffe08a"],
		"leaf": true, ## one corner of every shape is pointed
		"tiles": ["e6a5be", "b0628a"], "sky": "f3c3d4", "fog": "eec6d3", "low": Vector3(.17, .36, .15), "high": Vector3(.30, .50, .24),
		"leaves": ["ff8db5", "f76f9f", "ffb0ca"], "stones": ["e2cdd2", "d5c4cc", "e8d8d2"], "flowers": ["ffffff", "ff9cbf", "fff1a8"], "grass": ["a8dca0", "bfe8b4"],
		"wall": "fffaf2", "roof": "c94f7c", "sun": Color(1, .93, .90), "light": .32, "ambient": .15, "beams": ["ffd9b8", .12], "plumage": ["fbe8e3", "fffaf7"],
	},
}
## The panels: [fill, corners, border]. A border has the colour of the outlines.
const BOXES := {
	"Card": ["card", 20, 3], "Sheet": ["card", 26, 3], "Paper": ["card", 18, 3], "Bar": ["card", 22, 3],
	"Seat": ["", 16, 0], "SeatOn": ["go", 16, 0], "Dark": ["dark", 18, 0], "Note": ["dark", 18, 0],
	"Tab": ["go", 14, 0], "Chip": ["raised", 14, 0], "ChipOn": ["go", 14, 0], "NavOn": ["go", 14, 0], "Grab": ["soft", 3, 0], "Field": ["raised", 14, 0],
	"Track": ["raised", 7, 2], "Ring": ["line", 999, 0], "Disc": ["disc", 999, 0],
}
const DANGER := ["d63a40", "96242b", "ffffff"] ## face, lip, text: the same in every theme

static var current := ""


static func of(loadout: Dictionary) -> String:
	var id: String = loadout.get("theme", "")
	return id if THEMES.has(id) else Chicken.catalog()["default"].theme


## The round, heavy letters of titles, for the signs in the world.
static func loud() -> Font:
	return ThemeDB.get_project_theme().get_font("font", "Heavy")


## Recolours the project's theme in place, so that every screen follows at once.
static func paint(id: String) -> void:
	current = id
	var t: Dictionary = THEMES[id]
	var ui := ThemeDB.get_project_theme()
	ui.set_block_signals(true) # each change would redraw every screen: a second of freeze
	for kind: String in BOXES:
		var spec: Array = BOXES[kind]
		var box: StyleBoxFlat = ui.get_stylebox("box", kind)
		box.bg_color = Color(t[spec[0]]) if spec[0] else Color.TRANSPARENT
		box.border_color = Color(t.line)
		box.set_border_width_all(spec[2])
		var corners := _corners(spec[1])
		for i in 4:
			box.set_corner_radius(i, corners[i])
	for kind: Array in [["Button", t.go, t.go_lip, t.on_go], ["Second", t.second, t.second_lip, t.ink], ["Danger"] + DANGER]:
		var up := Toy.block(Color(kind[1]), Color(kind[2]), Color(t.line), _corners(18))
		var down := Toy.block(Color(kind[1]), Color(kind[2]), Color(t.line), _corners(18), true)
		for state in ["normal", "hover"]:
			ui.set_stylebox(state, kind[0], up)
		for state in ["pressed", "hover_pressed"]:
			ui.set_stylebox(state, kind[0], down)
		ui.set_stylebox("disabled", kind[0], Toy.block(Color(t.off), Color(t.off_lip), Color(t.line, .45), _corners(18)))
		_letters(ui, kind[0], Color(kind[3]), Color(kind[3]), Color(t.soft))
	for kind in ["Label", "Plain", "LineEdit"]:
		_letters(ui, kind, Color(t.ink), Color(t.ink), Color(t.soft))
	for kind in ["Chip", "Nav"]:
		_letters(ui, kind, Color(t.ink), Color(t.on_go), Color(t.soft))
	_letters(ui, "Tab", Color.WHITE, Color(t.on_go), Color(1, 1, 1, .6))
	for kind in ["Note", "Light"]:
		_letters(ui, kind, Color.WHITE, Color.WHITE, Color.WHITE)
	_letters(ui, "Soft", Color(t.soft), Color(t.soft), Color(t.soft))
	for kind in ["Title", "Count"]:
		ui.set_color("font_color", kind, Color(t.title[0]))
		ui.set_color("font_outline_color", kind, Color(t.title[1]))
		ui.set_color("font_shadow_color", kind, Color(t.title[1]).darkened(.35))
	ui.set_block_signals(false)
	ui.emit_changed()


static func _corners(size: int) -> Array:
	return [size, size, size, size / 3 if THEMES[current].has("leaf") and size < 100 else size]


static func _letters(ui: Theme, kind: String, up: Color, down: Color, off: Color) -> void:
	for state in ["font_color", "font_hover_color", "font_focus_color", "icon_normal_color", "icon_hover_color", "icon_focus_color", "caret_color"]:
		ui.set_color(state, kind, up)
	for state in ["font_pressed_color", "font_hover_pressed_color", "icon_pressed_color", "icon_hover_pressed_color"]:
		ui.set_color(state, kind, down)
	for state in ["font_disabled_color", "font_placeholder_color", "icon_disabled_color"]:
		ui.set_color(state, kind, off)


static func color(of_: String) -> Color:
	return Color(THEMES[current][of_])


static func ink(on := false) -> Color:
	return Color(THEMES[current].on_go if on else THEMES[current].ink)


## Lights up a seat or a row of the ranking, with the text that is readable on it.
static func light_up(panel: PanelContainer, on: bool) -> void:
	panel.theme_type_variation = "SeatOn" if on else "Seat"
	for l: Label in panel.find_children("*", "Label", true, false):
		l.add_theme_color_override("font_color", ink(on))
	for i: TextureRect in panel.find_children("Foot", "TextureRect", true, false):
		i.self_modulate = ink(on)


## Gives the board and its garden the colours of the current theme.
static func dress(world: Node3D) -> void:
	var t: Dictionary = THEMES[current]
	world.get_node("Board").tint(t.tiles)
	var shafts: ShaderMaterial = world.get_node("Shafts").mesh.surface_get_material(0)
	shafts.set_shader_parameter("color", Color(t.beams[0]))
	shafts.set_shader_parameter("strength", t.beams[1])
	_grow(world.get_node("Garden"), t)
	_grow(world.get_node("Stage/Model"), t)
	var air: Environment = world.get_node("Air").environment
	air.background_color = Color(t.sky)
	air.fog_light_color = Color(t.fog)
	air.ambient_light_energy = t.ambient
	air.sky.sky_material.ground_bottom_color = Color(t.sky) # what shows past the edge of the grass
	air.sky.sky_material.ground_horizon_color = Color(t.sky)
	for i in 2: # the light on the chickens: in the shade and in the sun
		RenderingServer.global_shader_parameter_set(["plumage_shade", "plumage_lit"][i], Color(t.plumage[i]))
	var sun: DirectionalLight3D = world.get_node("Sun")
	sun.light_color = t.sun
	sun.light_energy = t.light * (1.0 if sun.shadow_enabled else 2.3) # Godot adds shadowed light in a brighter way
	var extra := world.get_node("Extra")
	for old in extra.get_children():
		old.free()
	if t.has("extra"):
		extra.add_child(load(t.extra).instantiate())


## Colours the plants, the wood and the ground of a place.
static func _grow(garden: Node3D, t: Dictionary) -> void:
	for part in ["leaves", "crowns", "stones", "flowers", "grass"]:
		if not garden.has_node(part):
			continue
		var c: String = "leaves" if part == "crowns" else part
		for patch: MultiMeshInstance3D in garden.get_node(part).get_children():
			var ids: PackedInt32Array = patch.get_meta("ids")
			for i in ids.size():
				patch.multimesh.set_instance_color(i, Color(t[c][ids[i] % t[c].size()]))
			if c in ["leaves", "grass"]: # light shines through them in their own colour
				patch.multimesh.mesh.surface_get_material(0).backlight = Color(t[c][0]).darkened(.75)
	for m: MeshInstance3D in garden.find_children("*", "MeshInstance3D", true, false):
		var paint_: Material = m.mesh.surface_get_material(0)
		if paint_ is ShaderMaterial:
			paint_.set_shader_parameter("low_color", t.low)
			paint_.set_shader_parameter("high_color", t.high)
		elif paint_.resource_name in ["wall", "roof"]:
			paint_.albedo_color = Color(t[paint_.resource_name])


# ---- backgrounds of the VS screen ----

## An unknown one, from a newer app, becomes the default.
static func versus(loadout: Dictionary) -> Dictionary:
	for id in [loadout.get("versus", ""), Chicken.catalog()["default"].versus]:
		for item in Chicken.catalog().items:
			if item.slot == "versus" and item.id == id:
				return item
	return {}


## Shows the background on a rectangle, which must call `flow` to keep it moving.
static func backdrop(rect: ColorRect, item: Dictionary, rival := false) -> void:
	var m := ShaderMaterial.new()
	m.shader = load("res://cosmetics/versus/%s.gdshader" % item.id)
	m.set_shader_parameter("rival", float(rival))
	m.set_shader_parameter("time", 3.0)
	rect.material = m
	var fit := func() -> void: m.set_shader_parameter("ratio", rect.size.x / maxf(1, rect.size.y))
	for old in rect.resized.get_connections():
		rect.resized.disconnect(old.callable)
	rect.resized.connect(fit)
	fit.call()


static func flow(rect: ColorRect, time: float) -> void:
	rect.material.set_shader_parameter("time", time)
