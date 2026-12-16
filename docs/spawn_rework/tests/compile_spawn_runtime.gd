extends SceneTree
# Compiles spawn_runtime.json -> LegacyLibrary YXSD v2 container (.bin): u32 magic, u32 version, u64 source len, var_to_bytes(payload)
func _init():
	var src := "/home/user/XYDS_work/spawn_pkg/刷怪机制改造包/data/spawn_runtime.json"
	var dst := OS.get_cmdline_user_args()[0] if OS.get_cmdline_user_args().size() > 0 else "res://assets/compiled/spawn_runtime.bin"
	var text := FileAccess.get_file_as_string(src)
	var data = JSON.parse_string(text)
	if data == null or not data is Dictionary:
		print("COMPILE FAIL parse"); quit(1); return
	var payload := var_to_bytes(data)
	var f := FileAccess.open(dst, FileAccess.WRITE)
	if f == null:
		print("COMPILE FAIL open ", dst); quit(1); return
	f.store_32(1146312793)
	f.store_32(2)
	f.store_64(text.length())
	f.store_buffer(payload)
	f.close()
	var g := FileAccess.open(dst, FileAccess.READ)
	var magic := g.get_32(); var ver := g.get_32(); var srclen := g.get_64()
	var back = bytes_to_var(g.get_buffer(g.get_length() - 16))
	g.close()
	print("COMPILED ", dst, " size=", FileAccess.get_file_as_bytes(dst).size(), " magic=", magic, " ver=", ver, " src=", srclen, " payload=", payload.size(), " scenes=", back["scenes"].size() if back is Dictionary and back.has("scenes") else -1)
	quit(0)
