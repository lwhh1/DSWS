class_name LegacyGodFight
extends LegacyForm
signal mode_chosen ( mode : int )
signal closed
const POSTER_ROOT = "res://assets/ui_art/god_fight/"
const POSTER_FILES = [ "immortal_demon-boss.png" , "evade_edge-boss.png" , "twin_ghosts-boss.png" , "single_rush-boss.png" , "double_rush-boss-v2.png" , "triple_rush-boss.png" , "quadruple_rush-boss.png" , "quintuple_rush-boss.png" , "grand_slam-boss.png" ]
const MODE_TITLE = preload ( "res://presentation/god_fight_mode_title.gd" )
const POSTER_CLARITY = preload ( "res://presentation/god_fight_poster.gdshader" )
var cards : Array [ Button ] = [ ]
var rush_cards : Array [ Button ] = [ ]
var tabs : Array [ Button ] = [ ]
var prices : Array [ Label ] = [ ]
var classic_page : Control
var rush_page : Control
var footer : Label
var posters : Array [ Control ] = [ ]
var classic_posters : Array [ Control ] = [ ]
var rush_posters : Array [ Control ] = [ ]
var selected_page = 0
var subpages = [ 0 , 0 ]
var pager_label : Label
var previous_button : Button
var next_button : Button
var grand_card : Button
func open ( content : LegacyLibrary , level : int ) -> void :
 configure ( content , 44 )
 mouse_filter = Control . MOUSE_FILTER_STOP
 ImperialPageSkin . shell ( self , "斗神殿" , "群神争锋  ·  挑战诸天首领" )
 nodes [ 7 ] = ImperialPageSkin . button ( self , "×" , Rect2 ( 1163 , 52 , 46 , 42 ) , func ( ) : closed . emit ( ) )
 ImperialPageSkin . label ( self , "当前等级  %d" % level , Rect2 ( 908 , 65 , 238 , 34 ) , 22 , ImperialPageSkin . GOLD , true )
 for index in 2 :
  tabs . append ( ImperialPageSkin . button ( self , [ "经典挑战" , "连战挑战" ] [ index ] , Rect2 ( 79 + 218 * index , 131 , 206 , 40 ) , select_page . bind ( index ) , false , true ) )
 classic_page = _page ( )
 rush_page = _page ( )
 _build_classic ( level )
 _build_rush ( )
 footer = ImperialPageSkin . label ( self , "" , Rect2 ( 522 , 133 , 470 , 32 ) , 16 , ImperialPageSkin . MUTED , true )
 previous_button = ImperialPageSkin . button ( self , "‹" , Rect2 ( 1004 , 131 , 44 , 40 ) , func ( ) : change_subpage ( -1 ) )
 pager_label = ImperialPageSkin . label ( self , "" , Rect2 ( 1054 , 133 , 84 , 36 ) , 20 , ImperialPageSkin . GOLD , true )
 next_button = ImperialPageSkin . button ( self , "›" , Rect2 ( 1144 , 131 , 44 , 40 ) , func ( ) : change_subpage ( 1 ) )
 select_page ( 0 )
func _page ( ) -> Control :
 var page = Control . new ( )
 page . size = size
 page . mouse_filter = Control . MOUSE_FILTER_IGNORE
 page . z_index = 12
 add_child ( page )
 return page
func select_page ( index : int ) -> void :
 selected_page = index
 classic_page . visible = index == 0
 rush_page . visible = index == 1
 for tab in tabs . size ( ) : tabs [ tab ] . set_pressed_no_signal ( tab == index )
 footer . text = "经典试炼 · 大满贯集结全部13名首领" if index == 0 else "每次入场50元宝 · 层间不重复扣费 · 装备锁定"
 _update_pages ( )
func change_subpage ( direction : int ) -> void :
 var count = ceili ( float ( classic_posters . size ( ) if selected_page == 0 else rush_posters . size ( ) ) / 2 )
 subpages [ selected_page ] = clampi ( int ( subpages [ selected_page ] ) + direction , 0 , count - 1 )
 _update_pages ( )
func _update_pages ( ) -> void :
 for category in 2 :
  var items : Array [ Control ] = classic_posters if category == 0 else rush_posters
  for index in items . size ( ) : items [ index ] . visible = index / 2 == int ( subpages [ category ] )
 var count = ceili ( float ( classic_posters . size ( ) if selected_page == 0 else rush_posters . size ( ) ) / 2 )
 pager_label . text = "%d / %d" % [ int ( subpages [ selected_page ] ) + 1 , count ]
 previous_button . disabled = int ( subpages [ selected_page ] ) == 0
 next_button . disabled = int ( subpages [ selected_page ] ) == count - 1
func reveal_mode ( mode : int ) -> Button :
 if mode < 3 :
  subpages [ 0 ] = mode / 2
  select_page ( 0 )
  return cards [ mode ]
 if mode == BossRushRules . GRAND_SLAM + 3 :
  subpages [ 0 ] = 1
  select_page ( 0 )
  return grand_card
 subpages [ 1 ] = ( mode - 3 ) / 2
 select_page ( 1 )
 return rush_cards [ mode - 3 ]
func _build_classic ( level : int ) -> void :
 for mode in 3 :
  var values : Array = GodFightRules . offer ( library , level , mode ) . values
  var poster = _poster ( classic_page , mode , Rect2 ( 66 + 584 * ( mode % 2 ) , 181 , 564 , 508 ) )
  classic_posters . append ( poster )
  _art_title ( poster , GodFightRules . NAMES [ mode ] )
  _readability ( poster , Rect2 ( 16 , 357 , 532 , 133 ) , false )
  var description = [ "多首领挑战 · 紫色以上装备" , "限时击败首领 · 高级斗魂碎片" , "独战黑白无常 · 顶级装备掉落" ] [ mode ]
  ImperialPageSkin . label ( poster , description , Rect2 ( 24 , 395 , 516 , 26 ) , 20 , ImperialPageSkin . INK , true )
  ImperialPageSkin . rule ( poster , Rect2 ( 32 , 424 , 500 , 1 ) )
  var minimum = [ 20 , 30 , 40 ] [ mode ]
  ImperialPageSkin . label ( poster , "%d 级开启" % minimum , Rect2 ( 24 , 427 , 235 , 27 ) , 18 , ImperialPageSkin . MUTED if level >= minimum else ImperialPageSkin . ROSE , true )
  prices . append ( ImperialPageSkin . label ( poster , "%d %s" % [ int ( values [ 4 ] ) , "铜钱" if int ( values [ 2 ] ) == 0 else "元宝" ] , Rect2 ( 276 , 427 , 264 , 27 ) , 19 , ImperialPageSkin . GOLD , true ) )
  var enter = ImperialPageSkin . button ( poster , "进入挑战" , Rect2 ( 40 , 453 , 484 , 45 ) , func ( ) : mode_chosen . emit ( mode ) , true )
  enter . name = "GodFightMode%d" % mode
  cards . append ( enter )
 var poster = _challenge_poster ( classic_page , BossRushRules . GRAND_SLAM , 650 )
 classic_posters . append ( poster )
func _build_rush ( ) -> void :
 for mode in 5 :
  var x = 358 if mode == 4 else 66 + 584 * ( mode % 2 )
  rush_posters . append ( _challenge_poster ( rush_page , mode , x ) )
func _challenge_poster ( parent : Control , mode : int , x : int ) -> Control :
 var poster = _poster ( parent , mode + 3 , Rect2 ( x , 181 , 564 , 508 ) )
 _art_title ( poster , BossRushRules . NAMES [ mode ] )
 _readability ( poster , Rect2 ( 16 , 336 , 532 , 154 ) , false )
 var summary = "%d 层 · 每层 %d 名首领 · 气血×%s" % [ BossRushRules . floor_count ( mode ) , BossRushRules . group_size ( mode ) , str ( BossRushRules . hp_multiplier ( mode ) ) ]
 if mode == BossRushRules . GRAND_SLAM : summary = "13 名首领同场 · 全部属性与人物一致"
 ImperialPageSkin . label ( poster , summary , Rect2 ( 24 , 366 , 516 , 28 ) , 21 , ImperialPageSkin . GOLD , true )
 var rule = "其余属性与入场人物一致 · 挑战期间锁定装备"
 if mode == BossRushRules . GRAND_SLAM : rule = "全首领击败后结算 · 挑战期间锁定背包及装备"
 ImperialPageSkin . label ( poster , rule , Rect2 ( 24 , 397 , 516 , 25 ) , 17 , ImperialPageSkin . INK , true )
 var drops = "绿装15% · 粉装8% · 碎片36% · 金装15% · 橙装21% · 红装5%" if mode == 0 else "绿装15% · 粉装10% · 碎片35% · 金装15% · 橙装20% · 红装5%"
 ImperialPageSkin . label ( poster , drops , Rect2 ( 24 , 424 , 516 , 25 ) , 15 , RedEquipmentRules . COLOR , true )
 var enter = ImperialPageSkin . button ( poster , "%d元宝 · 进入挑战" % BossRushRules . entry_cost ( mode ) , Rect2 ( 40 , 453 , 484 , 45 ) , func ( ) : mode_chosen . emit ( mode + 3 ) , true )
 enter . name = "BossRushMode%d" % mode
 if mode == BossRushRules . GRAND_SLAM : grand_card = enter
 else : rush_cards . append ( enter )
 return poster
func _poster ( parent : Control , index : int , area : Rect2 ) -> Control :
 var poster = Control . new ( )
 poster . name = "ModePoster%d" % index
 poster . position = area . position
 poster . size = area . size
 poster . clip_contents = true
 poster . mouse_filter = Control . MOUSE_FILTER_IGNORE
 parent . add_child ( poster )
 posters . append ( poster )
 ImperialPageSkin . picture ( poster , "card.png" , Rect2 ( Vector2 . ZERO , area . size ) )
 var painting = TextureRect . new ( )
 painting . name = "Painting"
 painting . texture = load ( POSTER_ROOT + POSTER_FILES [ index ] )
 painting . expand_mode = TextureRect . EXPAND_IGNORE_SIZE
 painting . stretch_mode = TextureRect . STRETCH_KEEP_ASPECT_COVERED
 painting . position = Vector2 ( 16 , 49 )
 painting . size = Vector2 ( area . size . x - 32 , area . size . y - 67 )
 painting . texture_filter = CanvasItem . TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
 var clarity = ShaderMaterial . new ( )
 clarity . shader = POSTER_CLARITY
 painting . material = clarity
 painting . mouse_filter = Control . MOUSE_FILTER_IGNORE
 painting . z_index = 2
 poster . add_child ( painting )
 _readability ( poster , Rect2 ( 16 , 49 , area . size . x - 32 , 61 ) , false , true )
 return poster
func _art_title ( poster : Control , caption : String ) -> void :
 var title = MODE_TITLE . new ( )
 title . setup ( caption , Rect2 ( 22 , 42 , poster . size . x - 44 , 60 ) )
 poster . add_child ( title )
func _readability ( parent : Control , area : Rect2 , horizontal : bool , reverse : bool = false ) -> void :
 var gradient = Gradient . new ( )
 gradient . offsets = PackedFloat32Array ( [ 0 , 0.25 , 1 ] )
 gradient . colors = PackedColorArray ( [ Color ( 0.015 , 0.035 , 0.065 , 0 ) , Color ( 0.015 , 0.035 , 0.065 , 0.6 ) , Color ( 0.015 , 0.035 , 0.065 , 0.96 ) ] )
 if reverse : gradient . colors = PackedColorArray ( [ Color ( 0.015 , 0.035 , 0.065 , 0.9 ) , Color ( 0.015 , 0.035 , 0.065 , 0.6 ) , Color ( 0.015 , 0.035 , 0.065 , 0 ) ] )
 var texture = GradientTexture2D . new ( )
 texture . gradient = gradient
 texture . fill_from = Vector2 . ZERO
 texture . fill_to = Vector2 . RIGHT if horizontal else Vector2 . DOWN
 var shade = TextureRect . new ( )
 shade . texture = texture
 shade . position = area . position
 shade . size = area . size
 shade . mouse_filter = Control . MOUSE_FILTER_IGNORE
 shade . z_index = 18
 parent . add_child ( shade )
