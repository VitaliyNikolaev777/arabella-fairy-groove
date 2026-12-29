extends Node
## The last fight and what leads up to it: the gate, the Empress Shadow's five stages, the friends who come in, and which ending plays.
## (Game/src/story/finale.ts) The endings and the credits are files of their own in story/endings/, the tenth friendship events in
## story/events/<fairy>_10.gd, and what a friend does in the hall in story/friend_in_hall.gd. The words are in story/text (finale, ending).

## The four tenth events.
const EVENTS10 := ["pip_10", "ember_10", "lumi_10", "bramble_10"]
## The Shadow's stages and the friend who breaks each one. The fifth, the Crown, is Arabella's alone.
const FRIEND_OF := {"legion": "pip", "forge": "ember", "night": "lumi", "frost": "bramble"}
const STAGES := ["legion", "forge", "night", "frost", "crown"]

## How often each friend's help was asked for ("pip-asked") and how often it landed ("pip"), this fight. For the checks.
var HELPED: Dictionary = {}

## The endings and the credits, made once and kept: an event that is dropped while it waits never goes on.
var _endings: Dictionary = {}

func _ready() -> void:
	for id in ["good", "tsundere", "thorn", "credits"]:
		_endings[id] = load("res://story/endings/%s.gd" % id).new()

# ---- shared by the tenth events ----
## The vow at the end of a tenth event. The two stand close to the camera, cut at the knee, in front of the view: drawn small they
## stood on a hillside or hung in the air over the road. Finishes the event.
func vow(fairy: String, picture: String) -> void:
	Sfx.mood("vow")
	await Hud.backdrop(picture, 500, [["st-cutscene-pairs-vow-" + fairy, 0.5, false, true]])
	await Story.scene(fairy + "_10.vow")
	await Hud.backdrop("")
	G.complete_event(fairy + "_10")
	Sfx.play("jingle-vow")

## From anywhere to the Manor's front step, with the screen already dark. Returns once the farm is standing.
func to_manor() -> void:
	if not Stage.is_active("Farm"):
		await Stage.main.goto_farm(true)

## Arabella in one of her painted story poses for a moment, where she stands in the world: her own figure steps aside and the picture
## (st-arabella-story-<pose>) stands in its place, then she is herself again.
func strike_pose(pose: String, ms := 1400) -> void:
	var p: Variant = Stage.place.get("player") if Stage.place != null and is_instance_valid(Stage.place) else null
	if not (p is Player):
		return
	var her: Player = p
	var key := "st-arabella-story-%s%s" % [pose, "-left" if her.side == "left" else ""]
	var picture := Tex.tex(key)
	if picture == null:
		return
	var old := her.get_node_or_null("StoryPose")
	if old:
		old.free()
	# lying down she fills her picture from edge to edge, so at the standing size she was longer than the bed
	var shown: float = her.sprite.texture.get_height() * absf(her.sprite.scale.y)
	var size := Npc.pose_size(key, Npc.stand_height("arabella"), shown * (0.85 if pose == "asleep" else 1.2))
	var img := Sprite2D.new()
	img.name = "StoryPose"
	img.texture = picture
	img.centered = false
	img.scale = Vector2(size / picture.get_width(), size / picture.get_height())
	img.offset = Vector2(-0.5 * picture.get_width(), -420.0 / 432.0 * picture.get_height())
	her.add_child(img)
	her.sprite.visible = false
	var t := img.create_tween()
	t.tween_interval(ms / 1000.0)
	t.tween_callback(func() -> void:
		her.sprite.visible = true
		img.queue_free())

## What stands about for the tenth events, and what they leave there for good.
func marks10(place: String, layer: String) -> Array:
	return Hearts67.event_marks(EVENTS10, place, layer)

## What the tenth events send in the morning. Returns notes for the morning line.
func deliveries10() -> Array:
	var notes: Array = []
	if G.flag("shared_field") and int(G.s["day"]) % 4 == 0:
		G.s["dew"] += 150
		notes.append(Story.text("pip_10.note_morning"))
	if G.flag("midwinter_bloom") and G.flag("snow_orchard") and G.season() == "Winter" and int(G.s["day"]) % 3 == 0:
		G.give("frostbloom", 3)
		notes.append(Story.text("bramble_10.note_morning"))
	return notes

# ---- the gate ----
## The gate answers once the Summons has come, or once she has walked the Underkeep to its foot; not while Bramble is still at it.
## On the last morning of the five-year limit it answers whoever she is.
func gate_answers() -> bool:
	if G.flag("last_day"):
		return true
	var bramble_there: bool = Hearts89.bramble_at_gate()
	return (bool(G.flag("all_09")) or bool(G.flag("keep_seen_5"))) and not bramble_there

func _hearts(test: Callable) -> bool:
	return G.FAIRIES.all(func(f: String) -> bool: return test.call(int(G.s["hearts"][f])))

## Standing before the gate.
func face_gate() -> void:
	# One question before the end of the story: a careless press could spend the whole playthrough. On the last morning there is nothing left to put off.
	if not G.flag("last_day"):
		var go: int = await Hud.choose(Story.text("finale.ask"), Story.texts("finale.answers"))
		if go != 1:
			return
	G.locked += 1
	Sfx.mood("gate-hall")
	if G.flag("fought_shadow"):
		await Story.scene("finale.again")
	else:
		await Story.scene("finale.gate")
		# Nobody is close to her: the Shadow offers its hand.
		if _hearts(func(h: int) -> bool: return h <= 4):
			var picked: Array = await Story.scene("finale.offer")
			if "hand" in picked:
				await _endings["thorn"].run()
				G.locked -= 1
				return
	# All five stages, always. A friend at ten does not take her stage away before it starts: she comes in half way through and breaks it.
	Boss.EMPRESS_STAGES = STAGES.duplicate()
	G.set_flag("boss_empress-shadow", 0)
	G.set_flag("fought_shadow")
	Sfx.play("door")
	await Hud.fade(true, 0.35)
	await Stage.main.goto_dungeon("gate-fight", [8, 8], false)
	G.locked -= 1

# ---- the fight ----
## The stages a friend will break: the ones whose friend is at ten hearts.
func allied_stages() -> Array:
	return FRIEND_OF.keys().filter(func(stage: String) -> bool: return G.s["hearts"][FRIEND_OF[stage]] >= 10)

## Walking into the fight. Nobody is there yet: each friend at ten arrives when her own stage is half gone.
func finale_enter() -> void:
	HELPED.clear()
	G.locked += 1
	Sfx.mood("boss-empress")
	await stage_begins(Boss.EMPRESS_STAGES[0])
	G.locked -= 1

## Half of a stage is gone and its friend is at ten: she comes into the hall, breaks what is left of it, and stays to help.
func ally_breaks(stage: String) -> void:
	if not FRIEND_OF.has(stage):
		return
	var fairy: String = FRIEND_OF[stage]
	Sfx.play("fairy-arrive")
	Sfx.mood("event-warm")
	if Stage.is_active("Dungeon"):
		var friend := FriendInHall.new(Stage.place, fairy)
		Stage.place.sorted_layer().add_child(friend)
		friend.land()
	await Story.scene("finale." + fairy)
	Sfx.play("phase-break")

## What is said as a stage begins. Each has its own recording over the same minute of her theme.
func stage_begins(stage: String) -> void:
	Sfx.mood("boss-empress-crown" if stage == "crown" else "empress-" + stage)
	Sfx.play("empress-laugh", 0.7)
	Sfx.play("empress-stage-shift", 0.8)
	Hud.toast(Story.line_at("finale.stage", STAGES.find(stage)).get("text", ""), 4200)
	await Story.scene("finale." + stage)

func finale_objective() -> String:
	return Story.text("finale.goal_after" if G.flag("boss_empress-shadow") else "finale.goal_fight")

## The Shadow is down. All four friends at ten: the good ending. Otherwise the other one. "leave" takes her home.
func finale_won() -> String:
	G.locked += 1
	if _hearts(func(h: int) -> bool: return h >= 10):
		await _endings["good"].run()
	else:
		await _endings["tsundere"].run()
	Hud.objective = ""
	G.locked -= 1
	return "leave"

## The credits; `short` is the two pages of the Thorn ending.
func credits(short := false) -> void:
	await _endings["credits"].run(short)

## The last picture, held until a button is pressed.
func end_card() -> void:
	await Hud.backdrop("bg-story-end-card", 900)
	await Hud.say([{"who": "", "text": Story.one("shell.end-card")["text"]}])
