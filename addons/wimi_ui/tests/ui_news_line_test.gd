extends WimiTestCase
## WimiNewsLine: one line for news at the top of the screen, and who has it.


func test_danger_has_the_line_and_the_prize_comes_back() -> void:
	var line := WimiNewsLine.new()
	line.say("prize", WimiNewsLine.Rank.PRIZE, 4.0)
	line.advance(3.0)
	line.say("attack", WimiNewsLine.Rank.DANGER, 2.5)
	check_eq(line.text(), "attack", "the player's base at once")
	line.advance(1.0)
	line.say("half", WimiNewsLine.Rank.DANGER, 2.5)
	check_eq(line.text(), "half", "and the next word on it")
	line.advance(2.6)
	check_eq(line.text(), "prize", "then the prize")
	line.advance(WimiNewsLine.AGAIN - 0.1)
	check_eq(line.text(), "prize", "long enough to read")
	line.advance(0.2)
	check_eq(line.text(), "", "and that is all")


func test_a_prize_in_the_middle_of_an_attack_is_seen() -> void:
	var line := WimiNewsLine.new()
	line.say("fall", WimiNewsLine.Rank.DANGER, 3.5)
	line.say("news", WimiNewsLine.Rank.NEWS, 3.0)
	line.say("prize one", WimiNewsLine.Rank.PRIZE, 4.0)
	line.say("prize two", WimiNewsLine.Rank.PRIZE, 4.0)
	check_eq(line.text(), "fall", "the danger stays")
	line.advance(3.6)
	check_eq(line.text(), "prize one", "the prize before mere news")
	line.advance(4.1)
	check_eq(line.text(), "prize two", "two bases at once: one after the other")
	line.advance(4.1)
	check_eq(line.text(), "", "by now the other news is old")


func test_who_is_out_hears_that_first() -> void:
	var line := WimiNewsLine.new()
	line.say("attack", WimiNewsLine.Rank.DANGER, 2.5)
	line.say("prize", WimiNewsLine.Rank.PRIZE, 4.0)
	line.say("out", WimiNewsLine.Rank.OUT, 5.0)
	check_eq(line.text(), "out", "out")
	line.advance(5.1)
	check_eq(line.text(), "", "nothing of before comes after it")
	check_eq(line.strength(), 0.0, "an empty line is no line")
