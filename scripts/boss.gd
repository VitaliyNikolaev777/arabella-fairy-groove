class_name Boss
extends Enemy
## A guardian: slow, cannot be knocked about or held, and fights in two halves (the Empress Shadow in stages, one after another down
## one long health bar). Everything it does is shown on the floor for a beat before it lands.
## A port of Boss in Game/src/world/actors.ts. The room hears: "boss-phase" when half its health is gone, "boss-stage" [name, broke]
## when the Empress goes into a new stage, "boss-summon" when it calls for help, "boss-tell" [what, second half?] as it marks the floor,
## "boss-steal" / "boss-return" [what] from the Hollow Wick, and "boss-dead".

## What each guardian does in its first and second half, in turn.
const DEFS := {
	"blightcap": {"name": "The Blightcap", "first": ["slam", "spores", "slam"], "second": ["spores", "slam", "summon", "spores"], "height": 4.3},
	# Winds an arm and punches in a line; vents steam in a ring round itself; throws gears that land where she stands and beside it.
	"unfinished-99": {"name": "Unfinished No. 99", "first": ["punch", "steam", "punch", "gears"], "second": ["gears", "punch", "steam", "punch", "gears"], "height": 4.1},
	# Flares where she stands; reaches out and takes something if the reach lands; then draws the light in, glass chest open: hit it
	# then to get the last thing back.
	"hollow-wick": {"name": "The Hollow Wick", "first": ["flare", "grab", "draw", "flare"], "second": ["grab", "flare", "draw", "grab", "flare", "draw"], "height": 4.2},
	# Runs her down in a straight line, and trips over a groove cut across it; breaks the ice up round her; howls for hares.
	"frost-wolf": {"name": "The Crowned Frost Wolf", "first": ["charge", "rime", "charge"], "second": ["charge", "charge", "rime", "summon"], "height": 3.0},
	"empress-shadow": {"name": "The Empress Shadow", "first": ["slam"], "second": ["slam"], "height": 3.6},
}
## The Empress Shadow's stages, in the order she goes through them. Finale sets which she has.
static var EMPRESS_STAGES: Array = ["legion", "forge", "night", "frost", "crown"]
const STAGE := {
	"legion": ["summon", "slam", "summon", "flare"],        # imps in rings
	"forge": ["flare", "punch", "flare", "steam"],          # fire that follows her, then a wall of it
	"night": ["slam", "flare", "slam", "gears"],            # the same, in the dark
	"frost": ["punch", "steam", "punch", "gears"],          # spikes in lines and rings
	"crown": ["punch", "slam", "flare", "punch", "steam"],
}
## What the Hollow Wick takes, in order.
const STEAL_ORDER := ["bond", "basket", "brace"]
const LANDS := {"slam": "boss-slam", "punch": "boss-slam", "steam": "steam-ring", "gears": "gear-bounce-a", "flare": "wick-flare", "grab": "wick-steal", "charge": "wolf-lunge", "rime": "empress-spike"}
const STAGE_SOUND := {"forge": "empress-pillar", "frost": "empress-spike", "legion": "empress-summon", "crown": "empress-swing"}
## The painted effect where an attack lands (two frames where there are two), by attack or else by the Empress's stage.
const BURST := {"punch": ["fist-shockwave"], "steam": ["steam-puff"], "gears": ["gear-spin-1", "gear-spin-2"], "grab": ["reach-hand"], "flare": ["stolen-light"], "rime": ["ice-spike-1", "ice-spike-2"]}
const STAGE_BURST := {"forge": ["fire-pillar-1", "fire-pillar-2"], "frost": ["ice-spike-1", "ice-spike-2"], "night": ["eyes-in-dark", "dark-patch"], "legion": ["summon-ring"], "crown": ["black-sickle-arc"]}

var second := false
## While true nothing hurts it and it does nothing: the room is telling a piece of story.
var paused := false
var title := ""
## Which of her stages the Empress is in.
var stage := 0
## Stages a friend breaks at half (build 21): the friend of that stage is at ten hearts and comes into the hall when half of it is gone.
var cut: Array = []
## Bramble has her frost ready: the next attack marked on the floor freezes a moment after it appears. Called when it does.
var frost_ready := Callable()

var _stages: Array = []       # the Empress's stages; empty for every other guardian
var _guard := 0.0             # seconds nothing lands, while it gathers itself at half
var _hold := 0.0              # seconds she is held where she stands (Pip's vines): she neither walks nor starts anything new
var _cool := 2.5              # seconds before the next attack
var _n := 0                   # which attack of the list is next
var _now: Dictionary = {}     # the attack going on: { kind, t, struck, spots: [{ x, y, r, ring }] }
var _def: Dictionary
var _pose := "idle"
var _posed := ""              # a pose held for a staged scene
var _flip := false
var _hurt_t := 0.0
var _run := Vector2.ZERO      # the Frost Wolf's run: how fast, and for how long yet
var _run_t := 0.0
var _down := 0.0              # it has tripped and lies open this long: every blow counts double

func _init(r: Node, k: String, at_x: float, at_y: float) -> void:
	super(r, k, at_x, at_y)
	_def = DEFS[k]
	title = _def["name"]
	_shadow_w = Defs.TW * 0.8 * 3.2
	if k == "empress-shadow":
		_stages = EMPRESS_STAGES.duplicate()
		# about nine plain blows a stage whatever the sickle (build 21: 70 a stage was two blows late in the game)
		stats["hp"] = maxi(70, 9 * Fight.sickle_power()) * _stages.size()
		hp = stats["hp"]
		second = _stages[0] == "crown"
	_draw_pose()
	Sfx.play("boss-roar", 0.8)

## The stage the Empress is in now, or "".
func stage_name() -> String:
	return str(_stages[stage]) if stage < _stages.size() else ""

# ---- how it looks ----
## For a staged scene: hold a pose (idle, windup, slam, attack) until told otherwise.
func show_pose(pose: String) -> void:
	_posed = "" if pose == "idle" else pose
	_pose = pose
	_draw_pose()

## The picture for the pose it is in, how tall it is drawn, and where in the picture its feet are.
func _picture() -> Array:
	var tall: float = Defs.TW * float(_def["height"])
	if kind == "empress-shadow":
		# Her poses are loose pictures; in the Crown stage she swings the black sickle.
		var crown := stage_name() == "crown"
		var key: String = "st-empress-shadow-" + str({"move": "glide", "hurt": "hurt", "defeated": "defeated"}.get(_pose, "idle"))
		if _pose == "windup":
			key = "st-boss-extras-2-shadow-swing-1" if crown else "st-empress-shadow-cast"
		elif _pose == "slam":
			key = "st-boss-extras-2-shadow-swing-3" if crown else "st-empress-shadow-sweep"
		return [Tex.tex(key) if Tex.exists(key) else Tex.tex("st-empress-shadow-idle"), tall, 0.97]
	if kind == "frost-wolf":
		var look := "dazed" if _down > 0 or _pose == "defeated" else str({"windup": "idle", "slam": "attack", "hurt": "hurt"}.get(_pose, "idle"))
		if _pose == "move" and _down <= 0:
			look = "move-%d" % (1 + int(_t * 7) % 2)
		return [Tex.tex("st-enemies-3-elite-frost-wolf-" + look), tall, 0.97]
	var extra := _pose in ["windup", "slam", "defeated"]
	var pat := str(_now.get("kind", ""))
	var sheet := "boss-extras" if extra else "bosses"
	var label := _pose
	# No. 99 and the Hollow Wick have a pose for each thing they do; the Blightcap has one strike.
	if kind == "hollow-wick" and extra and _pose != "defeated":
		if pat == "draw":
			sheet = "boss-extras-2"
			label = "drawing"
		elif pat == "grab":
			label = "steal"
		elif _pose == "slam":
			label = "flare"
		else:
			sheet = "bosses"
			label = "attack"
	elif kind == "unfinished-99" and _pose == "slam":
		if pat == "punch":
			sheet = "boss-extras-2"
			label = "punch"
		elif pat == "steam":
			label = "vent"
		else:
			sheet = "bosses"
			label = "attack"
	var s: Dictionary = Defs.META["story"][sheet]
	return [Tex.tex("st-%s-%s-%s" % [sheet, kind, label]), tall * (1.0 if sheet == "bosses" else 0.9), float(s["pivot"][1]) / float(s["cell"][1])]

func _draw_pose() -> void:
	var p := _picture()
	var t: Texture2D = p[0]
	position = Vector2(roundf(x), y)
	if t == null:
		return
	var sc: float = p[1] / t.get_height()
	_spr.texture = t
	_spr.scale = Vector2(sc, sc)
	_spr.offset = Vector2(-0.5 * t.get_width(), -p[2] * t.get_height())
	_spr.flip_h = _flip
	_spr.position = Vector2.ZERO
	_spr.modulate = Color(3, 3, 3) if _flash > 0 else Color.WHITE

# ---- what can be done to it ----
func root(_seconds: float, _how := "") -> void:
	pass   # too big to hold

func ignite(_seconds: float) -> void:
	pass   # too damp to burn

# What the friends in the gate hall do to her (build 21).
func _open() -> bool:
	return not dead and not paused and _guard <= 0 and G.locked == 0

## Pip's vines: held where she stands for a moment. What she has already begun still lands.
func root_for(seconds: float) -> bool:
	if not _open():
		return false
	_hold = maxf(_hold, seconds)
	return true

## Ember's hammer: a real blow, and whatever she was winding up is knocked out of her hands.
func hammered(dmg: int) -> bool:
	if not _open():
		return false
	_clear_rings()
	_cool = maxf(_cool, 1.4)
	hit(dmg, Vector2(x, y), 0)
	_hurt_t = 0.5
	return true

## Bramble's frost: an attack already marked on the floor freezes there and never lands. False when nothing is marked.
func freeze() -> bool:
	if not _open() or _now.is_empty() or _now["struck"] or _now["spots"].is_empty():
		return false
	for s: Dictionary in _now["spots"]:
		Fight.effect(room, "st-fx-ice", s["x"], s["y"], {"size": s["r"] * 1.9, "depth": s["y"] + 2, "alpha": 0.95, "delay": 0.7, "time": 0.5})
	_clear_rings()
	_cool = maxf(_cool, 1.6)
	Sfx.play("freeze", 0.7)
	return true

## A seed thrown into the Blightcap's cap while it stands open to breathe out: it chokes, and the spores never come.
func seeded() -> bool:
	if kind != "blightcap" or not _open() or _now.get("kind", "") != "spores" or _now["struck"]:
		return false
	Fight.effect(room, "st-fx-vines", x, y - 210, {"size": 330.0, "depth": y + 5, "alpha": 0.95, "grow": 1.2, "delay": 0.7, "time": 0.5})
	_choke()
	return true

## The deep can over the Hollow Wick's flames as they flare: they go out, and it has to breathe in, its glass chest open.
func drenched() -> bool:
	if kind != "hollow-wick" or not _open() or _now.get("kind", "") != "flare" or _now["struck"]:
		return false
	Fight.effect(room, "st-fx-2-steam", x, y - 160, {"size": 340.0, "depth": y + 5, "alpha": 0.95, "rise": 60.0, "grow": 1.3, "delay": 0.3, "time": 0.6})
	_clear_rings()
	_now = {"kind": "draw", "t": 0.0, "struck": false, "spots": []}
	Sfx.play("wick-out", 0.8)
	return true

## The magnet hoe on No. 99 while it vents and its panels stand open: one of them comes away, and with it the steam.
func magnetised() -> bool:
	if kind != "unfinished-99" or not _open() or _now.get("kind", "") != "steam" or _now["struck"]:
		return false
	var off := Fight.picture(room, "st-boss-extras-2-fallen-panel", x, y - 170, 150, 150, y + 8)
	if off:
		var tw := off.create_tween().set_parallel()
		tw.tween_property(off, "position", off.position + Vector2(-190 if _flip else 190, 150), 0.5).set_ease(Tween.EASE_IN)
		tw.tween_property(off, "rotation", 7.0, 0.5)
		tw.tween_property(off, "modulate:a", 0.0, 0.25).set_delay(0.6)
		tw.chain().tween_callback(off.get_parent().queue_free)
	Sfx.play("panel-fall")
	_choke()
	return true

## The Frost Wolf's feet go into a groove.
func _trip() -> void:
	_run_t = 0.0
	_clear_rings()
	_down = 3.0
	_hold = 3.0
	_cool = maxf(_cool, 3.2)
	Sfx.play("hit-hard", 0.8)
	Sfx.play("wolf-die", 0.5)
	room.shake(0.25, 9.0)
	Fight.effect(room, "st-fx-2-snow-gust", x, y - 30, {"size": 300.0, "depth": y + 5, "alpha": 0.95, "grow": 1.3, "time": 0.6})
	Hud.toast(Story.text("dungeon.boss_tripped"), 1500)

func _choke() -> void:
	_clear_rings()
	_cool = maxf(_cool, 2.4)
	_hold = maxf(_hold, 2.4)
	hit(Fight.sickle_power() * 2, Vector2(x, y), 0)
	_hurt_t = 0.8

func hit(dmg: int, _from: Vector2, _knock: float, el := "", _heavy := false) -> bool:
	if dead or paused or _guard > 0:
		return false   # nothing lands while it gathers itself at half
	var w := weakness(kind, el)
	if w > 1.0:
		dmg = int(ceil(dmg * w))
		Sfx.play("element-weak", 0.7)
		room.event("weak", self)
	# The Wick's open moment: a blow on the glass chest counts double and gives back the last thing it took.
	if _now.get("kind", "") == "draw" and not _now["struck"]:
		_now["struck"] = true
		_now["t"] = maxf(_now["t"], 1.9)
		dmg *= 2
		Fight.effect(room, "st-boss-fx-glass-crack", x, y - 170, {"size": 230.0, "depth": y + 5, "delay": 0.35, "time": 0.3})
		var back: Variant = Fight.STOLEN.pop_back()
		if back:
			room.event("boss-return", back)
		Sfx.play("wick-out", 0.8)
	if _down > 0:
		dmg *= 2
	hp -= dmg
	_hurt_t = 0.12
	_flash = 0.07
	Sfx.play("hit", 0.7)
	if not _stages.is_empty():
		if _stage_ends():
			return false
	elif not second and hp <= int(stats["hp"]) / 2.0:
		second = true
		hp = int(ceil(stats["hp"] / 2.0))
		_clear_rings()
		_cool = 2.0
		_guard = 2.0
		room.event("boss-phase", self)
		return false
	if hp > 0:
		return false
	hp = 0
	dead = true
	_clear_rings()
	Fight.STOLEN.clear()
	_pose = "defeated"
	_draw_pose()
	Sfx.play("boss-die", 0.9)
	room.event("boss-dead", self)
	var tw := create_tween()
	tw.tween_interval(1.6)
	tw.tween_property(self, "modulate:a", 0.0, 0.7)
	tw.tween_callback(queue_free)
	return true

## Has this blow finished the Empress's stage? One stage's share of the bar at a time: a blow never carries into the next.
func _stage_ends() -> bool:
	if stage >= _stages.size() - 1:
		return false
	var share: float = float(stats["hp"]) / _stages.size()
	var floor_: float = stats["hp"] - share * (stage + 1)
	# A stage whose friend is at ten breaks when half of it is gone: she arrives, and the room tells it before the next stage begins.
	var broke := stage_name() if cut.has(stage_name()) and hp <= floor_ + share / 2.0 else ""
	if broke == "" and hp > floor_:
		return false
	hp = int(round(floor_))
	stage += 1
	second = stage_name() == "crown"
	_clear_rings()
	shards()
	_cool = 2.2
	if broke != "":
		_hold = 0.0
	room.event("boss-stage", [stage_name(), broke])
	return true

## Dark glass flying off her when a stage breaks.
func shards() -> void:
	for i in [1, 2, 3]:
		var s := Fight.picture(room, "st-boss-fx-phase-shard-%d" % i, x, y - 150, 150, 150, y + 5)
		if s == null:
			return
		var a := randf() * TAU
		var tw := s.create_tween().set_parallel().set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
		tw.tween_property(s, "position", s.position + Vector2(cos(a) * 330, sin(a) * 230), 0.8)
		tw.tween_property(s, "rotation_degrees", 200.0 * (i - 2), 0.8)
		tw.tween_property(s, "modulate:a", 0.0, 0.8)
		tw.chain().tween_callback(s.get_parent().queue_free)

# ---- attacks ----
func _clear_rings() -> void:
	for s: Dictionary in _now.get("spots", []):
		if is_instance_valid(s["ring"]):
			s["ring"].queue_free()
	_now = {}

func _exit_tree() -> void:
	_clear_rings()

## A warning on the floor where something is about to land.
func _ring(at_x: float, at_y: float, r: float) -> Dictionary:
	var ring := Fight.warn_ring(room, "st-fx-2-warn-violet" if second else "st-fx-2-warn-red", at_x, at_y, r)
	ring.modulate.a = 0.2
	ring.create_tween().tween_property(ring, "modulate:a", 0.95, 0.5)
	return {"x": at_x, "y": at_y, "r": r, "ring": ring}

## Where an attack will land.
func _spots(what: String, p: Player, u: Vector2) -> Array:
	var out: Array = []
	match what:
		"draw":
			pass   # it only breathes in
		"slam":
			out = [_ring(p.px, p.py, 200)]
		"grab":
			out = [_ring(p.px, p.py, 170)]
		"flare":
			out = [_ring(p.px, p.py, 130)]
			for i in [1, 2, 3]:
				out.append(_ring(p.px + cos(i * 2.1 + _n) * 240, p.py + sin(i * 2.1 + _n) * 170, 120))
		"punch":
			for i in range(1, 6):
				out.append(_ring(x + u.x * i * 165, y + u.y * i * 165, 105))
		"charge":
			# as far as the ice goes; a groove on the way ends it
			for i in range(1, 7):
				var at := Vector2(x + u.x * i * 150, y + u.y * i * 150)
				if room.blocked_px(at.x, at.y):
					break
				out.append(_ring(at.x, at.y, 92))
		"rime":
			out = [_ring(p.px, p.py, 105)]
			for i in (5 if second else 3):
				var an := i * TAU / (5 if second else 3) + _n
				out.append(_ring(p.px + cos(an) * 215, p.py + sin(an) * 150, 95))
		"steam":
			for i in 8:
				out.append(_ring(x + cos(i * 0.785) * 250, y + sin(i * 0.785) * 175, 110))
		"gears":
			out = [_ring(p.px, p.py, 100)]
			for i in (4 if second else 2):
				out.append(_ring(p.px + (randf() - 0.5) * 620, p.py + (randf() - 0.5) * 380, 100))
		_:
			# spores: one where she stands and more scattered round her
			for i in (5 if second else 3):
				var an := i * 2.1 + _n
				var far := (150.0 + (i % 2) * 110.0) if i else 0.0
				out.append(_ring(p.px + cos(an) * far, p.py + sin(an) * far * 0.7, 120))
	return out

## The attack lands on every marked spot.
func _land(a: Dictionary, p: Player) -> void:
	a["struck"] = true
	if a["kind"] == "charge":
		_set_off(a)
	Sfx.play(LANDS.get(a["kind"], "shroom-spore"), 0.8)
	room.shake(0.16, 8.0)
	for s: Dictionary in a["spots"]:
		if Vector2((p.px - s["x"]) / 1.15, (p.py - s["y"]) / 0.75).length() < s["r"]:
			_strike_her(a, s, p)
		_burst(s["x"], s["y"], s["r"], a["kind"])
		var ring: Sprite2D = s["ring"]
		var tw := ring.create_tween()
		tw.tween_property(ring, "modulate:a", 0.0, 0.26)
		tw.parallel().tween_property(ring, "scale", ring.scale * 1.2, 0.26)
		tw.tween_callback(ring.queue_free)
	a["spots"] = []

## The Frost Wolf runs down the line it has marked, or as far as the first groove in it.
func _set_off(a: Dictionary) -> void:
	if a["spots"].is_empty():
		return
	var end: Dictionary = a["spots"][-1]
	var to := Vector2(end["x"], end["y"])
	var cut: Vector2i = room.groove_on(Vector2(x, y), to) if room.has_method("groove_on") else Vector2i(-1, -1)
	if cut.x >= 0:
		to = Vector2((cut.x + 0.5) * Defs.TW, (cut.y + 0.6) * Defs.TH)
		var far := Vector2(x, y).distance_to(to) + 40.0
		for s: Dictionary in a["spots"]:
			if Vector2(s["x"] - x, s["y"] - y).length() > far:
				s["ring"].queue_free()
		a["spots"] = a["spots"].filter(func(s: Dictionary) -> bool: return Vector2(s["x"] - x, s["y"] - y).length() <= far)
		a["cut"] = cut
	_run_t = clampf(Vector2(x, y).distance_to(to) / 1500.0, 0.08, 0.6)
	_run = (to - Vector2(x, y)) / _run_t

func _strike_her(a: Dictionary, s: Dictionary, p: Player) -> void:
	var r := p.hurt(int(stats["dmg"]) + (2 if second else 0), Vector2(s["x"], s["y"]))
	if r == -1:
		room.event("parry", self)
	elif r > 0:
		room.event("player-hurt", r)
		# the Empress's fire and frost take hold of her in the stages of fire and frost only
		p.afflict_by(str({"forge": "fire", "frost": "frost"}.get(stage_name(), "")) if not _stages.is_empty() else str(stats.get("el", "")), kind)
		if a["kind"] == "grab":
			for what: String in STEAL_ORDER:
				if not Fight.STOLEN.has(what):
					Fight.STOLEN.append(what)
					room.event("boss-steal", what)
					break

## What lands where a ring was: the painted effect for the attack.
func _burst(at_x: float, at_y: float, r: float, what: String) -> void:
	var pick: Array = BURST.get(what, STAGE_BURST.get(stage_name(), []))
	if STAGE_SOUND.has(stage_name()):
		Sfx.play(STAGE_SOUND[stage_name()], 0.7, 1.0, 200)
	if pick.is_empty():
		return
	# pillars, spikes and the reaching hand stand up from the spot; the rest lie flat on it
	var tall: bool = "pillar" in pick[0] or "spike" in pick[0] or "hand" in pick[0]
	var size := r * (2.6 if tall else 2.4)
	var cy := at_y + r * 0.45 - size * 0.42 if tall else at_y
	var img := Fight.effect(room, "st-boss-fx-" + str(pick[0]), at_x, cy, {"size": size, "depth": at_y + r * 0.45, "alpha": 0.95, "delay": 0.3, "time": 0.26, "flat": not tall})
	if img and pick.size() > 1:
		Fight.later(img, 0.14, func() -> void: img.texture = Tex.tex("st-boss-fx-" + str(pick[1])))

func tick(dt: float, p: Player) -> void:
	if dead:
		return
	_t += dt
	_flash = maxf(0.0, _flash - dt)
	_hurt_t = maxf(0.0, _hurt_t - dt)
	_guard = maxf(0.0, _guard - dt)
	if G.locked == 0 and not paused:
		_down = maxf(0.0, _down - dt)
		if _run_t > 0:
			var step := minf(dt, _run_t)
			_run_t -= step
			_move(_run.x * step, _run.y * step, 34.0)
			if _run_t <= 0 and _now.has("cut"):
				room.close_groove(_now["cut"])
				_trip()
	var tell := 0.75 if second else 1.0
	if G.locked > 0 or paused:
		_pose = _posed if _posed != "" else "idle"
	elif not _now.is_empty():
		_attack(dt, p, tell)
	else:
		_roam(dt, p)
	_draw_pose()

## An attack is under way: shown, landed, then recovered from.
func _attack(dt: float, p: Player, tell: float) -> void:
	var a := _now
	a["t"] += dt
	_pose = "windup" if a["t"] < tell else "slam"
	if frost_ready.is_valid() and not a["struck"] and not a["spots"].is_empty() and a["t"] >= 0.35:
		var then := frost_ready
		frost_ready = Callable()
		if freeze():
			then.call()
			return
	if a["kind"] == "draw":
		if a["t"] > 2.4:
			_now = {}
			_cool = 1.2 if second else 1.8
		return
	if not a["struck"] and a["t"] >= tell:
		_land(a, p)
	if a["t"] > tell + 0.55:
		_now = {}
		_cool = 1.3 if second else 2.1

## Between attacks: it comes after her, and marks the next attack when it is ready.
func _roam(dt: float, p: Player) -> void:
	_pose = "hurt" if _hurt_t > 0 else "idle"
	if _hold > 0:
		_hold -= dt
		return
	_cool -= dt
	var d := Vector2(p.px - x, p.py - y)
	var dist := maxf(1.0, d.length())
	if dist > 210:
		_move(d.x / dist * float(stats["speed"]) * dt, d.y / dist * float(stats["speed"]) * dt, 40.0)
		if _hurt_t <= 0:
			_pose = "move"
	if absf(d.x) > 12:
		_flip = d.x < 0
	if _cool > 0:
		return
	var list: Array = STAGE[stage_name()] if not _stages.is_empty() else (_def["second"] if second else _def["first"])
	var what: String = list[_n % list.size()]
	_n += 1
	if what == "summon":
		room.event("boss-summon", self)
		_cool = 1.2
	else:
		Sfx.play("telegraph", 0.7)
		room.event("boss-tell", [what, second])
		_now = {"kind": what, "t": 0.0, "struck": false, "spots": _spots(what, p, d / dist)}
