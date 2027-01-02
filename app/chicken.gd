class_name Chicken
extends Node3D
## A chicken put together from a loadout: one item per slot of cosmetics.json.
## A new item is a scene at res://cosmetics/<slot>/<id>.scn plus its line in the
## catalog; docs/DESIGN.md lists what a chicken model must contain.

const DOME := 1.3 ## across the raised shield
const GOLD := Color("ffbe1e")
const REST := .06 ## height on a leaf

static var _catalog := {}

var facing := 0.0 ## the yaw it turns towards
var _anim: AnimationPlayer
var _stars: Node3D
var _splash: PackedScene
var _tone := Color.WHITE ## of its feathers
var _path: Tween
var _hat: Node3D ## null without one
var _comb: Node3D
var _wings: Node3D ## golden ones, while it holds them
var _shield: Node3D ## at its side, until it is needed
var _dome: MeshInstance3D ## around it, while the shield is raised
var _glow: ShaderMaterial ## of the dome
var _face: Node3D ## its expression, null for the usual one
var _mood := 1.0 ## how much of the expression shows
var _change: Tween ## the dome opens or closes
var _flight: Array[ShaderMaterial] = [] ## of the long feathers of its wings
var _wing := Color.WHITE ## their colour
var _egg: Node3D ## the one that broke on its head


static func catalog() -> Dictionary:
	if _catalog.is_empty():
		_catalog = JSON.parse_string(FileAccess.get_file_as_string("res://cosmetics.json"))
	return _catalog


static func scene_path(slot: String, id: String) -> String:
	return "res://cosmetics/%s/%s.scn" % [slot, id]


## A loadout with the default item in every slot that is left out, or that holds
## something this version does not know: an old save, or a rival's newer app.
static func outfit(loadout: Dictionary) -> Dictionary:
	var on: Dictionary = catalog()["default"].duplicate()
	for item in catalog().items:
		if loadout.get(item.slot) == item.id:
			on[item.slot] = item.id
	return on


func wear(loadout: Dictionary) -> void:
	_hat = null
	_face = null
	_egg = null
	for c in get_children():
		c.free()
	var on := outfit(loadout)
	var model: Node3D = load(scene_path("chicken", on.chicken)).instantiate()
	add_child(model)
	_anim = model.find_child("AnimationPlayer")
	_anim.playback_default_blend_time = .1
	_comb = model.find_child("comb")
	if on.face != "none":
		_face = load(scene_path("face", on.face)).instantiate()
		var head := model.find_child("head")
		head.add_child(_face)
		for part in _face.get_children():
			if part is MeshInstance3D: # lies on the head
				continue
			var under := head.get_node(NodePath(part.name))
			if part.name.begins_with("brow"): # in place of the chicken's own
				under.get_child(0).hide()
			part.reparent(under, false)
		_mood = 1
		_anim.mixer_applied.connect(_express.bind(model.find_child("head")))
	for slot in ["hat", "neck"]:
		if on[slot] != "none":
			var item: Node3D = load(scene_path(slot, on[slot])).instantiate()
			model.find_child("socket_" + slot).add_child(item)
			if slot == "hat":
				_hat = item
	_stars = load("res://models/stars.scn").instantiate()
	_stars.position.y = .75
	add_child(_stars)
	_splash = load(scene_path("splash", on.splash))
	_wings = load("res://models/wings.scn").instantiate()
	_wings.position = Vector3(0, .5, -.26)
	_wings.scale = Vector3.ONE * 1.8
	add_child(_wings)
	_shield = load("res://models/shield.scn").instantiate()
	_shield.position = Vector3(.4, .42, .22)
	_shield.rotation = Vector3(0, .45, -.1)
	add_child(_shield)
	_dome = MeshInstance3D.new()
	_dome.mesh = SphereMesh.new()
	_dome.scale = Vector3.ONE * DOME
	_dome.position.y = .42
	_dome.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_glow = ShaderMaterial.new()
	_glow.shader = preload("res://addons/nojoule-energy-shield/shield_web_front.gdshader")
	_glow.set_shader_parameter("_noise_texture", preload("res://addons/nojoule-energy-shield/shield_noise.tres"))
	_glow.set_shader_parameter("_object_scale", DOME)
	_glow.set_shader_parameter("_color_shield", Color("2f9dff"))
	_glow.set_shader_parameter("_intensity_shield", 1.5)
	_glow.set_shader_parameter("_color_brightness_shield", 6.0)
	_glow.set_shader_parameter("_relative_origin_impact", true)
	_glow.set_shader_parameter("_origin_impact", PackedVector3Array([Vector3(0, .45, .2), Vector3.ZERO, Vector3.ZERO, Vector3.ZERO, Vector3.ZERO]))
	_dome.material_override = _glow
	add_child(_dome)
	hold(false, 0)
	for item in catalog().items:
		if item.slot == "color" and item.id == on.color:
			_tone = Color(item.body)
			_wing = Color(item.wing)
			_paint(model, {"body": Color(item.body), "wing": Color(item.wing), "flight": Color(item.wing)}, item.get("spot", ""))
	stand(position - Vector3.UP * REST) # stays where it is


## A chicken model wears shaders/plumage.gdshader; its outline follows the colour.
func _paint(model: Node, colors: Dictionary, spot: String) -> void:
	_flight.clear()
	for m: MeshInstance3D in model.find_children("*", "MeshInstance3D", true, false):
		var skin := m.mesh.surface_get_material(0) as ShaderMaterial
		if not skin or not colors.has(skin.resource_name):
			continue
		var called := skin.resource_name
		var on_eye := m.get_parent().name == "lid"
		var tone: Color = _face.get_meta("lid") if on_eye and _face else colors[called]
		skin = skin.duplicate()
		skin.set_shader_parameter("tint", tone)
		if skin.next_pass:
			skin.next_pass = skin.next_pass.duplicate()
			skin.next_pass.set_shader_parameter("tint", tone)
		if spot and called == "body" and not on_eye:
			skin.set_shader_parameter("spot", Color(spot))
			skin.set_shader_parameter("spotted", 1.0)
		if called == "flight":
			_flight.append(skin)
		m.set_surface_override_material(0, skin)


## The upper lid at `open` (0 is shut, 1 awake, more is startled), slanted by the
## mood. `s` is -1 for the left eye and 1 for the right.
static func lid(open: float, mood: float, s: int) -> Quaternion:
	return Quaternion(Vector3.BACK, s * .3 * mood * minf(open, 1)) * Quaternion(Vector3.RIGHT, lerpf(PI / 2, -1.1 if open > 1 else -.85, clampf(open, 0, 1)))


static func brow(open: float, mood: float, s: int) -> Vector3:
	return Vector3(s * .14, .2 + .03 * (open - 1) - .012 * mood, .268)


## Puts the chosen expression over the pose, after the animation has set the
## face. A blink stays a blink.
func _express(head: Node3D) -> void:
	for i in 2:
		var s := 2 * i - 1
		var side: String = "lr"[i]
		var open: float = _face.get_meta("open")[i]
		var mood: float = _face.get_meta("mood")[i]
		var eye: Node3D = head.get_node("eye_" + side)
		var cover: Node3D = eye.get_node("flat/lid")
		var shut := clampf(cover.quaternion.angle_to(lid(1, .9, s)) / 2.4, 0, 1)
		cover.quaternion = cover.quaternion.slerp(lid(open * (1 - shut), mood, s), _mood)
		eye.scale = eye.scale.lerp(Vector3.ONE * maxf(1, open), _mood)
		var above: Node3D = head.get_node("brow_" + side)
		above.position = above.position.lerp(brow(open, mood, s) + Vector3.UP * _face.get_meta("lift")[i], _mood)
		above.rotation.z = lerpf(above.rotation.z, s * .5 * mood, _mood)
	var jaw: Node3D = head.get_node("jaw")
	jaw.rotation.x = lerpf(jaw.rotation.x, _face.get_meta("jaw"), _mood)


## Shows the powers it has: wings, and a shield (as in Duel: 0, HELD or RAISED).
func hold(wings: bool, shield: int) -> void:
	_wings.visible = wings
	for m in _flight: # its own long feathers turn golden
		m.set_shader_parameter("tint", GOLD if wings else _wing)
		m.set_shader_parameter("shine", .25 if wings else 0.0)
	_shield.visible = shield == Duel.HELD
	if (shield == Duel.RAISED) == _dome.visible:
		return
	if _change:
		_change.kill()
	_glow.set_shader_parameter("_time_impact", PackedFloat32Array([0, 0, 0, 0, 0]))
	_dome.visible = shield == Duel.RAISED
	if _dome.visible:
		Sound.play("shield")
		_grow(false, .5)


## The raised shield is used up and closes.
func lower() -> void:
	if _dome.visible:
		_grow(true, .35)
		_change.tween_callback(_dome.hide)


func _grow(closing: bool, time: float) -> void:
	if _change:
		_change.kill()
	_glow.set_shader_parameter("_collapse", closing)
	_change = create_tween()
	_change.tween_method(func(k: float) -> void: _glow.set_shader_parameter("_time_generate", k), 0.0, 1.0, time)


## Something hits the raised shield: waves run over it.
func block() -> void:
	Sound.play("shield")
	create_tween().tween_method(func(k: float) -> void: _glow.set_shader_parameter("_time_impact", PackedFloat32Array([k, 0, 0, 0, 0])), .01, .99, .9)


func _process(dt: float) -> void:
	if _face: # a fright, a win and a defeat have faces of their own
		_mood = move_toward(_mood, float(_anim.current_animation in ["idle", "walk", "land", "fly"]), dt * 8)
	for i in 2 if _wings and _wings.visible else 0:
		_wings.get_child(i).rotation.y = (1 - 2 * i) * (.35 + .35 * sin(Time.get_ticks_msec() * .012))
	rotation.y = lerp_angle(rotation.y, facing, minf(1, dt * 11))


## Drops whatever it was doing and rests at `at`.
func stand(at: Vector3) -> void:
	if _path:
		_path.kill()
	position = at + Vector3.UP * REST
	_stars.hide()
	hold(false, 0)
	_clean()
	_anim.stop() # no blending: it may have been upside down
	calm()


func calm(worried := false) -> void:
	_anim.play("idle", .2, 2.5 if worried else 1.0)


## Hops for joy where it stands. False while it still does.
func happy() -> bool:
	if _anim.current_animation == "win":
		return false
	act("win")
	get_tree().create_timer(1.2).timeout.connect(func() -> void:
		if _anim.current_animation == "win":
			calm())
	return true


func act(anim: String) -> void:
	_anim.play(anim)


## Travels in an arc that starts after `wait` seconds, then lands.
func travel(to: Vector3, wait: float, time: float, height: float, up := 0.0) -> void:
	var from := position
	to.y = REST + up
	_path = create_tween()
	_path.tween_method(func(k: float) -> void:
		position = from.lerp(to, k) + Vector3.UP * 4 * height * k * (1 - k), 0.0, 1.0, time).set_delay(wait)


## Off the board, stuck in the lawn head down: it plunges, then wobbles.
func soak() -> void:
	_stars.show()
	act("wet")
	Sound.play("thump")
	_path = create_tween()
	_path.tween_property(self, "position:y", Board.GROUND - .3, .16).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_QUAD)
	_path.tween_property(self, "position:y", Board.GROUND + .12, .9).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_ELASTIC)


## An egg falls on its head and breaks there; it stays until the chicken stands
## somewhere again. A hat flies off first.
func egg(wait: float) -> void:
	_clean()
	_egg = load("res://models/splat.scn").instantiate()
	_comb.get_parent().find_child("socket_hat").add_child(_egg)
	var whole: Node3D = _egg.get_node("egg")
	var mess: Node3D = _egg.get_node("mess")
	whole.hide()
	mess.hide()
	var t := _egg.create_tween() # ends with the egg
	t.tween_interval(wait)
	if _hat:
		t.tween_property(_hat, "position", Vector3(.5, 1.1, -.4), .3).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_QUAD)
		t.parallel().tween_property(_hat, "scale", Vector3.ONE * .01, .3)
		t.tween_callback(_hat.hide)
	t.tween_callback(whole.show)
	t.tween_property(whole, "position:y", .1, .4).from(2.6).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD)
	t.tween_callback(func() -> void:
		whole.hide()
		mess.show()
		_comb.hide()
		_egg.get_node("shards").emitting = true
		Sound.play("egg"))
	t.tween_property(mess, "scale", Vector3.ONE, .5).from(Vector3(1.5, .2, 1.5)).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_ELASTIC)
	t.parallel().tween_property(mess.get_node("drips"), "scale:y", 1.0, 2.5).from(.3)


func _clean() -> void:
	if _egg:
		_egg.free()
		_egg = null
	if _hat:
		_hat.position = Vector3.ZERO
		_hat.scale = Vector3.ONE
		_hat.show()
	_comb.visible = _hat == null or _hat.has_meta("comb") and not _comb.has_meta("soft") # most hats cover it, and all press down fluff


func new_splash() -> CPUParticles3D:
	return _splash.instantiate()


## Feathers that come loose and drift down.
func new_plumes(amount := 7) -> CPUParticles3D:
	var p: CPUParticles3D = preload("res://models/plumes.scn").instantiate()
	p.amount = amount
	p.color = _tone
	return p
