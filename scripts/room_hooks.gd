class_name RoomHooks
extends RefCounted
## What the dungeon rooms do beyond standing there: which way out is shut and why, who comes along, what a chest holds, which scene
## plays when. The rooms themselves (plan, creatures, fittings, ways out) are data/rooms.json; there every function is written as
## "fn:..." and the working version of it is here. (Game/src/world/rooms.ts)
##
## RoomHooks.of("rootway-1") -> a Dictionary that may hold:
##   objective: func() -> String        the line at the top right
##   tick: func(dt) -> String           called every running frame; what it returns becomes the objective line
##   guest: func() -> String            a fairy who comes along for this room whatever the party ("" for nobody)
##   alone: func() -> bool              nobody walks with her here
##   enter, phase, won, thinned, cleared: func()   the first time in; the guardian at half; the guardian down; two or fewer creatures
##                                      left; all of them down. A story that returns "leave" sends her home afterwards.
##   safe: func() -> bool               the snowstorm does not bite
##   fittings: func() -> Array          instead of the room's own list, where it changes
##   need: { "2": func() -> String }    by the digit of the way out in the plan: why it is shut ("" when it is open)
##   things: { "x,y": { when, open, talk } }   by the cell; "x,y label" where two share one.
##                                      when: func() -> bool. open: func(). talk: func(room). absent: func() -> bool, not in the room at all.

static func _flag(k: String) -> bool:
	return bool(G.flag(k))

## Begun and not finished.
static func _going(event_id: String) -> bool:
	return _flag(event_id + "_started") and not _flag(event_id)

static func _text(v: Variant) -> String:
	return str(v) if v else ""

## A chest or a shrine that gives what it has once.
static func _once(id: String, give: Callable) -> Dictionary:
	return {
		"when": func() -> bool: return not _flag(id),
		"open": func() -> void:
			if not _flag(id):
				G.set_flag(id)
				give.call(),
	}

## A chest with something to keep: held up to be seen, a few words about it, and more if a fairy is with her who has any.
## Its flag is set when all that is over.
static func _found(id: String, picture: String, words: String, give: Callable, may := Callable()) -> Dictionary:
	return {
		"when": func() -> bool: return not _flag(id),
		"open": func() -> void:
			if _flag(id):
				return
			if may.is_valid() and not may.call():
				Hud.toast(Story.text("dungeon.sealed"), 1800)
				return
			Sfx.jingle("jingle-get")
			var put_down: Callable = await Hud.hold(picture, 400)
			await Story.tell(words)
			put_down.call()
			var party := str(G.s["party"]) if G.s["party"] else ""
			if party != "" and Story.has(words + "." + party):
				await Story.tell(words + "." + party)
			G.set_flag(id)
			give.call(),
	}

## The same for a charm: it goes in the bag, and the line below says what it does.
static func _charm(id: String, charm: String) -> Dictionary:
	return _found(id, Defs.GEAR[charm]["icon"], "find." + charm, func() -> void:
		G.give(charm)
		Hud.toast(Story.text("dungeon.charm", {"what": Lang.t(Defs.GEAR[charm]["name"]), "does": Lang.t(Defs.GEAR[charm]["text"])}), 4200))

## Something that does her good for ever: more Health or Vigor from this day on.
static func _lasting(id: String, picture: String, words: String, what: String, more: int) -> Dictionary:
	return _found(id, picture, words, func() -> void:
		G.s["max" + what] += more
		G.s[{"Hp": "hp", "Vigor": "vigor"}[what]] += more
		Sfx.play("cure")
		Hud.toast(Story.text("dungeon.lasting_" + what.to_lower(), {"n": more}), 3600))

static func of(room: String) -> Dictionary:
	if room.begins_with("keep-"):
		return _keep(int(room.trim_prefix("keep-")))
	match room:
		"rootway-1", "rootway-2", "rootway-store", "rootway-2b", "rootway-garden", "rootway-3": return _rootway(room)
		"hollow-1", "hollow-2": return _hollow(room)
		"shrine-1", "shrine-2": return _shrine(room)
		"vault-1", "vault-2", "vault-store", "vault-crane", "vault-3": return _vault(room)
		"vents-1", "vents-2": return _vents(room)
		"snowfield": return _snowfield()
		"grotto-1", "grotto-2", "grotto-3", "grotto-cistern", "grotto-wheels", "grotto-dark": return _grotto(room)
		"frost-1", "frost-den", "frost-store", "frost-lake", "frost-wolf", "frost-2", "frost-3": return _frost(room)
		"warden-1", "gate-hall", "gate-fight": return _gate(room)
	return {}

# ---------------- The Rootway ----------------
static func _rootway(room: String) -> Dictionary:
	match room:
		"rootway-1":
			return {
				"need": {
					"2": func() -> String: return "" if _flag("pip_05_started") else Story.text("room.rootway-1.need_down"),
					"3": func() -> String: return "" if _flag("ember_06_started") else Story.text("room.rootway-1.need_crack"),
					"4": func() -> String: return "" if _flag("rootway_short") else Story.text("room.rootway-1.need_trapdoor"),
				},
				"things": {"16,3": _charm("rootway_whetstone", "charm-whetstone"), "2,5": {
					"when": func() -> bool: return int(G.s["seen"].get("glowcaps", 0)) != int(G.s["day"]),
					"open": func() -> void:
						G.s["seen"]["glowcaps"] = int(G.s["day"])
						G.give("glowcap", 2)
						Hud.toast(Story.text("room.rootway-1.glowcaps"), 1800),
				}},
				"objective": func() -> String:
					if _going("pip_05"):
						return Story.text("room.rootway-1.goal_roots")
					return Story.text("room.rootway-1.goal_clear") if _flag("clear_rootway-1") else Story.text("room.rootway-1.goal"),
			}
		"rootway-2":
			return {
				"enter": func() -> Variant: return await Hearts.roots_descent(),
				"need": {"2": func() -> String: return "" if _flag("rootway_key") or _flag("boss_blightcap") else Story.text("room.rootway-2.need_key")},
				"things": {"13,2": _once("rootway_key", func() -> void:
					Sfx.play("puzzle-solved")
					await Story.tell("room.rootway-2.key"))},
				"objective": func() -> String:
					if not _flag("cut_rootway-2_3_2"):
						return Story.text("room.rootway-2.goal")
					return Story.text("room.rootway-2.goal_open" if _flag("rootway_key") or _flag("boss_blightcap") else "room.rootway-2.goal_locked"),
			}
		"rootway-store":
			return {
				"things": {"12,5": _found("has_pouch", "st-gear-seed-pouch", "find.seed-pouch", func() -> void: pass,
					func() -> bool: return _flag("clear_rootway-store"))},
				"objective": func() -> String: return Story.text("room.rootway-store.goal"),
			}
		"rootway-2b":
			return {
				"things": {"6,3": _charm("rootway_turnip", "charm-turnip")},
				"objective": func() -> String: return Story.text("room.rootway-2b.goal"),
			}
		"rootway-garden":
			return {
				"things": {"15,2": _once("rootway_garden_chest", func() -> void:
					G.s["dew"] += 120
					G.give("seed-heart-beet", 4)
					Hud.toast(Story.text("room.rootway-garden.chest"), 2600))},
				"objective": func() -> String: return Story.text("room.rootway-garden.goal"),
			}
	return {
		"need": {"2": func() -> String:
			if not _flag("boss_blightcap"):
				return Story.text("room.rootway-3.need")
			return "" if Hearts89.hollow_open() else Story.text("need.hollow")},
		# Pip comes along until she is struck down; from there to the end Arabella fights on alone.
		"guest": func() -> String: return "pip" if _going("pip_05") and not _flag("pip_05_down") else "",
		"alone": func() -> bool: return _flag("pip_05_down") and not _flag("pip_05"),
		"enter": func() -> Variant: return await Hearts.blight_start(),
		"phase": func() -> Variant: return await Hearts.blight_half(),
		"won": func() -> Variant: return await Hearts.blight_down(),
		"objective": func() -> String: return Story.text("room.rootway-3.goal_done") if _flag("boss_blightcap") else Story.text("room.rootway-3.goal"),
	}

# ---------------- The deep hollow (Pip's eighth) ----------------
static func _hollow(room: String) -> Dictionary:
	var alone := func() -> bool: return bool(Hearts89.hollow_alone())
	if room == "hollow-1":
		return {
			"alone": alone,
			"enter": func() -> Variant: return await Hearts89.hollow_descent(),
			"objective": func() -> String: return Story.text("room.hollow-1.goal_alone") if Hearts89.hollow_alone() else Story.text("room.hollow-1.goal"),
		}
	return {
		"alone": alone,
		"things": {
			"7,5": {"when": func() -> bool: return bool(Hearts89.pip_in_hollow()), "talk": func(_room: Node) -> Variant: return await Hearts89.hollow_talk()},
			"11,5": {"when": func() -> bool: return bool(Hearts89.dandelion_there()), "open": func() -> void: await Hearts89.pick_dandelion()},
		},
		"objective": func() -> String: return Story.text("room.hollow-2.goal_pip") if Hearts89.pip_in_hollow() else Story.text("room.hollow-2.goal"),
	}

# ---------------- The drowned shrine under the Grotto (Lumi's eighth) ----------------
static func _shrine(room: String) -> Dictionary:
	var guest := func() -> String: return _text(Hearts89.shrine_guest())
	if room == "shrine-1":
		return {
			"guest": guest,
			"enter": func() -> Variant: return await Hearts89.shrine_dark(),
			"objective": func() -> String: return Story.text("room.shrine-1.goal"),
		}
	return {
		"guest": guest,
		"enter": func() -> Variant: return await Hearts89.wick_start(),
		"won": func() -> Variant: return await Hearts89.wick_down(),
		"objective": func() -> String: return Story.text("room.shrine-2.goal_done") if _flag("boss_hollow-wick") else Story.text("room.shrine-2.goal"),
	}

# ---------------- The scrap vault under the forge (Ember's eighth) ----------------
static func _vault(room: String) -> Dictionary:
	var alone := func() -> bool: return bool(Hearts89.vault_alone())
	match room:
		"vault-1":
			return {
				"alone": alone,
				"enter": func() -> Variant: return await Hearts89.vault_enter(),
				"objective": func() -> String: return Story.text("room.vault-1.goal"),
			}
		"vault-2":
			return {"alone": alone, "objective": func() -> String: return Story.text("room.vault-2.goal")}
		"vault-store":
			return {
				"alone": alone,
				"things": {"11,5": _found("has_magnet_hoe", "st-tools-hoe", "find.magnet-hoe", func() -> void: pass, func() -> bool: return _flag("clear_vault-store"))},
				"objective": func() -> String: return Story.text("room.vault-store.goal_shut" if _flag("has_magnet_hoe") and not _flag("open_vault-store") else "room.vault-store.goal"),
			}
		"vault-crane":
			return {
				"alone": alone,
				"things": {"16,2": _found("has_counterweight", "st-items-2-ring-gears", "find.counterweight", func() -> void:
					Hud.toast(Story.text("dungeon.counterweight"), 3600))},
				"objective": func() -> String:
					if _flag("vault_short"):
						return Story.text("room.vault-crane.goal_done")
					return Story.text("room.vault-crane.goal" if _flag("has_magnet_hoe") else "room.vault-crane.goal_early"),
			}
	return {
		"alone": alone,
		"enter": func() -> Variant: return await Hearts89.ninety_nine_start(),
		"won": func() -> Variant: return await Hearts89.ninety_nine_down(),
		"objective": func() -> String: return Story.text("room.vault-3.goal_done") if _flag("boss_unfinished-99") else Story.text("room.vault-3.goal"),
	}

# ---------------- The ember vents (Ember's sixth) ----------------
static func _vents(room: String) -> Dictionary:
	var out := {
		"guest": func() -> String: return _text(Hearts67.vents_guest()),
		"tick": func(dt: float) -> String: return _text(Hearts67.core_tick(dt)),
		"objective": func() -> String: return _text(Hearts67.core_tick(0.0)),
	}
	if room == "vents-1":
		out["enter"] = func() -> Variant: return await Hearts67.vents_entered()
		out["things"] = {"2,3": {"when": func() -> bool: return bool(Hearts67.core_cage_open()), "open": func() -> void: await Hearts67.core_cage()}}
	return out

# ---------------- The snowfield (Bramble's fifth) ----------------
static func _snowfield() -> Dictionary:
	return {
		"need": {"1": func() -> String: return Story.text("room.snowfield.need") if _going("bramble_05") else ""},
		"guest": func() -> String: return "bramble" if _flag("bramble_05_mid") else "",
		"alone": func() -> bool: return not _flag("bramble_05_mid"),
		"safe": func() -> bool: return _flag("bramble_05_mid") or _flag("wolf_cloak"),
		"enter": func() -> Variant: return await Hearts.whiteout_lost(),
		"thinned": func() -> Variant: return await Hearts.whiteout_arrive(),
		"cleared": func() -> Variant: return await Hearts.whiteout_cave(),
		"objective": func() -> String: return Story.text("room.snowfield.goal_together") if _flag("bramble_05_mid") else Story.text("room.snowfield.goal"),
	}

# ---------------- The Sunken Grotto ----------------
static func _grotto(room: String) -> Dictionary:
	var ember_along := func() -> String: return "ember" if _going("ember_03") else ""
	match room:
		"grotto-1":
			return {
				"need": {"3": func() -> String: return "" if _flag("lumi_02_started") else Story.text("room.grotto-1.need")},
				"guest": ember_along,
				"objective": func() -> String: return Story.text("room.grotto-1.goal"),
			}
		"grotto-2":
			return {
				"guest": ember_along,
				"things": {
					"10,2": {"absent": func() -> bool: return not _flag("ember_03_started"), "when": func() -> bool: return _going("ember_03"), "open": func() -> void: await Tale.blueprint_found()},
					"8,2": _once("grotto_gallery_chest", func() -> void:
						G.s["dew"] += 100
						G.give("seed-pearl-peas", 4)
						Hud.toast(Story.text("room.grotto-2.gallery_chest"), 2600)),
					"13,2": _once("grotto_bottom", func() -> void:
						Stage.place.drain("c")   # and so the short way back is dry
						Hud.toast(Story.text("room.grotto-2.spring"), 3000)
						G.s["dew"] += 80),
				},
				"objective": func() -> String: return Story.text("room.grotto-2.goal_done") if _flag("grotto_bottom") else Story.text("room.grotto-2.goal"),
			}
		"grotto-cistern":
			return {
				"guest": ember_along,
				"things": {
					"8,4": _found("has_deep_can", "obj-watering-can", "find.deep-can", func() -> void: pass, func() -> bool: return _flag("clear_grotto-cistern")),
					"14,5": _charm("grotto_snowflake", "charm-snowflake"),
				},
				"objective": func() -> String: return Story.text("room.grotto-cistern.goal"),
			}
		"grotto-wheels":
			return {
				"guest": ember_along,
				"objective": func() -> String: return Story.text("room.grotto-wheels.goal_done" if _flag("open_grotto-wheels") else "room.grotto-wheels.goal"),
			}
		"grotto-dark":
			return {
				"things": {"13,4": _charm("grotto_plate", "charm-plate")},
				"objective": func() -> String: return Story.text("room.grotto-dark.goal"),
			}
	return {
		"need": {"2": func() -> String: return "" if Hearts89.shrine_open() else Story.text("need.shrine-stair")},
		"guest": func() -> String: return _text(Hearts89.shrine_guest()),
		"things": {
			"5,8": {"when": func() -> bool: return bool(Hearts89.sluice_there()), "open": func() -> void: await Hearts89.turn_sluice()},
			"7,2": {"when": func() -> bool: return not _flag("lumi_02"), "talk": func(there: Node) -> void:
				there.hint_stone()
				await Story.tell("room.grotto-3.lumi")},
		},
		"objective": func() -> String: return Story.text("room.grotto-3.goal_done") if _flag("lumi_02") else Story.text("room.grotto-3.goal"),
	}

# ---------------- The Frost Cavern ----------------
static func _frost(room: String) -> Dictionary:
	match room:
		"frost-1":
			return {
				"things": {"3,9": {"when": func() -> bool: return _going("bramble_02"), "talk": func(there: Node) -> void:
					var n: int = there.shatters
					if n >= 3:
						await Story.tell("room.frost-1.bramble_counts", {"n": n})
					else:
						await Story.tell("room.frost-1.bramble_broke" if n else "room.frost-1.bramble")}},
				"objective": func() -> String: return Story.text("room.frost-1.goal"),
			}
		"frost-den":
			return {
				"things": {"12,5": _once("frost_den_chest", func() -> void:
					G.s["dew"] += 120
					G.give("seed-frost-carrot", 4)
					Hud.toast(Story.text("room.frost-den.chest"), 2400))},
				"cleared": func() -> void: G.set_flag("wolf_den"),
				"objective": func() -> String: return Story.text("room.frost-den.goal"),
			}
		"frost-store":
			return {
				"things": {"2,4": _found("has_ice_shovel", "st-tools-canal-shovel", "find.ice-shovel", func() -> void: pass)},
				"objective": func() -> String: return Story.text("room.frost-store.goal"),
			}
		"frost-lake":
			return {
				"things": {"1,3": _lasting("frost_honey", "st-drops-honey", "find.honey-jar", "Hp", 5)},
				"objective": func() -> String: return Story.text("room.frost-lake.goal_done" if _flag("open_frost-lake") else "room.frost-lake.goal"),
			}
		"frost-wolf":
			return {
				"need": {"2": func() -> String: return "" if _wolf_gone() else Story.text("room.frost-wolf.need")},
				"enter": func() -> Variant:
					return null if _flag("boss_frost-wolf") else await Story.scene("room.frost-wolf.enter"),
				"won": func() -> Variant: return await Story.scene("room.frost-wolf.won"),
				"objective": func() -> String: return Story.text("room.frost-wolf.goal_done" if _flag("boss_frost-wolf") else "room.frost-wolf.goal"),
			}
		"frost-2":
			return {"objective": func() -> String: return Story.text("room.frost-2.goal")}
	return {
		"need": {
			"2": func() -> String: return "" if Hearts89.stair_open() else Story.text("need.warden-stair"),
			"3": func() -> String:
				if Hearts89.keep_open():
					return keep_ask()
				return Story.text("need.keep-door"),
			"4": func() -> String: return "" if _wolf_gone() else Story.text("room.frost-3.need_wolf"),
		},
		"things": {
			"4,6": {"when": func() -> bool: return bool(Hearts89.crystal_there()), "open": func() -> void: await Hearts89.take_crystal()},
			"10,5": {"when": func() -> bool: return not _flag("frost_seeds"), "open": func() -> void: await Tale.frost_seeds_found()},
			# A shell of old ice lies over the shrine until the wolf that keeps it cold has given way. (Bramble's seeds and crystal need no wolf.)
			"7,3": {"when": func() -> bool: return not _flag("frost_bottom"), "open": func() -> void:
				if not _flag("boss_frost-wolf"):
					await Story.tell("room.frost-3.shrine_ice")
					return
				G.set_flag("frost_bottom")
				Hud.toast(Story.text("room.frost-3.shrine"), 3600)
				G.s["dew"] += 80},
		},
		"objective": func() -> String: return Story.text("room.frost-3.goal" if _wolf_gone() else "room.frost-3.goal_ice"),
	}

## Is the way between the shrine and the howling floor open? Also for whoever touched the shrine before there was a wolf.
static func _wolf_gone() -> bool:
	return _flag("boss_frost-wolf") or _flag("frost_bottom")

## The Underkeep's doors ask once a visit before they let her through (build 17: it could be walked into by accident).
static func keep_ask() -> String:
	return "" if Hearts89.keep_dare["on"] else str(Hearts89.KEEP_ASK)

# ---------------- The warden's stair and the gate hall (Bramble's eighth and ninth), and the last fight ----------------
static func _gate(room: String) -> Dictionary:
	match room:
		"warden-1":
			return {
				"alone": func() -> bool: return bool(Hearts89.warden_alone()),
				"enter": func() -> Variant: return await Hearts89.warden_descent(),
				"objective": func() -> String: return Story.text("room.warden-1.goal"),
			}
		"gate-hall":
			return {
				# The gate itself changes: leaking mist, sealed with frost and brass, and after the good ending a Scowl blooming on the iron.
				"fittings": func() -> Array:
					var gate := "gate-flower" if _flag("ending_good") else ("gate-sealed" if _flag("bramble_09") else "gate-open-mist")
					var out := [["torch", 4, 1], ["torch", 12, 1], [gate, 8, 2]]
					if not _flag("bramble_09"):
						out.append_array([["imp-crack", 6, 1], ["imp-crack", 10, 1]])
					return out + [["brazier-lantern", 3, 3], ["brazier-lantern", 13, 3]],
				"need": {"2": keep_ask},
				"things": {
					"8,3": {"when": func() -> bool: return bool(Hearts89.bramble_at_gate()), "talk": func(_room: Node) -> Variant: return await Hearts89.gate_talk()},
					"8,2 Stand before the gate": {"when": func() -> bool: return bool(Finale.gate_answers()), "open": func() -> void: await Finale.face_gate()},
					"8,2 Look at the gate": {"when": func() -> bool: return not Finale.gate_answers() and not _flag("bramble_08_started"), "open": func() -> void:
						await Story.scene("finale.locked")},
				},
				"alone": func() -> bool: return true,
				"enter": func() -> Variant: return await Hearts89.gate_enter(),
				"tick": func(dt: float) -> String: return _text(Hearts89.hold_tick(dt)),
				"objective": func() -> String: return _text(Hearts89.hold_tick(0.0)),
			}
	return {
		"enter": func() -> Variant: return await Finale.finale_enter(),
		"won": func() -> Variant: return await Finale.finale_won(),
		"objective": func() -> String: return _text(Finale.finale_objective()),
	}

# ---------------- The Underkeep: the main way down, five floors ----------------
## The tools a floor's main way asks for, in the order she meets them. Never the magnet hoe: the vault opens late, and perhaps never.
const KEEP_TOOLS := {1: ["pouch", "can"], 2: ["pouch"], 3: ["can", "shovel"], 4: ["can"], 5: ["can", "pouch", "shovel"]}
const TOOL_FLAG := {"pouch": "has_pouch", "can": "has_deep_can", "shovel": "has_ice_shovel"}

static func _keep(n: int) -> Dictionary:
	var things := {}
	match n:
		2: things = {"2,8": _keep_box(2, 250), "14,2": _keep_box(6, 600)}
		3: things = {"15,2": _lasting("keep_clay_pot", "st-items-2-clay-pot", "find.clay-pot", "Vigor", 10)}
		4: things = {"2,8": _keep_box(4, 400), "16,2": _lasting("keep_frost_lily", "st-items-2-frost-lily", "find.frost-lily", "Hp", 5)}
	return {
		"enter": func() -> Variant: return await Hearts89.keep_seen(n),
		"things": things,
		"objective": func() -> String:
			# somebody who came down before there were tools to find is told where the one she lacks lies
			if not _flag("keep_short_%d" % n):
				for t: String in KEEP_TOOLS[n]:
					if not _flag(TOOL_FLAG[t]):
						return Story.text("room.keep.need_" + t)
			return Story.text("room.keep.goal_winch") if n == 2 or n == 4 else Story.text("room.keep.goal", {"n": n}),
	}

static func _keep_box(which: int, dew: int) -> Dictionary:
	return _once("keep_box_%d" % which, func() -> void:
		G.s["dew"] += dew
		var coin := str(Story.line_at("keep.strongbox", (which / 2) % 2).get("text", ""))
		Hud.toast(Story.text("room.keep.box", {"what": coin, "dew": dew}), 4200))
