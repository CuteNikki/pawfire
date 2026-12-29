class_name BenchmarkFile
# Saves what the benchmark found as a file, and returns what to say about that, which browsers do by themselves

static func save(text: String, name: String) -> String:
	if OS.has_feature("web"):
		JavaScriptBridge.download_buffer(text.to_utf8_buffer(), name, "text/plain")
		return ""
	var path := OS.get_system_dir(OS.SYSTEM_DIR_DOWNLOADS).path_join(name)
	var file := FileAccess.open(path, FileAccess.WRITE)
	if not file: return "It couldn't be saved. Copy it instead."
	file.store_string(text)
	return "Saved as " + path
