class_name EquipmentIconStyleRules
extends RefCounted
## 装备图标套装配色规则。
## 目标：同一套装的图标（不同品阶 q4-q7 / 不同部位 / 低周期同族行）共用同一种配色；
## 同一 10 级阶段（同职业）内不同套装使用不同色相；相邻两个 10 级阶段使用互不相交的两组色板
## （奇数档/偶数档交替，因此 10 级与 30 级可复用，10 级与 20 级一定不同）。

const PALETTE_SIZE := 6
const PALETTE_HUES := {
	0: [18.0, 78.0, 138.0, 198.0, 258.0, 318.0],
	1: [48.0, 108.0, 168.0, 228.0, 288.0, 348.0],
}
const PALETTE_SATURATION := { 0: 1.30, 1: 1.00 }
const PALETTE_BRIGHTNESS := { 0: 1.06, 1: 0.82 }
const COLOR_PREFIXES := ["绿·", "粉·", "红·", "紫·", "金·"]

static var _family_cache: Dictionary = { }

## 去掉品阶前缀后的套装族名：绿/粉/红·同名套装视为同一族，共享同一配色。
static func set_family_name(name: String) -> String:
	var result := name.strip_edges()
	for prefix in COLOR_PREFIXES:
		if result.begins_with(prefix):
			result = result.substr(prefix.length())
			break
	return result

static func _bands_for_library(library: LegacyLibrary) -> Dictionary:
	var cache_id := library.get_instance_id()
	if _family_cache.has(cache_id):
		var cached: Dictionary = _family_cache[cache_id]
		var cached_library: Variant = cached.get("ref", null)
		if cached_library != null and cached_library.get_ref() == library:
			return cached.bands
	var bands: Dictionary = { }
	for row in library.tables[2].rows:
		if row.has("level_rule_source"):
			continue
		var v: Array = row.values
		if not int(v[2]) in [4, 5, 6, 7]:
			continue
		var set_link: Array = v[30]
		if int(set_link[0]) != 13 or int(set_link[1]) < 0:
			continue
		var level := int(v[5])
		if level <= 0:
			continue
		var set_row: Dictionary = library.row(13, int(set_link[1]))
		if set_row.is_empty() or set_row.values.is_empty():
			continue
		var family := set_family_name(str(set_row.values[0]))
		if family.is_empty():
			continue
		var band := int((level - 1) / 10)
		var role := int(v[8])
		var key := "%d:%d" % [band, role]
		if not bands.has(key):
			bands[key] = { }
		bands[key][family] = true
	for key in bands.keys():
		var names: Array = bands[key].keys()
		names.sort()
		bands[key] = names
	_family_cache[cache_id] = { "ref": weakref(library), "bands": bands }
	return bands

static func _family_index(library: LegacyLibrary, template_band: int, role: int, family: String) -> int:
	var bands := _bands_for_library(library)
	var key := "%d:%d" % [template_band, role]
	if not bands.has(key):
		return -1
	return (bands[key] as Array).find(family)

## 返回单件装备的图标配色样式；非套装（无 set 归属）返回 { "enabled": false }。
## 字段：enabled / hue_shift(0..1) / saturation / brightness / palette_index / band / parity / role / family。
static func style_for_row(library: LegacyLibrary, row: Dictionary) -> Dictionary:
	if row.is_empty() or row.values.is_empty():
		return { "enabled" : false }
	var v: Array = row.values
	var set_link: Array = v[30]
	if int(set_link[0]) != 13 or int(set_link[1]) < 0:
		return { "enabled" : false }
	var set_row: Dictionary = library.row(13, int(set_link[1]))
	if set_row.is_empty() or set_row.values.is_empty():
		return { "enabled" : false }
	var family := set_family_name(str(set_row.values[0]))
	if family.is_empty():
		return { "enabled" : false }
	var level := maxi(1, int(v[5]))
	var band := int((level - 1) / 10)
	var template_band := band
	var source_id := int(row.get("level_rule_source", -1))
	if source_id >= 0:
		var source_row: Dictionary = library.row(2, source_id)
		if not source_row.is_empty() and not source_row.values.is_empty():
			template_band = int((maxi(1, int(source_row.values[5])) - 1) / 10)
	var role := int(v[8])
	var index := _family_index(library, template_band, role, family)
	if index < 0:
		index = absi(family.hash()) % PALETTE_SIZE
	var parity := posmod(band, 2)
	var palette: Array = PALETTE_HUES[parity]
	var slot := index % palette.size()
	return {
		"enabled" : true,
		"hue_shift" : float(palette[slot]) / 360.0,
		"saturation" : float(PALETTE_SATURATION[parity]),
		"brightness" : float(PALETTE_BRIGHTNESS[parity]),
		"palette_index" : slot,
		"band" : band,
		"parity" : parity,
		"role" : role,
		"family" : family,
	}
