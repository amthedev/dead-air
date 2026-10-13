extends GutTest
## Every texture a model or surface uses reaches the GPU compressed and with mipmaps
## (tools/compress_textures.py). A lossless import is 4-8x the video memory: on 13/10/2026 the
## station held 6.9 GB in chapter 1, past the 4 GB of the RTX 2050 the Windows build is tested on,
## and the CC0 walls had no mipmaps, so they shimmered in motion.

const FLAT := ["res://assets/icon.png", "res://assets/ui/", "res://assets/fonts/", "res://assets/store/"]


func _imports(dir: String, out: Array[String]) -> void:
	for f in DirAccess.get_files_at(dir):
		if f.ends_with(".import"):
			out.append(dir + f)
	for d in DirAccess.get_directories_at(dir):
		_imports(dir + d + "/", out)


func _flat(src: String) -> bool:
	for prefix in FLAT:
		if src.begins_with(prefix):
			return true
	return false


func test_3d_textures_are_vram_compressed_with_mipmaps() -> void:
	var files: Array[String] = []
	_imports("res://assets/", files)
	var bad: Array[String] = []
	var checked := 0
	for path in files:
		var cfg := ConfigFile.new()
		if cfg.load(path) != OK or str(cfg.get_value("remap", "importer", "")) != "texture":
			continue
		var src := path.trim_suffix(".import")
		if _flat(src):
			continue
		checked += 1
		if int(cfg.get_value("params", "compress/mode", 0)) != 2 or not bool(cfg.get_value("params", "mipmaps/generate", false)):
			bad.append(src.trim_prefix("res://assets/"))
	assert_gt(checked, 100, "the scan found the model textures")
	assert_eq(bad.size(), 0, "lossless or without mipmaps (run python3 tools/compress_textures.py, then import): %s" % ", ".join(bad.slice(0, 8)))


func test_normal_maps_are_flagged() -> void:
	# A normal map compressed as colour (BC1) loses its detail; flagged, it is stored as BC5.
	var files: Array[String] = []
	_imports("res://assets/", files)
	var bad: Array[String] = []
	var rx := RegEx.create_from_string("(?i)(normal|_nor_|nor_gl|nor_dx)")
	for path in files:
		var src := path.trim_suffix(".import")
		if rx.search(src.get_file()) == null or _flat(src):
			continue
		var cfg := ConfigFile.new()
		if cfg.load(path) == OK and str(cfg.get_value("remap", "importer", "")) == "texture" \
				and int(cfg.get_value("params", "compress/normal_map", 0)) != 1:
			bad.append(src.trim_prefix("res://assets/"))
	assert_eq(bad.size(), 0, "normal maps not flagged: %s" % ", ".join(bad.slice(0, 8)))
