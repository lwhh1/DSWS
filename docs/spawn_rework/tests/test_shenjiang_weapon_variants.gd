extends SceneTree
## 神将变体武器验收（normal/easy 共用）。
## 18 把新金色武器（每 10 级阶段 3 把，与 18 套神将变体贴图同序），每把 金/绿·/粉·/红· 四档行追加在表2 末尾（id 2744..2815），
## 沿用原版按等级×品质属性公式 / 背包图标（动画27 action 187..204 → 6001..6018 图集）/ 身上手持武器贴图（动画22 皮肤 7..24 部位组1 → 5001+vi*5.png）/ 斗神连战两阶段掉落池 / 60 级一轮动态延伸。

const StatRules = preload ( "res://domain/equipment_stat_system_rules.gd" )
const BASELINE := 2816
const NEW_BASE_ID := 2744
const NEW_ROW_COUNT := 72
const ORIG_GOLD_WEAPON_COUNT := 55

var failed := 0
var passed := 0

func check ( name : String , ok : bool , extra : String = "" ) -> void :
	if ok :
		passed += 1
	else :
		failed += 1
		print ( "FAIL " , name , " " , extra )

func _initialize ( ) -> void :
	var lib := LegacyLibrary . new ( )
	lib . load_tables ( )
	var rows : Array = lib . tables [ 2 ] . rows
	check ( "table2 baseline 2816" , rows . size ( ) == BASELINE , str ( rows . size ( ) ) )

	# 1. 72 行布局 / 名称 / 品质 / 皮肤 / 图标 / 元信息链
	var layout_bad : Array = [ ]
	for vi in 18 :
		var spec : Dictionary = ShenjiangWeaponVariants . variant_of ( vi )
		var base := NEW_BASE_ID + vi * 4
		var skins : Array = [ 4 , 5 , 6 , 7 ]
		var names : Array = [ spec . name , "绿·" + str ( spec . name ) , "粉·" + str ( spec . name ) , "红·" + str ( spec . name ) ]
		for q in 4 :
			var row : Dictionary = rows [ base + q ]
			var v : Array = row . values
			if int ( row . id ) != base + q : layout_bad . append ( [ "id" , vi , q ] )
			if str ( v [ 0 ] ) != names [ q ] : layout_bad . append ( [ "name" , vi , q , v [ 0 ] ] )
			if int ( v [ 2 ] ) != skins [ q ] : layout_bad . append ( [ "q" , vi , q , v [ 2 ] ] )
			if int ( v [ 5 ] ) != int ( spec . level ) : layout_bad . append ( [ "lv" , vi , q ] )
			if int ( v [ 8 ] ) != 0 or int ( v [ 9 ] ) != 1 or int ( v [ 11 ] ) != 0 : layout_bad . append ( [ "role/grp/slot" , vi , q ] )
			if int ( v [ 10 ] ) != ShenjiangSuitVariants . variant_skin ( vi ) : layout_bad . append ( [ "skin" , vi , q , v [ 10 ] ] )
			if int ( v [ 7 ] [ 0 ] ) != 27 or int ( v [ 7 ] [ 1 ] ) != ShenjiangSuitVariants . weapon_icon_action ( vi ) : layout_bad . append ( [ "icon" , vi , q , v [ 7 ] ] )
			if int ( v [ 30 ] [ 0 ] ) != - 1 or int ( v [ 30 ] [ 1 ] ) != - 1 : layout_bad . append ( [ "link" , vi , q ] )
		if str ( rows [ base ] . values [ 6 ] ) != str ( spec . desc ) : layout_bad . append ( [ "desc" , vi ] )
		if int ( rows [ base ] . get ( "shenjiang_weapon_variant" , - 1 ) ) != vi : layout_bad . append ( [ "variant_key" , vi ] )
		for q in range ( 1 , 4 ) : 
			if rows [ base + q ] . has ( "shenjiang_weapon_variant" ) : layout_bad . append ( [ "variant_key_leak" , vi , q ] )
		var gold_id := base
		if int ( rows [ base + 1 ] . get ( "weapon_source_gold" , - 1 ) ) != gold_id : layout_bad . append ( [ "green_src" , vi ] )
		if int ( rows [ base + 2 ] . get ( "weapon_source_gold" , - 1 ) ) != gold_id or int ( rows [ base + 2 ] . get ( "green_source" , - 1 ) ) != base + 1 : layout_bad . append ( [ "pink_src" , vi ] )
		if int ( rows [ base + 3 ] . get ( "gold_source" , - 1 ) ) != gold_id or int ( rows [ base + 3 ] . get ( "pink_source" , - 1 ) ) != base + 2 or int ( rows [ base + 3 ] . get ( "green_source" , - 1 ) ) != base + 1 : layout_bad . append ( [ "red_src" , vi ] )
	check ( "72 行布局/名称/品质/皮肤/图标/元信息链" , layout_bad . is_empty ( ) , str ( layout_bad . slice ( 0 , 6 ) ) )
	var last_row : Dictionary = rows [ rows . size ( ) - 1 ]
	check ( "末行为红·玄铁虎符枪 id=2815" , int ( last_row . id ) == 2815 and str ( last_row . values [ 0 ] ) == "红·玄铁虎符枪" )
	var extend_again : int = ShenjiangWeaponVariants . extend_tables ( lib . tables )
	check ( "extend_tables 幂等不重复追加" , extend_again == 0 and rows . size ( ) == BASELINE , "ret=%d size=%d" % [ extend_again , rows . size ( ) ] )

	# 2. 属性 = 同等级同品质原版武器（统一公式）
	var anchor := StatRules . anchor_for ( lib , 0 , 0 )
	var stat_bad : Array = [ ]
	var gold_orig_ids := [ 4 , 9 , 14 , 19 , 24 , 29 , 34 , 39 , 44 , 49 , 54 , 59 ]
	for vi in 18 :
		var base := NEW_BASE_ID + vi * 4
		var gold : Dictionary = rows [ base ]
		var level := int ( gold . values [ 5 ] )
		var orig_id : int = int ( gold_orig_ids [ ( level - 5 ) / 5 ] )
		var orig : Dictionary = rows [ orig_id ]
		for q in 4 :
			var row : Dictionary = rows [ base + q ]
			var v : Array = row . values
			for si in 9 :
				var alo := int ( anchor . lowers [ si ] )
				var ahi := int ( anchor . uppers [ si ] )
				var pair := StatRules . level_stats_for ( alo , ahi , level , 4 + q )
				var expect_lo := pair . x if ( alo > 0 or ahi > 0 ) else 0
				var expect_hi := pair . y if ( alo > 0 or ahi > 0 ) else 0
				if int ( v [ 12 + si * 2 ] ) != expect_lo or int ( v [ 13 + si * 2 ] ) != expect_hi :
					stat_bad . append ( [ vi , q , si , int ( v [ 12 + si * 2 ] ) , int ( v [ 13 + si * 2 ] ) , expect_lo , expect_hi ] )
			if q == 0 :
				for col in range ( 12 , 30 ) :
					if int ( v [ col ] ) != int ( orig . values [ col ] ) : stat_bad . append ( [ vi , "vs_orig" , col ] )
	check ( "72 行属性=同等级同品质原版武器公式（金行与同等级原版金武逐列相等）" , stat_bad . is_empty ( ) , str ( stat_bad . slice ( 0 , 5 ) ) )

	# 3. 原版武器行未被改动
	var orig_bad := 0
	for oid in gold_orig_ids :
		var ov : Array = rows [ oid ] . values
		if str ( ov [ 0 ] ) == "" or int ( ov [ 2 ] ) != 4 or int ( ov [ 11 ] ) != 0 : orig_bad += 1
	if str ( rows [ 4 ] . values [ 0 ] ) != "紫霄连环枪" or int ( rows [ 4 ] . values [ 10 ] ) != 1 or int ( rows [ 4 ] . values [ 7 ] [ 1 ] ) != 1 : orig_bad += 1
	if str ( rows [ 59 ] . values [ 0 ] ) != "傲世狂歌" or int ( rows [ 59 ] . values [ 10 ] ) != 5 : orig_bad += 1
	var gold_weapon_count := 0
	for row in rows :
		if int ( row . values [ 11 ] ) == 0 and int ( row . values [ 2 ] ) == 4 : gold_weapon_count += 1
	check ( "原版武器行不变 & 金武 55+18=73" , orig_bad == 0 and gold_weapon_count == ORIG_GOLD_WEAPON_COUNT + 18 , "bad=%d count=%d" % [ orig_bad , gold_weapon_count ] )

	# 4. 动画27：武器图标 action 187..204 → 6001..6018 图集
	var icons : Dictionary = lib . animation ( 27 )
	check ( "动画27 action 数 = 205" , icons . action_lengths . size ( ) == 205 , str ( icons . action_lengths . size ( ) ) )
	var icon_ok := true
	var module_by_skin : Dictionary = { 1 : 18 , 2 : 17 , 3 : 16 , 4 : 15 , 5 : 75 , 6 : 88 }
	for vi in 18 :
		var action : int = ShenjiangSuitVariants . weapon_icon_action ( vi )
		if action != 187 + vi : icon_ok = false
		var slot := int ( icons . action_offsets [ action ] ) / 2
		var frame := int ( icons . timeline [ slot ] [ 1 ] )
		var commands : Array = lib . frame_commands ( 27 , frame )
		if commands . size ( ) != 1 :
			icon_ok = false
			continue
		var texture = commands [ 0 ] [ 0 ]
		var expected_path : String = ShenjiangSuitVariants . ATLAS_ROOT + str ( ShenjiangSuitVariants . icon_graphic ( vi ) ) + ".png"
		if texture == null or not texture is Texture2D or texture . resource_path != expected_path : icon_ok = false
		if icons . timeline_event_data [ slot ] . is_empty ( ) : icon_ok = false
		var part : Array = icons . parts [ int ( icons . part_offsets [ frame ] ) ]
		var packed := int ( part [ 0 ] )
		var handle := int ( icons . module_handles [ ( packed >> 18 ) & 1023 ] )
		if int ( handle >> 16 ) != ShenjiangSuitVariants . icon_graphic ( vi ) : icon_ok = false
		var want_module := int ( module_by_skin [ int ( ShenjiangSuitVariants . VARIANTS [ vi ] . skin ) ] )
		if ( handle & 65535 ) != want_module : icon_ok = false
	check ( "变体武器图标帧解析到 6001..6018 对应原版武器裁切区" , icon_ok )

	# 5. 动画22：皮肤 7..24 部位组1（武器）→ 5001+vi*5.png，且可从真实帧命令取到
	var hero : Dictionary = lib . animation ( 22 )
	var skin_ok := true
	var weapon_frame := - 1
	for frame in int ( hero . frame_count ) :
		var start := int ( hero . part_offsets [ frame ] )
		for index in range ( start , start + int ( hero . part_counts [ frame ] ) ) :
			var packed := int ( hero . parts [ index ] [ 0 ] )
			var handle := int ( hero . module_handles [ ( packed >> 18 ) & 1023 ] )
			if int ( handle >> 16 ) == 1 and weapon_frame < 0 :
				weapon_frame = frame
	for vi in 18 :
		var skin : int = ShenjiangSuitVariants . variant_skin ( vi )
		if int ( hero . skin_maps [ 1 ] [ skin - 1 ] ) != ShenjiangSuitVariants . part_graphic ( vi , 1 ) : skin_ok = false
		var path : String = ShenjiangSuitVariants . ATLAS_ROOT + str ( ShenjiangSuitVariants . part_graphic ( vi , 1 ) ) + ".png"
		if not ResourceLoader . exists ( path , "Texture2D" ) : skin_ok = false
		if int ( lib . variant_graphic_source . get ( ShenjiangSuitVariants . part_graphic ( vi , 1 ) , - 1 ) ) != int ( hero . skin_maps [ 1 ] [ int ( ShenjiangSuitVariants . VARIANTS [ vi ] . skin ) - 1 ] ) : skin_ok = false
	check ( "动画22 皮肤 7..24 武器组映射 + 18 张武器贴图可加载" , skin_ok and weapon_frame >= 0 , "frame=%d" % weapon_frame )
	var body_ok := weapon_frame >= 0
	if weapon_frame >= 0 :
		for vi in 18 :
			var skin : int = ShenjiangSuitVariants . variant_skin ( vi )
			var expected : String = ShenjiangSuitVariants . ATLAS_ROOT + str ( ShenjiangSuitVariants . part_graphic ( vi , 1 ) ) + ".png"
			var hit := false
			for command in lib . frame_commands ( 22 , weapon_frame , false , { 1 : skin } ) :
				var texture = command [ 0 ]
				if texture != null and texture is Texture2D and texture . resource_path == expected : hit = true
			if not hit :
				body_ok = false
				print ( "FAIL 身上武器帧未命中变体 " , vi )
	check ( "穿戴变体皮肤后身上武器帧命中 5001+vi*5 贴图" , body_ok )

	# 6. 斗神连战两阶段掉落池：每阶段含对应变体武器四档；L=30 实际 select_good 可抽到
	var lib_pool := LegacyLibrary . new ( )
	lib_pool . load_tables ( )
	var pool_bad : Array = [ ]
	for level in [ 10 , 15 , 20 , 25 , 30 , 35 , 40 , 45 , 50 , 55 , 60 ] :
		var links : Array = LootPoolRules . monster_drop_equipment_links ( lib_pool , level )
		var in_pool : Dictionary = { }
		for link in links : in_pool [ int ( link [ 1 ] ) ] = true
		var lv_level := int ( level )
		var tier : int = ( ( lv_level + 9 ) / 10 ) * 10
		var expect_variants := 0
		for vi in 18 :
			var lv : int = int ( ShenjiangWeaponVariants . variant_of ( vi ) . level )
			var cur_ok : bool = lv > tier - 10 and lv <= tier and lv >= lv_level
			var next_ok : bool = lv > tier and lv <= tier + 10
			if cur_ok or next_ok :
				expect_variants += 1
				for q in 4 :
					if not in_pool . has ( NEW_BASE_ID + vi * 4 + q ) : pool_bad . append ( [ level , "missing" , vi , q ] )
			elif in_pool . has ( NEW_BASE_ID + vi * 4 ) :
				pool_bad . append ( [ level , "unexpected" , vi ] )
		if expect_variants < 2 : pool_bad . append ( [ level , "expect_variants" , expect_variants ] )
	check ( "每阶段（含下一阶段并集）掉落池精确包含对应变体武器四档" , pool_bad . is_empty ( ) , str ( pool_bad . slice ( 0 , 6 ) ) )
	var stage30 := { "id" : 1 , "kind" : BossRushRules . KIND , "mode" : 1 , "round" : 0 , "rounds" : [ [ 0 ] ] ,
		"attributes" : { "hero" : 0 , "level" : 30 , "equipment" : [ ] , "equipped" : { } , "souls" : { } , "active_soul" : - 1 } }
	var pool30 : Dictionary = BossRushRules . loot_pool ( lib_pool , stage30 , 413 , - 1 , 0 )
	var rng := RandomNumberGenerator . new ( )
	rng . seed = 20270102
	var drawn_new := { }
	for _i in 1500 :
		var item : Dictionary = BossRushRules . select_good ( lib_pool , stage30 , pool30 , 0 , false , rng , { } )
		if item . is_empty ( ) or int ( item . table ) != 2 : continue
		var rid := int ( item . item )
		if rid >= NEW_BASE_ID and rid < BASELINE : drawn_new [ rid ] = true
	check ( "L30 斗神连战 select_good 实际可抽到变体武器" , drawn_new . size ( ) > 0 , "n=%d" % drawn_new . size ( ) )

	# 7. 60 级一轮：模板 2704、cycle1 跳过 lv5 撞 65（4 行）→ 2604；cycle2 起 2704；新武器生成行沿用皮肤/图标
	check ( "baseline_size=2816" , EquipmentLevelRules . baseline_size ( lib ) == BASELINE )
	EquipmentLevelRules . ensure_for_cycle ( lib , 1 )
	check ( "cycle1 生成 2604 行" , lib . tables [ 2 ] . rows . size ( ) == BASELINE + 2604 , str ( lib . tables [ 2 ] . rows . size ( ) ) )
	check ( "lv5 变体武器 cycle1 同原版撞静态65跳过" , EquipmentLevelRules . generated_id_for ( lib , 2744 , 1 ) == - 1 )
	var gen_v1_c1 : int = EquipmentLevelRules . generated_id_for ( lib , 2748 , 1 )
	check ( "lv10 变体武器 cycle1 生成存在" , gen_v1_c1 >= 0 , str ( gen_v1_c1 ) )
	if gen_v1_c1 >= 0 :
		var gr : Dictionary = lib . row ( 2 , gen_v1_c1 )
		check ( "生成行 70 级沿用名称/皮肤/图标/属性" , int ( gr . values [ 5 ] ) == 70 and str ( gr . values [ 0 ] ) == "月魄霜凤枪"
			and int ( gr . values [ 10 ] ) == 8 and int ( gr . values [ 7 ] [ 1 ] ) == 188 and int ( gr . values [ 2 ] ) == 4
			and int ( gr . get ( "level_rule_source" , - 1 ) ) == 2748 and int ( gr . get ( "level_rule_cycle" , - 1 ) ) == 1 )
	EquipmentLevelRules . ensure_for_cycle ( lib , 2 )
	check ( "cycle2 生成 2704 行（总 8124）" , lib . tables [ 2 ] . rows . size ( ) == BASELINE + 2604 + 2704 , str ( lib . tables [ 2 ] . rows . size ( ) ) )
	var gen_2744_c2 : int = EquipmentLevelRules . generated_id_for ( lib , 2744 , 2 )
	var gen_2815_c2 : int = EquipmentLevelRules . generated_id_for ( lib , 2815 , 2 )
	check ( "变体武器 cycle2 生成行存在（源 2744 / 2815）" , gen_2744_c2 >= 0 and gen_2815_c2 >= 0 )
	if gen_2744_c2 >= 0 :
		var r2 : Dictionary = lib . row ( 2 , gen_2744_c2 )
		check ( "cycle2 紫霄丹凤枪 125 级 沿用皮肤 7 图标 187" , int ( r2 . values [ 5 ] ) == 125 and str ( r2 . values [ 0 ] ) == "紫霄丹凤枪"
			and int ( r2 . values [ 10 ] ) == 7 and int ( r2 . values [ 7 ] [ 1 ] ) == 187 and int ( r2 . values [ 2 ] ) == 4
			and int ( r2 . get ( "level_rule_source" , - 1 ) ) == 2744 and int ( r2 . get ( "level_rule_cycle" , - 1 ) ) == 2 )
	if gen_2815_c2 >= 0 :
		var r2b : Dictionary = lib . row ( 2 , gen_2815_c2 )
		check ( "cycle2 红·玄铁虎符枪 180 级 沿用皮肤 24 图标 204" , int ( r2b . values [ 5 ] ) == 180 and str ( r2b . values [ 0 ] ) == "红·玄铁虎符枪"
			and int ( r2b . values [ 10 ] ) == 24 and int ( r2b . values [ 7 ] [ 1 ] ) == 204 and int ( r2b . values [ 2 ] ) == 7 )
	# L=130 斗神连战池含 60 级轮生成的新变体武器（cycle2 区段）
	var links130 : Array = LootPoolRules . monster_drop_equipment_links ( lib , 130 )
	var gen_variant_hits := 0
	for link in links130 :
		var gr2 : Dictionary = lib . row ( 2 , int ( link [ 1 ] ) )
		if gr2 . has ( "level_rule_source" ) and int ( gr2 . level_rule_source ) >= NEW_BASE_ID and int ( gr2 . level_rule_source ) < BASELINE and int ( gr2 . values [ 10 ] ) >= 7 :
			gen_variant_hits += 1
	check ( "L130 池含 60 级轮生成的新变体武器" , gen_variant_hits > 0 , "hits=%d" % gen_variant_hits )

	# 8. 缓存清空后重读仍一致
	lib . release_scene_cache ( )
	var icons_again : Dictionary = lib . animation ( 27 )
	check ( "缓存清空后动画27仍为 205 action" , icons_again . action_lengths . size ( ) == 205 , str ( icons_again . action_lengths . size ( ) ) )
	var again_frame := int ( icons_again . timeline [ int ( icons_again . action_offsets [ 204 ] ) / 2 ] [ 1 ] )
	var again_commands : Array = lib . frame_commands ( 27 , again_frame )
	check ( "缓存清空后 action204 仍解析到 6018.png" , again_commands . size ( ) == 1 and again_commands [ 0 ] [ 0 ] != null
		and again_commands [ 0 ] [ 0 ] . resource_path == ShenjiangSuitVariants . ATLAS_ROOT + "6018.png" )
	check ( "缓存清空后表2 行数/末行不变" , lib . tables [ 2 ] . rows . size ( ) == 8124 and str ( lib . tables [ 2 ] . rows [ 2744 ] . values [ 0 ] ) == "紫霄丹凤枪" )

	print ( "SHENJIANG_WEAPON_VARIANTS passed=" , passed , " failed=" , failed )
	quit ( 1 if failed > 0 else 0 )
