extends SceneTree

## Asset QA for the drawn UI art: rasterizes every SVG listed in docs/asset-manifest.json,
## checks its size against the manifest and that alpha is real where it should be, and saves
## a contact sheet over a checkerboard at the scale the art shows on a 1080-wide phone.
##   godot --headless --path . -s res://game/scenes/test/ArtSheet.gd -- --out=C:/tmp/art
## Exit code 0 = every check passed.

const MANIFEST := "res://docs/asset-manifest.json"
const CELL := 300

func _initialize() -> void:
	var out := "user://art_sheet"
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			out = a.substr(6)
	DirAccess.make_dir_recursive_absolute(out)
	var manifest: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(MANIFEST))
	var failures := 0
	var cells: Array[Image] = []
	for asset in manifest.assets:
		var path: String = asset.path
		if not (path.ends_with(".svg") or path.ends_with(".png")):
			continue
		var img := Image.new()
		var loaded := img.load(ProjectSettings.globalize_path("res://" + path)) if path.ends_with(".png") else img.load_svg_from_string(FileAccess.get_file_as_string("res://" + path))
		if loaded != OK:
			print("FAIL: %s does not rasterize" % path)
			failures += 1
			continue
		var want: String = asset.technical.dimensions
		var got := "%dx%d" % [img.get_width(), img.get_height()]
		var transparent := _has_transparency(img)
		var ok := got == want and transparent == bool(asset.technical.alpha)
		print(("ok:   " if ok else "FAIL: ") + "%s %s alpha=%s" % [path, got, transparent])
		if not ok:
			failures += 1
		# Preview at on-screen size (display_px in the manifest is in 1080-wide UI units).
		var shown: Vector2 = _parse_size(asset.technical.get("display_px", want))
		var k := minf(float(CELL - 20) / shown.x, float(CELL - 20) / shown.y)
		k = minf(k, 1.0)
		img.convert(Image.FORMAT_RGBA8)
		img.resize(int(shown.x * k), int(shown.y * k), Image.INTERPOLATE_LANCZOS)
		cells.append(img)
	_save_sheet(cells, out + "/art_sheet.png")
	print("ArtSheet: %s (%d failures)" % ["PASS" if failures == 0 else "FAIL", failures])
	quit(1 if failures else 0)

func _has_transparency(img: Image) -> bool:
	img.convert(Image.FORMAT_RGBA8)
	for y in range(0, img.get_height(), 4):
		for x in range(0, img.get_width(), 4):
			if img.get_pixel(x, y).a < 0.99:
				return true
	return false

func _parse_size(s: String) -> Vector2:
	var p := s.split("x")
	return Vector2(float(p[0]), float(p[1]))

func _save_sheet(cells: Array[Image], file: String) -> void:
	var cols := 5
	var rows := ceili(cells.size() / float(cols))
	var sheet := Image.create_empty(cols * CELL, rows * CELL, false, Image.FORMAT_RGBA8)
	for y in sheet.get_height():
		for x in sheet.get_width():
			var dark := ((x / 16) + (y / 16)) % 2 == 0
			sheet.set_pixel(x, y, Color(0.18, 0.18, 0.2) if dark else Color(0.28, 0.28, 0.3))
	for i in cells.size():
		var c := cells[i]
		var pos := Vector2i((i % cols) * CELL + (CELL - c.get_width()) / 2, (i / cols) * CELL + (CELL - c.get_height()) / 2)
		sheet.blend_rect(c, Rect2i(Vector2i.ZERO, c.get_size()), pos)
	sheet.save_png(file)
	print("saved ", file)
