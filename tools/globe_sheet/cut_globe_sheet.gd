extends SceneTree
## Cuts the globe-menu asset sheet (tools/globe_sheet/globe_sheet.png, art supplied by the
## project owner) into the PNGs Home uses (game/assets/sprites/single/ui/globe_art/), trims
## the sheet's soft background glow from their edges, and writes a darkened gate for locked
## levels. Run after replacing the sheet (same layout):
##   godot --headless --path . --script res://tools/globe_sheet/cut_globe_sheet.gd

const SHEET := "res://tools/globe_sheet/globe_sheet.png"
const OUT := "res://game/assets/sprites/single/ui/globe_art/"
const GLOW_CUT := Vector2(0.55, 0.9)   # alpha below .55 goes, above .9 stays (the sheet's haze)
const LOCKED_TINT := Color(0.42, 0.4, 0.52)
# name: region of the 1536x1024 sheet
const PIECES := {
	"gate": Rect2i(12, 32, 184, 204), "castle": Rect2i(876, 8, 388, 308), "cottage": Rect2i(1268, 64, 256, 240),
	"tree_dead": Rect2i(16, 276, 176, 208), "tree_pine": Rect2i(200, 276, 140, 208), "tree_purple": Rect2i(348, 320, 140, 152),
	"rocks": Rect2i(476, 364, 128, 108), "grave_cross": Rect2i(760, 328, 88, 144), "grave": Rect2i(872, 352, 112, 124),
	"ruin_arch": Rect2i(1004, 324, 136, 148), "fence": Rect2i(1148, 368, 120, 84), "lamp_post": Rect2i(1384, 324, 120, 160),
	"tombstone": Rect2i(20, 492, 112, 144), "wheel": Rect2i(284, 516, 108, 108), "well": Rect2i(552, 480, 148, 164),
	"pumpkins": Rect2i(876, 536, 176, 92), "cat": Rect2i(1072, 508, 76, 116), "barrel": Rect2i(1164, 532, 80, 92),
	"tree_dead_small": Rect2i(1316, 512, 100, 120), "bush": Rect2i(296, 644, 88, 76), "moon": Rect2i(1388, 632, 128, 124),
	"title": Rect2i(12, 740, 404, 148), "play": Rect2i(912, 756, 340, 104), "sound": Rect2i(1440, 760, 84, 88),
	"frame": Rect2i(572, 900, 268, 96),
}

func _initialize() -> void:
	var sheet := Image.load_from_file(ProjectSettings.globalize_path(SHEET))
	sheet.convert(Image.FORMAT_RGBA8)
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT))
	for key in PIECES:
		var img := sheet.get_region(PIECES[key])
		for y in img.get_height():
			for x in img.get_width():
				var c := img.get_pixel(x, y)
				c.a = smoothstep(GLOW_CUT.x, GLOW_CUT.y, c.a)
				img.set_pixel(x, y, c)
		img = img.get_region(img.get_used_rect())
		img.save_png(ProjectSettings.globalize_path(OUT + key + ".png"))
		if key == "gate":
			for y in img.get_height():
				for x in img.get_width():
					img.set_pixel(x, y, img.get_pixel(x, y) * LOCKED_TINT)
			img.save_png(ProjectSettings.globalize_path(OUT + "gate_locked.png"))
	print("cut ", PIECES.size() + 1, " pieces")
	quit()
