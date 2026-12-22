extends SceneTree
## Windowed screenshots of the game, to look at what a change put on screen.
## Run it windowed (a headless run draws nothing), from bash, with a timeout:
##
##   timeout 60 "$GODOT" --path . --resolution 1152x648 --log-file build/shot.log \
##       --script res://tools/shot.gd -- --out=build/shots --kind=samara --variant=1
##
## Options (after `--`):
##   --out=<dir>        where the PNG goes (default build/shots)
##   --name=<file>      the PNG's name (default shot.png)
##   --scene=<res://…>  the scene to open (default the battle, res://Scenes/main.tscn)
##   --seed=<n>         Global.rng's seed before the scene opens (default 1)
##   --kind=<k>         battle only: open with the first seed, from --seed on,
##                      whose opening enemy is this kind (chupa, doggo, samara,
##                      orc, or 0-3)
##   --variant=<0-2>    battle only: ... and this variant
##   --attack=<n>       battle only: then set the enemy's attack to n
##   --enemy-hp=<n/max> battle only: ... the enemy's HP
##   --hp=<n/max>       battle only: ... your HP
##   --block=<n/max>    battle only: ... your block
##   --bleeding=<n>     battle only: ... bleeding, with n turns left
##   --card=<i>         battle only: then lift the hand's card i, as pointing at it does (0-2,
##                      from the right), with its preview
##   --card-kind=<k>    battle only: ... after making it attack, heal, magic or block
##   --power=<n>        battle only: ... with this power
##   --buff=<b:level>   battle only: ... and this buff on (block, maxhp or bleed)
##   --play=<i>         battle only: then play the hand's card i (0-2); --wait
##                      then times the capture (the enemy hits back at 1 s)
##   --play-at=<s>      battle only: ... s seconds after opening (default 0)
##   --then=<i>         battle only: ... and the next hand's card i, once it is dealt (a film of two turns)
##   --hit=<roll>       battle only: ... and make that hit roll this (it must be one it can
##                      land)
##   --forge=<o/r/b>    battle only: then open the forge with this much ore, regenerate
##                      ore and buff ore (0/3/5; empty: what the run has)
##   --floor=<n>        battle: on floor n, against the same enemy; with --forge: on reaching
##                      floor n (default 1)
##   --forged=<n>       forge only: ... with the first n cards upgraded until their buff is
##                      on, some of them further
##   --forge-do=<what>  forge only: ... then press upgrade, buff or regenerate, or unlock (an
##                      upgrade that brings the card's buff on); hold-upgrade, hold-buff and
##                      hold-unlock keep it down. With no ore left it shows that.
##   --slot=<i>         forge only: ... under this card (0-14, default 0)
##   --game-over=<n>    battle only: then die, on --floor, with floor n the record of the runs
##                      before (a higher --floor is a new record): the Game Over panel
##   --pause=1          battle only: then pause
##   --press=<path>     then press this button (a node path from the scene's root)
##   --device=<pad|keys> the pad or the keyboard leads, not the mouse
##   --steps=<a,b,...>  with --device: then these presses, one every 0.1 s: left, right, up,
##                      down, accept, cancel, pause, continue
##   --hover=<path>     point the mouse at this Control (a node path from the
##                      scene's root; "enemy/..." is under the battle's enemy)
##                      and wait for its tooltip
##   --shuffle=1        battle only: open on the turn whose hand needs a reshuffle,
##                      just dealt
##   --take=<name:s>    battle only: hold a 3D enemy in this take, s seconds in (idle, draw_back,
##                      strike, hit, fall), and where its attack has it
##   --turn=<degrees>   battle only: ... its front turned this far to your right
##   --look=<what>      battle only: a 3D enemy without the cards and bars, labelled: variants (its three
##                      drawings, each beside its model) or takes (each at its strongest moment)
##   --roster=1         battle only: every enemy at rest, all 12 in one picture
##   --pixel=<n>        battle only: the view's pixels to one of the 3D picture (3: 384x216, 2: 576x324)
##   --frames=<n>       save n frames side by side in one picture (a contact sheet), of
##                      the opening deal, or of what --play, --shuffle or --forge-do starts
##   --crop=<x/y/w/h>   ... only this part of the view
##   --every=<seconds>  ... this far apart (default 0.08); run Godot with --fixed-fps 60
##                      so that slow frames don't skip any of it
##   --from=<seconds>   ... the first one this long after it started (default 0; the enemy hits
##                      back 1 s after --play); one frame alone is saved at its own size
##   --wait=<seconds>   wait this long after opening, before the capture (default 0.5)
##
## Without --frames the hand is already dealt when the options act on it.
##
## Prints "shot: <png> (seed <n>)" and quits with 0, or 1 when nothing was saved.
##
## The work is in shot_steps.gd, loaded once the game is up: a --script main
## loop is compiled before the autoloads exist, and naming the game's classes
## here would load their scripts too early (their scenes then fail to type-check).

const STEPS_PATH: String = "res://tools/shot_steps.gd"


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var options: Dictionary = {}
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--") and arg.contains("="):
			var parts: PackedStringArray = arg.trim_prefix("--").split("=", true, 1)
			options[parts[0]] = parts[1]
	var steps_script: GDScript = load(STEPS_PATH) as GDScript
	var steps: Object = steps_script.new()
	var code: int = await steps.call("run", self, options)
	quit(code)
