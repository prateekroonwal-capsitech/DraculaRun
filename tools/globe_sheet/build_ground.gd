extends SceneTree
## Builds the globe menu's ground tile (globe_art/ground.png) from two painted textures from the
## project owner: a seamless grass tile (grass.png) and a straight cobbled road strip that tiles
## top to bottom (road.png). The grass is repeated over the tile; the road is bent along
## GlobeMap.road_x() row by row. The tile repeats both ways, like the shader expects.
##   godot --headless --path . --script res://tools/globe_sheet/build_ground.gd

const DIR := "res://tools/globe_sheet/"
const OUT := "res://game/assets/sprites/single/ui/globe_art/ground.png"
const TILE := Vector2i(1600, 1240)   # = GlobeMap.TILE
const GRASS_COLS := 3                # grass copies across and down the tile
const GRASS_ROWS := 2
const ROAD_WIDTH := 200              # road width on the tile, world units
const ROAD_REPEATS := 2              # road strip copies up one tile (must divide TILE.y evenly)
const WHITE_CUT := 0.93              # a near-white backdrop round the road counts as transparent

func _initialize() -> void:
	var grass := _load("grass.png")
	var cell := Vector2i(ceili(TILE.x / float(GRASS_COLS)), TILE.y / GRASS_ROWS)
	grass.resize(cell.x, cell.y, Image.INTERPOLATE_LANCZOS)
	var ground := Image.create_empty(TILE.x, TILE.y, false, Image.FORMAT_RGBA8)
	for gx in GRASS_COLS:
		for gy in GRASS_ROWS:
			ground.blit_rect(grass, Rect2i(Vector2i.ZERO, cell), Vector2i(gx * TILE.x / GRASS_COLS, gy * cell.y))

	var road := _load("road.png")
	var used := road.get_used_rect()
	road = road.get_region(used)
	road.resize(ROAD_WIDTH, TILE.y / ROAD_REPEATS, Image.INTERPOLATE_LANCZOS)
	for y in road.get_height():
		for x in road.get_width():
			var c := road.get_pixel(x, y)
			if c.r > WHITE_CUT and c.g > WHITE_CUT and c.b > WHITE_CUT:
				c.a = 0.0
				road.set_pixel(x, y, c)
	for y in TILE.y:
		var t := float(TILE.y - y)
		var centre := TILE.x * 0.5 + GlobeMap.ROAD_SWAY * sin(TAU * t / TILE.y)
		var row := posmod(int(t), road.get_height())
		for x in road.get_width():
			var c := road.get_pixel(x, road.get_height() - 1 - row)
			if c.a <= 0.0:
				continue
			var px := posmod(int(centre) - ROAD_WIDTH / 2 + x, TILE.x)
			ground.set_pixel(px, y, ground.get_pixel(px, y).blend(c))
	ground.save_png(ProjectSettings.globalize_path(OUT))
	print("ground written ", TILE)
	quit()

func _load(file: String) -> Image:
	var img := Image.load_from_file(ProjectSettings.globalize_path(DIR + file))
	img.convert(Image.FORMAT_RGBA8)
	return img
