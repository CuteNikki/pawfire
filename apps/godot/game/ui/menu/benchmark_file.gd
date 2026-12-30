class_name BenchmarkFile
# Saves what the benchmark found as a file, and returns what to say about that

static func save(text: String, name: String) -> String:
	var where := await SavedFile.save(text.to_utf8_buffer(), name, "text/plain")
	if not where: return "It couldn't be saved. Copy it instead."
	# Browsers show it by themselves
	return "" if where == SavedFile.CANCELED or OS.has_feature("web") else "Saved as " + where
