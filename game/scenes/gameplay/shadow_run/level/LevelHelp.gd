class_name LevelHelp
extends Resource

## LevelHelp — the way through one level, for a player who is stuck (TutorialCoach, "help"). Never typed by hand:
## LevelValidatorRunner writes levels/help/<LevelNN>.tres from the solver's plan with `--help-out=res://…/levels/help`.
## Run it again after every change of a level: HelpCheck plays each level by these files alone.

## Where he stands (x, z), one spot after another; the last one is the crypt.
@export var spots: PackedVector2Array
## Per spot: the way the sun takes while he stands there (azimuth, elevation). Empty = he walks on.
@export var suns: Array[PackedVector2Array]
## Per spot: 1 = he has to hide there first.
@export var hides: PackedByteArray
## Per spot, in a level whose sun moves by itself: the hold he waits for there. -1 = none.
@export var holds: PackedInt32Array

func add(spot: Vector3, sun_way: PackedVector2Array, hide: bool = false, hold: int = -1) -> void:
	spots.append(Vector2(spot.x, spot.z))
	suns.append(sun_way)
	hides.append(1 if hide else 0)
	holds.append(hold)

static func path_for(level_scene: String) -> String:
	return level_scene.get_base_dir() + "/help/" + level_scene.get_file().get_basename() + ".tres"
