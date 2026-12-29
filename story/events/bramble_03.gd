extends StoryEvent
## bramble_03: Frost Tea  (Bramble, heart 3: from now on she can walk along)
## Starts: the morning after Push Gently Arabella decides on it herself (.plan); then talking to Bramble in Winter with Frost Tea (1 Frostbloom, 1 Honey) in the basket or the pantry.
## The player: says nothing, three times running. Any other answer begins the silence again.
## Scenes (story/text/<language>/bramble_03.json): .plan (a morning), .no_tea, .start, .answers_1 .answers_2 .answers_3 (the three silences), .quiet,
## .pot_empty, .lasted with .once_more (she spoke), .second_cup.
## Flags: bramble_03_planned; at the end bramble_03.
## Painting: there is one (bramble-03-tea-for-one) that is not shown. scene("bramble_03.start") instead of turn(...) would open on it.

## Which row of answers_1, _2 and _3 says nothing.
const SILENT := [1, 2, 3]

## The morning after the five seeds: she means to out-sit the Frost Fairy at her own table.
func plan() -> bool:
	return await decide("bramble_03", "bramble_02")

func run() -> void:
	mood("event-tender")
	if not G.has_dish("frosted-tea"):
		await turn("bramble_03.no_tea")
		return
	G.use_dish("frosted-tea")
	await turn("bramble_03.start")
	await _silence()
	await turn("bramble_03.second_cup")
	complete("bramble_03")

## Three quiet moments in a row and the pot is finished.
func _silence() -> void:
	var quiet := 0
	while quiet < 3:
		var answers := texts("bramble_03.answers_%d" % (quiet + 1))
		var pick := await choose(text("bramble_03.silence_goes_on" if quiet else "bramble_03.silence_begins"), answers)
		if pick == SILENT[quiet]:
			quiet += 1
			await turn("bramble_03.pot_empty" if quiet == 3 else "bramble_03.quiet")
			continue
		# She spoke. Bramble says how long it lasted, and it begins again.
		var blurt := str(answers[pick])
		for mark in ["\"", "“", "”", "「", "」"]:
			blurt = blurt.replace(mark, "")
		await say("Arabella", blurt, "worry")
		await tell("bramble_03.once_more", {"lasted": texts("bramble_03.lasted")[quiet]})
		quiet = 0
