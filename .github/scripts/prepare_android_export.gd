# res://.github/scripts/prepare_android_export.gd
# Pure Godot headless helper for CI (requires no python3 inside barichello/godot-ci).
extends SceneTree


func _initialize() -> void:
	var opts := _parse_args(OS.get_cmdline_user_args())
	var build_mode := str(opts.get("build-mode", "")).strip_edges()
	if build_mode != "play_store_aab" and build_mode != "debug_apk":
		push_error("Missing or invalid --build-mode (expected play_store_aab or debug_apk)")
		quit(1)
		return

	var presets_path := str(opts.get("presets", "res://export_presets.cfg"))
	var version_code := int(str(opts.get("version-code", "1")).to_int())
	var version_name := str(opts.get("version-name", "1.0.0"))
	var target_sdk := str(opts.get("target-sdk", "35"))
	var keystore_path := str(opts.get("keystore-path", ""))
	var keystore_user := str(opts.get("keystore-user", ""))
	var android_zip := str(opts.get("android-zip", ""))
	var android_build_dir := str(opts.get("android-build-dir", "res://android/build"))

	var patch_err := _patch_export_presets(
		presets_path,
		build_mode == "play_store_aab",
		maxi(1, version_code),
		version_name,
		target_sdk,
		keystore_path,
		keystore_user
	)
	if patch_err != OK:
		quit(1)
		return

	print("Patched %s for mode=%s v=%s (%d)" % [presets_path, build_mode, version_name, version_code])

	if build_mode == "play_store_aab":
		if android_zip.is_empty():
			push_error("Missing --android-zip for play_store_aab mode")
			quit(1)
			return
		var unzip_err := _extract_zip(android_zip, android_build_dir)
		if unzip_err != OK:
			quit(1)
			return
		var stamp_err := _write_template_metadata(android_zip, android_build_dir)
		if stamp_err != OK:
			quit(1)
			return
		print("Unpacked %s -> %s" % [android_zip, android_build_dir])

	quit(0)


func _parse_args(args: PackedStringArray) -> Dictionary:
	var out := {}
	for raw: String in args:
		if not raw.begins_with("--"):
			continue
		var body := raw.substr(2)
		var eq := body.find("=")
		if eq != -1:
			var k := body.substr(0, eq).strip_edges()
			var v := body.substr(eq + 1).strip_edges()
			out[k] = v
		else:
			out[body.strip_edges()] = "true"
	return out


func _patch_export_presets(
	presets_path: String,
	is_aab: bool,
	version_code: int,
	version_name: String,
	target_sdk: String,
	keystore_path: String,
	keystore_user: String
) -> Error:
	var abs_path := ProjectSettings.globalize_path(presets_path)
	if not FileAccess.file_exists(abs_path):
		push_error("Missing presets file: %s" % abs_path)
		return ERR_FILE_NOT_FOUND

	var raw_text := FileAccess.get_file_as_string(abs_path)
	var line_sep := "\r\n" if raw_text.contains("\r\n") else "\n"
	var lines := raw_text.split(line_sep)

	var updates: Dictionary = {
		"gradle_build/use_gradle_build": "true" if is_aab else "false",
		"gradle_build/export_format": "1" if is_aab else "0",
		"gradle_build/target_sdk": "\"%s\"" % target_sdk if is_aab else "\"\"",
		"version/code": str(version_code),
		"version/name": "\"%s\"" % version_name,
	}
	if not keystore_path.is_empty():
		updates["keystore/release"] = "\"%s\"" % keystore_path
	if not keystore_user.is_empty():
		updates["keystore/release_user"] = "\"%s\"" % keystore_user

	var in_android_preset := false
	var in_android_options := false
	var applied := {}
	var out_lines := PackedStringArray()

	for line: String in lines:
		var trimmed := line.strip_edges()
		if trimmed.begins_with("[") and trimmed.ends_with("]"):
			if in_android_options:
				_append_missing_keys(out_lines, updates, applied)
			in_android_preset = (trimmed == "[preset.1]" or trimmed == "[preset.1.options]")
			in_android_options = (trimmed == "[preset.1.options]")
			out_lines.append(line)
			continue

		if in_android_preset:
			var eq := line.find("=")
			if eq != -1:
				var k := line.substr(0, eq).strip_edges()
				if updates.has(k):
					out_lines.append("%s=%s" % [k, str(updates[k])])
					applied[k] = true
					continue
		out_lines.append(line)

	if in_android_options:
		_append_missing_keys(out_lines, updates, applied)

	var f := FileAccess.open(abs_path, FileAccess.WRITE)
	if f == null:
		push_error("Cannot write presets file %s: %s" % [abs_path, error_string(FileAccess.get_open_error())])
		return FileAccess.get_open_error()
	f.store_string(line_sep.join(out_lines))
	f.close()
	return OK


func _append_missing_keys(out_lines: PackedStringArray, updates: Dictionary, applied: Dictionary) -> void:
	for k_var: Variant in updates.keys():
		var k := str(k_var)
		if not applied.has(k):
			out_lines.append("%s=%s" % [k, str(updates[k])])
			applied[k] = true


func _extract_zip(zip_path: String, dest_dir: String) -> Error:
	var abs_zip := ProjectSettings.globalize_path(zip_path)
	var abs_dest := ProjectSettings.globalize_path(dest_dir)
	var reader := ZIPReader.new()
	var open_err := reader.open(abs_zip)
	if open_err != OK:
		push_error("Cannot open zip %s: %s" % [abs_zip, error_string(open_err)])
		return open_err

	var dir_err := DirAccess.make_dir_recursive_absolute(abs_dest)
	if dir_err != OK:
		reader.close()
		push_error("Cannot create dest dir %s: %s" % [abs_dest, error_string(dir_err)])
		return dir_err

	for entry: String in reader.get_files():
		var target := abs_dest.path_join(entry)
		if entry.ends_with("/"):
			DirAccess.make_dir_recursive_absolute(target)
			continue
		DirAccess.make_dir_recursive_absolute(target.get_base_dir())
		var data := reader.read_file(entry)
		var out_f := FileAccess.open(target, FileAccess.WRITE)
		if out_f == null:
			var w_err := FileAccess.get_open_error()
			reader.close()
			push_error("Failed writing extracted file %s: %s" % [target, error_string(w_err)])
			return w_err
		out_f.store_buffer(data)
		out_f.close()

	reader.close()
	return OK


func _write_template_metadata(android_zip: String, android_build_dir: String) -> Error:
	var abs_zip := ProjectSettings.globalize_path(android_zip)
	var abs_dest := ProjectSettings.globalize_path(android_build_dir)

	var gdignore_path := abs_dest.get_base_dir().path_join(".gdignore")
	var ig_f := FileAccess.open(gdignore_path, FileAccess.WRITE)
	if ig_f == null:
		var ig_err := FileAccess.get_open_error()
		push_error("Cannot create %s: %s" % [gdignore_path, error_string(ig_err)])
		return ig_err
	ig_f.close()

	var version_txt := abs_zip.get_base_dir().path_join("version.txt")
	var version_str := ""
	if FileAccess.file_exists(version_txt):
		version_str = FileAccess.get_file_as_string(version_txt).strip_edges()
	if version_str.is_empty():
		var info := Engine.get_version_info()
		var major := int(info.get("major", 4))
		var minor := int(info.get("minor", 7))
		var patch := int(info.get("patch", 0))
		var status := str(info.get("status", "stable"))
		if patch > 0:
			version_str = "%d.%d.%d.%s" % [major, minor, patch, status]
		else:
			version_str = "%d.%d.%s" % [major, minor, status]

	var bv_path := abs_dest.get_base_dir().path_join(".build_version")
	var bv_f := FileAccess.open(bv_path, FileAccess.WRITE)
	if bv_f == null:
		var bv_err := FileAccess.get_open_error()
		push_error("Cannot write %s: %s" % [bv_path, error_string(bv_err)])
		return bv_err
	bv_f.store_string(version_str)
	bv_f.close()
	print("Wrote template version '%s' -> %s" % [version_str, bv_path])
	return OK
