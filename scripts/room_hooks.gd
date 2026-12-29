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
##                                      when: func() -> bool. open: func(). talk: func(room).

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

static func of(room: String) -> Dictionary:
	if room.begins_with("keep-"):
		return _keep(int(room.trim_prefix("keep-")))
	match room:
		"rootway-1", "rootway-2", "rootway-2b", "rootway-3": return _rootway(room)
		"hollow-1", "hollow-2": return _hollow(room)
		"shrine-1", "shrine-2": return _shrine(room)
		"vault-1", "vault-2", "vault-3": return _vault(room)
		"vents-1", "vents-2": return _vents(room)
		"snowfield": return _snowfield()
		"grotto-1", "grotto-2", "grotto-3": return _grotto(room)
		"frost-1", "frost-den", "frost-2", "frost-3": return _frost(room)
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
				},
				"things": {"2,5": {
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
				"objective": func() -> String: return Story.text("room.rootway-2.goal"),
			}
		"rootway-2b":
			return {"objective": func() -> String: return Story.text("room.rootway-2b.goal")}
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
					"10,2": {"when": func() -> bool: return _going("ember_03"), "open": func() -> void: await Tale.blueprint_found()},
					"13,2": _once("grotto_bottom", func() -> void:
						Hud.toast(Story.text("room.grotto-2.spring"), 3000)
						G.s["dew"] += 80),
				},
				"objective": func() -> String: return Story.text("room.grotto-2.goal_done") if _flag("grotto_bottom") else Story.text("room.grotto-2.goal"),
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
		"frost-2":
			return {"objective": func() -> String: return Story.text("room.frost-2.goal")}
	return {
		"need": {
			"2": func() -> String: return "" if Hearts89.stair_open() else Story.text("need.warden-stair"),
			"3": func() -> String:
				if Hearts89.keep_open():
					return keep_ask()
				return Story.text("need.keep-door"),
		},
		"things": {
			"4,6": {"when": func() -> bool: return bool(Hearts89.crystal_there()), "open": func() -> void: await Hearts89.take_crystal()},
			"10,5": {"when": func() -> bool: return not _flag("frost_seeds"), "open": func() -> void: await Tale.frost_seeds_found()},
			"7,3": _once("frost_bottom", func() -> void:
				Hud.toast(Story.text("room.frost-3.shrine"), 3600)
				G.s["dew"] += 80),
		},
		"objective": func() -> String: return Story.text("room.frost-3.goal"),
	}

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
static func _keep(n: int) -> Dictionary:
	var winch := n == 2 or n == 4
	var out := {
		"enter": func() -> Variant: return await Hearts89.keep_seen(n),
		"objective": func() -> String: return Story.text("room.keep.goal_winch") if winch else Story.text("room.keep.goal", {"n": n}),
	}
	if winch:
		var dew := 250 if n == 2 else 400
		out["things"] = {"2,8": _once("keep_box_%d" % n, func() -> void:
			G.s["dew"] += dew
			var coin := str(Story.line_at("keep.strongbox", n % 2).get("text", ""))
			Hud.toast(Story.text("room.keep.box", {"what": coin, "dew": dew}), 4200))}
	return out
