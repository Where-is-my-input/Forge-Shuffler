class_name HurtEdge
extends ColorRect
## The red that comes up round the edges of the view when a hit takes HP from you,
## stronger the bigger its share of your max HP, and is gone in under half a
## second. Soft, and never more than one at a time: a hit on top of another only
## takes it up from where it is. It takes no mouse.

## How see-through it stays at the very edge: from FAINTEST up to STRONGEST, for a
## hit that takes FULL_SHARE of the max HP or more.
const FAINTEST: float = 0.25
const STRONGEST: float = 0.65
const FULL_SHARE: float = 0.6
const RISE_SECONDS: float = 0.08
const FADE_SECONDS: float = 0.36

## How strong it is now, 0 to 1.
var strength: float = 0.0:
	set = setStrength

var _fade: Tween


func _ready() -> void:
	setStrength(0.0)


## How strong it gets for a hit that took `damage` of `max_hp`.
static func strengthFor(damage: int, max_hp: int) -> float:
	return lerpf(FAINTEST, STRONGEST, clampf(float(damage) / maxi(max_hp, 1) / FULL_SHARE, 0.0, 1.0))


## A hit took `damage` of your `max_hp`.
func hurt(damage: int, max_hp: int) -> void:
	if _fade != null:
		_fade.kill()
	_fade = create_tween()
	_fade.tween_property(self, "strength", maxf(strengthFor(damage, max_hp), strength), RISE_SECONDS)
	_fade.tween_property(self, "strength", 0.0, FADE_SECONDS).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)


func clear() -> void:
	if _fade != null:
		_fade.kill()
	strength = 0.0


func setStrength(value: float) -> void:
	strength = value
	visible = value > 0.0
	(material as ShaderMaterial).set_shader_parameter(&"strength", value)
