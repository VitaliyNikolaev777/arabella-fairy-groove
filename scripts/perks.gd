class_name Perks
## What each fairy is good for when she walks with Arabella, besides the company. The numbers are here, the words in
## story/text/<language>/party.json (party.perk.<name>).

## Ember: work on the farm takes this share of its Vigor.
const EMBER_WORK := 0.5
## Pip: this many pep talks of her own each day, on top of Arabella's one.
const PIP_TALKS := 2
## Bramble: what everything costs in a shop with her looking at the shopkeeper.
const BRAMBLE_PRICE := 0.9
## Lumi: hours past midnight before Arabella drops where she stands.
const LUMI_HOURS := 2

static func with(who: String) -> bool:
	return str(G.s["party"]) == who

## What she is good for is explained the first time she comes along, and not again.
static func first_time(who: String) -> bool:
	if G.flag("told_perk_" + who):
		return false
	G.set_flag("told_perk_" + who)
	return true

# ---- Ember ----
static var _owed := 0.0
## What a piece of farm work costs today. Halves are saved up, so two small jobs cost one Vigor.
static func work(vigor: int) -> int:
	if not with("ember") or vigor <= 0:
		return vigor
	_owed += vigor * EMBER_WORK
	var now := int(floorf(_owed + 0.001))
	_owed -= now
	return now

## Now and then she has something to say about it, once a day. A line that is about a tool carries "held".
static func at_work() -> void:
	if not with("ember") or randf() > 0.2 or int(G.s["seen"].get("perk_ember", 0)) == int(G.s["day"]):
		return
	if _aloud("perk.ember.work", func(l: Dictionary) -> bool: return not l.has("held") or G.selected() in str(l["held"]).split(" ")):
		G.s["seen"]["perk_ember"] = int(G.s["day"])

## One line of a list over the head of whoever walks with her. False when there is nobody, or nothing fits.
static func _aloud(id: String, fits: Callable) -> bool:
	var at := Stage.place
	if at == null or not is_instance_valid(at) or not at.get("friend") or Time.get_ticks_msec() < Bark.speaking_until:
		return false
	var all := Story.rows(id).filter(fits)
	if all.is_empty():
		return false
	var who: Companion = at.friend
	Bark.say(at, who.x, who.y - Npc.head_lift(who.id), str(all.pick_random()["text"]), Companion.VOICE)
	return true

# ---- Bramble ----
static func price(dew: int) -> int:
	return int(ceil(dew * BRAMBLE_PRICE)) if with("bramble") else dew

## The first time each day a counter is opened with her there: a word from her, from Barnaby when it is his counter, and why everything
## is cheaper. The handcart has nobody behind it to stare at, so there it is only the note. Lines for Barnaby's shop alone carry "at".
static func at_counter(where := "shop") -> void:
	if not with("bramble"):
		return
	if where != "cart" and G.once_per_day("perk_bramble_said"):
		var hers: Array = Story.rows("perk.bramble.shop").filter(func(l: Dictionary) -> bool: return where == "moss" or not l.has("at"))
		var told: Array = [] if where != "moss" else [Story.one("perk.barnaby.shop")]
		if not hers.is_empty():
			told.append(hers.pick_random())
		told = told.filter(func(l: Dictionary) -> bool: return not l.is_empty())
		if not told.is_empty():
			await Hud.say(told)
	if G.once_per_day("perk_bramble"):
		Hud.toast(Story.text("party.note_bramble_price") if where == "cart" else str(Story.one("party.note_bramble_price").get("text", "")), 2500)   # under 2600: it passes by itself

# ---- Lumi ----
## The minute of the day at which she falls asleep on her feet. Sending Lumi home after midnight does not drop her at once.
static func day_end() -> float:
	if with("lumi") and G.s["minutes"] >= 24 * 60 - 1:
		if int(G.s["seen"].get("late", 0)) != int(G.s["day"]):
			G.s["seen"]["late"] = int(G.s["day"])
			Hud.toast(str(Story.one("party.note_lumi_late").get("text", "")), 2500)
	var late: bool = with("lumi") or int(G.s["seen"].get("late", 0)) == int(G.s["day"])
	return (24 + (LUMI_HOURS if late else 0)) * 60.0

## A little later she says something about the hour, once a night. Lines about the sky and the soil carry "at": outside.
static func small_hours() -> bool:
	if not with("lumi") or G.s["minutes"] < 24 * 60 + 12 or int(G.s["seen"].get("perk_lumi", 0)) == int(G.s["day"]):
		return false
	var out: bool = Stage.is_active("Farm") or (Stage.is_active("Place") and not Stage.place.get("_indoors"))
	if not _aloud("perk.lumi.late", func(l: Dictionary) -> bool: return out or not l.has("at")):
		return false
	G.s["seen"]["perk_lumi"] = int(G.s["day"])
	return true

# ---- Pip ----
static func pip_talks_left() -> int:
	if not with("pip"):
		return 0
	return PIP_TALKS - (int(G.s["seen"].get("pip_peps", 0)) if int(G.s["seen"].get("pip_pep_day", 0)) == int(G.s["day"]) else 0)

static func pip_talked() -> void:
	var n := PIP_TALKS - pip_talks_left() + 1
	G.s["seen"]["pip_pep_day"] = int(G.s["day"])
	G.s["seen"]["pip_peps"] = n
