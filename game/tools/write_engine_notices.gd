extends SceneTree
## Writes the Godot Engine's license and its third-party notices, taken from
## the engine itself, into legal/ so every build ships them (the MIT license
## asks for its notice in all copies). Run after changing Godot versions:
##   --headless --path game --script res://tools/write_engine_notices.gd


func _initialize() -> void:
	var dir := ProjectSettings.globalize_path("res://legal")
	var f := FileAccess.open(dir.path_join("GODOT-LICENSE.txt"), FileAccess.WRITE)
	f.store_string("This game uses the Godot Engine (%s), under the MIT license:\n\n%s\n" % [Engine.get_version_info()["string"], Engine.get_license_text()])
	f.close()
	var out := PackedStringArray(["THIRD-PARTY COMPONENTS OF THE GODOT ENGINE", "", "The Godot Engine includes the components below, each under its own license.", ""])
	for part in Engine.get_copyright_info():
		out.append("%s" % part["name"])
		for p in part["parts"]:
			for c in p["copyright"]:
				out.append("  Copyright %s" % c)
			out.append("  License: %s" % p["license"])
		out.append("")
	out.append("")
	out.append("LICENSE TEXTS")
	out.append("")
	var info := Engine.get_license_info()
	for k in info:
		out.append("---- %s ----" % k)
		out.append(String(info[k]))
		out.append("")
	var g := FileAccess.open(dir.path_join("GODOT-THIRD-PARTY.txt"), FileAccess.WRITE)
	g.store_string("\n".join(out))
	g.close()
	print("Wrote legal/GODOT-LICENSE.txt and legal/GODOT-THIRD-PARTY.txt")
	quit()
