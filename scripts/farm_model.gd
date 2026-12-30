class_name FarmModel
extends RefCounted
## The farm as data: ground, terraces, props, crops and the water network. No drawing here.
## A line-for-line port of Game/src/world/farm.ts, so that both games follow the same rules.

const FW := 64
const FH := 48
const N := FW * FH
const HOUSE := {"x": 27, "y": 16, "w": 7, "h": 5, "doorX": 30, "doorY": 21}
const SPOTS := {
	"start": Vector2i(30, 22), "pip": Vector2i(34, 24), "ember": Vector2i(17, 25), "bramble": Vector2i(38, 21), "anvil": Vector2i(18, 25), "workbench": Vector2i(19, 25), "cart": Vector2i(26, 22),
	"compost": Vector2i(35, 21), "rootway": Vector2i(12, 19), "manorPond": Vector2i(36, 23), "spring": Vector2i(8, 5), "creek": Vector2i(57, 0),
}
## The two cave mouths, a row or two down from the map's top edge, so the larger pictures are not cut off.
const DOORS := {"grotto": Vector2i(14, 4), "frost": Vector2i(48, 4)}
## The first row the crowns of the southern tree line cover: she can stand on the row above it and be seen.
const HIDDEN_ROW := 45
## The Low Marsh, flooded until a canal carries it off to the creek. x0, y0, x1, y1
const MARSH := [2, 34, 25, 46]
## Nine beds in the Manor yard, three by three, inside Pip's glasshouse. Its walls are solid; the way in is the gap in the left wall, middle row.
const FRAME := [40, 17, 42, 19]
## The Frost Hollow, where snow lies late and Frostbloom grows in any season.
const HOLLOW := [34, 1, 55, 12]
const SOURCE_NAMES := {"manorPond": "Manor pond", "spring": "Spring head", "creek": "The creek"}
const N4: Array[Vector2i] = [Vector2i(0, -1), Vector2i(1, 0), Vector2i(0, 1), Vector2i(-1, 0)]
const BRIDGE_MAX := 2
const WILD := ["thistle", "dandelions", "tuft", "daisies", "leaves", "boulder", "pebbles", "stump", "spruce", "frost-lily", "reeds", "mushrooms", "lily"]
## The grounds whose clearing is remarked on, in the order of the lines in bark.arabella.zone (the marsh, number 4, counts as clear when it is drained).
const ZONES := [[2, 15, 20, 22], [2, 26, 20, 31], [2, 1, 21, 12], [34, 1, 55, 12], [2, 34, 25, 46], [28, 34, 55, 46], [42, 26, 55, 31], [24, 26, 29, 31]]
const HOME := [2, 15, 43, 31]       ## the terrace the Manor stands on, as far as the Orchard Rise
const DANDELIONS := 8               ## as many as grow there again in Spring
const WELL := 12                    ## beds a wishing well keeps wet (Arabella says the number herself: examine.json, "wishing-well")

var ground := PackedByteArray()
var elev := PackedByteArray()
var cliff := PackedByteArray()      ## 1 = terrace wall, impassable
var canal := PackedByteArray()      ## 1 canal, 2 canal with a shut sluice gate, 3 with an open one
var filter := PackedByteArray()     ## 1 = a triple filter set in the canal here
var filled := PackedByteArray()     ## canal carries water
var wet_can := PackedByteArray()    ## watered by hand today
var wet := PackedByteArray()        ## watered by network or by hand
var soaked := PackedByteArray()     ## reached by the network at some point today: stays wet until morning
var pipe := PackedByteArray()       ## 1 pipe, 2 pipe with a shut valve, 3 with an open one
var bridge := PackedByteArray()     ## planks over water or a canal
var iced := PackedByteArray()       ## canal frozen over: no flow
var stale := PackedByteArray()      ## canal gone stagnant
var clean := PackedByteArray()      ## bed watered through a triple filter
var powered := PackedByteArray()    ## pipe carries water today
var outlet := PackedByteArray()     ## powered pipe end, where the water comes out
var rainy := false                  ## it is raining today: a bed tilled now is wet at once
var took := 1                       ## how many pieces the last `unfit` handed back
## How many beds each named source can keep wet.
var supply := {"manorPond": 48, "spring": 120, "creek": 240}
var still := false                  ## no wind today: windmill pumps stand idle
var props: Dictionary = {}          ## cell -> { kind, on, store }
var crops: Dictionary = {}          ## cell -> { id, days, fed, dry }
var thirsty := 0                    ## tiles the network could not reach because the source ran out
var winter := false
var idle: Dictionary = {}           ## mornings in a row a canal network has watered nothing, by the first cell of its source
var sources: Array = []
var drain_days := 0
var drained := false
var clean_harvests := 0
## Set from the story by Estate.settle(): how far a brazier's warmth reaches (one tile until Ember finishes it), whether Pip's
## glasshouse is up, and whether the Orchard Rise is still chained.
var warm_reach := 1
var cold_frame := false
var orchard_shut := true
var _stats: Dictionary = {}

func _init() -> void:
	for a in [ground, elev, cliff, canal, filter, filled, wet_can, wet, soaked, pipe, bridge, iced, stale, clean, powered, outlet]:
		a.resize(N)

static func idx(x: int, y: int) -> int:
	return y * FW + x

static func inside(x: int, y: int) -> bool:
	return x >= 0 and y >= 0 and x < FW and y < FH

static func in_rect(r: Array, k: int) -> bool:
	var x := k % FW
	var y := k / FW
	return x >= r[0] and x <= r[2] and y >= r[1] and y <= r[3]

func is_water(g: int) -> bool:
	return g == Defs.M["pond"] or g == Defs.M["creek"]

## Was this tile terrace wall when the valley was new? (The two wall rows, less their steps and the creek.)
static func wall(k: int) -> bool:
	var x := k % FW
	var y := k / FW
	if x == 57 or x == 58:
		return false
	if y == 14:
		return not (x in [22, 23, 46, 47])
	if y == 32:
		return not (x in [30, 31, 10, 11, 50, 51])
	return false

# ---- reading the world the Phaser game wrote, and our own saves ----
static func _digits(a: PackedByteArray, text: String) -> void:
	for k in mini(a.size(), text.length()):
		var c := text.unicode_at(k)
		a[k] = c - 48 if c < 58 else c - 87

## The farm as a new game finds it: data/world.json, taken from the running Phaser game.
static func from_world(d: Dictionary) -> FarmModel:
	var f := FarmModel.new()
	_digits(f.ground, d["ground"])
	_digits(f.elev, d["elev"])
	_digits(f.cliff, d["cliff"])
	_digits(f.canal, d["canal"])
	_digits(f.wet_can, d["wetCan"])
	_digits(f.pipe, d.get("pipe", ""))
	_digits(f.bridge, d.get("bridge", ""))
	_digits(f.soaked, d.get("soaked", ""))
	_digits(f.filter, d.get("filter", ""))
	for p in d["props"]:
		var q := {"kind": str(p[1])}
		if int(p[2]): q["on"] = int(p[2])
		if int(p[3]): q["store"] = int(p[3])
		f.props[int(p[0])] = q
	for c in d["crops"]:
		f.crops[int(c[0])] = {"id": str(c[1]), "days": int(c[2]), "fed": int(c[3]), "dry": int(c[4])}
	if d.has("supply"):
		for k in d["supply"]:
			f.supply[k] = int(d["supply"][k])
	f.compute_water()
	return f

## For a while the bench by the pond took a second square, "bench-end": saves from then are rid of it.
func _drop_bench_ends() -> void:
	for k: int in props.keys():
		if props[k]["kind"] == "bench-end":
			props.erase(k)

## Dandelions that came up again before they were marked: those standing where the new valley had none.
func _know_the_new_dandelions() -> void:
	var first := {}
	for p: Array in Defs.WORLD["farm"]["props"]:
		if str(p[1]) == "dandelions":
			first[int(p[0])] = true
	for k: int in props:
		if props[k]["kind"] == "dandelions" and not first.has(k):
			props[k]["again"] = 1

func to_save() -> Dictionary:
	return {
		"ground": ground, "elev": elev, "cliff": cliff, "canal": canal, "wet_can": wet_can, "soaked": soaked, "pipe": pipe, "bridge": bridge, "filter": filter,
		"props": props.duplicate(true), "crops": crops.duplicate(true), "supply": supply.duplicate(),
		"idle": idle.duplicate(), "drain_days": drain_days, "drained": drained, "clean_harvests": clean_harvests, "rainy": rainy,
	}

static func from_save(d: Dictionary) -> FarmModel:
	var f := FarmModel.new()
	for name in ["ground", "elev", "cliff", "canal", "wet_can", "soaked", "pipe", "bridge", "filter"]:
		var a: PackedByteArray = d[name]
		if a.size() == N:
			f.set(name, a.duplicate())
	f.props = d["props"].duplicate(true)
	f.crops = d["crops"].duplicate(true)
	f.supply = d["supply"].duplicate()
	f.idle = d["idle"].duplicate()
	f.drain_days = d["drain_days"]
	f.drained = d["drained"]
	f.clean_harvests = d["clean_harvests"]
	f.rainy = d["rainy"]
	f._drop_bench_ends()
	f._know_the_new_dandelions()
	f.compute_water()
	# Nobody has told it yet whether it is winter or a day without wind (Estate.settle does): what this first look would soak is not kept,
	# or opening a save would water beds from frozen canals and from pumps that stand still.
	f.soaked = d["soaked"].duplicate()
	for k in N:
		f.wet[k] = f.wet_can[k] | f.soaked[k]
	return f

func kind_at(k: int) -> String:
	return props[k]["kind"] if props.has(k) else ""

func framed(k: int) -> bool:
	return cold_frame and in_rect(FRAME, k)

# ---- queries ----
func house_at(x: int, y: int) -> bool:
	return x >= HOUSE["x"] and x < HOUSE["x"] + HOUSE["w"] and y >= HOUSE["y"] and y < HOUSE["y"] + HOUSE["h"]

func blocked(x: int, y: int) -> bool:
	if not inside(x, y):
		return true
	var k := idx(x, y)
	if cliff[k] or house_at(x, y):
		return true
	if orchard_shut and x >= 45 and x <= 55 and y >= 15 and y <= 21:
		return true   # the Orchard Rise, chained until the deed is bought
	if is_water(ground[k]) and not bridge[k]:
		return true
	# The cave mouths are four tiles wide: the rock either side of the opening is solid too.
	for dx: int in [-1, 1]:
		if inside(x + dx, y):
			var kd := kind_at(idx(x + dx, y))
			if kd == "grotto-door" or kd == "frost-door":
				return true
	if not props.has(k):
		return false
	return bool(Defs.prop(props[k]["kind"]).get("block", false))

## Material to draw: canals show as water when filled and bare earth when dry.
func look(x: int, y: int) -> int:
	var k := idx(x, y)
	var M := Defs.M
	if canal[k]:
		if iced[k]: return M["canalIce"]
		if stale[k]: return M["canalStale"]
		return M["canal"] if filled[k] else M["canalBed"]
	if ground[k] == M["tilled"] and wet[k]:
		return M["watered"]
	return ground[k]

func is_free(x: int, y: int) -> bool:
	if not inside(x, y):
		return false
	var k := idx(x, y)
	var g := ground[k]
	var M := Defs.M
	return not cliff[k] and not house_at(x, y) and not props.has(k) and not crops.has(k) and not canal[k] and not pipe[k] \
		and not is_water(g) and g != M["path"] and g != M["stone"] and g != M["marsh"]

# ---- actions; each returns true when something changed ----
func till(x: int, y: int) -> bool:
	var k := idx(x, y)
	if not is_free(x, y) or ground[k] == Defs.M["tilled"]:
		return false
	ground[k] = Defs.M["tilled"]
	if rainy:
		wet_can[k] = 1
	compute_water()
	return true

## The hoe again on a bed with nothing in it: the bed is smoothed back to grass.
func untill(x: int, y: int) -> bool:
	if not inside(x, y):
		return false
	var k := idx(x, y)
	if ground[k] != Defs.M["tilled"] or crops.has(k) or props.has(k) or canal[k] or pipe[k]:
		return false
	if framed(k):
		return false
	ground[k] = Defs.M["meadow"]
	wet_can[k] = 0
	compute_water()
	return true

## A way up through a terrace wall: a path tile in one of the two wall rows.
func stair_at(x: int, y: int) -> bool:
	return (y == 14 or y == 32) and inside(x, y) and ground[idx(x, y)] == Defs.M["path"]

func dig(x: int, y: int) -> bool:
	if not inside(x, y):
		return false
	var k := idx(x, y)
	if not canal[k] and (stair_at(x, y) or wall(k)):
		return false   # the terrace walls and their steps are not dug: water goes down a terrace through pipes
	if canal[k] and filter[k]:
		return false   # the filter comes off first
	if canal[k]:
		canal[k] = 0
		bridge[k] = 0
		if wall(k):
			cliff[k] = 1
		compute_water()
		return true
	var g := ground[k]
	if house_at(x, y) or props.has(k) or crops.has(k) or pipe[k] or is_water(g):
		return false
	canal[k] = 1
	if g == Defs.M["tilled"]:
		ground[k] = Defs.M["meadow"]
	compute_water()
	return true

func water_by_hand(x: int, y: int) -> bool:
	var k := idx(x, y)
	if ground[k] != Defs.M["tilled"] or wet[k]:
		return false
	wet_can[k] = 1
	wet[k] = 1
	return true

func plant(x: int, y: int, id: String) -> bool:
	var k := idx(x, y)
	if ground[k] != Defs.M["tilled"] or crops.has(k) or props.has(k):
		return false
	crops[k] = {"id": id, "days": 1 if (drained and in_rect(MARSH, k)) else 0, "fed": 0, "dry": 0}   # drained marsh is the richest soil on the farm
	return true

## Compost pushes a growing crop on by a day, once.
func feed(x: int, y: int) -> bool:
	var k := idx(x, y)
	if not crops.has(k):
		return false
	var c: Dictionary = crops[k]
	if c["fed"] or c["days"] >= Defs.CROPS[c["id"]]["days"]:
		return false
	c["fed"] = 1
	c["days"] += 1
	return true

## A frosty night kills every tender crop that has no brazier near. Returns the cells where one died.
func frost() -> Array:
	var dead: Array = []
	for k in crops:
		var c: Dictionary = crops[k]
		if Defs.CROPS[c["id"]].get("hardy", false) or framed(k):
			continue
		var x: int = k % FW
		var y: int = k / FW
		var warm := false
		for dy in range(-warm_reach, warm_reach + 1):
			for dx in range(-warm_reach, warm_reach + 1):
				if inside(x + dx, y + dy) and kind_at(idx(x + dx, y + dy)) == "brazier":
					warm = true
		if not warm:
			dead.append(k)
	for k in dead:
		crops.erase(k)
	return dead

# ---- fittings ----
## A sluice gate goes on a canal. It starts open.
func set_gate(x: int, y: int) -> bool:
	var k := idx(x, y)
	if canal[k] != 1:
		return false
	canal[k] = 3
	return true

## A triple filter is set in a plain stretch of canal. Everything the water reaches after passing it is clean.
func set_filter(x: int, y: int) -> bool:
	var k := idx(x, y)
	if canal[k] != 1 or filter[k] or bridge[k]:
		return false
	filter[k] = 1
	compute_water()
	return true

## A valve goes on a pipe. It starts open.
func set_valve(x: int, y: int) -> bool:
	var k := idx(x, y)
	if pipe[k] != 1:
		return false
	pipe[k] = 3
	return true

## Open or shut the gate or valve on a cell. Returns 'open', 'shut' or ''.
func toggle(x: int, y: int) -> String:
	var k := idx(x, y)
	var now := ""
	if canal[k] > 1:
		canal[k] = 3 if canal[k] == 2 else 2
		now = "open" if canal[k] == 3 else "shut"
	elif pipe[k] > 1:
		pipe[k] = 3 if pipe[k] == 2 else 2
		now = "open" if pipe[k] == 3 else "shut"
	if now != "":
		compute_water()
	return now

## Take a gate, valve, filter or bridge off again. Returns the item to hand back, or ''.
func unfit(x: int, y: int) -> String:
	var k := idx(x, y)
	if bridge[k]:
		took = 0
		for b in bridge_span(x, y):
			if bridge[b]:
				bridge[b] = 0
				took = 1
		if not took:
			bridge[k] = 0
			took = 1
		return "footbridge"   # a creek bridge comes up whole
	took = 1
	if filter[k]:
		filter[k] = 0
		compute_water()
		return "triple-filter"
	if canal[k] > 1:
		canal[k] = 1
		compute_water()
		return "sluice"
	if pipe[k] > 1:
		pipe[k] = 1
		compute_water()
		return "sluice-valve"
	return ""

func _watery(ax: int, ay: int) -> bool:
	return inside(ax, ay) and (is_water(ground[idx(ax, ay)]) or canal[idx(ax, ay)] > 0)

func _run(x: int, y: int, dx: int, dy: int) -> Array:
	var a := 0
	var b := 0
	while _watery(x - (a + 1) * dx, y - (a + 1) * dy):
		a += 1
	while _watery(x + (b + 1) * dx, y + (b + 1) * dy):
		b += 1
	var out: Array = []
	for n in range(-a, b + 1):
		out.append(idx(x + n * dx, y + n * dy))
	return out

## The tiles one bridge here covers. A bridge crosses water the short way, bank to bank: always two tiles (the creek,
## or a canal dug two wide). One tile of water is hopped, not bridged; wider water cannot be bridged: the result is empty.
func bridge_span(x: int, y: int) -> Array:
	if not inside(x, y) or not _watery(x, y):
		return []
	var h := _run(x, y, 1, 0)
	var v := _run(x, y, 0, 1)
	var short: Array = h if h.size() <= v.size() else v
	return short if short.size() == BRIDGE_MAX else []

func set_bridge(x: int, y: int) -> bool:
	var did := false
	for k in bridge_span(x, y):
		if not bridge[k]:
			bridge[k] = 1
			did = true
	return did

func _by(k: int, test: Callable) -> bool:
	for d in N4:
		var x := k % FW + d.x
		var y := k / FW + d.y
		if inside(x, y) and test.call(idx(x, y)):
			return true
	return false

## Is there a canal from the marsh to the creek along the bottom terrace?
func marsh_linked() -> bool:
	var seen := PackedByteArray()
	seen.resize(N)
	var q: Array[int] = []
	var in_marsh := func(n: int) -> bool: return in_rect(MARSH, n)
	for k in N:
		if canal[k] and canal[k] != 2 and elev[k] == 0 and (in_rect(MARSH, k) or _by(k, in_marsh)):
			seen[k] = 1
			q.append(k)
	var creek := Defs.M["creek"] as int
	var is_creek := func(n: int) -> bool: return ground[n] == creek
	var i := 0
	while i < q.size():
		var k := q[i]
		i += 1
		if _by(k, is_creek):
			return true
		for d in N4:
			var x := k % FW + d.x
			var y := k / FW + d.y
			if not inside(x, y):
				continue
			var n := idx(x, y)
			if not seen[n] and canal[n] and canal[n] != 2 and elev[n] == 0:
				seen[n] = 1
				q.append(n)
	return false

## Why the marsh is not draining yet, in a sentence, or '' if its canal has reached the creek.
func marsh_why() -> String:
	if marsh_linked():
		return ""
	var seen := PackedByteArray()
	seen.resize(N)
	var q: Array[int] = []
	var in_marsh := func(n: int) -> bool: return in_rect(MARSH, n)
	for k in N:
		if canal[k] and (in_rect(MARSH, k) or _by(k, in_marsh)):
			seen[k] = 1
			q.append(k)
	if q.is_empty():
		return "no canal touches it yet. Start one at its edge and dig east along the bottom terrace to the creek."
	var gate := false
	var high := false
	var short := 999
	var creek: Array[int] = []
	for k in N:
		if ground[k] == Defs.M["creek"] and elev[k] == 0:
			creek.append(k)
	var i := 0
	while i < q.size():
		var k := q[i]
		i += 1
		if canal[k] == 2:
			gate = true
			continue
		if elev[k] != 0:
			high = true
			continue
		for c in creek:
			short = mini(short, absi(c % FW - k % FW) + absi(c / FW - k / FW) - 1)
		for d in N4:
			var x := k % FW + d.x
			var y := k / FW + d.y
			if not inside(x, y):
				continue
			var n := idx(x, y)
			if not seen[n] and canal[n]:
				seen[n] = 1
				q.append(n)
	if gate:
		return "a shut sluice gate is holding its canal. Open it."
	if short <= 0 and high:
		return "its canal climbs onto a higher terrace. Water will not run uphill: keep it on the bottom terrace."
	if short < 999:
		return "its canal stops %d tile%s short of the creek. It has to be one unbroken line, with no tree, rock or pipe in it." % [short, "" if short == 1 else "s"]
	return "its canal has not found the creek."

## One line per water source and pump, for the menu.
func report() -> Array:
	var out: Array = []
	for s in sources:
		var line := "%s: %d of %d beds" % [s["name"], s["used"], s["total"]]
		if s["reservoirs"]:
			line += " (with %d reservoir%s)" % [s["reservoirs"], "s" if s["reservoirs"] > 1 else ""]
		line += ", %d canal tiles" % s["canals"]
		if s["stale"]:
			line += ", STAGNANT: give it a bed to water or a way out"
		out.append(line)
	for k in props:
		var kind: String = props[k]["kind"]
		if Defs.is_pump(kind):
			var why := pump_idle(k)
			out.append("%s: %s" % [Defs.PUMPS[kind]["name"], ("idle, " + why) if why != "" else "running"])
		if kind == "reservoir":
			var st := int(props[k].get("store", 0))
			out.append("Reservoir: " + (("%d dry day%s of water" % [mini(3, st), "s" if st > 1 else ""]) if st else "empty, waiting for rain"))
	if thirsty:
		out.append("%d beds are within reach of water but the source has run out." % thirsty)
	if not drained:
		out.append(("Low Marsh: draining, day %d of 3" % drain_days) if drain_days else ("Low Marsh: flooded; " + marsh_why()))
	if out.is_empty():
		out.append("No canals or pumps yet. Dig from the pond with the canal shovel.")
	return out

## Every growing crop loses a day (a night without the valley's water).
func parch() -> void:
	for c in crops.values():
		if c["days"] < Defs.CROPS[c["id"]]["days"]:
			c["days"] = maxi(0, c["days"] - 1)

## Push one crop on by a stage: a quarter of its growing time. False if it is ripe or not there.
func pep(x: int, y: int) -> bool:
	var k := idx(x, y)
	if not crops.has(k) or ripe(x, y):
		return false
	var days: int = Defs.CROPS[crops[k]["id"]]["days"]
	crops[k]["days"] = mini(days, crops[k]["days"] + maxi(1, roundi(days / 4.0)))
	return true

## A planted bed that a can would wet.
func parched(k: int) -> bool:
	return crops.has(k) and ground[k] == Defs.M["tilled"] and not wet[k]

func ripe(x: int, y: int) -> bool:
	var k := idx(x, y)
	return crops.has(k) and crops[k]["days"] >= Defs.CROPS[crops[k]["id"]]["days"]

## Takes a ripe crop off its bed. Returns its id, or ''.
func harvest(x: int, y: int) -> String:
	var k := idx(x, y)
	if not ripe(x, y):
		return ""
	var id: String = crops[k]["id"]
	crops.erase(k)
	Achieve.count("harvest")
	return id

## Nothing wild grows on the two rows the southern tree line hides.
func clear_hidden() -> void:
	for k in props.keys():
		var y: int = k / FW
		if y >= HIDDEN_ROW and y < FH - 1 and props[k]["kind"] in WILD:
			props.erase(k)

## What the achievements and the remarks about cleared grounds ask of the farm.
func facts() -> Dictionary:
	var cleared: Array = []
	var zones := 1 if drained else 0
	for z in ZONES:
		var clear := true
		for k in props:
			if in_rect(z, k) and props[k]["kind"] in WILD and props[k]["kind"] != "lily" and not props[k].has("again"):
				clear = false
				break
		cleared.append(clear)
		if clear:
			zones += 1
	cleared[4] = drained
	var planted := 0
	var by_net := 0
	for k in crops:
		planted += 1
		if wet[k] and not wet_can[k]:
			by_net += 1
	var uphill := false
	for k in props:
		if Defs.is_pump(props[k]["kind"]) and int(Defs.PUMPS[props[k]["kind"]]["lift"]) > 0 and pump_idle(k) == "":
			uphill = true
	var canals := 0
	for s in sources:
		if s["used"]:
			canals += s["canals"]
	return {"cleared": cleared, "zones": zones, "canals": canals, "selfWater": planted >= 6 and by_net == planted, "uphill": uphill}

func near_water(x: int, y: int) -> bool:
	for dy in [-1, 0, 1]:
		for dx in [-1, 0, 1]:
			if inside(x + dx, y + dy):
				var k := idx(x + dx, y + dy)
				if is_water(ground[k]) or filled[k] or kind_at(k) == "wishing-well":
					return true
	return false

## Pipes run under paths and up terrace walls, but not through water, canals, crops or things.
func can_pipe(x: int, y: int) -> bool:
	if not inside(x, y):
		return false
	var k := idx(x, y)
	return not house_at(x, y) and not pipe[k] and not canal[k] and not props.has(k) and not crops.has(k) and not is_water(ground[k])

func lay_pipe(x: int, y: int) -> bool:
	if not can_pipe(x, y):
		return false
	var k := idx(x, y)
	if ground[k] == Defs.M["tilled"]:
		ground[k] = Defs.M["meadow"]
	pipe[k] = 1
	compute_water()
	return true

func lift_pipe(x: int, y: int) -> bool:
	var k := idx(x, y)
	if not pipe[k]:
		return false
	pipe[k] = 0
	compute_water()
	return true

## Which of the four neighbours a pipe joins to: north 1, east 2, south 4, west 8.
func pipe_mask(x: int, y: int) -> int:
	var m := 0
	for n in 4:
		var nx := x + N4[n].x
		var ny := y + N4[n].y
		if not inside(nx, ny):
			continue
		var k := idx(nx, ny)
		if pipe[k] or Defs.is_pump(kind_at(k)):
			m |= 1 << n
	return m

## Why a pump is not running today, or '' when it is.
func pump_idle(k: int) -> String:
	if not props.has(k) or not Defs.is_pump(props[k]["kind"]):
		return "not a pump"
	var p: Dictionary = props[k]
	var def: Dictionary = Defs.PUMPS[p["kind"]]
	var needs: String = str(def.get("needs", ""))
	var x := k % FW
	var y := k / FW
	var on := int(p.get("on", 0))
	if needs == "hand" and not on:
		return "needs pumping by hand"
	var flywheel := false
	var by_flow := false
	var by_creek := false
	var by_water := false
	for d in N4:
		if not inside(x + d.x, y + d.y):
			continue
		var n := idx(x + d.x, y + d.y)
		if props.has(n) and props[n]["kind"] == "flywheel-pump" and int(props[n].get("store", 0)) == 2:
			flywheel = true
		if filled[n]:
			by_flow = true
		if ground[n] == Defs.M["creek"]:
			by_creek = true
		if is_water(ground[n]) or filled[n] or kind_at(n) == "wishing-well":
			by_water = true
	if needs == "wind" and still and not flywheel:
		return "no wind today"
	if needs == "fuel" and not on and not flywheel:
		return "the firebox is cold: it burns one Wood a morning"
	if needs == "flow" and not by_flow:
		return "must stand beside a flowing canal"
	if needs == "creek" and not by_creek:
		return "must stand on the creek"
	if not by_water:
		return "no water beside it"
	return ""

## How high the water in a tile stands. The creek runs in a gully at the height of the bottom terrace all the way down the farm.
func water_level(k: int) -> int:
	return 0 if ground[k] == Defs.M["creek"] else elev[k]

## Beside the creek but above it: a canal dug here cannot be fed from the gully.
func above_creek(x: int, y: int) -> bool:
	if elev[idx(x, y)] == 0:
		return false
	for d in N4:
		if inside(x + d.x, y + d.y) and ground[idx(x + d.x, y + d.y)] == Defs.M["creek"]:
			return true
	return false

## Water flows from each source through canals, level or downhill. A running pump beside the water pushes it along
## pipes, uphill if it can lift, and it comes out at every pipe end. Tilled soil beside water drinks until the
## source's supply is used up.
func compute_water() -> void:
	var TILLED: int = Defs.M["tilled"]
	filled.fill(0); powered.fill(0); outlet.fill(0); iced.fill(0); stale.fill(0); clean.fill(0)
	thirsty = 0
	sources = []
	_stats.clear()
	# In winter a canal freezes unless a brazier stands within two tiles.
	if winter:
		var warm := PackedByteArray()
		warm.resize(N)
		for k in props:
			if props[k]["kind"] == "brazier":
				var bx: int = k % FW
				var by: int = k / FW
				for dy in range(-2, 3):
					for dx in range(-2, 3):
						if inside(bx + dx, by + dy):
							warm[idx(bx + dx, by + dy)] = 1
		for k in N:
			if canal[k] and not warm[k]:
				iced[k] = 1
	var net := PackedByteArray()
	net.resize(N)
	var seen := PackedByteArray()
	seen.resize(N)
	var owner := PackedInt32Array()
	owner.resize(N)
	owner.fill(-1)
	var ran: Dictionary = {}
	# Ponds and the creek first, then each wishing well that no other water has reached.
	var springs: Array[int] = []
	for k in N:
		if is_water(ground[k]):
			springs.append(k)
	for k: int in props:
		if props[k]["kind"] == "wishing-well":
			springs.append(k)
	for start in springs:
		if seen[start]:
			continue
		var body: Array[int] = [start]
		seen[start] = 1
		owner[start] = start
		var q := 0
		while q < body.size():
			var bx := body[q] % FW
			var by := body[q] / FW
			q += 1
			for d in N4:
				var nx := bx + d.x
				var ny := by + d.y
				if not inside(nx, ny):
					continue
				var k := idx(nx, ny)
				if is_water(ground[k]) and not seen[k]:
					seen[k] = 1
					owner[k] = start
					body.append(k)
		var sup: int = maxi(12, body.size() * 3)
		var name := "Marsh pool" if in_rect(MARSH, start) else "Pool"
		for spot in supply:
			var at: Vector2i = SPOTS[spot]
			if body.has(idx(at.x, at.y)):
				sup = supply[spot]
				name = SOURCE_NAMES.get(spot, spot)
		if kind_at(start) == "wishing-well":
			sup = WELL
			name = "Wishing well"
		# Breadth-first, so nearer fields drink first.
		var wave: Array[int] = body.duplicate()
		var order: Array[int] = []
		var lines: Array[int] = []
		var pure := PackedByteArray()   # reached through a filter in the canal: clean from there on, and not before it
		pure.resize(N)
		var canals := 0
		var has_outlet := false
		q = 0
		while q < wave.size():
			var cur := wave[q]
			q += 1
			var x := cur % FW
			var y := cur / FW
			order.append(cur)
			if canal[cur]:
				canals += 1
			for d in N4:
				var nx := x + d.x
				var ny := y + d.y
				if not inside(nx, ny):
					continue
				var k := idx(nx, ny)
				# A canal that runs into other water has somewhere to go, so it never stagnates.
				if canal[cur] and is_water(ground[k]) and owner[k] != start:
					has_outlet = true
				# A well that this water touches joins it and brings its own beds along.
				if not seen[k] and kind_at(k) == "wishing-well":
					seen[k] = 1
					sup += WELL
					wave.append(k)
				if canal[k] and canal[k] != 2 and not iced[k] and not filled[k] and elev[k] <= water_level(cur):
					filled[k] = 1
					pure[k] = pure[cur] | filter[k]
					wave.append(k)
				if outlet[cur] or ran.has(k) or not Defs.is_pump(kind_at(k)):
					continue
				ran[k] = true   # idle pumps are checked once and left alone
				if pump_idle(k) != "":
					continue
				# Lift is counted from the water the pump draws, not from where the pump stands.
				var base := water_level(cur)
				var def: Dictionary = Defs.PUMPS[props[k]["kind"]]
				var run: Array = [[k, 0]]
				var mine: Array[int] = []
				var r := 0
				while r < run.size():
					var at_k: int = run[r][0]
					var far: int = run[r][1]
					r += 1
					if far >= def["reach"]:
						continue
					for e in N4:
						var px := at_k % FW + e.x
						var py := at_k / FW + e.y
						if not inside(px, py):
							continue
						var pk := idx(px, py)
						if pipe[pk] and pipe[pk] != 2 and not powered[pk] and elev[pk] - base <= def["lift"]:
							powered[pk] = 1
							pure[pk] = pure[cur]
							mine.append(pk)
							run.append([pk, far + 1])
				for pk in mine:
					var m := pipe_mask(pk % FW, pk / FW)
					if (m & (m - 1)) == 0:
						outlet[pk] = 1
						wave.append(pk)
					else:
						lines.append(pk)
		# Reservoirs count when they stand beside any part of the network.
		var reservoirs := 0
		var filtered := false
		var counted: Dictionary = {}
		for cur in order + lines:
			var x := cur % FW
			var y := cur / FW
			for dy in [-1, 0, 1]:
				for dx in [-1, 0, 1]:
					if not inside(x + dx, y + dy):
						continue
					var k := idx(x + dx, y + dy)
					if not props.has(k) or counted.has(k):
						continue
					var p: Dictionary = props[k]
					if p["kind"] == "reservoir" and int(p.get("store", 0)):
						counted[k] = true
						reservoirs += 1
						sup += 30
					if p["kind"] == "triple-filter":
						counted[k] = true
						filtered = true
		var total := sup
		var used := 0
		# A sprinkler beside water or a live pipe throws it over a 5 x 5 patch.
		var cells: Array = []   # [bed, from] in the order the water reaches them
		for cur in order:
			var x := cur % FW
			var y := cur / FW
			for d in N4:
				if inside(x + d.x, y + d.y):
					cells.append([idx(x + d.x, y + d.y), cur])
			_sprinkled(x, y, cur, cells)
		for pk in lines:
			_sprinkled(pk % FW, pk / FW, pk, cells)
		for c in cells:
			var bed: int = c[0]
			if ground[bed] != TILLED or net[bed]:
				continue
			if sup > 0:
				net[bed] = 1
				sup -= 1
				used += 1
				if filtered or pure[c[1]]:
					clean[bed] = 1
			else:
				thirsty += 1
		_stats[start] = {"canals": canals, "used": used, "outlet": has_outlet}
		var is_stale: bool = canals > 0 and used == 0 and not has_outlet and int(idle.get(start, 0)) >= 3
		if is_stale:
			for cur in order:
				if canal[cur]:
					stale[cur] = 1
		if canals or used or reservoirs:
			sources.append({"name": name, "total": total, "used": used, "canals": canals, "stale": is_stale, "reservoirs": reservoirs})
	# A reservoir with water in it also waters the eight beds round it by itself, network or no network.
	for k in props:
		var p: Dictionary = props[k]
		if p["kind"] == "reservoir" and int(p.get("store", 0)):
			var x: int = k % FW
			var y: int = k / FW
			for dy in [-1, 0, 1]:
				for dx in [-1, 0, 1]:
					if (dx or dy) and inside(x + dx, y + dy) and ground[idx(x + dx, y + dy)] == TILLED:
						net[idx(x + dx, y + dy)] = 1
	for k in N:
		if net[k] and ground[k] == TILLED:
			soaked[k] = 1
		elif ground[k] != TILLED:
			soaked[k] = 0
		wet[k] = net[k] | wet_can[k] | soaked[k]

func _sprinkled(x: int, y: int, from: int, cells: Array) -> void:
	for dy in [-1, 0, 1]:
		for dx in [-1, 0, 1]:
			var sx: int = x + dx
			var sy: int = y + dy
			if not inside(sx, sy) or kind_at(idx(sx, sy)) != "sprinkler":
				continue
			for ty in range(sy - 2, sy + 3):
				for tx in range(sx - 2, sx + 3):
					if inside(tx, ty):
						cells.append([idx(tx, ty), from])

## Wild dandelions come up again on the Manor's own terrace, where she walks every day, until DANDELIONS stand there: on ground nobody
## is using, a few steps from each other, never on a bed, a path, water, or beside the Manor door. They are marked "again", because a
## ground once cleared stays cleared (see facts). Returns the squares. (The first version set three anywhere on the estate: nobody found them.)
func sprout_dandelions(seed: int) -> Array:
	var open: Array[int] = []
	var there: Array[int] = []
	for y in range(HOME[1], HOME[3] + 1):
		for x in range(HOME[0], HOME[2] + 1):
			var k := idx(x, y)
			if kind_at(k) == "dandelions":
				there.append(k)
			elif is_free(x, y) and not blocked(x, y) and ground[k] != Defs.M["tilled"] and ground[k] != Defs.M["watered"] \
					and not (absi(x - HOUSE["doorX"]) <= 2 and y >= HOUSE["doorY"] and y <= HOUSE["doorY"] + 3):
				open.append(k)
	var out: Array = []
	var r := (seed * 2654435761) & 0xFFFFFFFF
	while there.size() < DANDELIONS and not open.is_empty():
		r = (r * 1664525 + 1013904223) & 0xFFFFFFFF
		var at := r % open.size()
		var k := open[at]
		open.remove_at(at)
		if there.any(func(n: int) -> bool: return absi(n % FW - k % FW) < 3 and absi(n / FW - k / FW) < 3):
			continue
		props[k] = {"kind": "dandelions", "again": 1}
		there.append(k)
		out.append(k)
	return out

## Morning. Crops grow if they drank and it is their season; thirsty kinds wilt after two dry mornings.
## Rain waters every bed and fills the reservoirs. `fuel` is asked once per steam pump and answers whether a log was put in.
func new_day(season: String, rain: bool, fuel: Callable) -> Dictionary:
	var wilted: Array = []
	var asleep := 0
	for k in crops:
		var c: Dictionary = crops[k]
		var def: Dictionary = Defs.CROPS[c["id"]]
		var hollow: bool = c["id"] == "frostbloom" and in_rect(HOLLOW, k)
		# Frostbloom drinks only snow and meltwater.
		var is_wet: bool
		if c["id"] == "frostbloom":
			var is_iced := func(n: int) -> bool: return iced[n] > 0
			is_wet = winter or hollow or _by(k, is_iced)
		else:
			is_wet = wet[k] > 0
		c["dry"] = 0 if is_wet else int(c.get("dry", 0)) + 1
		if def["thirst"] == 3 and c["dry"] >= 2 and c["days"] < def["days"]:
			wilted.append(k)
			continue
		if c["days"] >= def["days"]:
			continue
		if not str(def["seasons"]).contains(season) and not hollow and not framed(k):
			asleep += 1
			continue
		if is_wet or (def["thirst"] == 1 and c["dry"] <= 1):
			c["days"] += 1
	for k in wilted:
		crops.erase(k)
	wet_can.fill(0)
	soaked.fill(0)
	rainy = rain
	# Flywheels: charged by a day their pump ran by itself, spent on the first day it would not.
	for k in props:
		var p: Dictionary = props[k]
		if p["kind"] != "flywheel-pump":
			continue
		var x: int = k % FW
		var y: int = k / FW
		var fed := false
		for d in N4:
			if not inside(x + d.x, y + d.y):
				continue
			var n := idx(x + d.x, y + d.y)
			if props.has(n) and Defs.is_pump(props[n]["kind"]):
				var needs := str(Defs.PUMPS[props[n]["kind"]].get("needs", ""))
				if (needs == "wind" and not still) or (needs == "fuel" and int(props[n].get("on", 0))):
					fed = true
		p["store"] = 1 if fed else (2 if int(p.get("store", 0)) == 1 else 0)
	var moon := false
	for k in props:
		var p: Dictionary = props[k]
		p.erase("on")
		if Defs.is_pump(p["kind"]) and str(Defs.PUMPS[p["kind"]].get("needs", "")) == "fuel" and fuel.is_valid() and fuel.call():
			p["on"] = 1
		if p["kind"] == "moon-pump":
			moon = true
	for k in props:
		var p: Dictionary = props[k]
		if p["kind"] == "reservoir":
			p["store"] = 4 if (rain or moon) else maxi(0, int(p.get("store", 0)) - 1)
	if rain:
		for k in N:
			if ground[k] == Defs.M["tilled"]:
				wet_can[k] = 1
	# The marsh empties over three days once a canal joins it to the creek.
	var now_drained := false
	if not drained:
		drain_days = drain_days + 1 if marsh_linked() else 0
		if drain_days >= 3:
			drained = true
			now_drained = true
			for y in range(MARSH[1], MARSH[3] + 1):
				for x in range(MARSH[0], MARSH[2] + 1):
					var k := idx(x, y)
					if ground[k] == Defs.M["marsh"] or ground[k] == Defs.M["pond"]:
						ground[k] = Defs.M["loam"]
					if kind_at(k) == "lily":
						props.erase(k)
	compute_water()
	var stagnant := false
	for start in _stats:
		var st: Dictionary = _stats[start]
		var was := int(idle.get(start, 0))
		idle[start] = was + 1 if (st["canals"] > 0 and st["used"] == 0 and not st["outlet"]) else 0
		if idle[start] == 3:
			stagnant = true
	if stagnant:
		compute_water()
	return {"wilted": wilted, "asleep": asleep, "stagnant": stagnant, "drained": now_drained, "draining": 0 if drained else drain_days}
