class_name HitPops
extends Node2D
## Where the battle's PopTexts live, yours and the enemy's: what a card, a hit
## or a bleed tick just did, popping up where it happened. Part of the battle's
## view, so they shake, pause and go away with it.

## The numbers' font sizes, from next to nothing up to all of the HP.
const SMALLEST: int = 40
const LARGEST: int = 72
## "Miss", "Blocked"; and "×2!", bigger than any number.
const WORD_SIZE: int = 36
const WEAKNESS_SIZE: int = 80

const ENEMY_DAMAGE_COLOR: Color = Color("fff1d0")
const DAMAGE_COLOR: Color = Color("ff4a3a")
## As the "Bleeding" line under your HP bar.
const BLEED_COLOR: Color = Color(1.0, 0.62, 0.6)
const HEAL_COLOR: Color = Color("6fe06a")
## As the shield.
const BLOCK_COLOR: Color = Color("a9c8f0")
const MISS_COLOR: Color = Color("d8d4cc")
const WEAKNESS_COLOR: Color = Color("ffc53d")


## Pops `words` with its middle at `at`, or its left edge there when `from_left`.
## If another one still up started there it goes under it. (All rise alike, the
## earlier ones ahead, so they stay apart.)
func pop(words: String, at: Vector2, color: Color, font_size: int, from_left: bool = false) -> PopText:
	var others: Array[PopText] = getPops()
	var popped: PopText = PopText.new()
	add_child(popped)
	popped.say(words, color, font_size)
	popped.start = at - Vector2(0.0 if from_left else popped.size.x / 2.0, popped.size.y / 2.0)
	var box: Rect2 = popped.box()
	var top: float = box.position.y
	var moved: bool = true
	while moved:
		moved = false
		for other: PopText in others:
			if box.intersects(other.box()):
				box.position.y = other.box().end.y
				moved = true
	popped.start += Vector2(0.0, box.position.y - top)
	popped.rise()
	return popped


## The font size for a number that is `amount` of `max_hp`.
static func sizeFor(amount: int, max_hp: int) -> int:
	return roundi(lerpf(SMALLEST, LARGEST, clampf(float(amount) / maxi(max_hp, 1), 0.0, 1.0)))


## Those on screen, the oldest first.
func getPops() -> Array[PopText]:
	var pops: Array[PopText] = []
	for child: PopText in get_children():
		if !child.is_queued_for_deletion():
			pops.append(child)
	return pops


## Takes them all away at once.
func clear() -> void:
	for pop_text: PopText in getPops():
		pop_text.queue_free()
