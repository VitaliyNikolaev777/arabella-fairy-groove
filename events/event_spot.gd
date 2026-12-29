@tool
class_name EventSpot
extends Node2D
## An event laid on a place by hand. Open edit/<place>.tscn, add a node of this kind, put it where it should happen, fill in the boxes.
## Its position is its foot: where Arabella would stand. See EDITING.md.

enum Starts { BUTTON, STEP_ON, ARRIVING }
enum Again { ALWAYS, ONCE_A_DAY, ONCE_EVER }
const TW := 128.0
const TH := 96.0

## BUTTON: with the talk button, standing near. STEP_ON: by walking onto it. ARRIVING: as soon as she comes into this place.
@export var starts: Starts = Starts.BUTTON
## What the button prompt says.
@export var prompt := "Look"
## How near she must be, in tiles.
@export_range(0.5, 6.0, 0.1) var reach := 1.4:
	set(v):
		reach = v
		queue_redraw()
@export var again: Again = Again.ALWAYS
## When it may happen. Leave it empty for any time.
@export var when: EventCondition
@export var steps: Array[EventStep] = []

@export_group("Picture")
## A picture by the game's own name ("obj-barrel", "ch-pip-front-1", "prop-lily"), or drop any picture in `own_picture`.
@export var picture := "":
	set(v):
		picture = v
		_show()
@export var own_picture: Texture2D:
	set(v):
		own_picture = v
		_show()
## Its width in tiles.
@export_range(0.1, 10.0, 0.05) var width := 1.0:
	set(v):
		width = v
		_show()
## Keep the picture there even when the event may not happen now.
@export var always_shown := true
## She cannot walk through it.
@export var solid := false

var _sprite: Sprite2D
var _busy := false
var _inside := false
var _arrived := 0.0

static var _paths: Dictionary = {}

func _ready() -> void:
	_show()
	if Engine.is_editor_hint():
		set_notify_local_transform(true)
		return
	Stage.spots.append(self)
	visible = true
	# stand among the people and things, so that whoever is lower on the screen is in front
	if _sprite and Stage.place and Stage.place.has_method("sorted_layer"):
		_sprite.reparent(Stage.place.sorted_layer())

func _notification(what: int) -> void:
	if what == NOTIFICATION_LOCAL_TRANSFORM_CHANGED and Engine.is_editor_hint():
		update_configuration_warnings()

## Said beside the node in the editor when it stands where the tool bar will cover it.
func _get_configuration_warnings() -> PackedStringArray:
	var map: Sprite2D = get_parent().get_node_or_null("Map (editor only)") if get_parent() else null
	if map and map.texture and get_parent().name.ends_with("_out") and position.y > map.texture.get_height() * map.scale.y - TH * 2.0:
		return ["This is the lowest line of the yard. The tool bar covers it most of the time: move it a line up."]
	return []

func _exit_tree() -> void:
	if not Engine.is_editor_hint():
		Stage.spots.erase(self)

func _texture() -> Texture2D:
	if own_picture or picture == "":
		return own_picture
	if _paths.is_empty():
		var m: Variant = JSON.parse_string(FileAccess.get_file_as_string("res://data/manifest.json"))
		_paths = m["tex"] if m is Dictionary else {}
	return load("res://assets/" + _paths[picture]) if _paths.has(picture) else null

func _show() -> void:
	if not is_inside_tree():
		return
	var t := _texture()
	if t == null:
		if _sprite:
			_sprite.queue_free()
			_sprite = null
	else:
		if _sprite == null:
			_sprite = Sprite2D.new()
			add_child(_sprite)
		_sprite.texture = t
		_sprite.centered = false
		_sprite.offset = Vector2(-t.get_width() / 2.0, -t.get_height())
		_sprite.scale = Vector2.ONE * (width * TW / t.get_width())
	queue_redraw()

func _draw() -> void:
	if not Engine.is_editor_hint():
		return
	draw_set_transform(Vector2.ZERO, 0.0, Vector2(1.0, TH / TW))
	draw_circle(Vector2.ZERO, reach * TW, Color(1.0, 0.75, 0.3, 0.18))
	draw_arc(Vector2.ZERO, reach * TW, 0, TAU, 48, Color(1.0, 0.75, 0.3, 0.9), 3.0)
	draw_set_transform(Vector2.ZERO)
	draw_string(ThemeDB.fallback_font, Vector2(-120, 34), name, HORIZONTAL_ALIGNMENT_CENTER, 240, 24, Color.WHITE)

# ---- in the game ----
## The name its memory is kept under in the save. Renaming the node makes it a new event.
func key() -> String:
	return "spot_%s_%s" % [get_parent().name, name]

func may() -> bool:
	if _busy or (again == Again.ONCE_EVER and G.flag(key())) or (again == Again.ONCE_A_DAY and int(G.s["seen"].get(key(), 0)) == int(G.s["day"])):
		return false
	return when == null or when.met()

func near() -> bool:
	var p: Variant = Stage.place.get("player") if Stage.place else null
	return p != null and is_instance_valid(p) and Vector2((p.px - global_position.x) / TW, (p.py - global_position.y) / TH).length() <= reach

## What it offers the button now: { label, run }, or {}.
func offer() -> Dictionary:
	return {"label": prompt, "run": play} if starts == Starts.BUTTON and near() and may() else {}

## Does it stand in the way at this spot on the ground?
func stands() -> bool:
	return solid and (always_shown or may())

func blocks(x: float, y: float) -> bool:
	return stands() and absf(x - global_position.x) < width * TW * 0.42 and absf(y - global_position.y) < TH * 0.4

func _process(dt: float) -> void:
	if Engine.is_editor_hint():
		return
	if _sprite and is_instance_valid(_sprite):
		_sprite.visible = always_shown or may()
	if G.locked > 0 or Hud.busy():
		return
	_arrived += dt
	var here := near()
	if starts == Starts.STEP_ON and here and not _inside and may():
		play()
	elif starts == Starts.ARRIVING and _arrived > 0.3 and _arrived < 5.0 and may():
		_arrived = 10.0
		play()
	_inside = here

func play() -> void:
	if _busy:
		return
	_busy = true
	if again == Again.ONCE_EVER:
		G.set_flag(key())
	G.s["seen"][key()] = int(G.s["day"])
	await run_event(steps)
	if is_instance_valid(self):
		_busy = false

## Static, so that it is carried through to the end even when a step leaves this place (and this node with it).
static func run_event(list: Array) -> void:
	G.locked += 1
	var state := {}
	await EventStep.run_all(list, state)
	if state.has("guest") and not state.has("left"):
		await (state["guest"] as Callable).call()
	if Hud.painting():
		await Hud.backdrop("")
	G.locked -= 1
