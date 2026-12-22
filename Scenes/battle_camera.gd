class_name BattleCamera
extends Camera2D
## The battle's camera. It has the view's top left corner fixed, so at rest the
## picture is exactly the one without a camera; a hit shakes all of it for less
## than half a second (wimi_camera's WimiCameraShake).

## How hard a hit shakes, of 1: from GENTLEST up to 1 for one that takes
## FULL_SHAKE_SHARE of the max HP or more.
const GENTLEST: float = 0.3
const FULL_SHAKE_SHARE: float = 0.6

@onready var shake: WimiCameraShake = $Shake


func _ready() -> void:
	shake.camera = self


## How hard a hit that took `damage` of `max_hp` shakes.
static func strengthFor(damage: int, max_hp: int) -> float:
	return lerpf(GENTLEST, 1.0, clampf(float(damage) / maxi(max_hp, 1) / FULL_SHAKE_SHARE, 0.0, 1.0))


## A hit took `damage` of your `max_hp`.
func shakeFor(damage: int, max_hp: int) -> void:
	shakeBy(strengthFor(damage, max_hp))


## Shakes this hard, of 1, unless it is shaking harder already.
func shakeBy(strength: float) -> void:
	shake.shake(strength)


## Back at rest at once, the shake over: something opens over the battle, or takes its
## place. (Left alone behind a pause, the rest of it would come after Resume.)
func still() -> void:
	shake.stop()
