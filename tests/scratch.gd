## Scratch folders for the tests and the tools. They live inside the project, in `.scratch/`
## (ignored by git, and by Godot through a .gdignore), never in the game's own user folder, where
## a player's settings, records and saves are kept. Every run gets a new folder of its own, so two
## runs never share files, and removes it when it ends.
extends RefCounted

## Where run folders go unless the caller names another place (`--scratch=<folder>`).
const ROOT := "res://.scratch"

## Folders made by make() in this process. remove_tree() deletes nothing outside them.
static var _made := {}


## The folder run folders are made in: `base` when given, otherwise `.scratch/` in the project.
static func root(base: String = "") -> String:
	if not base.is_empty():
		return base.replace("\\", "/").simplify_path()
	return ProjectSettings.globalize_path(ROOT).simplify_path()


## Makes a new, empty folder for one run and returns its absolute path, or "" if it cannot.
static func make(prefix: String, base: String = "") -> String:
	var parent := root(base)
	if DirAccess.make_dir_recursive_absolute(parent) != OK:
		return ""
	if base.is_empty() and not FileAccess.file_exists(parent.path_join(".gdignore")):
		var ignore := FileAccess.open(parent.path_join(".gdignore"), FileAccess.WRITE)
		if ignore != null:
			ignore.close()
	var path := ""
	for attempt in 100:
		path = parent.path_join("%s-%d-%d" % [prefix, OS.get_process_id(), Time.get_ticks_usec() + attempt])
		if not DirAccess.dir_exists_absolute(path):
			break
	if DirAccess.dir_exists_absolute(path) or DirAccess.make_dir_recursive_absolute(path) != OK:
		return ""
	_made[path] = true
	return path


## Deletes a folder made by make(), or a folder inside one, with everything in it. Anything else is
## refused (returns false), so a wrong path can never delete a player's files.
static func remove_tree(path: String) -> bool:
	path = path.replace("\\", "/").simplify_path()
	if not _is_ours(path):
		push_error("scratch: refusing to delete %s, which no run made" % path)
		return false
	if not DirAccess.dir_exists_absolute(path):
		return true
	_remove_inside(path)
	DirAccess.remove_absolute(path)
	if _made.has(path):
		_made.erase(path)
		# Leave no empty .scratch/ behind: remove the root once its last run folder is gone.
		var parent := path.get_base_dir()
		if parent == root():
			var dir := DirAccess.open(parent)
			if dir != null:
				dir.include_hidden = true
				if dir.get_directories().is_empty():
					DirAccess.remove_absolute(parent.path_join(".gdignore"))
					DirAccess.remove_absolute(parent)
	return not DirAccess.dir_exists_absolute(path)


static func _is_ours(path: String) -> bool:
	for made: String in _made.keys():
		if path == made or path.begins_with(made + "/"):
			return true
	return false


static func _remove_inside(dir_path: String) -> void:
	var dir := DirAccess.open(dir_path)
	if dir == null:
		return
	dir.include_hidden = true
	for d in dir.get_directories():
		var sub := dir_path.path_join(d)
		_remove_inside(sub)
		DirAccess.remove_absolute(sub)
	for f in dir.get_files():
		DirAccess.remove_absolute(dir_path.path_join(f))
