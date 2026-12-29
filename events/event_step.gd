@tool
class_name EventStep
extends Resource
## One step of a hand-made event. Choose what it does in `do`; only the boxes that belong to it are shown.

enum Do { SAY, WRITTEN_SCENE, CHOOSE, IF, GIVE, TAKE, DEW, SET_FLAG, PAINTING, FADE, WAIT, SOUND, MOOD, NOTE, OBJECTIVE, AFFECTION, RECIPE, WALK_ON, WALK_OFF, GO, STORY_EVENT, FINISH_EVENT, READ_LETTER, STOP }
const WHO := ",Arabella,Pip,Ember,Lumi,Bramble,Barnaby,Saffron,Nerine,Vesper,Rivet,Maris,Chime,Sprocket"
const FACES := "neutral,joy,blush,pout,anger,smug,surprise,worry,sadness,sleepy"
const PEOPLE := "pip,ember,lumi,bramble,barnaby,saffron,nerine,vesper,rivet,maris,chime"
## Which boxes each kind of step uses.
const USES := {
	Do.SAY: ["who", "face", "text"], Do.WRITTEN_SCENE: ["id"], Do.CHOOSE: ["text", "options"], Do.IF: ["when", "then", "otherwise"],
	Do.GIVE: ["id", "amount"], Do.TAKE: ["id", "amount"], Do.DEW: ["amount"], Do.SET_FLAG: ["id", "amount"],
	Do.PAINTING: ["id", "seconds"], Do.FADE: ["to_black", "seconds"], Do.WAIT: ["seconds"], Do.SOUND: ["id"], Do.MOOD: ["id"],
	Do.NOTE: ["text", "seconds"], Do.OBJECTIVE: ["text"], Do.AFFECTION: ["person", "amount"], Do.RECIPE: ["id"],
	Do.WALK_ON: ["person"], Do.WALK_OFF: [], Do.GO: ["where", "id"], Do.STORY_EVENT: ["id"], Do.FINISH_EVENT: ["id"],
	Do.READ_LETTER: ["text"], Do.STOP: [],
}
const HINTS := {
	Do.WRITTEN_SCENE: "A scene id from story/text/en, such as pip_04.start", Do.GIVE: "An item id, such as honey or seed-star-corn", Do.TAKE: "An item id. The event stops here if she does not have enough",
	Do.SET_FLAG: "Any name you like. Amount is its value, 0 clears it", Do.PAINTING: "A painting's name, such as bg-story-porch. Empty takes it away", Do.SOUND: "A sound's name, such as coin or door",
	Do.MOOD: "Story music, such as event-warm, event-comic, event-sad, event-tense", Do.RECIPE: "A dish id, such as honey-tart", Do.GO: "Yard: pip ember lumi bramble shop copperfall manor. Dungeon: a room id such as grotto-1",
	Do.STORY_EVENT: "A file in story/events, such as pip_04", Do.FINISH_EVENT: "Gives the heart of that event, such as pip_04",
}

@export var do: Do = Do.SAY:
	set(v):
		do = v
		notify_property_list_changed()
@export var who := "Arabella"
@export_enum("neutral", "joy", "blush", "pout", "anger", "smug", "surprise", "worry", "sadness", "sleepy") var face := "neutral"
@export_multiline var text := ""
@export var id := ""
@export var amount := 1
@export var seconds := 0.5
@export var to_black := true
@export_enum("pip", "ember", "lumi", "bramble", "barnaby", "saffron", "nerine", "vesper", "rivet", "maris", "chime") var person := "pip"
@export_enum("farm", "yard", "indoors", "dungeon") var where := "farm"
## The answers. The first one is also what backing out means, so make it the harmless one.
@export var options: Array[EventOption] = []
@export var when: EventCondition
@export var then: Array[EventStep] = []
@export var otherwise: Array[EventStep] = []

func _validate_property(p: Dictionary) -> void:
	if p["usage"] & PROPERTY_USAGE_SCRIPT_VARIABLE and p["name"] != "do" and not p["name"].begins_with("_"):
		if not p["name"] in USES[do]:
			p["usage"] = PROPERTY_USAGE_STORAGE   # kept, not shown
	if p["name"] == "who":
		p["hint"] = PROPERTY_HINT_ENUM
		p["hint_string"] = WHO
	if p["name"] == "id" and HINTS.has(do):
		p["hint"] = PROPERTY_HINT_PLACEHOLDER_TEXT
		p["hint_string"] = HINTS[do]

## Run a list of steps. False when a step stopped the event.
static func run_all(steps: Array, state: Dictionary) -> bool:
	for st: EventStep in steps:
		if st and not await st.run(state):
			return false
	return true

## `state` lives for one run of the event: who has walked on.
func run(state: Dictionary) -> bool:
	match do:
		Do.SAY:
			await Hud.say([{"who": who, "text": text, "face": face}])
		Do.WRITTEN_SCENE:
			if not Story.has(id):
				push_warning("No written scene called \"%s\"" % id)
			elif Story.rows(id)[0] is Array:
				await Story.turn(id)
			else:
				await Story.scene(id)
		Do.CHOOSE:
			if options.is_empty():
				return true
			var pick: int = await Hud.choose(text, options.map(func(o: EventOption) -> String: return o.text if o else ""))
			return options[pick] == null or await run_all(options[pick].steps, state)
		Do.IF:
			return await run_all(then if when == null or when.met() else otherwise, state)
		Do.GIVE:
			G.give(id, amount)
			Sfx.play("pickup")
			Hud.toast("+%d %s" % [amount, Defs.item(id)["name"]], 1800)
		Do.TAKE:
			if G.have(id) < amount:
				return false
			G.give(id, -amount)
		Do.DEW:
			G.s["dew"] = maxi(0, G.s["dew"] + amount)
			Sfx.play("coin")
		Do.SET_FLAG:
			G.set_flag(id, amount)
		Do.PAINTING:
			await Hud.backdrop(id, int(seconds * 1000))
		Do.FADE:
			await Hud.fade(to_black, seconds)
		Do.WAIT:
			await Hud.get_tree().create_timer(seconds).timeout
		Do.SOUND:
			Sfx.play(id)
		Do.MOOD:
			Sfx.mood(id)
		Do.NOTE:
			Hud.toast(text, int(maxf(seconds, 1.0) * 1000))
		Do.OBJECTIVE:
			Hud.objective = text
		Do.AFFECTION:
			if person in G.FAIRIES:
				Tale.warm(person, amount)
		Do.RECIPE:
			if not id in G.s["recipes"]:
				G.s["recipes"].append(id)
				Sfx.play("quest-done")
		Do.WALK_ON:
			state["guest"] = await Stage.caller(person)
		Do.WALK_OFF:
			if state.has("guest"):
				await (state["guest"] as Callable).call()
				state.erase("guest")
		Do.GO:
			state["left"] = true
			match where:
				"farm": await Stage.home()
				"yard": await Stage.to_place(id)
				"indoors": await Stage.to_room(id)
				"dungeon": await Stage.to_dungeon(id)
		Do.STORY_EVENT:
			await Hearts.play(id)
		Do.FINISH_EVENT:
			G.complete_event(id)
		Do.READ_LETTER:
			await Hud.read("letter", Array(text.split("\n\n")))
		Do.STOP:
			return false
	return true
