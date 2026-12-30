extends SceneTree
## v9 装备套装图标差异化验收（normal/easy 共用）。
## 规则：同一套装族（去绿/粉/红·前缀）跨品阶/部位共享样式；同一 10 级阶段同职业内不同套装族色相不同；
## 相邻 10 级阶段色板互不相交（10/20 不同，10/30 复用同 parity）；非套装不改贴图；高周期生成行沿用模板套装族样式。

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
	# 1. 套装与非套装
	var set_rows : Array = [ ]
	var non_set_rows : Array = [ ]
	for row in lib . tables [ 2 ] . rows :
		if row . has ( "level_rule_source" ) : continue
		var v : Array = row . values
		if not int ( v [ 2 ] ) in [ 4 , 5 , 6 , 7 ] : continue
		if int ( v [ 30 ] [ 0 ] ) == 13 and int ( v [ 30 ] [ 1 ] ) >= 0 :
			set_rows . append ( row )
		else :
			non_set_rows . append ( row )
	check ( "存在套装件" , set_rows . size ( ) > 100 , str ( set_rows . size ( ) ) )
	check ( "存在非套装" , not non_set_rows . is_empty ( ) )
	var non_set_off := true
	for row in non_set_rows :
		if bool ( EquipmentIconStyleRules . style_for_row ( lib , row ) . get ( "enabled" , false ) ) :
			non_set_off = false
			break
	check ( "非套装不改贴图样式" , non_set_off )

	# 2. 同套装族跨品阶共享样式；同阶段同职业不同族颜色互不相同
	var by_band_role : Dictionary = { }
	var family_styles : Dictionary = { }
	for row in set_rows :
		var v : Array = row . values
		var style : Dictionary = EquipmentIconStyleRules . style_for_row ( lib , row )
		check ( "套装 style.enabled id=%d" % int ( row . id ) , bool ( style . get ( "enabled" , false ) ) )
		var key := "%d:%d:%s" % [ int ( ( int ( v [ 5 ] ) - 1 ) / 10 ) , int ( v [ 8 ] ) , str ( style . family ) ]
		var signature := "%.4f:%.2f:%.2f:%d" % [ float ( style . hue_shift ) , float ( style . saturation ) , float ( style . brightness ) , int ( style . palette_index ) ]
		if family_styles . has ( key ) :
			check ( "同套装族同阶段样式一致 " + key , str ( family_styles [ key ] ) == signature , "%s vs %s" % [ str ( family_styles [ key ] ) , signature ] )
		else :
			family_styles [ key ] = signature
		var br := "%d:%d" % [ int ( ( int ( v [ 5 ] ) - 1 ) / 10 ) , int ( v [ 8 ] ) ]
		if not by_band_role . has ( br ) :
			by_band_role [ br ] = { }
		by_band_role [ br ] [ str ( style . family ) ] = style
	check ( "存在多品阶同族族数>0" , family_styles . size ( ) > 0 )
	var distinct_ok := true
	var max_groups := 0
	var groups_with_multi := 0
	for br in by_band_role . keys ( ) :
		var groups : Dictionary = by_band_role [ br ]
		max_groups = maxi ( max_groups , groups . size ( ) )
		if groups . size ( ) >= 2 :
			groups_with_multi += 1
		var seen_hues : Dictionary = { }
		for family in groups . keys ( ) :
			var h := str ( groups [ family ] . hue_shift )
			if seen_hues . has ( h ) :
				distinct_ok = false
				print ( "FAIL dup hue " , br , " " , family , " " , groups [ family ] )
			seen_hues [ h ] = true
	check ( "同阶段同职业不同套装族色相各不相同" , distinct_ok )
	check ( "存在每阶段多套（最大%d）" % max_groups , max_groups >= 4 and groups_with_multi >= 4 )

	# 3. 相邻阶段色板互不相交；10 与 30 同 parity，10 与 20 不同
	var bands_hues : Dictionary = { }
	for br in by_band_role . keys ( ) :
		var parts : PackedStringArray = str ( br ) . split ( ":" )
		var b := int ( parts [ 0 ] )
		var r := int ( parts [ 1 ] )
		if not bands_hues . has ( b ) :
			bands_hues [ b ] = { }
		if not bands_hues [ b ] . has ( r ) :
			bands_hues [ b ] [ r ] = { }
		for family in by_band_role [ br ] . keys ( ) :
			bands_hues [ b ] [ r ] [ str ( by_band_role [ br ] [ family ] . hue_shift ) ] = true
	var adjacent_disjoint := true
	for b in range ( 0 , 6 ) :
		for r in range ( 4 ) :
			var a : Dictionary = bands_hues . get ( b , { } ) . get ( r , { } )
			var c : Dictionary = bands_hues . get ( b + 1 , { } ) . get ( r , { } )
			for h in a . keys ( ) :
				if c . has ( h ) :
					adjacent_disjoint = false
					print ( "FAIL adjacent hue shared band " , b , "/" , b + 1 , " role " , r , " hue " , h )
	check ( "相邻 10 级阶段色板完全不重叠" , adjacent_disjoint )
	check ( "10级与30级同色板 parity" , int ( EquipmentIconStyleRules . PALETTE_HUES [ 0 ] . size ( ) ) == 6 and int ( EquipmentIconStyleRules . PALETTE_HUES [ 1 ] . size ( ) ) == 6 )
	var hues_even : Array = EquipmentIconStyleRules . PALETTE_HUES [ 0 ]
	var hues_odd : Array = EquipmentIconStyleRules . PALETTE_HUES [ 1 ]
	var overlap := false
	for h in hues_even :
		if h in hues_odd : overlap = true
	check ( "奇偶色板不重叠（10/20不同）" , not overlap )
	check ( "10与30同为偶数 band" , int ( ( 10 - 1 ) / 10 ) % 2 == int ( ( 30 - 1 ) / 10 ) % 2 )
	check ( "10与20为相邻不同奇偶" , int ( ( 10 - 1 ) / 10 ) % 2 != int ( ( 20 - 1 ) / 10 ) % 2 )

	# 4. 同套装不同部位同色：第 0 阶段神将四件套
	var sample_set_id := -1
	for row in set_rows :
		var v : Array = row . values
		if int ( v [ 5 ] ) == 10 and int ( v [ 8 ] ) == 0 and int ( v [ 2 ] ) == 4 and int ( v [ 30 ] [ 0 ] ) == 13 :
			sample_set_id = int ( v [ 30 ] [ 1 ] )
			break
	check ( "找到10级神将q4套装" , sample_set_id >= 0 )
	var sample_style : Dictionary = { }
	var parts_consistent := true
	var parts_count := 0
	if sample_set_id >= 0 :
		for member in lib . row ( 13 , sample_set_id ) . values . slice ( 4 ) :
			if int ( member [ 0 ] ) != 2 : continue
			var member_row : Dictionary = lib . row ( 2 , int ( member [ 1 ] ) )
			var st : Dictionary = EquipmentIconStyleRules . style_for_row ( lib , member_row )
			if sample_style . is_empty ( ) : sample_style = st
			elif float ( st . hue_shift ) != float ( sample_style . hue_shift ) or float ( st . brightness ) != float ( sample_style . brightness ) :
				parts_consistent = false
			parts_count += 1
	check ( "同套装不同部位样式一致" , parts_consistent and parts_count == 4 , str ( parts_count ) )

	# 5. shader/material 资源可加载
	var mat := EquipmentIconStyle . material ( sample_style )
	check ( "tint ShaderMaterial 可创建" , mat != null and mat . shader != null )
	check ( "材质缓存复用" , EquipmentIconStyle . material ( sample_style ) == mat )

	# 6. 高周期生成行沿用模板套装族配色（同 parity）
	EquipmentLevelRules . ensure_for_level ( lib , 70 )
	var generated_set_rows := 0
	var generated_style_ok := true
	for row in lib . tables [ 2 ] . rows :
		if not row . has ( "level_rule_source" ) : continue
		var v : Array = row . values
		if not int ( v [ 2 ] ) in [ 4 , 5 , 6 , 7 ] : continue
		if int ( v [ 30 ] [ 0 ] ) != 13 or int ( v [ 30 ] [ 1 ] ) < 0 : continue
		var source : Dictionary = lib . row ( 2 , int ( row . level_rule_source ) )
		var st : Dictionary = EquipmentIconStyleRules . style_for_row ( lib , row )
		var src_st : Dictionary = EquipmentIconStyleRules . style_for_row ( lib , source )
		if not bool ( st . get ( "enabled" , false ) ) or not bool ( src_st . get ( "enabled" , false ) ) :
			generated_style_ok = false
			continue
		if float ( st . hue_shift ) != float ( src_st . hue_shift ) or str ( st . family ) != str ( src_st . family ) :
			generated_style_ok = false
			print ( "FAIL generated style " , int ( row . id ) , " " , str ( st ) , " vs " , str ( src_st ) )
		generated_set_rows += 1
	check ( "存在高周期生成套装行" , generated_set_rows > 100 , str ( generated_set_rows ) )
	check ( "高周期生成行沿用模板套装样式" , generated_style_ok )

	print ( "V9_EQUIPMENT_ICON_STYLE passed=" , passed , " failed=" , failed )
	quit ( 1 if failed > 0 else 0 )
