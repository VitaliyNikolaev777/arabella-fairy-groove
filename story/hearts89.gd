extends Node
## Friendship events 8 and 9, the summons and the way into the Underkeep: what the places and the dungeon ask while one is under way.
## (Game/src/story/hearts89.ts) The events themselves are files of their own: story/events/pip_08.gd ... bramble_09.gd, all_09.gd.

const EVENTS89 := ["pip_08", "pip_09", "ember_08", "ember_09", "lumi_08", "lumi_09", "bramble_08", "bramble_09"]

func _going(id: String) -> bool:
	return bool(G.flag(id + "_started")) and not G.flag(id)

## Everything that begins by itself in the morning. `waking`: she has just got up at the Manor. Coming back onto the farm later in the day
## only brings Pip's empty fence; the rest was missed or out of place when it began in passing.
func morning89(waking := true) -> void:
	await Hearts.event("pip_08").morning()
	if not waking:
		return
	await Hearts.event("bramble_08").morning()
	if keep_open() and not G.flag("letter_underkeep"):   # pushed under her door
		G.set_flag("letter_underkeep")
		await Hud.say([Story.line_at("letter.underkeep.arrives", 0)])
		await Story.scene("letter.underkeep")
	await Hearts.event("all_09").morning()
	await Hearts.event("pip_09").morning()

func marks89(place: String, layer: String) -> Array:
	return Hearts67.event_marks(EVENTS89, place, layer)

# ---- pip_08: Ditch-born ----
func pip08() -> void:
	await Hearts.event("pip_08").run()
## Is Pip away from home and farm?
func pip_missing() -> bool:
	return (Hearts.event("pip_08").due() and not G.flag("pip_08")) or _going("pip_08")
## Arriving at Moss & Key on the morning she is gone. True if Barnaby had something to say.
func bloom_roll() -> bool:
	return await Hearts.event("pip_08").barnaby_saw_her()
func hollow_open() -> bool:
	return bool(G.flag("pip_08_started"))
func hollow_alone() -> bool:
	return _going("pip_08")
func hollow_descent() -> void:
	await Hearts.event("pip_08").descent()
func pip_in_hollow() -> bool:
	return _going("pip_08")
## "leave": the room lets them out.
func hollow_talk() -> String:
	return await Hearts.event("pip_08").hollow_talk()

# ---- pip_09: The Thistle Crown ----
func dandelion_there() -> bool:
	return _going("pip_09") and not G.flag("pip_09_dandelion")
func pick_dandelion() -> void:
	Hearts.event("pip_09").pick_dandelion()
## Coming indoors at the Manor. True if the crown was woven.
func weave_crown() -> bool:
	return await Hearts.event("pip_09").weave_crown()

# ---- ember_08: The Ninety-Nine ----
## Is Ember shut away in the vault?
func ember_missing() -> bool:
	return _going("ember_08")
func vault_alone() -> bool:
	return _going("ember_08")
func vault_enter() -> void:
	await Hearts.event("ember_08").vault_enter()
func ninety_nine_start() -> void:
	await Hearts.event("ember_08").boss_start()
## "leave" when it belonged to the event, otherwise null.
func ninety_nine_down() -> Variant:
	return await Hearts.event("ember_08").boss_down()

# ---- ember_09: Masterwork ----
var MOON_PARTS: Array:
	get: return Hearts.event("ember_09").PARTS

# ---- lumi_08: The First Lamp ----
## Lumi is in the quiet wing for her own errand, whoever came along. "" for nobody.
func shrine_guest() -> String:
	return "lumi" if _going("lumi_08") else ""
func sluice_there() -> bool:
	return _going("lumi_08") and not G.flag("shrine_drained")
func turn_sluice() -> void:
	await Hearts.event("lumi_08").turn_sluice()
func shrine_open() -> bool:
	return bool(G.flag("shrine_drained"))
func shrine_dark() -> void:
	await Hearts.event("lumi_08").dark_hall()
func wick_start() -> void:
	await Hearts.event("lumi_08").boss_start()
func wick_down() -> Variant:
	return await Hearts.event("lumi_08").boss_down()

# ---- lumi_09: Star Oil, and the shared flame ----
var OIL_PARTS: Array:
	get: return Hearts.event("lumi_09").PARTS
## Coming back to tell the true memory after a proud one. True if that is what the talk was about.
func tell_true(who: String) -> bool:
	return await Hearts.event("lumi_09").tell_true(who)
## A core from a cinder slime when Ember's own errand does not want it.
func spare_core() -> void:
	Hearts.event("lumi_09").core_dropped()

## She has fallen underground. True if the shared flame has just put her back on her feet: once a day, with half her health.
func shared_flame() -> bool:
	if not G.flag("shared_flame") or int(G.s["seen"].get("flame", 0)) == int(G.s["day"]):
		return false
	G.s["seen"]["flame"] = int(G.s["day"])
	G.s["hp"] = ceili(G.s["maxHp"] / 2.0)
	Sfx.play("revive")
	Hud.toast(Story.text("lumi_09.note_flame"), 2200)
	return true

# ---- the Underkeep ----
## The last way down asks before it lets her through. `on` once she has said yes; asked again each time she comes to its door from outside.
const KEEP_ASK := "The Underkeep."
var keep_dare := {"on": false}
## The keep door behind the crystal shrine opens once the bottom of all three dungeons has been reached.
func keep_open() -> bool:
	return bool(G.flag("boss_blightcap")) and bool(G.flag("lumi_02")) and bool(G.flag("frost_bottom"))
## What she remembers on the way down, once for each floor.
func keep_seen(n: int) -> void:
	if G.flag("keep_seen_%d" % n):
		return
	G.set_flag("keep_seen_%d" % n)
	Sfx.mood("underkeep")
	await Story.scene("underkeep.enter" if n == 1 else "underkeep.floor-%d" % n)

# ---- bramble_08 and bramble_09: the warden's stair and the gate hall ----
func stair_open() -> bool:
	return bool(G.flag("bramble_08_started"))
func warden_alone() -> bool:
	return _going("bramble_08")
func warden_descent() -> void:
	await Hearts.event("bramble_08").descent()
## She is at the gate, not at home, while either event is open.
func bramble_at_gate() -> bool:
	return _going("bramble_08") or _going("bramble_09")
func bramble_missing() -> bool:
	return bramble_at_gate()
## After the truth and before the seal she keeps her distance.
func bramble_apart() -> bool:
	return bool(G.flag("bramble_08")) and not G.flag("bramble_09")
func crystal_there() -> bool:
	return _going("bramble_09") and G.have("frost-crystal") < 1
func take_crystal() -> void:
	Hearts.event("bramble_09").take_crystal()
## Ember casts the brass for the seal. True if that is what the talk was about.
func brass_for(who: String) -> bool:
	return who == "ember" and await Hearts.event("bramble_09").ask_ember()

## Walking into the gate hall.
func gate_enter() -> void:
	Hearts.event("bramble_09").is_casting = false
	await Hearts.event("bramble_08").gate_enter()
## Talking to her there. "leave" when the room should let Arabella out, otherwise null.
func gate_talk() -> Variant:
	if _going("bramble_08"):
		return await Hearts.event("bramble_08").truth()
	return await Hearts.event("bramble_09").gate_talk()
## How far the casting has come, 0 to 1, or -1 when nobody is casting.
func casting() -> float:
	return Hearts.event("bramble_09").casting()
## Every running frame in the gate hall. Returns the objective line.
func hold_tick(dt: float) -> String:
	return Hearts.event("bramble_09").hold_tick(dt)
## For tests: jump the casting forward to this second.
func hold_skip(to: float) -> void:
	Hearts.event("bramble_09").skip_to(to)
