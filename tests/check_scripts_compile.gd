# Headless check that every GDScript file in the project parses and compiles
# with autoloads and global classes registered.
# Run: godot --headless --path . --script res://tests/check_scripts_compile.gd
extends SceneTree


func _initialize() -> void:
	var own_path: String = (get_script() as Script).resource_path
	var broken := 0
	var total := 0
	for path: String in _gd_files("res://"):
		if path == own_path:
			continue
		total += 1
		var script := load(path) as Script
		if script == null or not (script.can_instantiate() or script.is_abstract()):
			broken += 1
			printerr("BROKEN ", path)
	print("scripts checked: %d, broken: %d" % [total, broken])
	quit(1 if broken > 0 else 0)


func _gd_files(dir: String) -> PackedStringArray:
	var out := PackedStringArray()
	if FileAccess.file_exists(dir.path_join(".gdignore")):
		return out
	for file_name: String in DirAccess.get_files_at(dir):
		if file_name.get_extension() == "gd":
			out.append(dir.path_join(file_name))
	for sub: String in DirAccess.get_directories_at(dir):
		if not sub.begins_with("."):
			out.append_array(_gd_files(dir.path_join(sub)))
	return out
