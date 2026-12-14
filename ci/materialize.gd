extends SceneTree
# ============================================================================
# tool_materialize.gd  --  rebuild original asset SOURCE files from the
# imported artifacts (*.ctex / *.fontdata / *.mp3str / *.sample / *.oggvorbisstr)
# so that the project can be re-imported and re-exported to APK.
#
#   godot --headless --path <proj> --script res://tool_materialize.gd
#
# Never touches .gd logic. Never overwrites an existing source file.
# ============================================================================

const QOA_DEQUANT := [
	[1, -1, 3, -3, 5, -5, 7, -7],
	[5, -5, 18, -18, 32, -32, 49, -49],
	[16, -16, 53, -53, 95, -95, 147, -147],
	[34, -34, 113, -113, 203, -203, 315, -315],
	[63, -63, 210, -210, 378, -378, 588, -588],
	[104, -104, 345, -345, 621, -621, 966, -966],
	[158, -158, 528, -528, 950, -950, 1477, -1477],
	[228, -228, 760, -760, 1368, -1368, 2128, -2128],
	[316, -316, 1053, -1053, 1895, -1895, 2947, -2947],
	[422, -422, 1405, -1405, 2529, -2529, 3934, -3934],
	[548, -548, 1828, -1828, 3290, -3290, 5117, -5117],
	[696, -696, 2320, -2320, 4176, -4176, 6496, -6496],
	[868, -868, 2893, -2893, 5207, -5207, 8099, -8099],
	[1064, -1064, 3548, -3548, 6386, -6386, 9933, -9933],
	[1286, -1286, 4286, -4286, 7716, -7716, 12009, -12009],
	[1536, -1536, 5120, -5120, 9216, -9216, 14336, -14336],
]

var written := {}
var skipped := {}
var failed := {}
var fail_list := []
var note_list := []
var detail := []
var _svg_checks := {"datauri_ok": 0, "rect_ok": 0, "unverified": 0}
var _started := 0

func _initialize() -> void:
	_started = Time.get_ticks_msec()
	_run()
	quit(0)

func _inc(d: Dictionary, k: String) -> void:
	d[k] = int(d.get(k, 0)) + 1

func _fail(kind: String, src: String, why: String) -> void:
	_inc(failed, kind)
	fail_list.append(kind + " | " + src + " | " + why)
	print("MAT-FAIL [", kind, "] ", src, " :: ", why)

func _note(s: String) -> void:
	note_list.append(s)
	print("MAT-NOTE ", s)

func _run() -> void:
	print("MAT: scanning res:// for *.import ...")
	var stubs := []
	_scan("res://", stubs)
	print("MAT: stub files found = ", stubs.size())

	var seen := {}
	var uniq := []
	for s in stubs:
		var key := str(s.get("source", ""))
		if key == "" or seen.has(key):
			continue
		seen[key] = true
		uniq.append(s)
	print("MAT: unique sources = ", uniq.size())

	var idx := 0
	for e in uniq:
		idx += 1
		_materialize(e)
		if idx % 100 == 0:
			print("MAT: progress ", idx, "/", uniq.size(), "  written=", _total(written), " skipped=", _total(skipped), " failed=", _total(failed))

	var secs := (Time.get_ticks_msec() - _started) / 1000.0
	_report(uniq.size(), secs)

func _total(d: Dictionary) -> int:
	var t := 0
	for k in d.keys():
		t += int(d[k])
	return t

# ---------------------------------------------------------------- scanning ---
func _scan(dir_path: String, out: Array) -> void:
	var d := DirAccess.open(dir_path)
	if d == null:
		return
	d.list_dir_begin()
	var n := d.get_next()
	while n != "":
		if n != "." and n != "..":
			var p := dir_path.path_join(n)
			if d.current_is_dir():
				if n != ".godot" and not n.begins_with("_mat_backup"):
					_scan(p, out)
			elif n.ends_with(".import"):
				var info := _parse_stub(p)
				if info.is_empty():
					print("MAT-WARN unparsable stub: ", p)
				else:
					out.append(info)
		n = d.get_next()
	d.list_dir_end()

func _parse_stub(p: String) -> Dictionary:
	var txt := FileAccess.get_file_as_string(p)
	if txt == "":
		return {}
	var info := {"stub": p, "importer": "", "type": "", "imported": "", "source": ""}
	var section := ""
	for raw in txt.split("\n"):
		var line := raw.strip_edges()
		if line.begins_with("["):
			section = line
			continue
		var eq := line.find("=")
		if eq <= 0:
			continue
		var k := line.substr(0, eq).strip_edges()
		var v := line.substr(eq + 1).strip_edges().replace("\"", "")
		if section == "[remap]" and k == "importer":
			info["importer"] = v
		elif section == "[remap]" and k == "type":
			info["type"] = v
		elif section == "[remap]" and k == "path":
			info["imported"] = v
		elif section == "[deps]" and k == "source_file":
			info["source"] = v
	# fall back: strip ".import" from the stub path
	if str(info["source"]) == "":
		var guess := p.substr(0, p.length() - 7)
		if guess.begins_with("res://"):
			info["source"] = guess
	if str(info["imported"]) == "" or str(info["source"]) == "":
		return {}
	return info

# ------------------------------------------------------------- dispatching ---
func _materialize(e: Dictionary) -> void:
	var src := str(e["source"])
	var imp := str(e["imported"])
	var importer := str(e["importer"])
	var kind := str(e["type"])
	var abs_src := ProjectSettings.globalize_path(src)

	if FileAccess.file_exists(abs_src):
		_inc(skipped, kind)
		return

	match importer:
		"texture":
			_do_texture(kind, src, imp, abs_src)
		"font_data_dynamic":
			_do_font_dynamic(kind, src, imp, abs_src)
		"font_data_bmfont":
			_do_font_bmfont(kind, src, imp, abs_src)
		"mp3":
			_do_mp3(kind, src, imp, abs_src)
		"wav":
			_do_wav(kind, src, imp, abs_src)
		"oggvorbisstr":
			_do_ogg(kind, src, imp, abs_src)
		_:
			_fail(kind, src, "unsupported importer '" + importer + "'")

func _load_uncached(p: String):
	return ResourceLoader.load(p, "", ResourceLoader.CACHE_MODE_IGNORE)

# ----------------------------------------------------------------- textures ---
func _do_texture(kind: String, src: String, imp: String, abs_src: String) -> void:
	var res = _load_uncached(imp)
	if res == null:
		_fail(kind, src, "load(imported) returned null")
		return
	var img = res.get_image()
	if img == null:
		_fail(kind, src, "get_image() returned null")
		return
	if img.is_compressed():
		var derr: int = img.decompress()
		if derr != OK:
			_fail(kind, src, "decompress() failed err=" + str(derr))
			return
	var ext := src.get_extension().to_lower()
	var err := OK
	match ext:
		"svg":
			err = _write_svg(img, abs_src)
		"webp":
			err = img.save_webp(abs_src, true)
		_:
			err = img.save_png(abs_src)
	if err != OK:
		_fail(kind, src, "save(" + ext + ") err=" + str(err))
		return
	if not FileAccess.file_exists(abs_src):
		_fail(kind, src, "save reported OK but file missing")
		return
	_inc(written, kind)
	detail.append({"source": src, "kind": kind, "bytes": FileAccess.get_file_as_bytes(abs_src).size(), "w": img.get_width(), "h": img.get_height(), "ext": ext})

# SVG: the .ctex holds a raster, but the .gd loads "*.svg" by path, so we must
# emit a real SVG document.  Preferred encoding: <image> with a base64 PNG at
# the exact same pixel size.  Verified by re-rendering through Godot's own SVG
# loader; falls back to one <rect> per pixel run if that is not pixel-exact.
func _write_svg(img: Image, abs_src: String) -> int:
	var w := img.get_width()
	var h := img.get_height()
	var png := img.save_png_to_buffer()
	var b64 := Marshalls.raw_to_base64(png)
	var doc := '<svg xmlns="http://www.w3.org/2000/svg" xmlns:xlink="http://www.w3.org/1999/xlink" width="%d" height="%d" viewBox="0 0 %d %d"><image x="0" y="0" width="%d" height="%d" preserveAspectRatio="none" xlink:href="data:image/png;base64,%s"/></svg>' % [w, h, w, h, w, h, b64]
	var diff := _svg_diff(doc, img)
	if diff == 0:
		_svg_checks["datauri_ok"] = int(_svg_checks["datauri_ok"]) + 1
		return _write_text(abs_src, doc)
	var doc2 := _svg_from_rects(img)
	var diff2 := _svg_diff(doc2, img)
	if diff2 == 0:
		_svg_checks["rect_ok"] = int(_svg_checks["rect_ok"]) + 1
		_note("SVG rect-run fallback used for " + abs_src.get_file())
		return _write_text(abs_src, doc2)
	_svg_checks["unverified"] = int(_svg_checks["unverified"]) + 1
	_note("SVG pixel check imperfect for " + abs_src.get_file() + " (datauri diff=" + str(diff) + ", rect diff=" + str(diff2) + ") - writing data-uri variant")
	return _write_text(abs_src, doc)

func _write_text(abs_path: String, txt: String) -> int:
	var f := FileAccess.open(abs_path, FileAccess.WRITE)
	if f == null:
		return ERR_FILE_CANT_WRITE
	f.store_string(txt)
	f.close()
	return OK

func _svg_diff(doc: String, img: Image) -> int:
	var tmp_abs := ProjectSettings.globalize_path("user://_mat_probe.svg")
	var f := FileAccess.open(tmp_abs, FileAccess.WRITE)
	if f == null:
		return -1
	f.store_string(doc)
	f.close()
	var out = ResourceLoader.load("user://_mat_probe.svg", "Image", ResourceLoader.CACHE_MODE_IGNORE)
	if out == null or not (out is Image):
		DirAccess.remove_absolute(tmp_abs)
		return -1
	var a = img.duplicate()
	a.convert(5)
	var b = out
	if b.get_width() != a.get_width() or b.get_height() != a.get_height():
		DirAccess.remove_absolute(tmp_abs)
		return -1
	b = b.duplicate()
	b.convert(5)
	a.premultiply_alpha()
	b.premultiply_alpha()
	var da = a.get_data()
	var db = b.get_data()
	var diff := 0
	var n: int = da.size()
	for i in range(n):
		if da[i] != db[i]:
			diff += 1
	DirAccess.remove_absolute(tmp_abs)
	return diff

func _svg_from_rects(img: Image) -> String:
	var w := img.get_width()
	var h := img.get_height()
	var parts := PackedStringArray()
	parts.append('<svg xmlns="http://www.w3.org/2000/svg" width="%d" height="%d" viewBox="0 0 %d %d" shape-rendering="crispEdges">' % [w, h, w, h])
	for y in range(h):
		var x := 0
		while x < w:
			var c := img.get_pixel(x, y)
			var x2 := x + 1
			while x2 < w:
				if img.get_pixel(x2, y) != c:
					break
				x2 += 1
			if c.a > 0.0:
				var hex := c.to_html(true)
				parts.append('<rect x="%d" y="%d" width="%d" height="1" fill="#%s" fill-opacity="%.6f"/>' % [x, y, x2 - x, hex.substr(0, 6), c.a])
			x = x2
	parts.append("</svg>")
	return "".join(parts)

# -------------------------------------------------------------- dynamic font ---
func _do_font_dynamic(kind: String, src: String, imp: String, abs_src: String) -> void:
	var res = _load_uncached(imp)
	if res == null:
		_fail(kind, src, "load(imported) returned null")
		return
	var data = res.get("data")
	if data == null or not (data is PackedByteArray) or data.size() == 0:
		_fail(kind, src, "FontFile.data is empty - cannot recover " + src.get_extension() + " bytes")
		return
	var f := FileAccess.open(abs_src, FileAccess.WRITE)
	if f == null:
		_fail(kind, src, "cannot open for write")
		return
	f.store_buffer(data)
	f.close()
	_inc(written, kind)
	detail.append({"source": src, "kind": kind, "bytes": data.size(), "ext": src.get_extension()})

# --------------------------------------------------------------- bmfont .fnt ---
# FontFile for a .fnt has data.len()==0, but the glyph tables survive, so the
# BMFont text file plus its page bitmap can be regenerated exactly.
func _do_font_bmfont(kind: String, src: String, imp: String, abs_src: String) -> void:
	var font = _load_uncached(imp)
	if font == null:
		_fail(kind, src, "load(imported) returned null")
		return
	var sizes = font.get_size_cache_list(0)
	if sizes == null or sizes.size() < 1:
		_fail(kind, src, "no size cache in FontFile")
		return
	var skey = sizes[0]
	var size: int = skey.x if skey is Vector2i else int(skey)
	var page_name := src.get_file().get_basename() + ".png"
	var page_abs := abs_src.get_base_dir().path_join(page_name)
	var tex_count: int = font.get_texture_count(0, skey)
	if tex_count < 1:
		_fail(kind, src, "no atlas texture in FontFile")
		return
	var atlas = font.get_texture_image(0, skey, 0)
	if atlas == null:
		_fail(kind, src, "atlas image is null")
		return
	if atlas.save_png(page_abs) != OK:
		_fail(kind, src, "could not save atlas page png")
		return
	var aw = atlas.get_width()
	var ah = atlas.get_height()
	var ascent: float = font.get_ascent(size)
	var height: float = font.get_height(size)
	var chars: String = font.get_supported_chars()
	var char_lines := PackedStringArray()
	var n := 0
	for i in range(chars.length()):
		var code: int = chars.unicode_at(i)
		var gi: int = font.get_glyph_index(size, code, 0)
		if gi == 0:
			continue
		var uv: Rect2 = font.get_glyph_uv_rect(0, skey, gi)
		var gs: Vector2 = font.get_glyph_size(0, skey, gi)
		var go: Vector2 = font.get_glyph_offset(0, skey, gi)
		var ga: Vector2 = font.get_glyph_advance(0, size, gi)
		var normalized: bool = uv.size.x <= 1.0 and uv.size.y <= 1.0 and aw > 2
		var gx := int(round(uv.position.x * float(aw) if normalized else uv.position.x))
		var gy := int(round(uv.position.y * float(ah) if normalized else uv.position.y))
		var gw := int(round(gs.x))
		var gh := int(round(gs.y))
		if gw <= 0 or gh <= 0:
			gw = int(round(uv.size.x * float(aw) if normalized else uv.size.x))
			gh = int(round(uv.size.y * float(ah) if normalized else uv.size.y))
		char_lines.append("char id=%d x=%d y=%d width=%d height=%d xoffset=%d yoffset=%d xadvance=%d page=0 chnl=15" % [code, gx, gy, gw, gh, int(round(go.x)), int(round(ascent - float(gh))), int(round(ga.x))])
		n += 1
	if n == 0:
		_fail(kind, src, "no glyphs recoverable from bmfont FontFile")
		return
	var doc := PackedStringArray()
	doc.append('info face="%s" size=%d bold=0 italic=0 charset="" unicode=1 stretchH=100 smooth=1 aa=1 padding=0,0,0,0 spacing=1,1 outline=0' % [src.get_file().get_basename(), size])
	doc.append("common lineHeight=%d base=%d scaleW=%d scaleH=%d pages=1 packed=0 alphaChnl=0 redChnl=0 greenChnl=0 blueChnl=0" % [int(round(height)), int(round(ascent)), aw, ah])
	doc.append('page id=0 file="%s"' % page_name)
	doc.append("chars count=%d" % n)
	for l in char_lines:
		doc.append(l)
	var werr := _write_text(abs_src, "\n".join(doc) + "\n")
	if werr != OK:
		_fail(kind, src, "cannot write .fnt")
		return
	var vf := FontFile.new()
	if not vf.has_method("load_bitmap_font"):
		_note("bmfont verify skipped: load_bitmap_font not script-exposed")
	else:
		var verr = vf.call("load_bitmap_font", abs_src)
		if verr != OK:
			_note("bmfont verify: load_bitmap_font err=" + str(verr) + " for " + src)
		else:
			var bad := 0
			for i in range(chars.length()):
				var code: int = chars.unicode_at(i)
				var gi: int = font.get_glyph_index(size, code, 0)
				var vgi: int = vf.get_glyph_index(size, code, 0)
				if vgi == 0:
					bad += 1
					continue
				if vf.get_glyph_uv_rect(0, skey, vgi) != font.get_glyph_uv_rect(0, skey, gi):
					bad += 1
				elif vf.get_glyph_offset(0, skey, vgi) != font.get_glyph_offset(0, skey, gi):
					bad += 1
				elif vf.get_glyph_advance(0, size, vgi) != font.get_glyph_advance(0, size, gi):
					bad += 1
			if bad == 0:
				_note("bmfont verify OK: " + src.get_file() + " glyphs=" + str(n) + " atlas=" + str(aw) + "x" + str(ah) + " size=" + str(size) + " page=" + page_name)
			else:
				_note("bmfont verify MISMATCH " + src.get_file() + " bad_glyphs=" + str(bad) + "/" + str(n))
	_inc(written, kind)
	detail.append({"source": src, "kind": kind, "bytes": FileAccess.get_file_as_bytes(abs_src).size(), "glyphs": n, "atlas": str(aw) + "x" + str(ah), "page": page_name})

# --------------------------------------------------------------------- mp3 ---
func _do_mp3(kind: String, src: String, imp: String, abs_src: String) -> void:
	var res = _load_uncached(imp)
	if res == null:
		_fail(kind, src, "load(imported) returned null")
		return
	var data = res.get("data")
	if data == null or not (data is PackedByteArray) or data.size() == 0:
		_fail(kind, src, "AudioStreamMP3.data empty")
		return
	var f := FileAccess.open(abs_src, FileAccess.WRITE)
	if f == null:
		_fail(kind, src, "cannot open for write")
		return