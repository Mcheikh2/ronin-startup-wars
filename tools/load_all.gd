## Loads every GDScript file in the project so parse errors (and, under tools/lint.sh, every
## analyzer warning turned into an error) are reported. Exit code 1 if any script fails.
##
##   godot --headless --path . -s res://tools/load_all.gd
extends SceneTree


func _initialize() -> void:
	var failed := 0
	var count := 0
	for path in _scripts("res://"):
		count += 1
		var script: Variant = load(path)
		if script == null or not (script as GDScript).can_instantiate():
			failed += 1
			print("FAIL  ", path)
	print("%d scripts loaded, %d failed" % [count, failed])
	quit(1 if failed > 0 else 0)


func _scripts(dir_path: String) -> PackedStringArray:
	var out := PackedStringArray()
	var dir := DirAccess.open(dir_path)
	if dir == null:
		return out
	for f in dir.get_files():
		if f.ends_with(".gd"):
			out.append(dir_path.path_join(f))
	for d in dir.get_directories():
		if d.begins_with(".") or d == "tmp":
			continue
		# A folder with a .gdignore is not part of the project for Godot either (scratch copies
		# and probes under captures/, for example), so its scripts are not the game's to lint.
		if FileAccess.file_exists(dir_path.path_join(d).path_join(".gdignore")):
			continue
		out.append_array(_scripts(dir_path.path_join(d)))
	return out
