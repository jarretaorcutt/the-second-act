extends SceneTree
## Saves art contact sheets to screenshots/art_hd/ for review:
##   --path game --script res://tools/bake_art.gd


func _init() -> void:
	var out := ProjectSettings.globalize_path("res://").path_join("../screenshots/art_hd").simplify_path()
	DirAccess.make_dir_recursive_absolute(out)
	Sprites.contact_sheet(4).save_png(out.path_join("sprites.png"))
	var tex_script: Script = load("res://art/tex.gd")
	var sheet: Image = tex_script.call("contact_sheet", 4)
	sheet.save_png(out.path_join("textures.png"))
	var font := PixelFont.font()
	print("font ok: ", font != null, "  width(\"Hello\") = ", PixelFont.width("Hello"))
	print("palette colors: ", Pal.all().size())
	for n in ["warden", "cloaker"]:
		print(n, " ", Sprites.image(n).get_size())
	quit()
