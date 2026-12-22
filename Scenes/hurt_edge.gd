class_name HurtEdge
extends WimiFadingOverlay
## The red that comes up round the edges of the view when a hit takes HP from you,
## stronger the bigger its share of your max HP, and is gone in under half a
## second. Never more than one at a time (WimiFadingOverlay.flash).

## How see-through it stays at the very edge: from FAINTEST up to STRONGEST, for a
## hit that takes FULL_SHARE of the max HP or more.
const FAINTEST: float = 0.25
const STRONGEST: float = 0.65
const FULL_SHARE: float = 0.6


## How strong it gets for a hit that took `damage` of `max_hp`.
static func strengthFor(damage: int, max_hp: int) -> float:
	return lerpf(FAINTEST, STRONGEST, clampf(float(damage) / maxi(max_hp, 1) / FULL_SHARE, 0.0, 1.0))


## A hit took `damage` of your `max_hp`.
func hurt(damage: int, max_hp: int) -> void:
	flash(strengthFor(damage, max_hp))


func clear() -> void:
	snap_to(0.0)
