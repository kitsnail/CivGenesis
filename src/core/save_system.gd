class_name SaveSystem
extends RefCounted
## Saves/loads a Game with Godot's binary Variant format (FileAccess.store_var).
## Why not JSON: Godot's JSON float output loses the last bits of precision, so a
## loaded game would drift from the original (verified 2026-12-12 on Godot 4.7.2).
## Default location: user://saves/<slot>.save
## (macOS: ~/Library/Application Support/Godot/app_userdata/CivGenesis/saves/).

const SAVE_DIR := "user://saves"
const FORMAT_VERSION := 1
const MAGIC := "CIVG"  # file header, checked before get_var() so junk files fail quietly


static func slot_path(slot: String) -> String:
	return "%s/%s.save" % [SAVE_DIR, slot]


## Returns "" on success or an error message.
static func save_to_path(g: Game, path: String) -> String:
	DirAccess.make_dir_recursive_absolute(path.get_base_dir())
	var f := FileAccess.open(path, FileAccess.WRITE)
	if f == null:
		return "无法写入存档：%s" % error_string(FileAccess.get_open_error())
	f.store_buffer(MAGIC.to_ascii_buffer())
	f.store_32(FORMAT_VERSION)
	f.store_var(g.to_dict())
	f.close()
	return ""


## Returns the loaded Game, or null if the file is missing or corrupt.
static func load_from_path(data: GameData, path: String) -> Game:
	if not FileAccess.file_exists(path):
		return null
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null:
		return null
	if f.get_length() < 8 or f.get_buffer(4).get_string_from_ascii() != MAGIC or f.get_32() != FORMAT_VERSION:
		f.close()
		return null
	var d = f.get_var()  # allow_objects defaults to false: safe against code injection
	f.close()
	if typeof(d) != TYPE_DICTIONARY:
		return null
	return Game.from_dict(data, d)
