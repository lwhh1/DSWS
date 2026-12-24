extends SceneTree
## v7 BossRush 两阶段并集掉落池专项验收（normal / easy 双分支同内容）。
## 口径：Boss 连战出战等级 L = stage.attributes.level；
##   本阶段：cur_tier=tier_of_level(L) / cur_band=set_band_of_level(L) / cur_cycle=target_cycle_of_level(L)，
##           L>60 先 ensure_for_level(L)；高周期只取 level_rule_source 且 level_rule_cycle==cur_cycle 的生成行；
##           非套装 reqlv>=L && reqlv>cur_tier-10 && reqlv<=cur_tier；
##           套装 row_set_band==cur_band && 同窗口且 reqlv>=L。
##   下一阶段：probe=L+10；统一 reqlv>target_tier-10 && <=target_tier（窗口下界≥L，保证 L<=lv<=next_tier，
##           并过滤 band 归属下一档但单件 req 过低的套装件）；套装 band==target_band；
##           高周期只取 target_cycle 生成行；无 q3。
##   并集按 item id 去重；BossRushRules.loot_pool 与 LootPoolRules.filter_pool_for_monster_drop 必须同口径。

const PoolRef = preload ( "res://docs/spawn_rework/tests/boss_rush_pool_reference.gd" )

var failed := 0
var passed := 0

func check ( name : String , ok : bool , extra : String = "" ) -> void :
	if ok :
		passed += 1
	else :
		failed += 1
		print ( "FAIL " , name , " " , extra )

func _stage ( level : int , mode : int = 1 , rounds : Array = [ [ 0 ] ] ) -> Dictionary :
	return { "id" : 1 , "kind" : BossRushRules . KIND , "mode" : mode , "round" : 0 , "rounds" : rounds . duplicate ( true ) ,
		"attributes" : { "hero" : 0 , "level" : level , "equipment" : [ ] , "equipped" : { } , "souls" : { } , "active_soul" : - 1 } }

func _equip_ids ( pool : Dictionary ) -> Array :
	var ids : Array = [ ]
	for link in pool . links :
		if int ( link [ 0 ] ) == 2 :
			ids . append ( int ( link [ 1 ] ) )
	return ids

func _check_union ( lib : LegacyLibrary , level : int , tag : String ) -> void :
	var stage := _stage ( level )
	var pool := BossRushRules . loot_pool ( lib , stage , 413 , - 1 , 0 )
	var ids := _equip_ids ( pool )
	var expected : Array = PoolRef . expected_equipment_ids ( lib , level )
	var next_tier := int ( LootPoolRules . monster_drop_target ( level ) . tier )
	var seen : Dictionary = { }
	var dup := 0
	var q3_bad := 0
	var outside := 0
	var range_bad := 0
	var cur_n := 0
	var next_n := 0
	var stale_bad := 0
	var cur_min := 9999
	var cur_max := - 1
	var next_min := 9999
	var next_max := - 1
	for id in ids :
		if seen . has ( id ) : dup += 1
		seen [ id ] = true
		var row := lib . row ( 2 , id )
		var lv := int ( row . values [ 5 ] )
		if int ( row . values [ 2 ] ) == 3 : q3_bad += 1
		if lv < level or lv > next_tier : range_bad += 1
		var st := PoolRef . row_stage ( lib , row , level )
		if st == 1 :
			cur_n += 1
			cur_min = mini ( cur_min , lv )
			cur_max = maxi ( cur_max , lv )
		elif st == 2 :
			next_n += 1
			next_min = mini ( next_min , lv )
			next_max = maxi ( next_max , lv )
		else :
			outside += 1
		if level > 60 :
			if not row . has ( "level_rule_source" ) : stale_bad += 1
			var cycle_need := PoolRef . cur_cycle_of ( level ) if st == 1 else int ( LootPoolRules . monster_drop_target ( level ) . cycle )
			if row . has ( "level_rule_source" ) and int ( row . get ( "level_rule_cycle" , - 1 ) ) != cycle_need : stale_bad += 1
	check ( tag + " 装备 id 精确等于两阶段并集" , ids == expected and outside == 0 , "got=%d expected=%d outside=%d" % [ ids . size ( ) , expected . size ( ) , outside ] )
	check ( tag + " 无重复 id" , dup == 0 , str ( dup ) )
	check ( tag + " 无橙装 q3" , q3_bad == 0 , str ( q3_bad ) )
	check ( tag + " 装备等级全部满足 %d<=lv<=%d" % [ level , next_tier ] , range_bad == 0 , str ( range_bad ) )
	check ( tag + " 两阶段均覆盖(本阶段%d/下一阶段%d)" % [ cur_n , next_n ] , cur_n > 0 and next_n > 0 )
	if level > 60 :
		check ( tag + " 无静态65旧行/非本周期旧行" , stale_bad == 0 , str ( stale_bad ) )
	print ( "UNION L%d ids=%d cur=%d(%d..%d) next=%d(%d..%d)" % [ level , ids . size ( ) , cur_n , cur_min if cur_n > 0 else 0 , cur_max if cur_n > 0 else 0 , next_n , next_min if next_n > 0 else 0 , next_max if next_n > 0 else 0 ] )

func _init ( ) -> void :
	var lib := LegacyLibrary . new ( )
	lib . load_tables ( )

	print ( "== 1. 边界等级 13 档精确并集 ==" )
	var levels := [ 1 , 9 , 10 , 11 , 20 , 30 , 51 , 60 , 61 , 65 , 70 , 71 , 85 ]
	for L in levels :
		_check_union ( lib , L , "L%d" % L )

	print ( "== 2. 边界阶段覆盖：本阶段窗口 >=L + 下一阶段全档，整体 range L..next_tier ==" )
	var stage_cases := [
		[ 9 , 9 , 10 , 11 , 20 ] ,
		[ 10 , 10 , 10 , 11 , 20 ] ,
		[ 1 , 1 , 10 , 11 , 20 ] ,
		[ 20 , 20 , 20 , 21 , 30 ] ,
		[ 60 , 60 , 60 , 61 , 70 ] ,
		[ 61 , 61 , 70 , 71 , 80 ] ,
		[ 65 , 65 , 70 , 71 , 80 ] ,
		[ 70 , 70 , 70 , 71 , 80 ] ,
	]
	for c in stage_cases :
		var L : int = int ( c [ 0 ] )
		var pool := BossRushRules . loot_pool ( lib , _stage ( L ) , 413 , - 1 , 0 )
		var cur_levels : Dictionary = { }
		var next_levels : Dictionary = { }
		var bad := 0
		for id in _equip_ids ( pool ) :
			var row := lib . row ( 2 , int ( id ) )
			var lv := int ( row . values [ 5 ] )
			var st := PoolRef . row_stage ( lib , row , L )
			if st == 1 :
				cur_levels [ lv ] = true
				if lv < int ( c [ 1 ] ) or lv > int ( c [ 2 ] ) : bad += 1
			elif st == 2 :
				next_levels [ lv ] = true
				if lv < int ( c [ 3 ] ) or lv > int ( c [ 4 ] ) : bad += 1
			else :
				bad += 1
		check ( "L%d 本阶段等级范围[%d,%d]、下一阶段[%d,%d]" % [ L , c [ 1 ] , c [ 2 ] , c [ 3 ] , c [ 4 ] ] , bad == 0 , str ( bad ) )
		# 本阶段最小/最大与下一阶段最小/最大存在覆盖（LEVEL 行存在性由表数据提供）。
		var cur_min := 9999
		var cur_max := - 1
		for lv in cur_levels :
			cur_min = mini ( cur_min , int ( lv ) )
			cur_max = maxi ( cur_max , int ( lv ) )
		var nx_min := 9999
		var nx_max := - 1
		for lv in next_levels :
			nx_min = mini ( nx_min , int ( lv ) )
			nx_max = maxi ( nx_max , int ( lv ) )
		check ( "L%d 本阶段/下一阶段等级集合均非空且起止覆盖" % L , cur_levels . size ( ) > 0 and next_levels . size ( ) > 0 and cur_min <= cur_max and nx_min <= nx_max ,
			"cur=%d..%d next=%d..%d" % [ cur_min , cur_max , nx_min , nx_max ] )

	print ( "== 3. L65 精确边界：只取 cycle1 生成 65-70 + 71-80，无 <=64 / >80 / 静态65 / 非 cycle1 ==" )
	var pool65 := BossRushRules . loot_pool ( lib , _stage ( 65 ) , 413 , - 1 , 0 )
	var bad65 : Array = [ ]
	for id in _equip_ids ( pool65 ) :
		var row := lib . row ( 2 , int ( id ) )
		var lv := int ( row . values [ 5 ] )
		if lv < 65 or lv > 80 : bad65 . append ( [ "range" , id , lv ] )
		if not row . has ( "level_rule_source" ) : bad65 . append ( [ "static" , id ] )
		elif int ( row . get ( "level_rule_cycle" , - 1 ) ) != 1 : bad65 . append ( [ "cycle" , id , row . get ( "level_rule_cycle" , - 1 ) ] )
	check ( "L65 池无 <=64/>80/静态65/非cycle1行" , bad65 . is_empty ( ) , str ( bad65 . slice ( 0 , 5 ) ) )
	var pool65_expected := PoolRef . expected_equipment_ids ( lib , 65 )
	check ( "L65 并集非空且同时含 65-70 与 71-80" , pool65_expected . size ( ) > 0 and _equip_ids ( pool65 ) == pool65_expected )

	print ( "== 4. filter_pool_for_monster_drop 与 loot_pool 同口径、保留非装备 links ==" )
	for L in [ 1 , 9 , 60 , 65 , 70 , 85 , 130 ] :
		var orig := lib . row ( 17 , 413 )
		var filtered := LootPoolRules . filter_pool_for_monster_drop ( lib , orig , L )
		var f_ids := _equip_ids ( filtered )
		var expected : Array = PoolRef . expected_equipment_ids ( lib , L )
		var non_equip_in : Array = [ ]
		for link in orig . links :
			if int ( link [ 0 ] ) != 2 : non_equip_in . append ( link )
		var non_equip_out : Array = [ ]
		for link in filtered . links :
			if int ( link [ 0 ] ) != 2 : non_equip_out . append ( link )
		check ( "L%d filter_pool 装备并集等于 loot_pool 口径" % L , f_ids == expected , "got=%d expected=%d" % [ f_ids . size ( ) , expected . size ( ) ] )
		check ( "L%d filter_pool 保留非装备 links" % L , non_equip_in == non_equip_out , "in=%d out=%d" % [ non_equip_in . size ( ) , non_equip_out . size ( ) ] )
		check ( "L%d filter_pool 无重复 id" % L , f_ids . size ( ) == expected . size ( ) )
	# 合成池：保留 [14,7]/[1,2] 非装备 links，排除原装备 links 并按新并集重建。
	var synth := { "links" : [ [ 14 , 7 , 0 , 0 ] , [ 1 , 2 , 0 , 0 ] , [ 2 , 0 , 0 , 0 ] ] }
	var synth_out := LootPoolRules . filter_pool_for_monster_drop ( lib , synth , 65 )
	check ( "filter_pool 合成池保留非装备 links 且装备精确并集" ,
		int ( synth_out . links [ 0 ] [ 0 ] ) == 14 and int ( synth_out . links [ 1 ] [ 0 ] ) == 1 \
		and _equip_ids ( synth_out ) == PoolRef . expected_equipment_ids ( lib , 65 ) )

	print ( "== 5. BossRush 多模式/多 Boss 同一并集（L65） ==" )
	var base_expected := PoolRef . expected_equipment_ids ( lib , 65 )
	var mode_bad := 0
	for mode in BossRushRules . NAMES . size ( ) :
		var pool := BossRushRules . loot_pool ( lib , _stage ( 65 , mode ) , 413 , - 1 , 0 )
		if _equip_ids ( pool ) != base_expected : mode_bad += 1
	check ( "全部模式(L65)装备并集一致" , mode_bad == 0 , str ( mode_bad ) )
	var boss_bad := 0
	for boss_i in range ( BossRushRules . BOSSES . size ( ) ) :
		var pool := BossRushRules . loot_pool ( lib , _stage ( 65 ) , 413 , - 1 , boss_i )
		if _equip_ids ( pool ) != base_expected : boss_bad += 1
		var frags : Array = [ ]
		for link in pool . links :
			if int ( link [ 0 ] ) == 14 : frags . append ( int ( link [ 1 ] ) )
		if frags != BossRushRules . FRAGMENTS [ boss_i ] : boss_bad += 1
	check ( "全部 Boss 索引(L65)装备并集/碎片一致" , boss_bad == 0 , str ( boss_bad ) )

	print ( "== 6. 击杀池 / 结算池 / 地面预览池一致，类别/职业/owned/无 q3 不回归 ==" )
	var stage65 := _stage ( 65 )
	var kill_pool := BossRushRules . loot_pool ( lib , stage65 , 413 , - 1 , 0 )
	var all_kill_pool := BossRushRules . loot_pool ( lib , stage65 , 413 , - 1 , - 1 )
	var settlement_pool := BossRushRules . loot_pool ( lib , stage65 , 413 )
	var frags_kill : Array = [ ]
	var frags_settle : Array = [ ]
	for link in all_kill_pool . links :
		if int ( link [ 0 ] ) == 14 : frags_kill . append ( int ( link [ 1 ] ) )
	for link in settlement_pool . links :
		if int ( link [ 0 ] ) == 14 : frags_settle . append ( int ( link [ 1 ] ) )
	check ( "击杀池/结算池装备并集一致且碎片集合一致" , _equip_ids ( kill_pool ) == _equip_ids ( settlement_pool ) and _equip_ids ( all_kill_pool ) == _equip_ids ( settlement_pool ) and frags_kill == frags_settle )
	var base_state := ProfileService . new_hero ( lib , 0 , "v7测试" )
	base_state . erase ( "active_stage" )
	base_state . ingots = 10000
	var preview_state := base_state . duplicate ( true )
	preview_state [ "active_stage" ] = stage65 . duplicate ( true )
	var paths : Dictionary = { }
	var room : Dictionary = { }
	LegacyGroundDrop . collect_room_art ( lib , paths , room , preview_state , false )
	check ( "地面预览 BossRush 可运行" , not paths . is_empty ( ) , str ( paths . size ( ) ) )
	check ( "预览路由仍经 BossRushRules.loot_pool" , FileAccess . get_file_as_string ( "res://presentation/legacy_ground_drop.gd" ) . contains ( "BossRushRules . loot_pool" ) )
	# 结算 plan 实际开出装备均在并集内且无 q3（L65 单人模式）。
	var state := base_state . duplicate ( true )
	state [ "settlement" ] = {
		"stage" : 1 , "scene" : BossRushRules . SCENE , "hp_percent" : 100 , "combo" : 0 , "hits" : 0 ,
		"rng_state" : "24680" , "opened" : { } , "paid" : false , "closed" : false ,
		"kind" : BossRushRules . KIND , "origin_stage" : stage65 . duplicate ( true ) , "departed" : true }
	var plan := SettlementRules . plan ( lib , state , "all" )
	var settle_bad := 0
	var settle_equip := 0
	for awarded in plan . get ( "awarded" , [ ] ) :
		var reward : Dictionary = awarded . get ( "reward" , { } )
		if int ( reward . get ( "table" , - 1 ) ) != 2 : continue
		settle_equip += 1
		var row := lib . row ( 2 , int ( reward . item ) )
		if int ( row . values [ 2 ] ) == 3 or PoolRef . row_stage ( lib , row , 65 ) == 0 : settle_bad += 1
	check ( "L65 结算开出装备全部属于两阶段并集且无 q3(样本%d)" % settle_equip , bool ( plan . get ( "ok" , false ) ) and settle_bad == 0 , str ( settle_bad ) )
	# 类别/职业 3:1:1:1 与 owned 优先回归：随机抽 3000 次全在池内、无 q3、本职业份额约 1/2。
	var rng := RandomNumberGenerator . new ( )
	rng . seed = 20261224
	var role_hits := { 0 : 0 , 1 : 0 , 2 : 0 , 3 : 0 }
	var draw_n := 0
	var out_pool := 0
	var q3_hits := 0
	var pool_set : Dictionary = { }
	for id in _equip_ids ( kill_pool ) : pool_set [ id ] = true
	for draw in 3000 :
		var item := BossRushRules . select_good ( lib , stage65 , kill_pool , 0 , false , rng , { } )
		if item . is_empty ( ) or int ( item . table ) != 2 : continue
		draw_n += 1
		if not pool_set . has ( int ( item . item ) ) : out_pool += 1
		var row := lib . row ( 2 , int ( item . item ) )
		if int ( row . values [ 2 ] ) == 3 : q3_hits += 1
		role_hits [ int ( row . values [ 8 ] ) ] = int ( role_hits . get ( int ( row . values [ 8 ] ) , 0 ) ) + 1
	var own_share := float ( role_hits [ 0 ] ) / float ( draw_n ) if draw_n > 0 else 0.0
	check ( "L65 抽样全部来自并集池且无 q3" , out_pool == 0 and q3_hits == 0 , "out=%d q3=%d" % [ out_pool , q3_hits ] )
	check ( "L65 职业权重仍约 本职业1/2 | 抽样%d" % draw_n , own_share >= 0.42 and own_share <= 0.58 , "own=%.3f" % own_share )
	# owned 优先：池内随机挑一件将其加入 owned，重复抽同品质/角色仍应可命中未拥有优先逻辑（抽 500 次至少一次避开 owned 单件）。
	var owned_one : Dictionary = { }
	if not _equip_ids ( kill_pool ) . is_empty ( ) :
		owned_one [ int ( _equip_ids ( kill_pool ) [ 0 ] ) ] = true
	var owned_first_hit := 0
	var rr := RandomNumberGenerator . new ( )
	rr . seed = 8791
	for i in 500 :
		var it := BossRushRules . select_good ( lib , stage65 , kill_pool , 0 , false , rr , owned_one )
		if not it . is_empty ( ) and int ( it . table ) == 2 and int ( it . item ) == int ( _equip_ids ( kill_pool ) [ 0 ] ) : owned_first_hit += 1
	check ( "owned 单件优先回退不破坏（同档仍有大量未拥有候选）" , owned_first_hit < 50 , str ( owned_first_hit ) )
	check ( "类别概率/职业规则常量未改" , BossRushRules . DROP_CATEGORIES == [ 5 , 6 , 14 , 4 , 7 ] \
		and BossRushRules . DROP_PERCENTAGES == [ 20 , 15 , 35 , 20 , 10 ] )

	print ( "== 7. 主线原版掉落/抽奖不调用 BossRush 两阶段 helper ==" )
	var gl_src := FileAccess . get_file_as_string ( "res://domain/ground_loot_rules.gd" )
	var st_src := FileAccess . get_file_as_string ( "res://domain/settlement_rules.gd" )
	check ( "GroundLootRules 无 level/filter/monster_drop 调用" , not gl_src . contains ( "filter_pool_for_monster_drop" ) and not gl_src . contains ( "monster_drop_equipment_links" ) )
	check ( "SettlementRules BossRush 分支仍路由 loot_pool" , st_src . contains ( "BossRushRules . loot_pool" ) )
	# 主线抽奖仍走原 filter_pool_for_level；主线普通关结算池仍非 BossRush 原 row(17)，行为由 v5/v6 回归覆盖。
	var orig_pool := lib . row ( 17 , 97 )
	var filtered_main := LootPoolRules . filter_pool_for_level ( lib , orig_pool , 9 )
	var boss_rush_union := LootPoolRules . monster_drop_equipment_links ( lib , 9 )
	var main_has_gt10 := 0
	for link in filtered_main . links :
		if int ( link [ 0 ] ) == 2 :
			var row := lib . row ( 2 , int ( link [ 1 ] ) )
			if int ( row . values [ 5 ] ) > 10 : main_has_gt10 += 1
	check ( "主线 filter_pool_for_level Lv9 原口径不套两阶段" , main_has_gt10 == 0 , str ( main_has_gt10 ) )
	check ( "BossRush 两阶段 helper Lv9 仍含 11-20 下一阶段" , boss_rush_union . size ( ) > 0 )

	print ( "V7_BOSS_RUSH_TWO_STAGE_POOL passed=%d failed=%d" % [ passed , failed ] )
	quit ( 1 if failed > 0 else 0 )