extends Node
## Achievements and the counters behind them. Earned once per machine, not per save slot, as on Steam. (Game/src/core/achieve.ts)

signal awarded(id: String, name: String)

## What the farm knows that the save does not say outright; the farm fills it in each morning.
var farm_facts := {"canals": 0, "uphill": false, "selfWater": false, "zones": 0}

func earned(id: String) -> bool:
	return Prefs.get_pref("achievements", {}).has(id)

func award(id: String) -> void:
	if earned(id):
		return
	for a in Defs.ACHIEVEMENTS:
		if a[0] == id:
			var got: Dictionary = Prefs.get_pref("achievements", {})
			got[id] = int(Time.get_unix_time_from_system())
			Prefs.set_pref("achievements", got)
			awarded.emit(id, a[1])

## Count something that happened (a harvest, a perfect brace). Kept in the save.
func count(what: String, n := 1) -> int:
	G.s["stats"][what] = counted(what) + n
	check()
	return G.s["stats"][what]

func counted(what: String) -> int:
	return int(G.s["stats"].get(what, 0))

## Look over the save and hand out whatever is due. Cheap; called on counters and once a second.
func check() -> void:
	var s := G.s
	if counted("harvest") >= 1: award("first-turnip")
	if counted("harvest") >= 1000: award("harvest-1000")
	for f in G.FAIRIES:
		if s["hearts"][f] >= 10: award(f + "-10")
	if G.flag("all_03"): award("all-3")
	if farm_facts.zones >= 9: award("clear-zones")
	if farm_facts.canals >= 50: award("canal-50")
	if farm_facts.uphill: award("pipe-uphill")
	if farm_facts.selfWater: award("self-water")
	if ["lever", "frog", "windmill", "waterwheel", "steam", "turbine", "moon"].all(func(p: String) -> bool: return bool(G.flag("built_%s-pump" % p))): award("all-pumps")
	if Defs.DISHES.keys().all(func(d: String) -> bool: return bool(G.flag("cooked_" + d))): award("all-dishes")
	var kept := 0
	for k in s["pantry"] + s["basket"]:
		if Defs.DISHES.get(k["id"], {}).get("keeps"): kept += k["n"]
	if kept >= 10: award("preserves")
	if counted("scoop") >= 20: award("slime-rescue")
	if G.flag("wolf_den"): award("wolf-truce")
	if counted("brace") >= 50: award("perfect-brace")
	if G.flag("boss_blightcap"): award("boss-blightcap")
	if G.flag("boss_unfinished-99"): award("boss-99")
	if G.flag("boss_hollow-wick"): award("boss-wick")
	if G.flag("solo_shadow"): award("solo-shadow")
	if G.flag("ending_good"): award("good-ending")
	if G.flag("shy_seed") and s["hearts"]["pip"] >= 10: award("shy-seed")
