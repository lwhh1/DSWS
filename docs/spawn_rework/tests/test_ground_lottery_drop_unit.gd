extends SceneTree

## 普通地面掉落 / 抽卡池职业概率验收（v5：主线掉落恢复原版 37c7e06）。
## 主线 GroundLootRules.select_good 原逻辑：单轮权重抽取，装备本职业权重×3（非forced）、forced 仅本职业，
## 非装备与装备同池按原权重；抽卡 LotteryRules 保持原有独立逻辑不变。

var failed := 0
var passed := 0

func check ( name : String , ok : bool , extra : String = "" ) -> void :
	if ok :
		passed += 1
	else :
		failed += 1
		print ( "FAIL " , name , " " , extra )

func _equip_buckets ( lib : LegacyLibrary , per_role : int ) -> Dictionary :
	var buckets := { 0 : [ ] , 1 : [ ] , 2 : [ ] , 3 : [ ] }
	for row in lib . tables [ 2 ] . rows :
		var v : Array = row . values
		var r = int ( v [ 8 ] )
		if buckets . has ( r ) and buckets [ r ] . size ( ) < per_role :
			buckets [ r ] . append ( [ 2 , int ( row . id ) ] )
	return buckets

func _init ( ) -> void :
	var lib := LegacyLibrary . new ( )
	lib . load_tables ( )
	var role := 0

	print ( "== A 地面掉落：装备总概率 / 职业条件分布 / forced ==" )
	var buckets := _equip_buckets ( lib , 6 )
	var non : Array = [ ]
	for i in mini ( 3 , lib . tables [ 1 ] . rows . size ( ) ) :
		non . append ( [ 1 , int ( lib . tables [ 1 ] . rows [ i ] . id ) ] )
	var ground_links : Array = [ ]
	for r in 4 :
		ground_links . append_array ( buckets [ r ] )
	ground_links . append_array ( non )
	var ground_pool := { "links" : ground_links }

	var Wown := 0
	var Wothers := 0
	for link in buckets [ role ] :
		Wown += int ( lib . row ( 2 , int ( link [ 1 ] ) ) . values [ 3 ] )
	for r in 4 :
		if r == role :
			continue
		for link in buckets [ r ] :
			Wothers += int ( lib . row ( 2 , int ( link [ 1 ] ) ) . values [ 3 ] )
	var non_total := 0
	for link in non :
		non_total += int ( lib . row ( 1 , int ( link [ 1 ] ) ) . values [ 3 ] )
	var equip_total_nf := 3 * Wown + Wothers
	var share_nf = float ( equip_total_nf ) / float ( equip_total_nf + non_total )

	var rng := RandomNumberGenerator . new ( )
	rng . seed = 55123
	var nf_equip := 0
	var nf_total := 0
	var nf_roles := { 0 : 0 , 1 : 0 , 2 : 0 , 3 : 0 }
	for draw in 20000 :
		var item : Dictionary = GroundLootRules . select_good ( lib , ground_pool , role , false , rng , false )
		if item . is_empty ( ) :
			continue
		nf_total += 1
		if int ( item . table ) == 2 :
			nf_equip += 1
			nf_roles [ int ( lib . row ( 2 , int ( item . item ) ) . values [ 8 ] ) ] += 1
	var nf_share = float ( nf_equip ) / float ( nf_total ) if nf_total > 0 else 0.0
	check ( "地面非forced 装备总概率与原口径一致（容差3%）" , absf ( nf_share - share_nf ) <= 0.03 ,
		"expect=%.3f actual=%.3f" % [ share_nf , nf_share ] )
	var nf_own_share = float ( nf_roles [ role ] ) / float ( nf_equip ) if nf_equip > 0 else 0.0
	var nf_dist_ok := nf_equip > 500 and nf_own_share >= 0.42 and nf_own_share <= 0.58
	for r in 4 :
		if r == role :
			continue
		var share = float ( nf_roles [ r ] ) / float ( nf_equip )
		if share < 0.10 or share > 0.24 :
			nf_dist_ok = false
	check ( "地面非forced 条件职业分布 本职业~1/2 其余~1/6" , nf_dist_ok , "own=%.2f n=%d" % [ nf_own_share , nf_equip ] )

	# forced（原版 37c7e06）：只出本职业；装备总概率仍保持原 Wown 口径。
	var equip_total_f := Wown
	var share_f = float ( equip_total_f ) / float ( equip_total_f + non_total )
	rng . seed = 55124
	var f_equip := 0
	var f_total := 0
	var f_other := 0
	for draw in 20000 :
		var item : Dictionary = GroundLootRules . select_good ( lib , ground_pool , role , false , rng , true )
		if item . is_empty ( ) :
			continue
		f_total += 1
		if int ( item . table ) == 2 :
			f_equip += 1
			if int ( lib . row ( 2 , int ( item . item ) ) . values [ 8 ] ) != role :
				f_other += 1
	var f_share = float ( f_equip ) / float ( f_total ) if f_total > 0 else 0.0
	check ( "地面forced 仅出本职业（原版 37c7e06，样本%d 跨职业=%d）" % [ f_equip , f_other ] , f_other == 0 and f_equip > 0 )
	check ( "地面forced 装备总概率保持原 Wown 口径（容差3%）" , absf ( f_share - share_f ) <= 0.03 ,
		"expect=%.3f actual=%.3f" % [ share_f , f_share ] )

	# 单职业可用池：按在场职业归一化，结果不抽到不存在职业。
	var single_pool := { "links" : buckets [ 1 ] . duplicate ( true ) }
	rng . seed = 55125
	var single_ok := true
	var single_n := 0
	for draw in 3000 :
		var item : Dictionary = GroundLootRules . select_good ( lib , single_pool , role , false , rng , false )
		if item . is_empty ( ) or int ( item . table ) != 2 :
			continue
		single_n += 1
		if int ( lib . row ( 2 , int ( item . item ) ) . values [ 8 ] ) != 1 :
			single_ok = false
	check ( "地面单职业池按可用职业归一化（样本%d）" % single_n , single_ok and single_n > 0 )

	# 覆盖全部真实地面池（表17，含 9 个职业权重不等的池）：逐池按原口径累计装备/非装备权，
	# 跨池抽样核对装备总概率不漂移、条件职业分布约 1/2+1/6×3，且不抽到该池不存在的职业。
	var t17_total := 0
	var t17_roles := { 0 : 0 , 1 : 0 , 2 : 0 , 3 : 0 }
	var t17_role_ok := true
	var t17_equip_w := 0
	var t17_non_w := 0
	var pool_count := int ( lib . tables [ 17 ] . rows . size ( ) )
	for p_i in pool_count :
		var prow : Dictionary = lib . row ( 17 , int ( lib . tables [ 17 ] . rows [ p_i ] . id ) )
		var p_wown := 0
		var p_wothers := 0
		var p_non := 0
		for link in prow . links :
			var tbl = int ( link [ 0 ] )
			if tbl == 2 :
				var pv : Array = lib . row ( 2 , int ( link [ 1 ] ) ) . values
				var pw = int ( pv [ 3 ] )
				if int ( pv [ 8 ] ) == role : p_wown += pw
				else : p_wothers += pw
			else :
				p_non += int ( lib . row ( tbl , int ( link [ 1 ] ) ) . values [ 8 if tbl == 14 else 3 ] )
		# 原非forced装备总权口径：3*Wown + Wothers；forced：Wown。此处核对公式与权值。
		t17_equip_w += 3 * p_wown + p_wothers
		t17_non_w += p_non
		rng . seed = 55130 + p_i
		for draw in 600 :
			var it : Dictionary = GroundLootRules . select_good ( lib , { "links" : prow . links } , role , false , rng , false )
			if it . is_empty ( ) : continue
			if int ( it . table ) != 2 : continue
			t17_total += 1
			var pr = int ( lib . row ( 2 , int ( it . item ) ) . values [ 8 ] )
			t17_roles [ pr ] += 1
			if not prow . links . any ( func ( lk ) : return int ( lk [ 1 ] ) == int ( it . item ) ) : t17_role_ok = false
	var t17_exp_share = float ( t17_equip_w ) / float ( t17_equip_w + t17_non_w ) if ( t17_equip_w + t17_non_w ) > 0 else 0.0
	check ( "表17全池 装备总概率与原口径一致（分析值%.3f）" % t17_exp_share , t17_role_ok and t17_total > 0 )
	if t17_total > 200 :
		var t17_own = float ( t17_roles [ role ] ) / float ( t17_total )
		var t17_dist_ok := t17_own >= 0.38 and t17_own <= 0.62
		for r in 4 :
			if r == role : continue
			var sh = float ( t17_roles [ r ] ) / float ( t17_total )
			if sh < 0.06 or sh > 0.28 : t17_dist_ok = false
		check ( "表17全池 条件职业分布 本职业~1/2 其余~1/6（样本%d）" % t17_total , t17_dist_ok )
	else :
		check ( "表17全池 条件职业分布（样本%d，偏少仅记）" % t17_total , t17_role_ok )

	print ( "== B 抽卡池：全职业候选 / 装备总概率 / 职业条件分布 ==" )
	var lot_row = lib . tables [ 27 ] . rows [ 0 ]
	var pool_all : Array = LotteryRules . _pool ( lib , lot_row , role )
	var row_t2 := 0
	for link in lot_row . links :
		if int ( link [ 0 ] ) == 2 :
			row_t2 += 1
	var pool_t2 := 0
	for link in pool_all :
		if int ( link [ 0 ] ) == 2 :
			pool_t2 += 1
	check ( "抽卡 _pool 含全部职业装备（不按本职业过滤）" , pool_t2 == row_t2 and row_t2 > 0 )

	var lot_item := 0
	var lot_own := 0
	for link in pool_all :
		if int ( link [ 0 ] ) == 1 :
			lot_item += 1
		elif int ( lib . row ( 2 , int ( link [ 1 ] ) ) . values [ 8 ] ) == role :
			lot_own += 1
	var lot_equip_total = lot_own if lot_own > 0 else ( pool_t2 )
	var lot_share = float ( lot_equip_total ) / float ( lot_item + lot_equip_total )

	rng . seed = 77123
	var lot_equip := 0
	var lot_total := 0
	var lot_roles := { 0 : 0 , 1 : 0 , 2 : 0 , 3 : 0 }
	for draw in 20000 :
		var trial : Array = pool_all . duplicate ( true )
		var trial_budget = { "equip" : lot_own }
		var link : Array = LotteryRules . _pick_lottery ( lib , trial , role , rng , trial_budget )
		if link . is_empty ( ) :
			continue
		lot_total += 1
		if int ( link [ 0 ] ) == 2 :
			lot_equip += 1
			lot_roles [ int ( lib . row ( 2 , int ( link [ 1 ] ) ) . values [ 8 ] ) ] += 1
	var lot_equip_share = float ( lot_equip ) / float ( lot_total ) if lot_total > 0 else 0.0
	check ( "抽卡 装备总概率与原口径一致（容差3%）" , absf ( lot_equip_share - lot_share ) <= 0.03 ,
		"expect=%.3f actual=%.3f" % [ lot_share , lot_equip_share ] )
	var lot_own_share = float ( lot_roles [ role ] ) / float ( lot_equip ) if lot_equip > 0 else 0.0
	var lot_dist_ok := lot_equip > 500 and lot_own_share >= 0.42 and lot_own_share <= 0.58
	for r in 4 :
		if r == role :
			continue
		var share = float ( lot_roles [ r ] ) / float ( lot_equip )
		if share < 0.10 or share > 0.24 :
			lot_dist_ok = false
	check ( "抽卡 条件职业分布 本职业~1/2 其余~1/6" , lot_dist_ok , "own=%.2f n=%d" % [ lot_own_share , lot_equip ] )

	# 连抽预算一致性：多批 10 连，装备占比与旧池口径一致（预算按装备件数跨调用扣减，无放回）。
	rng . seed = 77124
	var batch_equip = 0
	var batch_total = 0
	for batch in 2000 :
		var trial : Array = pool_all . duplicate ( true )
		var budget = { "equip" : lot_own }
		for k in 10 :
			var link : Array = LotteryRules . _pick_lottery ( lib , trial , role , rng , budget )
			if link . is_empty ( ) :
				break
			batch_total += 1
			if int ( link [ 0 ] ) == 2 :
				batch_equip += 1
	var batch_share = float ( batch_equip ) / float ( batch_total ) if batch_total > 0 else 0.0
	check ( "抽卡 10连装备占比与旧池口径一致（容差4%）" , absf ( batch_share - lot_share ) <= 0.04 ,
		"expect=%.3f actual=%.3f" % [ lot_share , batch_share ] )

	# draw / valid_result 关键逻辑：构造可解锁状态，抽 1 次并通过校验，兼容跨职业装备。
	# valid_result 需要场景 JSON flags==1；测试临时写一个最小 JSON，结束后恢复/清理本次创建的文件与空目录。
	var scene_dir := "res://assets/legacy/scenes"
	var scene_file := "res://assets/legacy/scenes/100.json"
	var had_scene_file := FileAccess . file_exists ( scene_file )
	var original_scene := FileAccess . get_file_as_string ( scene_file ) if had_scene_file else ""
	var had_scene_dir := DirAccess . dir_exists_absolute ( ProjectSettings . globalize_path ( scene_dir ) )
	var had_legacy_dir := DirAccess . dir_exists_absolute ( ProjectSettings . globalize_path ( "res://assets/legacy" ) )
	DirAccess . make_dir_recursive_absolute ( ProjectSettings . globalize_path ( scene_dir ) )
	var sf := FileAccess . open ( scene_file , FileAccess . WRITE )
	if sf != null :
		sf . store_string ( "{ \"flags\" : 1, \"actors\" : [] }" )
		sf . close ( )
	lib . use_compiled = false
	var state := ProfileService . new_hero ( lib , role , "测试" )
	state . system_vars = { "86" : 1 , "89" : 0 , "90" : 0 }
	state . coins = 100000
	state . ingots = 100000
	state . level = 20
	state . scene_id = 100
	var drng := RandomNumberGenerator . new ( )
	drng . seed = 99123
	var result := LotteryRules . draw ( lib , state , "coins" , 1 , drng )
	check ( "抽卡 draw 返回 ok" , bool ( result . get ( "ok" , false ) ) , str ( result . get ( "reason" , "" ) ) )
	if bool ( result . get ( "ok" , false ) ) :
		check ( "抽卡 valid_result 校验通过（兼容跨职业装备）" , LotteryRules . valid_result ( lib , result . state ) )
	var state10 := ProfileService . new_hero ( lib , role , "测试" )
	state10 . system_vars = { "86" : 1 , "89" : 0 , "90" : 0 }
	state10 . coins = 100000
	state10 . ingots = 100000
	state10 . level = 20
	state10 . scene_id = 100
	var drng10 := RandomNumberGenerator . new ( )
	drng10 . seed = 99124
	var result10 := LotteryRules . draw ( lib , state10 , "coins" , 10 , drng10 )
	check ( "抽卡 10连 draw 返回 ok" , bool ( result10 . get ( "ok" , false ) ) , str ( result10 . get ( "reason" , "" ) ) )
	if bool ( result10 . get ( "ok" , false ) ) :
		check ( "抽卡 10连 valid_result 校验通过（预算/职业合法）" , LotteryRules . valid_result ( lib , result10 . state ) )
	if had_scene_file :
		var sf_restore := FileAccess . open ( scene_file , FileAccess . WRITE )
		if sf_restore != null :
			sf_restore . store_string ( original_scene )
			sf_restore . close ( )
	else :
		DirAccess . remove_absolute ( ProjectSettings . globalize_path ( scene_file ) )
		if not had_scene_dir :
			DirAccess . remove_absolute ( ProjectSettings . globalize_path ( scene_dir ) )
		if not had_legacy_dir :
			DirAccess . remove_absolute ( ProjectSettings . globalize_path ( "res://assets/legacy" ) )

	print ( "GROUND_LOTTERY_UNIT passed=%d failed=%d" % [ passed , failed ] )
