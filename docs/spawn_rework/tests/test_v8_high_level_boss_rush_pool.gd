extends SceneTree
## v8 高等级 Boss 连战（L=1000/1005/1020/1021/5000）行为与性能验收：
## - 装备动态生成保持确定性 ID 布局/旧结果（模板 2704、cycle1=2604、cycle2+=2704、baseline=2816）；
## - Boss 等级 = stage.attributes.level（所有 Boss/模式一致），掉落 = 本阶段>=L窗口 ∪ 下一阶段 probe L+10 并集；
## - 高等级进入 ensure_for_level/预览 collect_room_art 在可控时间/内存内完成且无重复生成；
## - 实际 select_good / 结算路径仍走两阶段并集、q4-q7 无 q3。

const PoolRef = preload ( "res://docs/spawn_rework/tests/boss_rush_pool_reference.gd" )
const BASELINE_ROWS := 2816
const TEMPLATE_COUNT := 2704
const CYCLE1_ROWS := 2604

var failed := 0
var passed := 0

func check ( name : String , ok : bool , extra : String = "" ) -> void :
	if ok :
		passed += 1
	else :
		failed += 1
		print ( "FAIL " , name , " " , extra )

func _stage ( level : int , mode : int = 1 ) -> Dictionary :
	return { "id" : 1 , "kind" : BossRushRules . KIND , "mode" : mode , "round" : 0 , "rounds" : [ [ 0 ] ] ,
		"attributes" : { "hero" : 0 , "level" : level , "equipment" : [ ] , "equipped" : { } , "souls" : { } , "active_soul" : - 1 } }

func _equip_ids ( pool : Dictionary ) -> Array :
	var ids : Array = [ ]
	for link in pool . links :
		if int ( link [ 0 ] ) == 2 :
			ids . append ( int ( link [ 1 ] ) )
	return ids

func _check_union ( lib : LegacyLibrary , L : int ) -> void :
	var pool := BossRushRules . loot_pool ( lib , _stage ( L ) , 413 , - 1 , 0 )
	var ids := _equip_ids ( pool )
	var expected : Array = PoolRef . expected_equipment_ids ( lib , L )
	var target := LootPoolRules . monster_drop_target ( L )
	var cur_tier := PoolRef . cur_tier_of ( L )
	var next_tier := int ( target . tier )
	var cur_cycle := PoolRef . cur_cycle_of ( L )
	var next_cycle := int ( target . cycle )
	var seen : Dictionary = { }
	var dup := 0
	var q3 := 0
	var outside := 0
	var range_bad := 0
	var window_bad := 0
	var cycle_bad := 0
	var cur_n := 0
	var next_n := 0
	for id in ids :
		if seen . has ( id ) : dup += 1
		seen [ id ] = true
		var row := lib . row ( 2 , id )
		var v : Array = row . values
		var lv := int ( v [ 5 ] )
		if int ( v [ 2 ] ) == 3 : q3 += 1
		if lv < L or lv > next_tier : range_bad += 1
		var st := PoolRef . row_stage ( lib , row , L )
		if st == 1 :
			cur_n += 1
			if lv <= cur_tier - 10 or lv > cur_tier : window_bad += 1
			if L > 60 and ( not row . has ( "level_rule_source" ) or int ( row . get ( "level_rule_cycle" , - 1 ) ) != cur_cycle ) : cycle_bad += 1
		elif st == 2 :
			next_n += 1
			if lv <= next_tier - 10 or lv > next_tier : window_bad += 1
			if L > 60 and ( not row . has ( "level_rule_source" ) or int ( row . get ( "level_rule_cycle" , - 1 ) ) != next_cycle ) : cycle_bad += 1
		else :
			outside += 1
	check ( "L%d 装备集合精确等于两阶段并集(ids=%d)" % [ L , ids . size ( ) ] , ids == expected and outside == 0 , "got=%d expected=%d outside=%d" % [ ids . size ( ) , expected . size ( ) , outside ] )
	check ( "L%d 无重复 id / 无 q3" % L , dup == 0 and q3 == 0 , "dup=%d q3=%d" % [ dup , q3 ] )
	check ( "L%d 等级范围 L<=lv<=next_tier(%d..%d) 且本阶段/下一阶段窗口正确" % [ L , L , next_tier ] , range_bad == 0 and window_bad == 0 , "range=%d window=%d" % [ range_bad , window_bad ] )
	check ( "L%d 两阶段均覆盖 且 高周期仅对应 cycle 生成行" % L , cur_n > 0 and next_n > 0 and cycle_bad == 0 , "cur=%d next=%d cycle_bad=%d" % [ cur_n , next_n , cycle_bad ] )
	var filter_ids := _equip_ids ( LootPoolRules . filter_pool_for_monster_drop ( lib , lib . row ( 17 , 413 ) , L ) )
	check ( "L%d filter_pool_for_monster_drop 与 loot_pool 同口径" % L , filter_ids == expected )

func _init ( ) -> void :
	print ( "== 1. 高等级动态生成性能与确定性布局（fresh lib） ==" )
	var lib := LegacyLibrary . new ( )
	var t_load := Time . get_ticks_msec ( )
	lib . load_tables ( )
	print ( "LOAD ms=%d baseline=%d" % [ Time . get_ticks_msec ( ) - t_load , lib . tables [ 2 ] . rows . size ( ) ] )
	check ( "基线行数仍为 2816（静态 1-60 + 静态65 + 神将变体武器 72）" , lib . tables [ 2 ] . rows . size ( ) == BASELINE_ROWS , str ( lib . tables [ 2 ] . rows . size ( ) ) )
	var t0 := Time . get_ticks_msec ( )
	EquipmentLevelRules . ensure_for_level ( lib , 1010 )
	var ms_1010 := Time . get_ticks_msec ( ) - t0
	print ( "ENSURE_1010 ms=%d rows=%d gen=%d" % [ ms_1010 , lib . tables [ 2 ] . rows . size ( ) , EquipmentLevelRules . state_generated ( lib ) . size ( ) ] )
	check ( "ensure_for_level(1010) 耗时可接受 <=5000ms" , ms_1010 <= 5000 , str ( ms_1010 ) )
	check ( "ensure(1010) 行数=45980 / 生成=43164 / cycle_done=16" , lib . tables [ 2 ] . rows . size ( ) == 45980 and EquipmentLevelRules . state_generated ( lib ) . size ( ) == 43164 and int ( lib . get_meta ( EquipmentLevelRules . BASELINE_META ) . get ( "cycle_done" , 0 ) ) == 16 )
	var state_meta : Dictionary = lib . get_meta ( EquipmentLevelRules . BASELINE_META )
	var maps : Dictionary = state_meta . get ( "generated_by_source" , { } )
	check ( "cycle1 生成 2604 行（静态65碰撞跳过100），cycle2..16 每周期 2704 行" , int ( maps . get ( 1 , { } ) . size ( ) ) == CYCLE1_ROWS and int ( maps . get ( 2 , { } ) . size ( ) ) == TEMPLATE_COUNT and int ( maps . get ( 16 , { } ) . size ( ) ) == TEMPLATE_COUNT )
	var gen_ids := EquipmentLevelRules . generated_ids ( lib )
	var gen_unique : Dictionary = { }
	for gid in gen_ids : gen_unique [ int ( gid ) ] = true
	check ( "生成 id 无重复且连续追加" , gen_unique . size ( ) == gen_ids . size ( ) and int ( gen_ids [ 0 ] ) == BASELINE_ROWS and int ( gen_ids [ gen_ids . size ( ) - 1 ] ) == lib . tables [ 2 ] . rows . size ( ) - 1 )
	# 确定性布局样例：source=5 base req=10，cycle1→70 级 id=2816；cycle16→970 级 id=43281。
	var id_5_1 := EquipmentLevelRules . generated_id_for ( lib , 5 , 1 )
	var id_5_16 := EquipmentLevelRules . generated_id_for ( lib , 5 , 16 )
	check ( "确定性 id 样例 source5 cycle1=2816 / cycle16=43281" , id_5_1 == 2816 and id_5_16 == 43281 , "%d/%d" % [ id_5_1 , id_5_16 ] )
	var r5_1 : Dictionary = lib . row ( 2 , id_5_1 )
	check ( "确定性行样例 source5 cycle1 lv=70 / cycle=1 / source=5" , int ( r5_1 . values [ 5 ] ) == 70 and int ( r5_1 . get ( "level_rule_cycle" , - 1 ) ) == 1 and int ( r5_1 . get ( "level_rule_source" , - 1 ) ) == 5 , str ( r5_1 . get ( "level_rule_source" , - 1 ) ) )
	var t1 := Time . get_ticks_msec ( )
	EquipmentLevelRules . ensure_for_level ( lib , 1040 )
	var ms_1040 := Time . get_ticks_msec ( ) - t1
	print ( "ENSURE_1040 ms=%d rows=%d cycle_done=%d" % [ ms_1040 , lib . tables [ 2 ] . rows . size ( ) , int ( lib . get_meta ( EquipmentLevelRules . BASELINE_META ) . get ( "cycle_done" , 0 ) ) ] )
	check ( "ensure(1040) 增量 cycle17 生成 2704 行(总48684) 且耗时 <=3000ms" , lib . tables [ 2 ] . rows . size ( ) == 48684 and int ( lib . get_meta ( EquipmentLevelRules . BASELINE_META ) . get ( "cycle_done" , 0 ) ) == 17 and ms_1040 <= 3000 , str ( ms_1040 ) )

	print ( "== 2. L=1000/1005/1020/1021 精确两阶段并集 + Boss 等级=出战等级 ==" )
	for L in [ 1000 , 1005 , 1020 , 1021 ] :
		_check_union ( lib , L )
		var stage := _stage ( L )
		var lvl_bad := 0
		for boss_i in range ( BossRushRules . BOSSES . size ( ) ) :
			if BossRushRules . loot_monster_level ( lib , stage , boss_i , - 1 ) != L : lvl_bad += 1
		check ( "L%d 全部 Boss 索引 loot_monster_level == %d" % [ L , L ] , lvl_bad == 0 , str ( lvl_bad ) )
		var enemy_ref : Array = lib . tables [ 4 ] . rows [ 0 ] . values . duplicate ( true )
		var enemy_out : Array = BossRushRules . loot_enemy ( lib , stage , enemy_ref )
		check ( "L%d loot_enemy 等级字段==%d / 经验=20×L" % [ L , L ] , int ( enemy_out [ 2 ] ) == L and int ( enemy_out [ 22 ] ) == 20 * L , "lv=%d exp=%d" % [ int ( enemy_out [ 2 ] ) , int ( enemy_out [ 22 ] ) ] )
	# 具体等级窗口断言
	var pool1000 := BossRushRules . loot_pool ( lib , _stage ( 1000 ) , 413 , - 1 , 0 )
	var lv1000_cur : Dictionary = { }
	var lv1000_next : Dictionary = { }
	for id in _equip_ids ( pool1000 ) :
		var row := lib . row ( 2 , int ( id ) )
		if PoolRef . row_stage ( lib , row , 1000 ) == 1 : lv1000_cur [ int ( row . values [ 5 ] ) ] = true
		else : lv1000_next [ int ( row . values [ 5 ] ) ] = true
	check ( "L1000 本阶段仅 req1000 档 / 下一阶段 req1005,1010" , lv1000_cur . keys ( ) == [ 1000 ] and _has_levels ( lv1000_next , [ 1005 , 1010 ] ) , str ( lv1000_cur . keys ( ) ) + " | " + str ( lv1000_next . keys ( ) ) )
	var pool1005 := BossRushRules . loot_pool ( lib , _stage ( 1005 ) , 413 , - 1 , 0 )
	var lv1005_cur : Dictionary = { }
	var lv1005_next : Dictionary = { }
	for id in _equip_ids ( pool1005 ) :
		var row := lib . row ( 2 , int ( id ) )
		if PoolRef . row_stage ( lib , row , 1005 ) == 1 : lv1005_cur [ int ( row . values [ 5 ] ) ] = true
		else : lv1005_next [ int ( row . values [ 5 ] ) ] = true
	check ( "L1005 本阶段 req1005,1010 / 下一阶段 req1015,1020" , _has_levels ( lv1005_cur , [ 1005 , 1010 ] ) and _has_levels ( lv1005_next , [ 1015 , 1020 ] ) , str ( lv1005_cur . keys ( ) ) + " | " + str ( lv1005_next . keys ( ) ) )
	var pool1021 := BossRushRules . loot_pool ( lib , _stage ( 1021 ) , 413 , - 1 , 0 )
	var lv1021_cur : Dictionary = { }
	var lv1021_next : Dictionary = { }
	for id in _equip_ids ( pool1021 ) :
		var row := lib . row ( 2 , int ( id ) )
		if PoolRef . row_stage ( lib , row , 1021 ) == 1 : lv1021_cur [ int ( row . values [ 5 ] ) ] = true
		else : lv1021_next [ int ( row . values [ 5 ] ) ] = true
	check ( "L1021 本阶段 req1025,1030 / 下一阶段 req1035,1040" , _has_levels ( lv1021_cur , [ 1025 , 1030 ] ) and _has_levels ( lv1021_next , [ 1035 , 1040 ] ) , str ( lv1021_cur . keys ( ) ) + " | " + str ( lv1021_next . keys ( ) ) )

	print ( "== 3. 实际 select_good / 结算 / 地面预览 走两阶段并集 ==" )
	var stage1005 := _stage ( 1005 )
	var pool1005_full := BossRushRules . loot_pool ( lib , stage1005 , 413 , - 1 , 0 )
	var pool_set : Dictionary = { }
	for id in _equip_ids ( pool1005_full ) : pool_set [ int ( id ) ] = true
	var rng := RandomNumberGenerator . new ( )
	rng . seed = 20261229
	var bad_draw := 0
	var bad_lv := 0
	var draw_n := 0
	for i in 2000 :
		var item := BossRushRules . select_good ( lib , stage1005 , pool1005_full , 0 , false , rng , { } )
		if item . is_empty ( ) or int ( item . table ) != 2 : continue
		draw_n += 1
		var row := lib . row ( 2 , int ( item . item ) )
		if not pool_set . has ( int ( item . item ) ) or PoolRef . row_stage ( lib , row , 1005 ) == 0 : bad_draw += 1
		var lv := int ( row . values [ 5 ] )
		if lv < 1005 or lv > 1020 : bad_lv += 1
		if int ( row . values [ 2 ] ) == 3 : bad_draw += 1
	check ( "L1005 select_good 2000 抽样全部在两阶段并集且 1005<=lv<=1020(样本%d)" % draw_n , draw_n > 200 and bad_draw == 0 and bad_lv == 0 , "draw=%d bad=%d lv=%d" % [ draw_n , bad_draw , bad_lv ] )
	# 结算路径：L1021 开全部箱子，开出装备均属并集且等级范围正确。
	var base_state := ProfileService . new_hero ( lib , 0 , "v8测试" )
	base_state . erase ( "active_stage" )
	base_state . ingots = 10000
	var settle_stage := _stage ( 1021 )
	var state := base_state . duplicate ( true )
	state [ "settlement" ] = {
		"stage" : 1 , "scene" : BossRushRules . SCENE , "hp_percent" : 100 , "combo" : 0 , "hits" : 0 ,
		"rng_state" : "20261229" , "opened" : { } , "paid" : false , "closed" : false ,
		"kind" : BossRushRules . KIND , "origin_stage" : settle_stage . duplicate ( true ) , "departed" : true }
	var plan := SettlementRules . plan ( lib , state , "all" )
	var settle_bad := 0
	var settle_equip := 0
	for awarded in plan . get ( "awarded" , [ ] ) :
		var reward : Dictionary = awarded . get ( "reward" , { } )
		if int ( reward . get ( "table" , - 1 ) ) != 2 : continue
		settle_equip += 1
		var row := lib . row ( 2 , int ( reward . item ) )
		if PoolRef . row_stage ( lib , row , 1021 ) == 0 or int ( row . values [ 2 ] ) == 3 : settle_bad += 1
	check ( "L1021 结算开出装备全部属于并集且无 q3(样本%d)" % settle_equip , bool ( plan . get ( "ok" , false ) ) and settle_bad == 0 and settle_equip > 0 , str ( settle_bad ) )
	# 地面预览 collect_room_art（BossRush 入口路径）
	var preview_state := base_state . duplicate ( true )
	preview_state [ "active_stage" ] = _stage ( 1000 ) . duplicate ( true )
	var paths : Dictionary = { }
	var room : Dictionary = { }
	var t_prev := Time . get_ticks_msec ( )
	LegacyGroundDrop . collect_room_art ( lib , paths , room , preview_state , false )
	var ms_prev := Time . get_ticks_msec ( ) - t_prev
	print ( "PREVIEW_1000 ms=%d paths=%d" % [ ms_prev , paths . size ( ) ] )
	check ( "L1000 地面预览 collect_room_art 耗时 <=3000ms 且汇集资源" , ms_prev <= 3000 and not paths . is_empty ( ) , str ( ms_prev ) )

	print ( "== 4. 极端 L=5000：全周期生成耗时/行数稳定无重复 ==" )
	var lib5 := LegacyLibrary . new ( )
	lib5 . load_tables ( )
	var t5 := Time . get_ticks_msec ( )
	EquipmentLevelRules . ensure_for_level ( lib5 , 5010 )
	var ms_5000 := Time . get_ticks_msec ( ) - t5
	print ( "ENSURE_5010 ms=%d rows=%d gen=%d" % [ ms_5000 , lib5 . tables [ 2 ] . rows . size ( ) , EquipmentLevelRules . state_generated ( lib5 ) . size ( ) ] )
	check ( "ensure_for_level(5010) 耗时 <=15000ms" , ms_5000 <= 15000 , str ( ms_5000 ) )
	check ( "ensure(5010) 行数=227148 / 生成=224332 / cycle_done=83" , lib5 . tables [ 2 ] . rows . size ( ) == 227148 and EquipmentLevelRules . state_generated ( lib5 ) . size ( ) == 224332 and int ( lib5 . get_meta ( EquipmentLevelRules . BASELINE_META ) . get ( "cycle_done" , 0 ) ) == 83 )
	var g5 := EquipmentLevelRules . generated_ids ( lib5 )
	var g5set : Dictionary = { }
	for gid in g5 : g5set [ int ( gid ) ] = true
	check ( "L5000 生成 id 无重复" , g5set . size ( ) == g5 . size ( ) )
	_check_union ( lib5 , 5000 )

	print ( "V8_HIGH_LEVEL_BOSS_RUSH_POOL passed=%d failed=%d" % [ passed , failed ] )
	quit ( 1 if failed > 0 else 0 )

func _has_levels ( d : Dictionary , levels : Array ) -> bool :
	for lv in levels :
		if not d . has ( int ( lv ) ) : return false
	return true
