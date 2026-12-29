class_name LevelCatalogEntry
extends Resource

## LevelCatalogEntry — Single level entry in the LevelCatalog.

@export var id: String = ""
@export var display_name: String = ""
@export_file("*.tscn") var scene_path: String = ""
@export var thumbnail: Texture2D = null

## More than 0: a level beside the road, which opens with this many moons in all and not by the level before it. They stand last in the catalog.
@export var moons_needed: int = 0

enum Goal { FEW_TURNS, LOST_BAT, NOT_SEEN, RING_UNDER_HALF, ALL_DROPS }
## Three goals, a moon each (LevelProgress.reached_goals()). Moons are saved by place, 1st to 3rd: a goal can be exchanged, its moon stays.
@export var goals: Array[Goal] = [Goal.FEW_TURNS, Goal.LOST_BAT, Goal.NOT_SEEN]
