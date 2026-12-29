class_name LevelCatalogEntry
extends Resource

## LevelCatalogEntry — Single level entry in the LevelCatalog.

@export var id: String = ""
@export var display_name: String = ""
@export_file("*.tscn") var scene_path: String = ""
@export var thumbnail: Texture2D = null

enum Goal { FEW_TURNS, LOST_BAT, NOT_SEEN, RING_UNDER_HALF, SUN_NOT_HELD }
## Three goals, a moon each (LevelProgress.reached_goals()). Moons are saved by place, 1st to 3rd: a goal can be exchanged, its moon stays.
@export var goals: Array[Goal] = [Goal.FEW_TURNS, Goal.LOST_BAT, Goal.NOT_SEEN]
## Tonight's Hunt never says "No hiding" here: the level's own words tell him to hide, or there is no way through without it
## (LevelValidatorRunner --level=<scene> --hide=<every HideSpot of it> finds the crypt or a key UNREACHABLE).
@export var needs_hiding: bool = false
