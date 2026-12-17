extends SceneTree
## Makes the game's icon from the King's sprite: his crowned hood and pallid
## mask on a velvet tile with a gilt edge, at 32 x 32, then whole-number
## scaled. Writes game/art/icon.png (256 x 256, the window icon) and
## game/art/icon.ico (16 to 256, the .exe's icon).
##
##   tools/godot/Godot_v4.8-stable_win64_console.exe --headless --path game --script tools/make_icon.gd
## (run from the repository; tools/make_art.sh runs it with the splash.)

func _init() -> void:
	var base := _icon32()
	var sizes := [16, 24, 32, 48, 64, 128, 256]
	var pngs: Array[PackedByteArray] = []
	for s in sizes:
		var img := base.duplicate() as Image
		if s == 16 or s == 24:
			img.resize(s, s, Image.INTERPOLATE_BILINEAR)
		elif s != 32:
			img.resize(s, s, Image.INTERPOLATE_NEAREST)
		pngs.append(img.save_png_to_buffer())
		if s == 256:
			img.save_png(ProjectSettings.globalize_path("res://art/icon.png"))
	_write_ico(ProjectSettings.globalize_path("res://art/icon.ico"), sizes, pngs)
	print("icon: art/icon.png, art/icon.ico (", sizes, ")")
	quit()


func _icon32() -> Image:
	var img := Image.create_empty(32, 32, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	# The velvet tile, folds running down it, darker at the top.
	for y in 32:
		for x in 32:
			var f := x % 6
			var c := Pal.VEL1
			if f == 1 or f == 2:
				c = Pal.VEL2
			elif f == 4:
				c = Pal.VEL0
			if y < 3:
				c = c.lerp(Pal.VOID, 0.5)
			img.set_pixel(x, y, c)
	# Gilt edge with clipped corners.
	for i in 32:
		for p in [Vector2i(i, 0), Vector2i(i, 31), Vector2i(0, i), Vector2i(31, i)]:
			img.set_pixelv(p, Pal.BRASS2)
	for i in range(1, 31):
		img.set_pixel(i, 1, Pal.BRASS1)
		img.set_pixel(1, i, Pal.BRASS1)
	for p in [Vector2i(0, 0), Vector2i(1, 0), Vector2i(0, 1), Vector2i(31, 0), Vector2i(30, 0), Vector2i(31, 1),
			Vector2i(0, 31), Vector2i(1, 31), Vector2i(0, 30), Vector2i(31, 31), Vector2i(30, 31), Vector2i(31, 30)]:
		img.set_pixelv(p, Color(0, 0, 0, 0))
	for p in [Vector2i(1, 1), Vector2i(30, 1), Vector2i(1, 30), Vector2i(30, 30)]:
		img.set_pixelv(p, Pal.BRASS4)
	# The King's head and shoulders: crown, hood, mask.
	var king := Sprites.image("king_in_yellow")
	img.blend_rect(king, Rect2i(19, 0, 26, 30), Vector2i(3, 1))
	return img


## A Windows .ico holding PNG images (Windows Vista and later read these).
func _write_ico(path: String, sizes: Array, pngs: Array[PackedByteArray]) -> void:
	var f := FileAccess.open(path, FileAccess.WRITE)
	f.store_16(0)
	f.store_16(1)
	f.store_16(sizes.size())
	var offset := 6 + 16 * sizes.size()
	for i in sizes.size():
		var s := int(sizes[i])
		f.store_8(0 if s >= 256 else s)
		f.store_8(0 if s >= 256 else s)
		f.store_8(0)
		f.store_8(0)
		f.store_16(1)
		f.store_16(32)
		f.store_32(pngs[i].size())
		f.store_32(offset)
		offset += pngs[i].size()
	for p in pngs:
		f.store_buffer(p)
	f.close()
