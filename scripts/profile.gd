extends RefCounted

const SAVE_PATH := "user://ninefields.save"
const MASTERY_PATH := "user://ninefields-mastery.save"
const SAVE_VERSION := 1


static func write_game(state: Dictionary) -> Error:
	return write_payload(SAVE_PATH, state)


static func write_mastery(state: Dictionary) -> Error:
	return write_payload(MASTERY_PATH, state)


static func write_payload(path: String, state: Dictionary) -> Error:
	var temporary_path := path + ".%d.tmp" % OS.get_process_id()
	var file := FileAccess.open(temporary_path, FileAccess.WRITE)
	if file == null:
		return FileAccess.get_open_error()
	file.store_var({"version": SAVE_VERSION, "village": state})
	file.flush()
	var error := file.get_error()
	file.close()
	if error != OK:
		return error
	return DirAccess.rename_absolute(temporary_path, path)


static func read_game() -> Dictionary:
	return read_payload(SAVE_PATH)


static func read_mastery() -> Dictionary:
	return read_payload(MASTERY_PATH)


static func read_payload(path: String) -> Dictionary:
	var file := FileAccess.open(path, FileAccess.READ)
	if file == null or file.get_length() < 8 or file.get_length() > 4 * 1024 * 1024:
		return {}
	var payload: Variant = file.get_var(false)
	if not payload is Dictionary or payload.get("version") != SAVE_VERSION:
		return {}
	var state: Variant = payload.get("village")
	return state if state is Dictionary else {}
