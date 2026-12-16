extends SceneTree
func _init() -> void:
	var files := [
		"res://presentation/legacy_confirmation.gd",
		"res://presentation/legacy_hero_select.gd",
		"res://presentation/profile_rename_dialog.gd",
		"res://presentation/game_activation_page.gd",
		"res://presentation/legacy_save_page.gd",
	]
	var ok := true
	for f in files:
		var s = load(f)
		print("LOAD ", f, " => ", s != null)
		if s == null: ok = false
	quit(0 if ok else 1)
