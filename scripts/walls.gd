class_name Walls
extends Node
## What cannot be walked through, as bodies of Godot's physics, and the way round it. Every place has one; the farm has a second for
## Arabella alone, who is held by pipes and canals too (farm/crossing.gd).
##
## A place answers cell_solid(x, y) for its squares and solids() for things that are not a square: people, a bench, the glasshouse.
## The squares near whoever moves are looked at again at every step, so a door that opens or a thistle that is planted counts at once.
## StaticBody2D nodes drawn by hand in edit/<place>.tscn (collision layer 1) hold everybody as well.

const TW := Defs.TW
const TH := Defs.TH
const HAND := 1                 # the layer of bodies drawn by hand
enum {CIRCLE, RECT}

var world: Object
var _space: RID
var _layer: int
var _cells: Dictionary = {}     # cell -> its shape's number
var _off: Dictionary = {}       # cell -> true when nothing stands there now
var _grid: RID                  # one body holds all squares
var _things: RID                # and one all the rest
var _thing_list: Array = []
var _thing_shapes: Array = []
var _square: RID
var _feet: Dictionary = {}      # width of a body -> [body, shape]
var _looked := -1
var _ask := PhysicsTestMotionParameters2D.new()
var _told := PhysicsTestMotionResult2D.new()
var _star: AStarGrid2D
var _star_at := Vector2i(-999, -999)
var _star_ms := 0

## The walls of a place, made the first time they are asked for. Null when the place knows no squares.
static func of(place: Object) -> Walls:
	if not "walls" in place:
		return null
	if place.walls == null:
		var w := Walls.new()
		w.world = place
		place.walls = w
		var home: Node = place if place is Node else place.yard
		w._layer = 1 << (9 if place is Node else 10)
		w._space = home.get_world_2d().space
		w._make()
		home.add_child(w)
	return place.walls

func _make() -> void:
	_square = PhysicsServer2D.rectangle_shape_create()
	PhysicsServer2D.shape_set_data(_square, Vector2(TW, TH) * 0.5)
	_grid = _body(PhysicsServer2D.BODY_MODE_STATIC, _layer)
	_things = _body(PhysicsServer2D.BODY_MODE_STATIC, _layer)
	_ask.margin = 0.08

func _body(mode: PhysicsServer2D.BodyMode, layer: int) -> RID:
	var b := PhysicsServer2D.body_create()
	PhysicsServer2D.body_set_mode(b, mode)
	PhysicsServer2D.body_set_space(b, _space)
	PhysicsServer2D.body_set_collision_layer(b, layer)
	PhysicsServer2D.body_set_collision_mask(b, 0)
	return b

func _exit_tree() -> void:
	for f: Array in _feet.values():
		PhysicsServer2D.free_rid(f[0])
		PhysicsServer2D.free_rid(f[1])
	for s: RID in _thing_shapes:
		PhysicsServer2D.free_rid(s)
	for r: RID in [_grid, _things, _square]:
		PhysicsServer2D.free_rid(r)
	world.walls = null

## Feet: a flat oval, twice `r` wide.
func _feet_of(r: float) -> RID:
	if not _feet.has(r):
		var shape := PhysicsServer2D.capsule_shape_create()
		PhysicsServer2D.shape_set_data(shape, Vector2(r * 0.4, r * 2.0))
		var b := _body(PhysicsServer2D.BODY_MODE_KINEMATIC, 0)
		PhysicsServer2D.body_add_shape(b, shape, Transform2D(PI / 2, Vector2(0, -r * 0.1)))
		PhysicsServer2D.body_set_collision_mask(b, _layer | HAND)
		_feet[r] = [b, shape]
	return _feet[r][0]

# ---- keeping up with the place ----
func _look_at_cells(a: Vector2, b: Vector2, r: float) -> void:
	var x0 := floori((minf(a.x, b.x) - r) / TW)
	var x1 := floori((maxf(a.x, b.x) + r) / TW)
	var y0 := floori((minf(a.y, b.y) - r) / TH)
	var y1 := floori((maxf(a.y, b.y) + r) / TH)
	for y in range(y0, y1 + 1):
		for x in range(x0, x1 + 1):
			var c := Vector2i(x, y)
			var solid: bool = world.cell_solid(x, y)
			if not _cells.has(c):
				if solid:
					_cells[c] = _cells.size()
					PhysicsServer2D.body_add_shape(_grid, _square, Transform2D(0.0, Vector2((x + 0.5) * TW, (y + 0.5) * TH)))
			elif solid == _off.has(c):
				PhysicsServer2D.body_set_shape_disabled(_grid, _cells[c], not solid)
				if solid:
					_off.erase(c)
				else:
					_off[c] = true

## People and other things that are not a square: once a frame.
func _look_at_things() -> void:
	var f := Engine.get_process_frames()
	if f == _looked:
		return
	_looked = f
	var list: Array = world.solids()
	if list == _thing_list:
		return
	var same := list.size() == _thing_list.size()
	for i in list.size():
		if not same:
			break
		same = list[i][0] == _thing_list[i][0] and list[i][3] == _thing_list[i][3] and list[i][4] == _thing_list[i][4]
	if not same:
		PhysicsServer2D.body_clear_shapes(_things)
		for s: RID in _thing_shapes:
			PhysicsServer2D.free_rid(s)
		_thing_shapes = []
		for t: Array in list:
			var s := PhysicsServer2D.circle_shape_create() if t[0] == CIRCLE else PhysicsServer2D.rectangle_shape_create()
			PhysicsServer2D.shape_set_data(s, t[3] if t[0] == CIRCLE else Vector2(t[3], t[4]) * 0.5)
			PhysicsServer2D.body_add_shape(_things, s)
			_thing_shapes.append(s)
	for i in list.size():
		PhysicsServer2D.body_set_shape_transform(_things, i, Transform2D(0.0, Vector2(list[i][1], list[i][2])))
	_thing_list = list

# ---- moving ----
## Whether she can go from here by `motion` without touching anything.
func clear(from: Vector2, motion: Vector2, r: float) -> bool:
	_look_at_things()
	_look_at_cells(from, from + motion, r + 2)
	_ask.from = Transform2D(0.0, from)
	_ask.motion = motion
	return not PhysicsServer2D.body_test_motion(_feet_of(r), _ask, _told)

## Go by `motion`, sliding along whatever is in the way. Returns where that ends. `guided`: a body that just misses a gap is led into it.
func slide(from: Vector2, motion: Vector2, r: float, guided := false) -> Vector2:
	_look_at_things()
	_look_at_cells(from, from + motion, r + 40)
	var feet := _feet_of(r)
	var at := from
	var left := motion
	var bumped := false
	for i in 4:
		_ask.from = Transform2D(0.0, at)
		_ask.motion = left
		var hit := PhysicsServer2D.body_test_motion(feet, _ask, _told)
		at += _told.get_travel()
		if not hit:
			break
		bumped = true
		left = _told.get_remainder().slide(_told.get_collision_normal())
		if left.length_squared() < 0.0001:
			break
	if bumped:
		if world.has_method("bumped"):
			world.bumped(from, motion)
		if guided and at.distance_to(from) < motion.length() * 0.3:
			at = _led(at, motion, r)
			if at.distance_to(from) < 0.5 and _caught(from, r):
				at = from.move_toward(_free_near(from, motion, r), maxf(2.0, motion.length()))
	return at

## Is a body inside something, not only against it? Then no way at all is free. (Put there by a scene, or somebody has stepped into her.)
func _caught(at: Vector2, r: float) -> bool:
	for i in 8:
		if clear(at, Vector2.from_angle(i * PI / 4) * 8.0, r):
			return false
	return true

## The nearest place where nobody is caught, first of all the way she is pushing.
func _free_near(at: Vector2, motion: Vector2, r: float) -> Vector2:
	var ahead := motion.angle()
	for far in range(12, 260, 12):
		for turn: float in [0.0, 0.5, -0.5, 1.0, -1.0, 1.6, -1.6, 2.3, -2.3, PI]:
			var p := at + Vector2.from_angle(ahead + turn) * far
			if clear(p, Vector2.ZERO, r):
				return p
	return at

## Stopped dead by a corner: if there is a gap a little to one side, step towards it.
func _led(at: Vector2, motion: Vector2, r: float) -> Vector2:
	var ahead := motion.normalized() * 30.0
	var side := Vector2(-motion.y, motion.x).normalized()
	var far := 8.0
	while far <= Feel.now.corner_help:
		for way: float in [far, -far]:
			if clear(at, side * way, r) and clear(at + side * way, ahead, r):
				return at + side * signf(way) * minf(absf(way), motion.length())
		far += 8.0
	return at

# ---- finding the way ----
## Which way to walk from here to there: straight if nothing is between, otherwise round it. A direction, or zero for no way.
func way(from: Vector2, to: Vector2, r: float) -> Vector2:
	var d := to - from
	if d.length() < 8.0 or clear(from, d * maxf(0.0, 1.0 - 40.0 / maxf(d.length(), 41.0)), r):
		return d.normalized()
	_draw_map(to)
	var a := Vector2i(floori(from.x / TW), floori(from.y / TH))
	var b := Vector2i(floori(to.x / TW), floori(to.y / TH))
	if not _star.region.has_point(a) or not _star.region.has_point(b):
		return d.normalized()
	var was := _star.is_point_solid(a)
	_star.set_point_solid(a, false)
	var path := _star.get_point_path(a, b, true)
	_star.set_point_solid(a, was)
	if path.size() < 2:
		return d.normalized()
	# the second square, or the one after it when that can be reached in a straight line
	var next := path[1]
	if path.size() > 2 and clear(from, path[2] - from, r):
		next = path[2]
	return (next - from).normalized()

## The squares round `mid`, as a map to find a way on.
func _draw_map(mid: Vector2) -> void:
	var c := Vector2i(floori(mid.x / TW), floori(mid.y / TH))
	var ms := Time.get_ticks_msec()
	if _star and c == _star_at and ms - _star_ms < 400:
		return
	_star_at = c
	_star_ms = ms
	if _star == null:
		_star = AStarGrid2D.new()
		_star.cell_size = Vector2(TW, TH)
		_star.offset = Vector2(TW * 0.5, TH * 0.6)
		_star.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
	_star.region = Rect2i(c - Vector2i(9, 9), Vector2i(19, 19))
	_star.update()
	for y in range(c.y - 9, c.y + 10):
		for x in range(c.x - 9, c.x + 10):
			if world.cell_solid(x, y):
				_star.set_point_solid(Vector2i(x, y))
