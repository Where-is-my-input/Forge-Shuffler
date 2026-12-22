class_name WimiNewsLine
extends RefCounted
## One line of news at the top of the screen, and what has it when several things happen
## at once: the player's own danger (DANGER) at once and whatever is there, then what they won
## (PRIZE), then the rest (NEWS). OUT ends it all. What had to give way comes back when the line is free,
## as long as it is still news. It draws nothing: call advance() every frame, and draw text() at strength().
##
##   news.say(tr("Your base is under attack"), WimiNewsLine.Rank.DANGER, 2.5)

enum Rank { NEWS, PRIZE, DANGER, OUT }

## Plain news that has waited this long is old, seconds.
const OLD := 6.0
## A prize cut short has at least this long left when it comes back: time to read it.
const AGAIN := 2.0


class Item:
	extends RefCounted
	var text: String = ""
	var rank: Rank = Rank.NEWS
	var left: float = 0.0
	## Seconds without the line.
	var waited: float = 0.0


## What is in the line, null for nothing.
var now: Item = null

var _waiting: Array[Item] = []


func say(text: String, rank: Rank, seconds: float) -> void:
	var item := Item.new()
	item.text = text
	item.rank = rank
	item.left = seconds
	if rank == Rank.OUT:
		# It is over for the player: so is all that came before.
		_waiting.clear()
		now = item
	elif now == null or (now.rank == rank and rank == Rank.DANGER):
		# The next word on the danger takes the last one's place.
		now = item
	elif rank > now.rank:
		if now.rank == Rank.PRIZE:
			now.left = maxf(now.left, AGAIN)
		now.waited = 0.0
		_waiting.push_front(now)
		now = item
	else:
		_waiting.append(item)


func advance(delta: float) -> void:
	for item in _waiting:
		item.waited += delta
	_waiting = _waiting.filter(func(item: Item) -> bool: return item.rank != Rank.NEWS or item.waited < OLD)
	if now == null:
		return
	now.left -= delta
	if now.left > 0.0:
		return
	now = null
	for item in _waiting:
		if now == null or item.rank > now.rank:
			now = item
	_waiting.erase(now)


func clear() -> void:
	now = null
	_waiting.clear()


func text() -> String:
	return now.text if now != null else ""


## 1 while it is there, going to 0 as it leaves.
func strength() -> float:
	return clampf(now.left * 3.0, 0.0, 1.0) if now != null else 0.0
