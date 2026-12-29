class_name FarmCrossing
extends RefCounted
## The farm as Arabella walks it. For everyone else only solid things are in the way (farm.blocked_px); she is also held by pipes
## and canals, which are hopped, and may hop a thistle. This is what her Player is given as its world.

const TW := Defs.TW
const TH := Defs.TH
const HOP_REACH := 520.0 * 0.42   ## how far a hop carries her: speed times time
const BODY := 26.0                ## half her width, as her steps are judged

var yard: Node
var _canal_judged := false
var _canal_clears := true
var _thistle_judged := false
var _thistle_clears := false
var _was_hop := false

func _init(y: Node) -> void:
	yard = y

func blocked_px(x: float, y: float) -> bool:
	return (yard.blocked_px(x, y) and not _over_thistle(x, y)) or _pipe_in_way(x, y)

## Her own bodies (scripts/walls.gd): what stops everybody, but a thistle she is hopping, and the pipes and canals that hold her.
var walls: Walls = null

func cell_solid(x: int, y: int) -> bool:
	var at := Vector2((x + 0.5) * TW, (y + 0.5) * TH)
	return (yard.cell_solid(x, y) and not _over_thistle(at.x, at.y)) or _pipe_in_way(at.x, at.y, false)

func solids() -> Array:
	return yard.solids()

## She walked into something. If it is a pipe or a canal, the first time, she is told that it can be hopped.
func bumped(from: Vector2, motion: Vector2) -> void:
	if yard.player == null or yard.player.mode == "hop":
		return
	var ahead := from + motion.normalized() * (BODY + 12.0)
	if not yard.cell_solid(_cell(ahead.x, ahead.y).x, _cell(ahead.x, ahead.y).y):
		_pipe_in_way(ahead.x, ahead.y)

func surface(x: float, y: float) -> String:
	return yard.surface(x, y)

func event(what: String, arg: Variant = null) -> void:
	yard.event(what, arg)

func sorted_layer() -> Node2D:
	return yard.sorted_layer()

func floor_layer() -> Node2D:
	return yard.floor_layer()

## Called every frame after she has moved: a new hop is judged anew.
func tick() -> void:
	var hopping: bool = yard.player.mode == "hop"
	if not hopping:
		_canal_judged = false
		_thistle_judged = false
	# A hop cut short can still set her down inside a thistle: she may walk out of that tile.
	if _was_hop and not hopping:
		var at := _cell(yard.player.px, yard.player.py)
		if FarmModel.inside(at.x, at.y) and yard.farm.blocked(at.x, at.y) and yard.farm.props.has(FarmModel.idx(at.x, at.y)):
			yard.ghost = FarmModel.idx(at.x, at.y)
	_was_hop = hopping

static func _cell(x: float, y: float) -> Vector2i:
	return Vector2i(int(floor(x / TW)), int(floor(y / TH)))

## The points of her body that her steps are tested with, when she stands at `p`.
## `less`: a little inside that, so that standing against something is not standing on it.
static func _body(p: Vector2, less := 0.0) -> Array:
	return [p, p + Vector2(less - BODY, 0), p + Vector2(BODY - less, 0), p + Vector2(0, less - BODY * 0.5), p + Vector2(0, BODY * 0.3 - less)]

func _thistle_at(x: float, y: float) -> bool:
	var c := _cell(x, y)
	return FarmModel.inside(c.x, c.y) and yard.farm.kind_at(FarmModel.idx(c.x, c.y)) in ["thistle", "hedge-thistle"]

## A thistle (one planted, or a hedge of them) can be hopped: for that hop it is no obstacle, provided she comes down on clear
## ground past it. If the landing is taken the thistles stay solid for the hop. Creatures are still stopped by them. Judged once a hop.
func _over_thistle(x: float, y: float) -> bool:
	var p: Player = yard.player
	if p == null or p.mode != "hop" or not _thistle_at(x, y):
		return false
	if not _thistle_judged:
		_thistle_judged = true
		var from := Vector2(p.px, p.py)
		var land := from
		var s := 8.0
		while s <= HOP_REACH:
			var at := from + p.hop_dir * s
			if yard.blocked_px(at.x, at.y) and not _thistle_at(at.x, at.y):
				break
			land = at
			s += 8.0
		_thistle_clears = not _body(land).any(func(b: Vector2) -> bool: return yard.blocked_px(b.x, b.y))
	return _thistle_clears

func _pipe_px(x: float, y: float) -> bool:
	var c := _cell(x, y)
	return FarmModel.inside(c.x, c.y) and yard.farm.pipe[FarmModel.idx(c.x, c.y)] > 0

func _canal_px(x: float, y: float) -> bool:
	var c := _cell(x, y)
	return yard.ditch(c.x, c.y)

## Pipes and canals are hopped, not walked through. She is held only on the way in: once any part of her is over one she moves
## freely, so a pipe or canal made at her feet, or a hop cut short, never traps her.
## A pipe run is always cleared by a hop. A canal is cleared only if the hop crosses one canal tile and comes down on dry ground:
## two canal tiles in a row, or a landing in the water, and the canal is a wall for that hop. A bridge is walked over; a gate is not.
func _pipe_in_way(x: float, y: float, told := true) -> bool:
	var p: Player = yard.player
	if p == null:
		return false
	var is_pipe := _pipe_px(x, y)
	var is_canal := _canal_px(x, y)
	if not is_pipe and not is_canal:
		return false
	for b in _body(Vector2(p.px, p.py), 2.0):
		if _pipe_px(b.x, b.y) or _canal_px(b.x, b.y):
			return false   # already over one: free to move
	if p.mode == "hop":
		if not is_canal:
			return false
		if not _canal_judged:
			_judge_canal(p)
		return not _canal_clears
	if told:
		_hop_hint("pipe" if is_pipe else "canal")
	return true

## Once a hop: look along it.
func _judge_canal(p: Player) -> void:
	_canal_judged = true
	var from := Vector2(p.px, p.py)
	var land := from
	var run := 0       # canal tiles in a row so far
	var worst := 0
	var last := -1
	var s := 8.0
	while s <= HOP_REACH:
		var at := from + p.hop_dir * s
		if yard.blocked_px(at.x, at.y):
			break
		land = at
		var c := _cell(at.x, at.y)
		if yard.ditch(c.x, c.y):
			var k := FarmModel.idx(c.x, c.y)
			if k != last:
				run += 1
				last = k
			worst = maxi(worst, run)
		else:
			run = 0
			last = -1
		s += 8.0
	_canal_clears = worst <= 1 and not _body(land).any(func(b: Vector2) -> bool: return _canal_px(b.x, b.y))
	if not _canal_clears and worst > 1 and not G.flag("taught_canal_wide"):
		G.set_flag("taught_canal_wide")
		Hud.toast(Story.text("farm.hop_wide"), 3200)

## The first time she walks into one she says something, and the button is named.
func _hop_hint(what: String) -> void:
	var taught := "taught_%s_hop" % what
	if G.flag(taught):
		return
	G.set_flag(taught)
	Bark.say(yard, yard.player.px, yard.player.py, str(Tale.hop_line()))
	Hud.toast(Story.text("farm.hop_" + what, {"button": Inp.label("hop")}), 3200)
