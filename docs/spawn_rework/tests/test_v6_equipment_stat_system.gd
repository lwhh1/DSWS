extends SceneTree
## v6 修订（version=7）统一 1-60 装备属性系统专项验收：
## 公式 S(L)=1.08^((L-5)/5)、Q(q)=1.15^(q-2)（q2 紫=1）、upper=floor(lower*1.05)（固定列 min=max）。
## 覆盖：20 anchor 全量静态行公式、q0..q7 品质系数、主曲线 8%、同等级 q4<q5<q6<q7 上下限不交叠、
## 红20>粉25 全列/战力、红20<粉30、55 把武器裸装战力（多随机种子）、动态 >60 新斜率、
## 全部旧档迁移位置与保留字段/幂等/JSON 二次读档一致。

const StatRules = preload ( "res://domain/equipment_stat_system_rules.gd" )

var failed := 0
var passed := 0

func check ( name : String , ok : bool , extra : String = "" ) -> void :
	if ok :
		passed += 1
	else :
		failed += 1
		print ( "FAIL " , name , " " , extra )

func _stats_from_pair ( library : LegacyLibrary , role : int , slot : int , level : int , quality : int , upper : bool = false , mask_source : Dictionary = { } ) -> Dictionary :
	var anchor := StatRules . anchor_for ( library , role , slot )
	var result : Dictionary = { }
	for si in EquipmentRules . STAT_KEYS . size ( ) :
		var pair := StatRules . level_stats_for ( int ( anchor . lowers [ si ] ) , int ( anchor . uppers [ si ] ) , level , quality )
		var active := int ( anchor . lowers [ si ] ) > 0 or int ( anchor . uppers [ si ] ) > 0
		if not mask_source . is_empty ( ) :
			var v : Array = mask_source . values
			active = int ( v [ 12 + si * 2 ] ) > 0 or int ( v [ 13 + si * 2 ] ) > 0
		if not active :
			pair = Vector2i ( 0 , 0 )
		result [ EquipmentRules . STAT_KEYS [ si ] ] = pair . y if upper else pair . x
	return result

func _power_for_pair ( library : LegacyLibrary , role : int , slot : int , level : int , quality : int , upper : bool = false ) -> int :
	var stats := _stats_from_pair ( library , role , slot , level , quality , upper )
	return EquipmentRules . instance_power ( library , { "stats" : stats , "base_stats" : stats ,
		"gems" : [ -1 , -1 , -1 , -1 ] , "rare_attributes" : [ ] } )

func _make_old_item ( row : Dictionary , uid : int , old_base : Dictionary ) -> Dictionary :
	var stats : Dictionary = old_base . duplicate ( true )
	stats [ "attack" ] = int ( stats . get ( "attack" , 0 ) ) + 25
	return { "uid" : uid , "id" : int ( row . id ) , "level" : 4 , "refine" : 2 ,
		"base_stats" : old_base . duplicate ( true ) , "stats" : stats ,
		"gems" : [ 101 , 102 , -1 , -1 ] , "rare_attributes" : [ ] ,
		"strengthen_qualities" : [ 1 , 2 ] , "generation_version" : 1 , "equip_row_layout" : 3 ,
		"weapon_special_effects" : [ ] , "weapon_special_version" : 2 }

func _v5_old_base ( library : LegacyLibrary , row : Dictionary ) -> Dictionary :
	var anchor := StatRules . anchor_for ( library , int ( row . values [ 8 ] ) , int ( row . values [ 11 ] ) )
	var level := int ( row . values [ 5 ] )
	var quality := int ( row . values [ 2 ] )
	var out : Dictionary = { }
	for si in EquipmentRules . STAT_KEYS . size ( ) :
		var alo := int ( anchor . lowers [ si ] )
		var ahi := int ( anchor . uppers [ si ] )
		var val := 0
		if alo > 0 or ahi > 0 :
			var scaled := float ( alo ) * StatRules . level_scale ( level ) * pow ( 1.15 , float ( quality - 4 ) )
			val = maxi ( 1 , int ( floor ( scaled + 0.5 ) ) )
		out [ EquipmentRules . STAT_KEYS [ si ] ] = val
	return out

func _init ( ) -> void :
	var lib := LegacyLibrary . new ( )
	lib . load_tables ( )
	var items : Array = lib . tables [ 2 ] . rows
	check ( "table2 baseline 2744 rows" , items . size ( ) == 2744 , "size=%d" % items . size ( ) )
	check ( "table2 system version meta=7" , int ( lib . tables [ 2 ] . get ( StatRules . VERSION_KEY , 0 ) ) == 7 )
	var anchor_map := StatRules . anchors ( lib )
	check ( "20 role x slot anchors" , anchor_map . size ( ) == 20 , "count=%d" % anchor_map . size ( ) )
	var anchor_ids_ok := true
	var expect_ids := { 0 : 4 , 1 : 134 , 2 : 69 , 3 : 199 , 4 : 264 , 10 : 329 , 11 : 459 , 12 : 394 , 13 : 524 , 14 : 589 ,
		20 : 767 , 21 : 897 , 22 : 832 , 23 : 962 , 24 : 1027 , 30 : 1147 , 31 : 1277 , 32 : 1212 , 33 : 1342 , 34 : 1407 }
	for key in expect_ids :
		if int ( anchor_map [ key ] . id ) != int ( expect_ids [ key ] ) :
			anchor_ids_ok = false
	check ( "20 anchors keep original q4/Lv5 row ids" , anchor_ids_ok )
	var qf_bad := 0
	for spec_q in [ [ 0 , 0.7561 ] , [ 1 , 0.8696 ] , [ 2 , 1.0 ] , [ 3 , 1.15 ] , [ 4 , 1.3225 ] , [ 5 , 1.5209 ] , [ 6 , 1.7490 ] , [ 7 , 2.0114 ] ] :
		if absf ( StatRules . quality_factor ( int ( spec_q [ 0 ] ) ) - float ( spec_q [ 1 ] ) ) > 0.001 :
			qf_bad += 1
	check ( "v6 quality coefficients Q(q2 purple=1, x1.15/step)" , qf_bad == 0 , "bad=%d" % qf_bad )
	var w30_expected := [ Vector2i ( 653 , 685 ) , Vector2i ( 751 , 788 ) , Vector2i ( 863 , 906 ) , Vector2i ( 993 , 1042 ) ]
	var w30_ok := true
	for i in w30_expected . size ( ) :
		var p30 := StatRules . level_stats_for ( 336 , 372 , 30 , 4 + i )
		if p30 != w30_expected [ i ] : w30_ok = false
	check ( "role0 weapon Lv30 exact matrix q4=653~685 q5=751~788 q6=863~906 q7=993~1042" , w30_ok )

	# ---------- 1. 公式 / 品质系数 / 主曲线 / 全静态行 ----------
	var formula_bad : Array = []
	var range_bad : Array = []
	var zero_mask_count := 0
	var row_count_checked := 0
	for row in items :
		var v : Array = row . values
		var lv := int ( v [ 5 ] )
		if lv < 1 or lv > 60 :
			continue
		var role := int ( v [ 8 ] )
		var slot := int ( v [ 11 ] )
		var anchor := StatRules . anchor_for ( lib , role , slot )
		if anchor . is_empty ( ) :
			formula_bad . append ( [ "no_anchor" , int ( row . id ) ] )
			continue
		row_count_checked += 1
		for si in 9 :
			var lo_col := 12 + si * 2
			var hi_col := lo_col + 1
			var alo := int ( anchor . lowers [ si ] )
			var ahi := int ( anchor . uppers [ si ] )
			var pair := StatRules . level_stats_for ( alo , ahi , lv , int ( v [ 2 ] ) )
			if alo <= 0 and ahi <= 0 :
				if int ( v [ lo_col ] ) != 0 or int ( v [ hi_col ] ) != 0 :
					formula_bad . append ( [ "anchor0" , int ( row . id ) , si ] )
			else :
				var row_active := int ( v [ lo_col ] ) > 0 or int ( v [ hi_col ] ) > 0
				if row_active :
					if int ( v [ lo_col ] ) != pair . x or int ( v [ hi_col ] ) != pair . y :
						formula_bad . append ( [ "formula" , int ( row . id ) , si , int ( v [ lo_col ] ) , int ( v [ hi_col ] ) , pair ] )
				else :
					zero_mask_count += 1
			if int ( v [ lo_col ] ) > int ( v [ hi_col ] ) or int ( v [ lo_col ] ) < 0 :
				range_bad . append ( [ int ( row . id ) , si ] )
	check ( "all Lv1-60 static rows checked" , row_count_checked == 2632 , "count=%d" % row_count_checked )
	check ( "all static rows values[12..29] match anchor S(L) Q(q) formula" , formula_bad . is_empty ( ) , str ( formula_bad . slice ( 0 , 5 ) ) )
	check ( "all static rows min<=max non-negative" , range_bad . is_empty ( ) , str ( range_bad . slice ( 0 , 5 ) ) )
	check ( "original inactive columns remain 0 (low quality weapons etc)" , zero_mask_count > 0 , "zero_pairs=%d" % zero_mask_count )
	var sample_belt := lib . row ( 2 , 199 )
	check ( "anchor r0 belt id199 row name/level unchanged and new Q(q2=1) applied" , str ( sample_belt . values [ 0 ] ) == "飞翎逸尘腰带" and int ( sample_belt . values [ 5 ] ) == 5 \
		and int ( sample_belt . values [ 12 ] ) == 136 and int ( sample_belt . values [ 13 ] ) == 136 )

	# 主曲线 Lv1/5/10/20/25/30/40/50/60 每 5 级约 ×1.08
	var curve_bad : Array = []
	var levels_check := [ 1 , 5 , 10 , 20 , 25 , 30 , 40 , 50 , 60 ]
	var anchor_a := StatRules . anchor_for ( lib , 0 , 0 )
	var weapon_atk_vals : Array = []
	for lv in levels_check :
		weapon_atk_vals . append ( StatRules . level_stats_for ( int ( anchor_a . lowers [ 3 ] ) , int ( anchor_a . uppers [ 3 ] ) , lv , 4 ) . x )
	for i in range ( 1 , weapon_atk_vals . size ( ) ) :
		var a := int ( weapon_atk_vals [ i - 1 ] )
		var b := int ( weapon_atk_vals [ i ] )
		var steps := ( int ( levels_check [ i ] ) - int ( levels_check [ i - 1 ] ) ) / 5
		var expected_ratio := StatRules . level_scale ( int ( levels_check [ i ] ) ) / StatRules . level_scale ( int ( levels_check [ i - 1 ] ) )
		var actual_ratio := float ( b ) / float ( a )
		if absf ( actual_ratio - expected_ratio ) > 0.02 :
			curve_bad . append ( [ levels_check [ i - 1 ] , levels_check [ i ] , a , b , actual_ratio , expected_ratio ] )
	check ( "main curve per 5 levels ~x1.08 (weapon atk Lv1..60)" , curve_bad . is_empty ( ) , str ( curve_bad . slice ( 0 , 3 ) ) )

	# ---------- 2. 20 anchor 同等级 q4<q5<q6<q7 上下限不交叠 + 红20 / 粉25 / 粉30 ----------
	var overlap_bad : Array = []
	var red25_bad : Array = []
	var red30_bad : Array = []
	var quality_ratio_bad : Array = []
	var matrix_lines : Array = []
	var quality_cols := [ 4 , 5 , 6 , 7 ]
	for key in anchor_map :
		var a : Dictionary = anchor_map [ key ]
		var role := int ( key ) / 10
		var slot := int ( key ) % 10
		var has_sample := false
		for si in 9 :
			var alo := int ( a . lowers [ si ] )
			var ahi := int ( a . uppers [ si ] )
			if alo <= 0 and ahi <= 0 :
				continue
			for lv in [ 1 , 5 , 10 , 15 , 20 , 25 , 30 , 40 , 50 , 60 ] :
				var prev := Vector2i ( 0 , 0 )
				for q in range ( 8 ) :
					var cur := StatRules . level_stats_for ( alo , ahi , lv , q )
					var expected_lo := int ( floor ( float ( alo ) * StatRules . level_scale ( lv ) * StatRules . quality_factor ( q ) + 0.5 ) )
					expected_lo = maxi ( 1 , expected_lo )
					if cur . x != expected_lo :
						quality_ratio_bad . append ( [ key , si , lv , q , cur . x , expected_lo ] )
					if q > 0 and not ( cur . x > prev . x and cur . y > prev . y ) :
						overlap_bad . append ( [ key , si , lv , q - 1 , prev , q , cur ] )
					if q >= 4 and q > 4 and cur . x <= prev . y :
						overlap_bad . append ( [ "overlap" , key , si , lv , q , prev , cur ] )
					prev = cur
			# 红20 > 粉25 upper；红20 < 粉30 lower
			var r20 := StatRules . level_stats_for ( alo , ahi , 20 , 7 )
			var p25 := StatRules . level_stats_for ( alo , ahi , 25 , 6 )
			var p30 := StatRules . level_stats_for ( alo , ahi , 30 , 6 )
			if not ( r20 . x > p25 . y ) :
				red25_bad . append ( [ key , si , alo , ahi , r20 , p25 ] )
			if not ( r20 . x < p30 . x ) :
				red30_bad . append ( [ key , si , alo , ahi , r20 , p30 ] )
			if not has_sample and alo != ahi :
				has_sample = true
				var q4 := StatRules . level_stats_for ( alo , ahi , 30 , 4 )
				var q5 := StatRules . level_stats_for ( alo , ahi , 30 , 5 )
				var q6 := StatRules . level_stats_for ( alo , ahi , 30 , 6 )
				var q7 := StatRules . level_stats_for ( alo , ahi , 30 , 7 )
				matrix_lines . append ( "r%d s%d pair%d anchor%d~%d L30 q4=%d~%d q5=%d~%d q6=%d~%d q7=%d~%d" % [
					role , slot , si , alo , ahi , q4 . x , q4 . y , q5 . x , q5 . y , q6 . x , q6 . y , q7 . x , q7 . y ] )
		if _power_for_pair ( lib , role , slot , 20 , 7 , false ) <= _power_for_pair ( lib , role , slot , 25 , 6 , true ) :
			red25_bad . append ( [ "power" , role , slot ] )
		if _power_for_pair ( lib , role , slot , 20 , 7 , false ) >= _power_for_pair ( lib , role , slot , 30 , 6 , false ) :
			red30_bad . append ( [ "power30" , role , slot ] )
	check ( "q0..q7 lower/upper strictly increase & q4-q7 no overlap for all 20 anchors" , overlap_bad . is_empty ( ) , str ( overlap_bad . slice ( 0 , 5 ) ) )
	check ( "all active columns red Lv20 lower > pink Lv25 upper" , red25_bad . is_empty ( ) , str ( red25_bad . slice ( 0 , 5 ) ) )
	check ( "all active columns red Lv20 lower < pink Lv30 lower" , red30_bad . is_empty ( ) , str ( red30_bad . slice ( 0 , 5 ) ) )
	check ( "quality ratios match Q(q)=1.15^(q-2) coefficients (q2 purple=1)" , quality_ratio_bad . is_empty ( ) , str ( quality_ratio_bad . slice ( 0 , 5 ) ) )
	for line in matrix_lines :
		print ( "MATRIX " + str ( line ) )

	# ---------- 3. 55 把武器全列 + 裸装战力（多随机种子） ----------
	var weapon_bad : Array = []
	var weapon_power_bad : Array = []
	var golds : Array = []
	for row in items :
		if int ( row . values [ 11 ] ) == 0 and int ( row . values [ 2 ] ) == 4 :
			golds . append ( row )
	for gold in golds :
		var gid := int ( gold . id )
		var green : Dictionary = { }
		var pink : Dictionary = { }
		var red : Dictionary = { }
		for row in items :
			if int ( row . values [ 11 ] ) != 0 : continue
			if int ( row . values [ 2 ] ) == 5 and int ( row . get ( "weapon_source_gold" , -1 ) ) == gid : green = row
			elif int ( row . values [ 2 ] ) == 6 and int ( row . get ( "weapon_source_gold" , -1 ) ) == gid : pink = row
			elif int ( row . values [ 2 ] ) == 7 and int ( row . get ( "gold_source" , -1 ) ) == gid : red = row
		if green . is_empty ( ) or pink . is_empty ( ) or red . is_empty ( ) :
			weapon_bad . append ( [ "missing" , gid ] )
			continue
		for col in range ( 12 , 30 ) :
			var vals := [ int ( gold . values [ col ] ) , int ( green . values [ col ] ) , int ( pink . values [ col ] ) , int ( red . values [ col ] ) ]
			if vals [ 0 ] == 0 and vals [ 1 ] == 0 and vals [ 2 ] == 0 and vals [ 3 ] == 0 :
				continue
			if not ( vals [ 0 ] < vals [ 1 ] and vals [ 1 ] < vals [ 2 ] and vals [ 2 ] < vals [ 3 ] ) :
				weapon_bad . append ( [ gid , col , vals ] )
		for seed_base in [ 101 , 202 , 303 , 404 , 505 ] :
			var rng := RandomNumberGenerator . new ( )
			rng . seed = seed_base + gid
			var powers : Array = [ ]
			for row in [ gold , green , pink , red ] :
				var inst := EquipmentRules . create ( lib , int ( row . id ) , 600000 + gid , rng , 1 , 0 )
				inst . rare_attributes = [ ]
				powers . append ( EquipmentRules . instance_power ( lib , inst ) )
			if not ( powers [ 0 ] < powers [ 1 ] and powers [ 1 ] < powers [ 2 ] and powers [ 2 ] < powers [ 3 ] ) :
				weapon_power_bad . append ( [ gid , seed_base , powers ] )
	check ( "55 weapons all active/nonzero columns q4<q5<q6<q7 strictly" , weapon_bad . is_empty ( ) , str ( weapon_bad . slice ( 0 , 5 ) ) )
	check ( "55 weapons bare instance_power q4<q5<q6<q7 across 5 seeds" , weapon_power_bad . is_empty ( ) , str ( weapon_power_bad . slice ( 0 , 5 ) ) )

	# ---------- 4. 新生成带版本6，读档不重 roll ----------
	var fresh_bad := 0
	for id in [ 4 , 199 , 29 , 2644 , 2645 , 1896 , 329 , 524 ] :
		var rng := RandomNumberGenerator . new ( )
		rng . seed = 777 + id
		var inst := EquipmentRules . create ( lib , id , 500000 + id , rng , 1 , 0 )
		if int ( inst . get ( StatRules . VERSION_KEY , 0 ) ) != StatRules . STAT_VERSION :
			fresh_bad += 1
		var base_before : Dictionary = inst . base_stats . duplicate ( true )
		var stats_before : Dictionary = inst . stats . duplicate ( true )
		if EquipmentLevelMigrationRules . migrate_item ( lib , inst ) or inst . base_stats != base_before or inst . stats != stats_before :
			fresh_bad += 1
	check ( "fresh create writes version7 and second read does not reroll" , fresh_bad == 0 , "bad=%d" % fresh_bad )

	# ---------- 4b. v5 旧档 version=6 -> version=7 一次性迁移 ----------
	var v6_bad : Array = [ ]
	for spec in [ [ 29 , 910001 , 0 , [ ] ] , [ 2634 , 910002 , 0 , [ ] ] , [ 2635 , 910003 , 0 , [ ] ] , [ 1896 , 910004 , 0 , [ 3 , 5 ] ] ] :
		var rid: int = int ( spec [ 0 ] )
		var uid: int = int ( spec [ 1 ] )
		var row := lib . row ( 2 , rid )
		var old_base := _v5_old_base ( lib , row )
		var item := _make_old_item ( row , uid , old_base )
		item [ StatRules . VERSION_KEY ] = 6
		item [ "weapon_special_effects" ] = spec [ 3 ] . duplicate ( )
		var rare: Array = [ ]
		for link in row . links :
			if int ( link [ 0 ] ) == 5 : rare . append ( int ( link [ 1 ] ) )
		item [ "rare_attributes" ] = rare . duplicate ( )
		var before_uid := int ( item . uid )
		if not EquipmentLevelMigrationRules . migrate_item ( lib , item ) :
			v6_bad . append ( [ "not_migrated" , rid ] )
			continue
		if int ( item . get ( StatRules . VERSION_KEY , 0 ) ) != 7 :
			v6_bad . append ( [ "version" , rid , item . get ( StatRules . VERSION_KEY , 0 ) ] )
		for si in EquipmentRules . STAT_KEYS . size ( ) :
			var key: String = EquipmentRules . STAT_KEYS [ si ]
			var b := int ( item . base_stats . get ( key , 0 ) )
			if b < int ( row . values [ 12 + si * 2 ] ) or b > int ( row . values [ 13 + si * 2 ] ) :
				v6_bad . append ( [ "range" , rid , key , b ] )
			var delta := 25 if key == "attack" else 0
			if int ( item . stats . get ( key , 0 ) ) != b + delta :
				v6_bad . append ( [ "delta" , rid , key ] )
		if int ( item . uid ) != before_uid or int ( item . level ) != 4 or int ( item . refine ) != 2 \
				or item . gems != [ 101 , 102 , -1 , -1 ] or item . rare_attributes != rare \
				or item . weapon_special_effects != spec [ 3 ] or item . strengthen_qualities != [ 1 , 2 ] :
			v6_bad . append ( [ "preserve" , rid ] )
		var b2: Dictionary = item . base_stats . duplicate ( true )
		if EquipmentLevelMigrationRules . migrate_item ( lib , item ) or item . base_stats != b2 :
			v6_bad . append ( [ "idem" , rid ] )
		var parsed_v6: Variant = JSON . parse_string ( JSON . stringify ( item ) )
		if parsed_v6 is Dictionary :
			var ri: Dictionary = parsed_v6
			if EquipmentLevelMigrationRules . migrate_item ( lib , ri ) :
				v6_bad . append ( [ "reload_migrated" , rid ] )
	check ( "v5 version6 static/q5/q6/q7 items migrate to version7 with preserved delta/fields" , v6_bad . is_empty ( ) , str ( v6_bad . slice ( 0 , 5 ) ) )

	# ---------- 5. 旧档迁移：静态 / q5-q7 武器 / 动态 / 容器 / 共享仓库 ----------
	var migrate_bad : Array = []
	var idem_bad := 0
	var reload_bad := 0
	var migrated_rows: Array = []
	for row in items :
		var v : Array = row . values
		var lv := int ( v [ 5 ] )
		var q := int ( v [ 2 ] )
		var slot := int ( v [ 11 ] )
		var target := ( lv >= 1 and lv <= 60 ) or ( slot == 0 and q in [ 5 , 6 , 7 ] )
		if not target : continue
		if slot == 0 and q in [ 4 , 0 ] and lv != 5 and lv != 30 : continue # 抽样静态 + 全部 q5-7 武器
		migrated_rows . append ( row )
	var anchor_weapon := StatRules . anchor_for ( lib , int ( lib . row ( 2 , 29 ) . values [ 8 ] ) , 0 )
	for row in migrated_rows :
		var uid := 700000 + int ( row . id )
		var old_base : Dictionary = { }
		for si in EquipmentRules . STAT_KEYS . size ( ) :
			old_base [ EquipmentRules . STAT_KEYS [ si ] ] = 10 + si
		var special : Array = [ ]
		if int ( row . values [ 11 ] ) == 0 :
			special = [ 1 , 2 ]
		var item := _make_old_item ( row , uid , old_base )
		if int ( row . id ) % 3 == 0 :
			item [ StatRules . VERSION_KEY ] = 6
		item [ "weapon_special_effects" ] = special . duplicate ( )
		var rare : Array = [ ]
		for link in row . links :
			if int ( link [ 0 ] ) == 5 : rare . append ( int ( link [ 1 ] ) )
		item [ "rare_attributes" ] = rare . duplicate ( )
		var changed := EquipmentLevelMigrationRules . migrate_item ( lib , item )
		if not changed or int ( item . get ( StatRules . VERSION_KEY , 0 ) ) != 7 :
			migrate_bad . append ( [ "flag" , int ( row . id ) ] )
			continue
		if int ( item . uid ) != uid or int ( item . level ) != 4 or int ( item . refine ) != 2 \
				or item . gems != [ 101 , 102 , -1 , -1 ] or item . rare_attributes != rare \
				or item . strengthen_qualities != [ 1 , 2 ] or item . weapon_special_effects != special :
			migrate_bad . append ( [ "preserve" , int ( row . id ) ] )
		for si in EquipmentRules . STAT_KEYS . size ( ) :
			var key : String = EquipmentRules . STAT_KEYS [ si ]
			var b := int ( item . base_stats . get ( key , 0 ) )
			if b < int ( row . values [ 12 + si * 2 ] ) or b > int ( row . values [ 13 + si * 2 ] ) :
				migrate_bad . append ( [ "range" , int ( row . id ) , key , b ] )
			var delta := 25 if key == "attack" else 0
			if int ( item . stats . get ( key , 0 ) ) != b + delta :
				migrate_bad . append ( [ "delta" , int ( row . id ) , key ] )
		var base_after : Dictionary = item . base_stats . duplicate ( true )
		var stats_after : Dictionary = item . stats . duplicate ( true )
		if EquipmentLevelMigrationRules . migrate_item ( lib , item ) or item . base_stats != base_after or item . stats != stats_after :
			idem_bad += 1
		var parsed : Variant = JSON . parse_string ( JSON . stringify ( item ) )
		if not parsed is Dictionary :
			reload_bad += 1
			continue
		var reload_item: Dictionary = parsed
		if EquipmentLevelMigrationRules . migrate_item ( lib , reload_item ) :
			reload_bad += 1
		for key in EquipmentRules . STAT_KEYS :
			if int ( round ( float ( reload_item . base_stats . get ( key , 0 ) ) ) ) != int ( base_after . get ( key , 0 ) ) \
					or int ( round ( float ( reload_item . stats . get ( key , 0 ) ) ) ) != int ( stats_after . get ( key , 0 ) ) :
				reload_bad += 1
				break
	check ( "migration targets sampled static + all 165 q5-q7 weapons" , migrated_rows . size ( ) >= 165 , "rows=%d" % migrated_rows . size ( ) )
	check ( "migration rerolls new range, preserves delta/uid/level/refine/gems/rare/strengthen/special" , migrate_bad . is_empty ( ) , str ( migrate_bad . slice ( 0 , 5 ) ) )
	check ( "migration idempotent" , idem_bad == 0 , "bad=%d" % idem_bad )
	check ( "JSON save roundtrip reload consistent" , reload_bad == 0 , "bad=%d" % reload_bad )

	# 动态高周期装迁移
	EquipmentLevelRules . ensure_for_cycle ( lib , 2 )
	var dyn_rows : Array = [ ]
	for row in items :
		if EquipmentLevelRules . row_cycle ( lib , int ( row . id ) ) > 0 and int ( row . values [ 11 ] ) == 0 and int ( row . values [ 2 ] ) == 5 :
			dyn_rows . append ( row )
			break
	check ( "dynamic high-cycle row exists for migration" , dyn_rows . size ( ) == 1 )
	if dyn_rows . size ( ) == 1 :
		var dyn_row : Dictionary = dyn_rows [ 0 ]
		var dyn_old : Dictionary = { }
		for si in EquipmentRules . STAT_KEYS . size ( ) :
			dyn_old [ EquipmentRules . STAT_KEYS [ si ] ] = 10
		var dyn_item := _make_old_item ( dyn_row , 888888 , dyn_old )
		dyn_item [ StatRules . VERSION_KEY ] = 6
		var dyn_changed := EquipmentLevelMigrationRules . migrate_item ( lib , dyn_item )
		var dyn_ok := dyn_changed and int ( dyn_item . get ( StatRules . VERSION_KEY , 0 ) ) == 7
		for si in EquipmentRules . STAT_KEYS . size ( ) :
			var b := int ( dyn_item . base_stats . get ( EquipmentRules . STAT_KEYS [ si ] , 0 ) )
			if b < int ( dyn_row . values [ 12 + si * 2 ] ) or b > int ( dyn_row . values [ 13 + si * 2 ] ) :
				dyn_ok = false
		check ( "dynamic high-cycle item migrated to new range & version7" , dyn_ok )

	# 五容器 + 共享仓库
	var static_row : Dictionary = lib . row ( 2 , 199 )
	var make_old := func ( uid : int ) -> Dictionary :
		var base : Dictionary = { }
		for si in EquipmentRules . STAT_KEYS . size ( ) :
			base [ EquipmentRules . STAT_KEYS [ si ] ] = 10 + si
		return _make_old_item ( static_row , uid , base )
	var state : Dictionary = {
		"equipment" : [ make_old . call ( 810001 ) ] ,
		"storage_equipment" : [ make_old . call ( 810002 ) ] ,
		"pouch_equipment" : [ make_old . call ( 810003 ) ] ,
		"waiting_equipment" : [ make_old . call ( 810004 ) ] ,
		"menu_script" : { "reserve" : { "equipment" : [ make_old . call ( 810005 ) ] } }
	}
	var state_ok := EquipmentLevelMigrationRules . migrate_state ( lib , state )
	for field in [ "equipment" , "storage_equipment" , "pouch_equipment" , "waiting_equipment" ] :
		for item in state [ field ] :
			if int ( item . get ( StatRules . VERSION_KEY , 0 ) ) != 7 : state_ok = false
	for item in state . menu_script . reserve . equipment :
		if int ( item . get ( StatRules . VERSION_KEY , 0 ) ) != 7 : state_ok = false
	if EquipmentLevelMigrationRules . migrate_state ( lib , state ) : state_ok = false
	check ( "state migration covers equipment/storage/pouch/waiting/reserve, idempotent" , state_ok )

	var wh : Dictionary = { "storage_equipment" : [ make_old . call ( 820001 ) ] ,
		"waiting_equipment" : [ make_old . call ( 820002 ) ] }
	var wh_ok := EquipmentLevelMigrationRules . migrate_warehouse ( lib , wh )
	for field in [ "storage_equipment" , "waiting_equipment" ] :
		for item in wh [ field ] :
			if int ( item . get ( StatRules . VERSION_KEY , 0 ) ) != 7 : wh_ok = false
	if EquipmentLevelMigrationRules . migrate_warehouse ( lib , wh ) : wh_ok = false
	check ( "warehouse migration covers storage/waiting, idempotent" , wh_ok )

	print ( "V6_EQUIP_STAT_SYSTEM passed=%d failed=%d" % [ passed , failed ] )
	quit ( )