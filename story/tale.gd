extends Node
## Everything that is said and given outside the friendship events. Other scripts call it here, by these names; the work is done in
## a file for each subject beside this one. (Game/src/story/script.ts)
##   opening.gd     the intro and the welcome sheet
##   talk.gd        the four fairies: which event a word with her starts, small talk, asking her along
##   neighbours.gd  the seven neighbours, strangers, a look round their places
##   gifts.gd       giving things
##   birthdays.gd   the fairies' and Arabella's own
##   post.gd        letters and what comes with them
##   mornings.gd    what happens on waking
##   looks.gd       furniture and books
## The friendship events themselves are in story/events/, and Hearts starts them. The words are in story/text/.

const Opening := preload("res://story/opening.gd")
const Talk := preload("res://story/talk.gd")
const Neighbours := preload("res://story/neighbours.gd")
const Gifts := preload("res://story/gifts.gd")
const Birthdays := preload("res://story/birthdays.gd")
const Post := preload("res://story/post.gd")
const Mornings := preload("res://story/mornings.gd")
const Looks := preload("res://story/looks.gd")

var opening := Opening.new()
var talk := Talk.new()
var neighbours := Neighbours.new()
var gifts := Gifts.new()
var birthdays := Birthdays.new()
var post := Post.new()
var mornings := Mornings.new()
var looks := Looks.new()

## fairy -> [season, day]
var BIRTHDAYS: Dictionary = Birthdays.BIRTHDAYS

# ---- the opening ----
func intro() -> void:
	await opening.intro()
func welcome() -> void:
	await opening.welcome()

# ---- talking to the four ----
## The count of thistles is read from the flag thistles_planted; the argument is not needed.
func talk_pip(_count_planted: Variant = null) -> void:
	await talk.talk_pip()
## has_canal: a canal has been dug on the farm.
func talk_ember(has_canal := false) -> void:
	await talk.talk_ember(has_canal)
func talk_lumi() -> void:
	await talk.talk_lumi()
func talk_bramble() -> void:
	await talk.talk_bramble()
## aside: the companion button, anywhere: only chat, a gift, or sending her home.
func chat_or_join(id: String, aside := false) -> void:
	await talk.chat_or_join(id, aside)
func small_talk(id: String) -> void:
	await talk.small_talk(id)
## Fill the meter. True when it is now full.
func warm(id: String, n: int) -> bool:
	return talk.warm(id, n)
func ready_word(id: String, full: bool) -> void:
	await talk.ready_word(id, full)
## Arabella has set her own mind on this fairy's next event before its season: the menu names it.
func planned(id: String) -> bool:
	return talk.planned(id)
## She has an event ready or under way, so she stays home for it.
func quest_busy(id: String) -> bool:
	return talk.quest_busy(id)
## A companion whose next event has just come ready says so and goes home.
func home_call() -> void:
	await talk.home_call()

# ---- everybody else ----
func talk_at(who: String, place: String) -> void:
	await neighbours.talk_at(who, place)
func visit_home(who: String) -> void:
	await neighbours.visit_home(who)

# ---- gifts and birthdays ----
func gift(id: String) -> void:
	await gifts.gift(id)
func gift_villager(who: String) -> void:
	await gifts.gift_villager(who)
func giftable(id: String) -> Array:
	return gifts.giftable(id)
## Called from the farm when nothing else is going on: birthdays and Fair day remembered.
func birthday_note() -> void:
	await birthdays.note()
## Talking to a fairy on her day. True if something came of it.
func birthday(id: String) -> bool:
	return await birthdays.birthday(id)
func birthday_line(f: String) -> String:
	return birthdays.journal_line(f)
func arabella_birthday(bedtime := false) -> bool:
	return await birthdays.arabella(bedtime)

# ---- the day ----
func morning(fainted := false, real := true) -> void:
	await mornings.morning(fainted, real)
func read_post() -> void:
	await post.read_post()
## Going to bed on the day of the pepper jam.
func pepper_night() -> void:
	await Hearts.part("pip_03", "night")

# ---- looking at things ----
func look_at(kind: String) -> bool:
	return await looks.look_at(kind)
func bookcase() -> bool:
	return await looks.bookcase()
## Her remark the first time a pipe or a canal has to be hopped: a speech bubble over her head.
func hop_line() -> String:
	return str(next_of("bark.arabella.hop").get("text", ""))
## The first line of the next version of an exchange; {} when there is none.
func next_of(id: String) -> Dictionary:
	var versions := Story.rows(id)
	if versions.is_empty():
		return {}
	var n := int(G.flag("said_" + id))
	G.set_flag("said_" + id, n + 1)
	var v: Variant = versions[n % versions.size()]
	return v[0] if v is Array else v

# ---- what the farm and the dungeon call in the middle of the first three events of each fairy ----
# pip_01: a thistle went into the ground
func refresh_objective(planted: int) -> void:
	Hearts.part("pip_01", "show_goal", [planted])
# pip_02: the third slime is in the basket
func slimes_rescued() -> void:
	await Hearts.part("pip_02", "slimes_rescued")
# ember_01: trying the workbench. True when it is open.
func use_workbench() -> bool:
	return await Hearts.part("ember_01", "try_workbench", [], true)
# ember_03: the brass tube in the Grotto
func blueprint_found() -> void:
	await Hearts.part("ember_03", "blueprint_found")
# lumi_01: a night crop went into the ground
func lumi_sown() -> void:
	Hearts.part("lumi_01", "sown")
# lumi_02: the last tune in the quiet wing
func stones_solved() -> void:
	await Hearts.part("lumi_02", "stones_solved")
# bramble_02: the small chest in the Frost Cavern
func frost_seeds_found() -> void:
	await Hearts.part("bramble_02", "seeds_found")
