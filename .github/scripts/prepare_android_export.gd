# res://.github/scripts/prepare_android_export.gd
# Pure Godot headless helper for CI (requires no python3 inside barichello/godot-ci).
extends SceneTree

const MIN_ANDROID_SDK := 24


func _initialize() -> void:
	var opts := _parse_args(OS.get_cmdline_user_args())
	var build_mode := str(opts.get("build-mode", "")).strip_edges()
	if build_mode != "play_store_aab" and build_mode != "debug_apk" and build_mode != "stamp_version":
		push_error("Missing or invalid --build-mode (expected play_store_aab, debug_apk, or stamp_version)")
		quit(1)
		return

	var presets_path := str(opts.get("presets", "res://export_presets.cfg"))
	var project_path := str(opts.get("project", "res://project.godot"))
	var version_code := maxi(1, int(str(opts.get("version-code", "1")).to_int()))
	var version_name := str(opts.get("version-name", "1.0.0")).strip_edges()
	if version_name.is_empty():
		version_name = "1.0.0"

	var ver_err := _stamp_project_version(project_path, version_name, version_code)
	if ver_err != OK:
		quit(1)
		return
	if build_mode == "stamp_version":
		print("Stamped project version v=%s (build=%d)" % [version_name, version_code])
		quit(0)
		return
	var target_sdk := str(opts.get("target-sdk", "36"))
	var keystore_path := str(opts.get("keystore-path", ""))
	var keystore_user := str(opts.get("keystore-user", ""))
	var android_zip := str(opts.get("android-zip", ""))
	var android_build_dir := str(opts.get("android-build-dir", "res://android/build"))
	var enable_gpgs := str(opts.get("enable-gpgs", "false")).to_lower() == "true"
	var gpgs_zip := str(opts.get("gpgs-zip", ""))
	var pgs_app_id := str(opts.get("pgs-app-id", "")).strip_edges().replace("\r", "").replace("\n", "")
	var pgs_ids_file := str(opts.get("pgs-ids-file", ""))
	var is_aab := (build_mode == "play_store_aab")
	var use_gradle := is_aab or enable_gpgs
	if enable_gpgs and is_aab:
		if not _is_valid_pgs_app_id(pgs_app_id):
			push_error("Invalid or missing PGS_APP_ID for play_store_aab build (expected numeric Project ID >= 8 digits, got len=%d)." % pgs_app_id.length())
			quit(1)
			return
		print("Validated PGS_APP_ID (digits_only=true, len=%d)" % pgs_app_id.length())

	var patch_err := _patch_export_presets(
		presets_path,
		is_aab,
		use_gradle,
		maxi(1, version_code),
		version_name,
		target_sdk,
		keystore_path,
		keystore_user,
		pgs_app_id
	)
	if patch_err != OK:
		quit(1)
		return

	print("Patched %s for mode=%s gradle=%s v=%s (%d)" % [presets_path, build_mode, use_gradle, version_name, version_code])

	if use_gradle:
		if android_zip.is_empty():
			push_error("Missing --android-zip for Gradle build")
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
		var gradle_patch_err := _patch_android_gradle_config(android_build_dir, target_sdk)
		if gradle_patch_err != OK:
			quit(1)
			return
		if is_aab:
			var r8_err := _enable_r8_in_build_gradle(android_build_dir)
			if r8_err != OK:
				quit(1)
				return
			var proguard_err := _append_proguard_rules(android_build_dir)
			if proguard_err != OK:
				quit(1)
				return

	if enable_gpgs:
		if not gpgs_zip.is_empty():
			var gpgs_err := _extract_gpgs_zip(gpgs_zip, "res://addons/GodotPlayGameServices")
			if gpgs_err != OK:
				quit(1)
				return
			var plug_err := _enable_project_plugin(project_path, "res://addons/GodotPlayGameServices/plugin.cfg")
			if plug_err != OK:
				quit(1)
				return
		var resolved_app_id := pgs_app_id if not pgs_app_id.is_empty() else "000000000000"
		if use_gradle:
			var res_err := _inject_pgs_android_resources(android_build_dir, resolved_app_id)
			if res_err != OK:
				quit(1)
				return
		var ids_err := _update_gpgs_ids_json(str(opts.get("gpgs-ids-out", "res://config/gpgs_ids.json")), pgs_app_id, pgs_ids_file)
		if ids_err != OK:
			quit(1)
			return
		print("Configured GPGS plugin & metadata (app_id=%s)" % resolved_app_id)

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
	use_gradle: bool,
	version_code: int,
	version_name: String,
	target_sdk: String,
	keystore_path: String,
	keystore_user: String,
	pgs_app_id: String
) -> Error:
	var abs_path := ProjectSettings.globalize_path(presets_path)
	if not FileAccess.file_exists(abs_path):
		push_error("Missing presets file: %s" % abs_path)
		return ERR_FILE_NOT_FOUND

	var raw_text := FileAccess.get_file_as_string(abs_path)
	var line_sep := "\r\n" if raw_text.contains("\r\n") else "\n"
	var lines := raw_text.split(line_sep)

	var updates: Dictionary = {
		"gradle_build/use_gradle_build": "true" if use_gradle else "false",
		"gradle_build/export_format": "1" if is_aab else "0",
		"gradle_build/minification": "true" if is_aab else "false",
		"gradle_build/min_sdk": "\"%d\"" % MIN_ANDROID_SDK if use_gradle else "\"\"",
		"gradle_build/target_sdk": "\"%s\"" % target_sdk if use_gradle else "\"\"",
		"version/code": str(version_code),
		"version/name": "\"%s\"" % version_name,
	}
	if not keystore_path.is_empty():
		updates["keystore/release"] = "\"%s\"" % keystore_path
	if not keystore_user.is_empty():
		updates["keystore/release_user"] = "\"%s\"" % keystore_user
	if not pgs_app_id.is_empty():
		updates["godot_play_game_services/game_id"] = "\"%s\"" % pgs_app_id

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


func _extract_gpgs_zip(zip_path: String, dest_addon_dir: String) -> Error:
	var abs_zip := ProjectSettings.globalize_path(zip_path)
	var abs_dest := ProjectSettings.globalize_path(dest_addon_dir)
	var reader := ZIPReader.new()
	var open_err := reader.open(abs_zip)
	if open_err != OK:
		push_error("Cannot open GPGS zip %s: %s" % [abs_zip, error_string(open_err)])
		return open_err

	var dir_err := DirAccess.make_dir_recursive_absolute(abs_dest)
	if dir_err != OK:
		reader.close()
		push_error("Cannot create GPGS addon dir %s: %s" % [abs_dest, error_string(dir_err)])
		return dir_err

	for entry: String in reader.get_files():
		var rel := entry
		var marker_idx := rel.find("GodotPlayGameServices/")
		if marker_idx != -1:
			rel = rel.substr(marker_idx + "GodotPlayGameServices/".length())
		elif rel.begins_with("addons/"):
			rel = rel.substr("addons/".length())
		if rel.is_empty():
			continue
		var target := abs_dest.path_join(rel)
		if entry.ends_with("/"):
			DirAccess.make_dir_recursive_absolute(target)
			continue
		DirAccess.make_dir_recursive_absolute(target.get_base_dir())
		var data := reader.read_file(entry)
		var out_f := FileAccess.open(target, FileAccess.WRITE)
		if out_f == null:
			var w_err := FileAccess.get_open_error()
			reader.close()
			push_error("Failed writing GPGS file %s: %s" % [target, error_string(w_err)])
			return w_err
		out_f.store_buffer(data)
		out_f.close()

	reader.close()
	print("Extracted GPGS plugin -> %s" % abs_dest)
	return OK


func _stamp_project_version(project_path: String, version_name: String, build_num: int) -> Error:
	var abs_proj := ProjectSettings.globalize_path(project_path)
	if not FileAccess.file_exists(abs_proj):
		push_error("Missing project.godot at %s" % abs_proj)
		return ERR_FILE_NOT_FOUND
	var cfg := ConfigFile.new()
	var err := cfg.load(abs_proj)
	if err != OK:
		push_error("Cannot parse %s: %s" % [abs_proj, error_string(err)])
		return err
	cfg.set_value("application", "config/version", version_name)
	cfg.set_value("application", "config/build_number", build_num)
	return cfg.save(abs_proj)


func _enable_project_plugin(project_path: String, plugin_cfg: String) -> Error:
	var abs_proj := ProjectSettings.globalize_path(project_path)
	if not FileAccess.file_exists(abs_proj):
		push_error("Missing project.godot at %s" % abs_proj)
		return ERR_FILE_NOT_FOUND
	var cfg := ConfigFile.new()
	var err := cfg.load(abs_proj)
	if err != OK:
		push_error("Cannot parse %s: %s" % [abs_proj, error_string(err)])
		return err
	var raw_enabled: Variant = cfg.get_value("editor_plugins", "enabled", PackedStringArray())
	var enabled_arr := PackedStringArray()
	if raw_enabled is PackedStringArray:
		enabled_arr = raw_enabled as PackedStringArray
	elif raw_enabled is Array:
		for item: Variant in (raw_enabled as Array):
			enabled_arr.append(str(item))
	if not (plugin_cfg in enabled_arr):
		enabled_arr.append(plugin_cfg)
	cfg.set_value("editor_plugins", "enabled", enabled_arr)
	var autoload_script := "res://addons/GodotPlayGameServices/scripts/autoloads/godot_play_game_services.gd"
	if FileAccess.file_exists(ProjectSettings.globalize_path(autoload_script)):
		cfg.set_value("autoload", "GodotPlayGameServices", "*%s" % autoload_script)
	return cfg.save(abs_proj)


func _inject_pgs_android_resources(android_build_dir: String, pgs_app_id: String) -> Error:
	var abs_build := ProjectSettings.globalize_path(android_build_dir)
	var strings_path := abs_build.path_join("res/values/strings.xml")
	if FileAccess.file_exists(strings_path):
		var s_txt := FileAccess.get_file_as_string(strings_path)
		var tag := "<string name=\"game_services_project_id\">%s</string>" % pgs_app_id
		var rx := RegEx.new()
		rx.compile("<string\\s+name=\"game_services_project_id\"[^>]*>.*?</string>")
		if rx.search(s_txt) != null:
			s_txt = rx.sub(s_txt, tag, false)
		elif s_txt.contains("</resources>"):
			s_txt = s_txt.replace("</resources>", "    %s\n</resources>" % tag)
		var sf := FileAccess.open(strings_path, FileAccess.WRITE)
		if sf == null:
			return FileAccess.get_open_error()
		sf.store_string(s_txt)
		sf.close()

	var manifest_path := abs_build.path_join("AndroidManifest.xml")
	if FileAccess.file_exists(manifest_path):
		var m_txt := FileAccess.get_file_as_string(manifest_path)
		if not m_txt.contains("com.google.android.gms.games.APP_ID") and m_txt.contains("</application>"):
			var meta := "        <meta-data android:name=\"com.google.android.gms.games.APP_ID\" android:value=\"@string/game_services_project_id\" />"
			m_txt = m_txt.replace("</application>", "%s\n    </application>" % meta)
			var mf := FileAccess.open(manifest_path, FileAccess.WRITE)
			if mf == null:
				return FileAccess.get_open_error()
			mf.store_string(m_txt)
			mf.close()
	return OK


func _update_gpgs_ids_json(out_path: String, pgs_app_id: String, override_file: String) -> Error:
	var abs_out := ProjectSettings.globalize_path(out_path)
	var data := {}
	if not override_file.is_empty():
		var abs_ov := ProjectSettings.globalize_path(override_file)
		if FileAccess.file_exists(abs_ov):
			var parsed_ov: Variant = JSON.parse_string(FileAccess.get_file_as_string(abs_ov))
			if parsed_ov is Dictionary:
				data = (parsed_ov as Dictionary).duplicate(true)
	if data.is_empty() and FileAccess.file_exists(abs_out):
		var parsed_cur: Variant = JSON.parse_string(FileAccess.get_file_as_string(abs_out))
		if parsed_cur is Dictionary:
			data = (parsed_cur as Dictionary).duplicate(true)
	if not pgs_app_id.is_empty():
		data["app_id"] = pgs_app_id
	var f := FileAccess.open(abs_out, FileAccess.WRITE)
	if f == null:
		return FileAccess.get_open_error()
	f.store_string(JSON.stringify(data, "  "))
	f.close()
	return OK


func _replace_gradle_prop(content: String, key: String, new_val_expr: String) -> Dictionary:
	var rx := RegEx.new()
	rx.compile("\\b" + key + "\\s*([:=])\\s*(?:'[^']*'|\"[^\"]*\"|\\d+)")
	var m := rx.search(content)
	if m == null:
		return {"changed": false, "text": content}
	var sep := m.get_string(1)
	var replacement := "%s %s %s" % [key, sep, new_val_expr]
	var updated := content.substr(0, m.get_start()) + replacement + content.substr(m.get_end())
	return {"changed": true, "text": updated}


func _patch_android_gradle_config(build_dir: String, target_sdk: String) -> Error:
	var sdk_int := target_sdk.to_int() if target_sdk.is_valid_int() else 36
	sdk_int = maxi(MIN_ANDROID_SDK, sdk_int)
	var config_path := ProjectSettings.globalize_path(build_dir.path_join("config.gradle"))
	if not FileAccess.file_exists(config_path):
		push_error("Missing config.gradle at %s" % config_path)
		return ERR_FILE_NOT_FOUND

	var text := FileAccess.get_file_as_string(config_path)
	var compile_res := _replace_gradle_prop(text, "compileSdk", str(sdk_int))
	text = str(compile_res["text"])
	var target_res := _replace_gradle_prop(text, "targetSdk", str(sdk_int))
	text = str(target_res["text"])
	if not bool(compile_res["changed"]) or not bool(target_res["changed"]):
		push_error("Failed to patch compileSdk/targetSdk in %s" % config_path)
		return ERR_PARSE_ERROR

	var sdk_root := OS.get_environment("ANDROID_HOME")
	if sdk_root.is_empty():
		sdk_root = "/usr/lib/android-sdk"
	var bt_dir := sdk_root.path_join("build-tools/%d.0.0" % sdk_int)
	var bt_patched := false
	if DirAccess.dir_exists_absolute(bt_dir):
		var bt_res := _replace_gradle_prop(text, "buildTools", "'%d.0.0'" % sdk_int)
		text = str(bt_res["text"])
		bt_patched = bool(bt_res["changed"])

	var f := FileAccess.open(config_path, FileAccess.WRITE)
	if f == null:
		return FileAccess.get_open_error()
	f.store_string(text)
	f.close()
	print("Patched config.gradle: compileSdk=%d targetSdk=%d buildTools_updated=%s" % [sdk_int, sdk_int, str(bt_patched)])
	return OK


func _enable_r8_in_build_gradle(build_dir: String) -> Error:
	var gradle_path := ProjectSettings.globalize_path(build_dir.path_join("build.gradle"))
	if not FileAccess.file_exists(gradle_path):
		push_error("Missing build.gradle at %s" % gradle_path)
		return ERR_FILE_NOT_FOUND

	var text := FileAccess.get_file_as_string(gradle_path)
	if text.contains("minifyEnabled"):
		print("R8 minifyEnabled already configured in %s" % gradle_path)
		return OK

	var bt_rx := RegEx.new()
	bt_rx.compile("buildTypes\\s*\\{")
	var bt_match := bt_rx.search(text)
	if bt_match == null:
		push_error("Failed to locate buildTypes block in %s" % gradle_path)
		return ERR_PARSE_ERROR

	var rel_rx := RegEx.new()
	rel_rx.compile("\\brelease\\s*\\{")
	var rel_match := rel_rx.search(text, bt_match.get_end())
	if rel_match == null:
		push_error("Failed to locate buildTypes.release block in %s" % gradle_path)
		return ERR_PARSE_ERROR

	var line_sep := "\r\n" if text.contains("\r\n") else "\n"
	var injection := line_sep.join([
		"",
		"            minifyEnabled true",
		"            shrinkResources true",
		"            proguardFiles getDefaultProguardFile('proguard-android-optimize.txt'), 'proguard-rules.pro'",
	])
	var updated := text.substr(0, rel_match.get_end()) + injection + text.substr(rel_match.get_end())
	var f := FileAccess.open(gradle_path, FileAccess.WRITE)
	if f == null:
		return FileAccess.get_open_error()
	f.store_string(updated)
	f.close()
	print("Enabled R8 minification in %s (buildTypes.release)" % gradle_path)
	return OK


func _append_proguard_rules(build_dir: String) -> Error:
	var proguard_path := ProjectSettings.globalize_path(build_dir.path_join("proguard-rules.pro"))
	var existing := ""
	if FileAccess.file_exists(proguard_path):
		existing = FileAccess.get_file_as_string(proguard_path)
	var marker := "# --- WORDSPARK R8 KEEP RULES ---"
	if existing.contains(marker):
		return OK

	var rules := "\n".join([
		"",
		marker,
		"-keep class org.godotengine.** { *; }",
		"-keep class com.godot.** { *; }",
		"-keep class ** extends org.godotengine.godot.plugin.GodotPlugin { *; }",
		"-keepclassmembers class * extends org.godotengine.godot.plugin.GodotPlugin { *; }",
		"-keepclassmembers class * { @org.godotengine.godot.plugin.UsedByGodot *; }",
		"-keep public class * extends android.app.Activity",
		"-keep public class * extends android.app.Application",
		"-keep public class * extends android.app.Service",
		"-keep public class * extends android.content.BroadcastReceiver",
		"-keep public class * extends android.content.ContentProvider",
		"-keepclasseswithmembernames class * { public <init>(android.content.Context, android.util.AttributeSet); }",
		"-keepattributes *Annotation*,Signature,InnerClasses,EnclosingMethod",
		"-keep class com.jacobibanez.plugin.android.godotplaygameservices.** { *; }",
		"-keep class com.google.android.gms.** { *; }",
		"-keep class com.google.games.** { *; }",
		"-dontwarn com.google.android.gms.**",
		"-dontwarn com.google.games.**",
		"-dontwarn kotlinx.coroutines.**",
		"-dontwarn kotlin.**",
		"-dontwarn org.godotengine.**",
		"-keepclasseswithmembernames,includedescriptorclasses class * { native <methods>; }",
		"-keepclassmembers class **.R$* { public static <fields>; }",
		"",
	])
	var f := FileAccess.open(proguard_path, FileAccess.WRITE)
	if f == null:
		return FileAccess.get_open_error()
	f.store_string(existing + rules)
	f.close()
	print("Wrote R8 ProGuard keep rules -> %s" % proguard_path)
	return OK


func _is_valid_pgs_app_id(raw: String) -> bool:
	if raw.length() < 8 or raw == "000000000000":
		return false
	for i: int in range(raw.length()):
		var ch := raw.unicode_at(i)
		if ch < 48 or ch > 57:
			return false
	return true
