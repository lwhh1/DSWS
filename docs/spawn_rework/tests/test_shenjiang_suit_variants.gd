extends SceneTree
## 神将套装拓展贴图验收（normal/easy 共用）。
## 规则：斗神连战每个 10 级阶段 4~6 个套装用不重复的整套贴图；相邻两阶段贴图不重叠（含 51-60 与 1-10 循环相邻）；
## 24 套贴图（6 原版 + 18 变体）全部用上；套装名/属性/效果不改，只换身上贴图（values[10]）与图标（values[7]）。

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
	var sets : Array = lib . tables [ 13 ] . rows
	var families : Dictionary = { }
	for set_id in sets . size ( ) :
		families [ set_id ] = ShenjiangSuitVariants . family_name ( str ( sets [ set_id ] . values [ 0 ] ) )
	var family_rows : Dictionary = { }
	for row in rows :
		var values : Array = row . values
		var link : Array = values [ 30 ]
		if int ( link [ 0 ] ) != 13 or int ( link [ 1 ] ) < 0 : continue
		var family : String = families . get ( int ( link [ 1 ] ) , "" )
		if not family_rows . has ( family ) : family_rows [ family ] = [ ]
		family_rows [ family ] . append ( row )

	# 1. 表：27 个神将套装族全部存在
	var textures : Dictionary = ShenjiangSuitVariants . SUIT_TEXTURES
	check ( "分配表覆盖 27 个套装族" , textures . size ( ) == 27 , str ( textures . size ( ) ) )
	for family in textures . keys ( ) :
		check ( "套装族存在 " + family , family_rows . has ( family ) and not family_rows [ family ] . is_empty ( ) )

	# 2. 每行皮肤号与图标：变体行 = 变体皮肤号 + 新图标 action；原版行保持原皮肤号与原图标 action
	var orig_actions : Dictionary = ShenjiangSuitVariants . _original_icon_actions
	check ( "读到 24 个原版图标 action" , orig_actions . size ( ) == 24 , str ( orig_actions . size ( ) ) )
	var patched_rows := 0
	var original_rows := 0
	var ok_rows := true
	var ok_original := true
	for family in textures . keys ( ) :
		if not family_rows . has ( family ) : continue
		var code : String = textures [ family ]
		var variant := ShenjiangSuitVariants . variant_index ( code )
		var filtered : bool = ShenjiangSuitVariants . FAMILY_SKIN_FILTER . has ( family )
		for row in family_rows [ family ] :
			var values : Array = row . values
			var group := int ( values [ 9 ] )
			var skin := int ( values [ 10 ] )
			var seq := int ( values [ 7 ] [ 1 ] )
			var icon_table := int ( values [ 7 ] [ 0 ] )
			if code . ends_with ( "O" ) :
				var orig_skin := code . substr ( 0 , 1 ) . to_int ( )
				original_rows += 1
				if skin != orig_skin or seq != int ( orig_actions [ "%d:%d" % [ orig_skin , group ] ] ) or icon_table != 27 :
					ok_original = false
					print ( "FAIL 原版行被改 " , family , " " , str ( values [ 7 ] ) , " skin=" , skin )
				continue
			if filtered and skin != ShenjiangSuitVariants . variant_skin ( variant ) :
				original_rows += 1
				if skin != 5 or seq < 75 or seq > 79 or icon_table != 27 :
					ok_original = false
					print ( "FAIL 蜘蛛侠保留行被改 " , str ( values [ 7 ] ) , " skin=" , skin )
				continue
			patched_rows += 1
			if skin != ShenjiangSuitVariants . variant_skin ( variant ) :
				ok_rows = false
				print ( "FAIL 皮肤号 " , family , " skin=" , skin )
			if icon_table != 27 or seq != ShenjiangSuitVariants . icon_action ( variant , group ) :
				ok_rows = false
				print ( "FAIL 图标序号 " , family , " " , str ( values [ 7 ] ) )
	check ( "原版贴图套装（6 族 + 蜘蛛侠极光惊鸿）未被改动（%d 行）" % original_rows , ok_original and original_rows > 80 )
	check ( "变体行全部指向变体皮肤号与新图标 action（%d 行）" % patched_rows , ok_rows and patched_rows >= 250 )

	# 3. 同族各品阶同贴图：同一套装族内所有行皮肤号一致
	var family_skin_consistent := true
	for family in textures . keys ( ) :
		if not family_rows . has ( family ) : continue
		var seen := { }
		for row in family_rows [ family ] :
			seen [ int ( row . values [ 10 ] ) ] = true
		var allowed := 1 if ShenjiangSuitVariants . FAMILY_SKIN_FILTER . has ( family ) else 0
		if seen . size ( ) > 1 + allowed :
			family_skin_consistent = false
			print ( "FAIL 族内皮肤号不一致 " , family , " " , str ( seen . keys ( ) ) )
	check ( "同套装族跨品阶同贴图" , family_skin_consistent )

	# 4. 阶段约束：按套装族最高成员等级定 band，阶段内不重复、相邻阶段（含 5↔0）不重叠、24 张全用
	var family_band : Dictionary = { }
	for family in textures . keys ( ) :
		var top := 0
		for row in family_rows . get ( family , [ ] ) :
			top = maxi ( top , int ( row . values [ 5 ] ) )
		family_band [ family ] = int ( ( top - 1 ) % 60 ) / 10
	var band_codes : Dictionary = { }
	for b in 6 : band_codes [ b ] = { }
	for family in textures . keys ( ) :
		band_codes [ int ( family_band [ family ] ) ] [ family ] = textures [ family ]
	var within_ok := true
	var sizes : Array = [ ]
	for b in 6 :
		var codes : Dictionary = { }
		for family in band_codes [ b ] . keys ( ) :
			codes [ band_codes [ b ] [ family ] ] = true
		sizes . append ( band_codes [ b ] . size ( ) )
		if codes . size ( ) != band_codes [ b ] . size ( ) :
			within_ok = false
			print ( "FAIL 阶段内重复 band=" , b , " " , str ( band_codes [ b ] ) )
	check ( "各阶段套装数 4~6（%s）" % str ( sizes ) , sizes == [ 4 , 4 , 5 , 4 , 4 , 6 ] )
	check ( "阶段内贴图不重复" , within_ok )
	var adjacent_ok := true
	for b in 6 :
		var a : Dictionary = band_codes [ b ]
		var c : Dictionary = band_codes [ ( b + 1 ) % 6 ]
		for family in a . keys ( ) :
			for other in c . keys ( ) :
				if a [ family ] == c [ other ] :
					adjacent_ok = false
					print ( "FAIL 相邻阶段撞贴图 " , b , "/" , ( b + 1 ) % 6 , " " , a [ family ] , " " , family , " & " , other )
	check ( "相邻阶段贴图不重叠（含 51-60 与 1-10）" , adjacent_ok )
	var used : Dictionary = { }
	for family in textures . keys ( ) : used [ textures [ family ] ] = int ( used . get ( textures [ family ] , 0 ) ) + 1
	check ( "24 套贴图全部用上" , used . size ( ) == 24 , str ( used . size ( ) ) )
	var reused : Array = [ ]
	for code in used . keys ( ) :
		if int ( used [ code ] ) > 1 : reused . append ( code )
	reused . sort ( )
	check ( "复用仅 3 处（%s）" % str ( reused ) , reused == [ "3A" , "5B" , "5C" ] )

	# 5. 动画 22：skin_maps 扩到 24 皮肤，虚拟图号映射回原版图号
	var hero : Dictionary = lib . animation ( 22 )
	var hero_ok := true
	for group in ShenjiangSuitVariants . SUIT_GROUPS :
		if hero . skin_maps [ group ] . size ( ) != 6 + ShenjiangSuitVariants . VARIANTS . size ( ) : hero_ok = false
	for variant in ShenjiangSuitVariants . VARIANTS . size ( ) :
		var skin := int ( ShenjiangSuitVariants . VARIANTS [ variant ] . skin )
		for group in ShenjiangSuitVariants . SUIT_GROUPS :
			var virtual := ShenjiangSuitVariants . part_graphic ( variant , group )
			var source := int ( hero . skin_maps [ group ] [ skin - 1 ] )
			if int ( hero . skin_maps [ group ] [ ShenjiangSuitVariants . variant_skin ( variant ) - 1 ] ) != virtual : hero_ok = false
			if int ( lib . variant_graphic_source . get ( virtual , - 1 ) ) != source : hero_ok = false
	check ( "动画22 skin_maps 24 皮肤 + 虚拟图号映射" , hero_ok )

	# 6. 动画 27：每个变体 4 个套装图标 action + 1 个武器图标 action（187..204），可正常解析到变体贴图
	var icons : Dictionary = lib . animation ( 27 )
	check ( "动画27 action 数 = 115 + 18×5" , icons . action_lengths . size ( ) == ShenjiangSuitVariants . WEAPON_ICON_ACTION_BASE + ShenjiangSuitVariants . VARIANTS . size ( ) , str ( icons . action_lengths . size ( ) ) )
	var icon_ok := true
	var sample_frame := - 1
	for variant in ShenjiangSuitVariants . VARIANTS . size ( ) :
		for group in ShenjiangSuitVariants . ICON_GROUPS :
			var action := ShenjiangSuitVariants . icon_action ( variant , group )
			var slot := int ( icons . action_offsets [ action ] ) / 2
			var frame := int ( icons . timeline [ slot ] [ 1 ] )
			var commands : Array = lib . frame_commands ( 27 , frame )
			if commands . size ( ) != 1 : icon_ok = false ; continue
			var command : Array = commands [ 0 ]
			var texture = command [ 0 ]
			if texture == null or not texture is Texture2D :
				icon_ok = false
				continue
			var expected := ShenjiangSuitVariants . ATLAS_ROOT + str ( ShenjiangSuitVariants . icon_graphic ( variant ) ) + ".png"
			if texture . resource_path != expected : icon_ok = false
			if icons . timeline_event_data [ slot ] . is_empty ( ) or not icons . timeline_event_data [ slot ] . has ( "flags" ) : icon_ok = false
			if group == 2 and variant == 0 : sample_frame = frame
	check ( "变体图标帧全部解析到变体 158 贴图" , icon_ok )
	check ( "变体图标帧可读取事件数据" , sample_frame > 0 )

	# 7. 身上贴图：按穿戴外观取帧命令，应命中变体部位贴图
	var body_ok := true
	var body_checked := 0
	var body_record : Dictionary = lib . animation ( 22 )
	for family in textures . keys ( ) :
		if not family_rows . has ( family ) : continue
		var code : String = textures [ family ]
		var variant := ShenjiangSuitVariants . variant_index ( code )
		if variant < 0 : continue
		var row : Dictionary = { }
		for candidate in family_rows [ family ] :
			if int ( candidate . values [ 10 ] ) == ShenjiangSuitVariants . variant_skin ( variant ) :
				row = candidate
				break
		if row . is_empty ( ) :
			body_ok = false
			print ( "FAIL 找不到变体行 " , family , " " , code )
			continue
		var group := int ( row . values [ 9 ] )
		var skins : Dictionary = { group : int ( row . values [ 10 ] ) }
		var frame := _first_frame_with_group ( body_record , group )
		if frame < 0 : body_ok = false ; continue
		var expected := ShenjiangSuitVariants . ATLAS_ROOT + str ( ShenjiangSuitVariants . part_graphic ( variant , group ) ) + ".png"
		var hit := false
		for command in lib . frame_commands ( 22 , frame , false , skins ) :
			var texture = command [ 0 ]
			if texture != null and texture is Texture2D and texture . resource_path == expected : hit = true
		if not hit :
			body_ok = false
			print ( "FAIL 身上贴图未命中变体 " , family , " " , code , " frame=" , frame )
		body_checked += 1
	check ( "身上贴图命中变体部位贴图（%d 族）" % body_checked , body_ok and body_checked >= 20 )

	# 8. 原版皮肤路径不受影响：原版套装族穿戴仍命中原版图集
	var orig_ok := true
	for family in textures . keys ( ) :
		if not textures [ family ] . ends_with ( "O" ) : continue
		if not family_rows . has ( family ) : continue
		var row : Dictionary = family_rows [ family ] [ 0 ]
		var group := int ( row . values [ 9 ] )
		var frame := _first_frame_with_group ( body_record , group )
		var hit := false
		for command in lib . frame_commands ( 22 , frame , false , { group : int ( row . values [ 10 ] ) } ) :
			var texture = command [ 0 ]
			if texture != null and texture is Texture2D and texture . resource_path == LegacySpriteArt . ROOT + str ( int ( row . values [ 10 ] ) + [ 31 , 37 , 43 , 49 , 55 ] [ group - 1 ] ) + ".png" : hit = true
		if not hit : orig_ok = false
	check ( "原版套装族仍使用原版图集" , orig_ok )

	# 9. 虚拟图号贴图文件均已导入
	var files_ok := true
	for variant in ShenjiangSuitVariants . VARIANTS . size ( ) :
		for group in ShenjiangSuitVariants . SUIT_GROUPS :
			var path := ShenjiangSuitVariants . ATLAS_ROOT + str ( ShenjiangSuitVariants . part_graphic ( variant , group ) ) + ".png"
			if not ResourceLoader . exists ( path , "Texture2D" ) : files_ok = false ; print ( "FAIL missing " , path )
		var icon_path := ShenjiangSuitVariants . ATLAS_ROOT + str ( ShenjiangSuitVariants . icon_graphic ( variant ) ) + ".png"
		if not ResourceLoader . exists ( icon_path , "Texture2D" ) : files_ok = false ; print ( "FAIL missing " , icon_path )
	check ( "108 张变体贴图可加载" , files_ok )

	# 10. 高周期生成行沿用模板的皮肤号与图标
	EquipmentLevelRules . ensure_for_level ( lib , 70 )
	var generated_ok := true
	var generated_rows := 0
	for row in lib . tables [ 2 ] . rows :
		if not row . has ( "level_rule_source" ) : continue
		var values : Array = row . values
		if int ( values [ 30 ] [ 0 ] ) != 13 or int ( values [ 30 ] [ 1 ] ) < 0 : continue
		var source : Dictionary = lib . row ( 2 , int ( row . level_rule_source ) )
		if int ( values [ 10 ] ) != int ( source . values [ 10 ] ) or int ( values [ 7 ] [ 1 ] ) != int ( source . values [ 7 ] [ 1 ] ) :
			generated_ok = false
		generated_rows += 1
	check ( "高周期生成行沿用模板贴图（%d 行）" % generated_rows , generated_ok and generated_rows > 100 )

	# 11. 缓存淘汰后重新读取动画仍带补丁
	lib . release_scene_cache ( )
	var hero_again : Dictionary = lib . animation ( 22 )
	var icons_again : Dictionary = lib . animation ( 27 )
	check ( "缓存清空后动画22仍为 24 皮肤" , hero_again . skin_maps [ 1 ] . size ( ) == 24 )
	check ( "缓存清空后动画27仍为 205 action" , icons_again . action_lengths . size ( ) == 205 , str ( icons_again . action_lengths . size ( ) ) )
	var icon_after_ok := true
	for variant in ShenjiangSuitVariants . VARIANTS . size ( ) :
		for group in ShenjiangSuitVariants . ICON_GROUPS :
			var action := ShenjiangSuitVariants . icon_action ( variant , group )
			var frame := int ( icons_again . timeline [ action ] [ 1 ] )
			var commands : Array = lib . frame_commands ( 27 , frame )
			if commands . size ( ) != 1 or commands [ 0 ] [ 0 ] == null or commands [ 0 ] [ 0 ] . resource_path != ShenjiangSuitVariants . ATLAS_ROOT + str ( ShenjiangSuitVariants . icon_graphic ( variant ) ) + ".png" :
				icon_after_ok = false
	check ( "缓存清空后图标帧仍解析到变体贴图" , icon_after_ok )

	print ( "SHENJIANG_SUIT_VARIANTS passed=" , passed , " failed=" , failed )
	quit ( 1 if failed > 0 else 0 )

func _first_frame_with_group ( record : Dictionary , group : int ) -> int :
	for frame in int ( record . frame_count ) :
		var start := int ( record . part_offsets [ frame ] )
		for index in range ( start , start + int ( record . part_counts [ frame ] ) ) :
			var packed := int ( record . parts [ index ] [ 0 ] )
			var handle := int ( record . module_handles [ ( packed >> 18 ) & 1023 ] )
			if int ( handle >> 16 ) == group : return frame
	return - 1
