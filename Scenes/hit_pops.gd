class_name HitPops
extends WimiPops
## Where the battle's words and numbers pop up, yours and the enemy's: what a card,
## a hit or a bleed tick just did, where it happened (WimiPops). Here are the battle's
## colours and sizes. Part of the battle's view, so they shake, pause and go away with it.

## "Miss", "Blocked"; and "×2!", bigger than any number (WimiPops.size_for).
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
