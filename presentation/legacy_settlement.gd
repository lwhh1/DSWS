class_name LegacySettlement
extends LegacyForm
signal action_requested ( command : String , slot : int )
signal sound_requested ( handle : int )
signal finished
signal intro_finished
const CHESTS = [ 32 , 34 , 33 , 35 , 10 ]
const SHADOWS = [ 28 , 30 , 29 , 31 ]
const STARS = [ 13 , 15 , 14 , 16 ]
const LEFT_IMAGES = [ 4 , 5 , 6 ]
const GREEN = Color ( "91e4bf" )
const GOLD = Color ( "f8d58a" )
var record : Dictionary
var profile : Dictionary
var strings : Dictionary
var _grade : int
var _busy : bool = true
var _currency_prompt : LegacyConfirmation
var _reward_popup : LegacyForm
var _detail : LegacyItemDetail
var _pending_awards : Array = [ ]
var _opening : int = 0
static func prefetch_resume ( content : LegacyLibrary , saved : Dictionary ) -> void :
 if not content . prefetch_enabled or saved . is_empty ( ) or bool ( saved . closed ) or saved . opened . is_empty ( ) : return
 var left_widgets : Array = content . read_json ( "ui/forms.json" ) . forms [ 36 ] . widgets
 var bases : Array [ String ] = [ ]
 for id in LEFT_IMAGES :
  var widget : Dictionary = left_widgets [ id ]
  var animation = int ( widget . animation )
  var action = int ( widget . action )
  if animation < 0 or action < 0 : continue
  var animation_record = content . animation ( animation , true )
  if LegacyLibrary . action_frame_count ( animation_record , action ) <= 0 : action = 0
  if LegacyLibrary . action_frame_count ( animation_record , action ) <= 0 : continue
  var frame = int ( animation_record . timeline [ int ( animation_record . action_offsets [ action ] ) / 2 ] [ 1 ] )
  for graphic in LegacyLibrary . frame_atlases ( animation_record , frame ) :
   var base = content . graphic_path ( "ui" ) + str ( graphic )
   if not bases . has ( base ) : bases . append ( base )
 content . prefetch_atlases ( bases , "settlement_left" )
func open ( content : LegacyLibrary , saved : Dictionary , current_profile : Dictionary ) -> void :
 configure ( content , 36 )
 widgets = widgets . duplicate ( true )
 widgets [ 1 ] . merge ( { "x" : 164 , "y" : 288 , "width" : 210 , "height" : 209 } , true )
 widgets [ 12 ] . merge ( { "x" : 191 , "y" : 330 , "width" : 156 , "height" : 132 } , true )
 for index in STARS . size ( ) :
  widgets [ STARS [ index ] ] . merge ( { "x" : 112 + index * 86 , "y" : 523 , "width" : 54 , "height" : 53 } , true )
 for index in 3 :
  var caption_id : int = [ 17 , 25 , 26 ] [ index ]
  var value_id : int = [ 18 , 23 , 24 ] [ index ]
  widgets [ caption_id ] . merge ( { "x" : 83 , "y" : 116 + index * 56 , "width" : 236 , "height" : 36 } , true )
  widgets [ value_id ] . merge ( { "x" : 316 , "y" : 116 + index * 56 , "width" : 136 , "height" : 36 } , true )
 widgets [ 19 ] . merge ( { "x" : 608 , "y" : 102 , "width" : 192 , "height" : 40 } , true )
 widgets [ 20 ] . merge ( { "x" : 617 , "y" : 308 , "width" : 179 , "height" : 38 } , true )
 widgets [ 21 ] . merge ( { "x" : 938 , "y" : 104 , "width" : 206 , "height" : 36 } , true )
 widgets [ 22 ] . merge ( { "x" : 861 , "y" : 308 , "width" : 319 , "height" : 38 } , true )
 widgets [ 27 ] . merge ( { "x" : 1155 , "y" : 104 , "width" : 40 , "height" : 36 } , true )
 widgets [ 36 ] . merge ( { "x" : 668 , "y" : 632 , "width" : 201 , "height" : 50 } , true )
 widgets [ 37 ] . merge ( { "x" : 927 , "y" : 632 , "width" : 215 , "height" : 50 } , true )
 mouse_filter = Control . MOUSE_FILTER_STOP
 z_index = 100
 record = saved
 profile = current_profile
 _grade = SettlementRules . evaluation ( library , record )
 strings = library . read_json ( "ui/strings.json" )
 _add_dim ( self , 204 )
 var stats = ProfilePageSkin . artwork ( self , "panel" , Rect2 ( 35 , 63 , 467 , 624 ) )
 stats . name = "SettlementStats"
 var awards = ProfilePageSkin . artwork ( self , "panel" , Rect2 ( 522 , 63 , 722 , 624 ) )
 awards . name = "SettlementChests"
 ProfilePageSkin . heading ( self , "通关结算" , Rect2 ( 436 , 17 , 408 , 66 ) , 36 , 45 )
 for row in 3 :
  ProfilePageSkin . inset ( self , Rect2 ( 63 , 112 + row * 56 , 411 , 43 ) )
 for slot in SettlementRules . SMALL_COUNT :
  var area = block ( CHESTS [ slot ] ) . grow ( 8 )
  ProfilePageSkin . artwork ( self , "product-card" , area )
 var featured = ProfilePageSkin . artwork ( self , "dialogue" , Rect2 ( 601 , 349 , 604 , 252 ) )
 featured . modulate . a = 0.92
 for id in LEFT_IMAGES : image ( id )
 for id in [ 4 , 5 , 6 ] : nodes [ id ] . modulate . a = 0.0
 for row in [ [ 17 , 18 , strings . GT_HIT_NUMBER , str ( int ( record . hits ) ) ] ,
   [ 25 , 23 , strings . GT_COMBO , str ( int ( record . combo ) ) ] ,
   [ 26 , 24 , strings . GT_RESIDUE_HP , "%d%%" % int ( record . hp_percent ) ] ] :
  label ( row [ 0 ] , row [ 2 ] , 24 )
  var value = label ( row [ 1 ] , row [ 3 ] , 27 , HORIZONTAL_ALIGNMENT_RIGHT )
  value . add_theme_color_override ( "font_color" , GREEN )
 if int ( record . get ( "blessing" , 0 ) ) > 0 :
  var area = Rect2 ( 70 , 602 , 398 , 51 )
  ProfilePageSkin . inset ( self , area , 0 , true )
  var blessing = ProfilePageSkin . label ( self , "祝福奖励：%d元宝" % int ( record . blessing ) , area , 24 , GOLD )
  blessing . name = "BlessingReward"
  blessing . horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
  blessing . add_theme_color_override ( "font_outline_color" , Color ( "20131a" ) )
  blessing . add_theme_constant_override ( "outline_size" , 4 )
  blessing . z_index = 45
 if record . get ( "kind" ) == MoneyStageRules . KIND :
  var coins = ProfilePageSkin . label ( self , "关卡金币：%d" % int ( record . get ( "coins_earned" , 0 ) ) , Rect2 ( 70 , 558 , 398 , 38 ) , 25 , GOLD )
  coins . name = "MoneyCoinsEarned"
  coins . horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
  coins . z_index = 45
 construction_section ( "left_bar" )
func _ready ( ) -> void :
 if not record . opened . is_empty ( ) :
  _capture_construction ( )
  _restore_result ( )
  return
 super . _ready ( )
 var left = block ( 5 ) . get_center ( ) . x + block ( 5 ) . size . x
 var motion = create_tween ( ) . set_parallel ( true )
 _slide ( motion , [ 5 , 25 , 23 ] , - left , 0.0 , 0.1 )
 _slide ( motion , [ 4 , 17 , 18 ] , - left , 0.1 , 0.1 )
 _slide ( motion , [ 6 , 26 , 24 ] , - left , 0.2 , 0.1 )
 var sequence = create_tween ( )
 sequence . tween_interval ( 0.3 )
 sequence . tween_callback ( _build_stamp . bind ( true ) )
 sequence . tween_interval ( 0.8 )
 sequence . tween_callback ( _build_stars . bind ( true ) )
 sequence . tween_interval ( ( _grade + 1 ) * 0.2 )
 sequence . tween_callback ( _build_right_bar . bind ( true ) )
 sequence . tween_interval ( 0.2 )
 sequence . tween_callback ( _build_small_chests . bind ( true ) )
 sequence . tween_interval ( 1.5 )
 sequence . tween_callback ( _build_big_chest . bind ( true ) )
 sequence . tween_interval ( 1.4 )
 sequence . tween_callback ( _finish_intro )
func _restore_result ( ) -> void :
 if DisplayServer . get_name ( ) != "headless" :
  await PresentationTiming . observe ( self , "LegacySettlement" , _construction_started , form_id , construction_profile , nodes [ 5 ] . art )
  if not is_inside_tree ( ) or is_queued_for_deletion ( ) : return
 await get_tree ( ) . process_frame
 if not is_inside_tree ( ) or is_queued_for_deletion ( ) : return
 var rating_started = Time . get_ticks_usec ( )
 _build_stamp ( )
 _build_stars ( )
 _build_right_bar ( )
 var rating_usec = Time . get_ticks_usec ( ) - rating_started
 var chests_started = Time . get_ticks_usec ( )
 _build_small_chests ( )
 _build_big_chest ( )
 for key in record . opened :
  var slot = int ( key )
  var chest : LegacyUIButton = nodes [ CHESTS [ slot ] ]
  chest . art . show_sequence ( chest . normal_action + 1 , chest . art . record . action_lengths [ chest . normal_action + 1 ] - 1 )
  _finish_chest ( slot )
 _finish_intro ( { "rating_started_ms" : snappedf ( ( rating_started - _construction_started ) / 1000.0 , 0.001 ) ,
  "rating_build_ms" : snappedf ( rating_usec / 1000.0 , 0.001 ) ,
  "chest_build_ms" : snappedf ( ( Time . get_ticks_usec ( ) - chests_started ) / 1000.0 , 0.001 ) } )
func _build_stamp ( animated : bool = false ) -> void :
 var emblem = ProfilePageSkin . artwork ( self , "settlement-emblem" , block ( 1 ) )
 emblem . z_index = 1
 nodes [ 1 ] = emblem
 var rank = label ( 12 , [ "C" , "B" , "A" , "S" ] [ _grade ] , 106 , HORIZONTAL_ALIGNMENT_CENTER )
 rank . add_theme_font_override ( "font" , load ( ProfilePageSkin . DISPLAY_FONT ) )
 rank . add_theme_color_override ( "font_color" , GOLD )
 rank . add_theme_color_override ( "font_outline_color" , Color ( "553314" ) )
 rank . add_theme_constant_override ( "outline_size" , 5 )
 if not animated : return
 var motion = create_tween ( ) . set_parallel ( true )
 for id in [ 1 , 12 ] :
  var stamp : Control = nodes [ id ]
  stamp . pivot_offset = stamp . size * 0.5
  stamp . scale = Vector2 . ONE * 3.0
  stamp . hide ( )
  motion . tween_callback ( stamp . show ) . set_delay ( 0.3 )
  motion . tween_property ( stamp , "scale" , Vector2 . ONE , 0.5 ) . set_delay ( 0.3 )
  motion . tween_property ( stamp , "rotation" , TAU * 2.0 , 0.5 ) . set_delay ( 0.3 )
func _build_stars ( animated : bool = false ) -> void :
 for index in _grade + 1 :
  var star = ProfilePageSkin . artwork ( self , "settlement-star" , block ( STARS [ index ] ) )
  star . z_index = int ( widgets [ STARS [ index ] ] . layer )
  nodes [ STARS [ index ] ] = star
 if not animated : return
 _shake_intro ( )
 var motion = create_tween ( ) . set_parallel ( true )
 for index in _grade + 1 :
  var star : Control = nodes [ STARS [ index ] ]
  var onset = index * 0.2
  star . pivot_offset = star . size * 0.5
  star . scale = Vector2 . ONE * 3.0
  star . hide ( )
  motion . tween_callback ( star . show ) . set_delay ( onset )
  motion . tween_property ( star , "scale" , Vector2 . ONE , 0.2 ) . set_delay ( onset ) . set_trans ( Tween . TRANS_BACK ) . set_ease ( Tween . EASE_OUT )
func _build_right_bar ( animated : bool = false ) -> void :
 for id in [ 8 , 11 ] : image ( id )
 for id in [ 8 , 11 ] : nodes [ id ] . hide ( )
 for entry in [ [ 19 , strings . GT_AWARD_BOX ] , [ 20 , strings . GT_EXTRA_AWARD ] ] :
  var title = label ( entry [ 0 ] , entry [ 1 ] , 29 )
  title . add_theme_font_override ( "font" , load ( ProfilePageSkin . DISPLAY_FONT ) )
  title . add_theme_color_override ( "font_color" , GOLD )
 label ( 21 , "免费开启次数" , 22 , HORIZONTAL_ALIGNMENT_RIGHT )
 label ( 22 , strings . GT_S_LEVEL + strings . GT_S_EVALUE , 21 , HORIZONTAL_ALIGNMENT_RIGHT )
 var free_left = SettlementRules . free_small_left ( record )
 _colored_label ( 27 , str ( free_left ) , 24 , GREEN )
 label ( 38 , "点击开启" , 20 , HORIZONTAL_ALIGNMENT_CENTER ) . add_theme_color_override ( "font_color" , ProfilePageSkin . MUTED )
 nodes [ 38 ] . position = Vector2 ( 793 , 272 )
 nodes [ 38 ] . size = Vector2 ( 182 , 27 )
 nodes [ 38 ] . visible = free_left > 0
 if not animated : return
 var motion = create_tween ( ) . set_parallel ( true )
 var right = block ( 8 ) . get_center ( ) . x + block ( 8 ) . size . x
 _slide ( motion , [ 19 , 20 , 21 , 22 , 27 , 38 ] , right , 0.0 , 0.1 )
func _build_small_chests ( animated : bool = false ) -> void :
 var section = image ( 3 )
 section . modulate . a = 0.0
 for id in SHADOWS : image ( id )
 for slot in SettlementRules . SMALL_COUNT :
  var chest = button ( CHESTS [ slot ] , _request . bind ( "open" , slot ) , true )
  chest . feedback = false
 if not animated : return
 var motion = create_tween ( ) . set_parallel ( true )
 var offset = block ( 3 ) . size . x
 _slide ( motion , [ 3 ] , offset , 0.0 , 0.3 )
 for slot in SettlementRules . SMALL_COUNT :
  var onset = ( slot + 1 ) * 0.3
  var pair = [ CHESTS [ slot ] , SHADOWS [ slot ] ]
  _slide ( motion , pair , offset , onset , 0.3 )
  for id in pair :
   var chest : Control = nodes [ id ]
   chest . pivot_offset = chest . size * 0.5
   motion . tween_property ( chest , "rotation" , TAU * 4.0 , 0.3 ) . set_delay ( onset )
func _build_big_chest ( animated : bool = false ) -> void :
 var section = image ( 7 )
 section . modulate . a = 0.0
 image ( 9 , true )
 button ( 10 , _request . bind ( "open" , SettlementRules . SPECIAL ) , true ) . feedback = false
 if not animated : return
 var motion = create_tween ( ) . set_parallel ( true )
 _slide ( motion , [ 7 ] , block ( 7 ) . size . x , 0.0 , 0.2 )
 for id in [ 9 , 10 ] :
  var chest : Control = nodes [ id ]
  chest . pivot_offset = chest . size * 0.5
  chest . scale = Vector2 . ONE * 2.0
  chest . modulate . a = 0.0
  motion . tween_property ( chest , "modulate:a" , 1.0 , 0.5 )
  motion . tween_property ( chest , "scale" , Vector2 . ONE , 0.2 ) . set_delay ( 0.8 ) . set_trans ( Tween . TRANS_BACK ) . set_ease ( Tween . EASE_OUT )
 motion . tween_callback ( _shake_intro ) . set_delay ( 1.2 )
func _finish_intro ( restore_timing : Dictionary = { } ) -> void :
 position = Vector2 . ZERO
 ProfilePageSkin . skin_button ( button ( 36 , _request . bind ( "close" , -1 ) ) , "确认" )
 ProfilePageSkin . skin_button ( button ( 37 , _request . bind ( "all" , -1 ) ) , "一键开启" , true )
 var currency = LegacyActor . new ( )
 var reference : Array = library . row ( 0 , 0 ) . values [ 10 ]
 currency . configure ( library , int ( reference [ 0 ] ) , true , -1 )
 currency . show_sequence ( int ( reference [ 1 ] ) , 0 )
 currency . position = Vector2 ( 1008 , 610 )
 currency . z_index = int ( widgets [ 41 ] . layer )
 add_child ( currency )
 nodes [ 41 ] = currency
 label ( 42 , str ( SettlementRules . price ( library , record ) ) , 20 ) . position = Vector2 ( 1027 , 598 )
 _refresh_labels ( )
 _busy = false
 var timing = { "opened" : record . opened . size ( ) , "ticks_msec" : Time . get_ticks_msec ( ) ,
  "elapsed_ms" : snappedf ( ( Time . get_ticks_usec ( ) - _construction_started ) / 1000.0 , 0.001 ) ,
  "confirm" : geometry ( 36 ) , "open_all" : geometry ( 37 ) }
 if not restore_timing . is_empty ( ) : timing . restore = restore_timing
 print ( "DSXY_SETTLEMENT_INPUT_READY " + JSON . stringify ( timing ) )
 intro_finished . emit ( )
func _slide ( intro : Tween , ids : Array , offset : float , onset : float , duration : float ) -> void :
 for id in ids :
  var item : Control = nodes [ id ]
  var destination = item . position . x
  item . position . x += offset
  intro . tween_property ( item , "position:x" , destination , duration ) . set_delay ( onset ) . set_trans ( Tween . TRANS_BACK ) . set_ease ( Tween . EASE_OUT )
func _shake_intro ( ) -> void :
 sound_requested . emit ( 5009 )
 var tremor = create_tween ( )
 for _repeat in 3 :
  for point in [ Vector2 ( -10 , 0 ) , Vector2 . ZERO , Vector2 ( 0 , 10 ) , Vector2 . ZERO ] :
   tremor . tween_property ( self , "position" , point , 0.02 )
func _add_dim ( parent : Control , opacity : int ) -> void :
 var dim = ColorRect . new ( )
 dim . size = size
 dim . color = Color ( 0 , 0 , 0 , opacity / 255.0 )
 dim . mouse_filter = Control . MOUSE_FILTER_IGNORE
 parent . add_child ( dim )
 GameDisplay . keep_covered ( dim )
func _colored_label ( id : int , value : String , font_size : int , color : Color ) -> void :
 label ( id , value , font_size ) . add_theme_color_override ( "font_color" , color )
func _request ( command : String , slot : int ) -> void :
 if not _busy and not is_instance_valid ( _currency_prompt ) and not is_instance_valid ( _detail ) :
  action_requested . emit ( command , slot )
func request_back ( ) -> void :
 if is_instance_valid ( _detail ) :
  _close_detail ( )
 elif is_instance_valid ( _currency_prompt ) :
  _close_currency ( )
 elif is_instance_valid ( _reward_popup ) :
  _next_award ( )
 else :
  _request ( "close" , -1 )
func confirm_all ( ) -> void :
 _currency_prompt = LegacyConfirmation . new ( )
 _currency_prompt . open_settlement_cost ( library , strings . GT_TOUCH_STATMENT_BOX , SettlementRules . price ( library , record ) )
 _currency_prompt . confirmed . connect ( func ( ) :
  _close_currency ( )
  _request ( "all" , -1 ) )
 _currency_prompt . cancelled . connect ( _close_currency )
 add_child ( _currency_prompt )
func _close_currency ( ) -> void :
 _currency_prompt . hide ( )
 _currency_prompt . queue_free ( )
 _currency_prompt = null
func show_awards ( updated : Dictionary , slots : Array , awards : Array ) -> void :
 record = updated
 _busy = true
 _pending_awards = awards . duplicate ( )
 _opening = slots . size ( )
 if _opening > 0 : sound_requested . emit ( LegacyFeedback . CHEST )
 _refresh_labels ( )
 for slot in slots :
  var chest : LegacyUIButton = nodes [ CHESTS [ slot ] ]
  chest . mouse_filter = Control . MOUSE_FILTER_IGNORE
  chest . art . action_finished . connect ( _on_chest_opened . bind ( slot ) , CONNECT_ONE_SHOT )
  chest . art . play ( chest . normal_action + 1 , false , true )
 if _opening == 0 : _next_award ( )
func _refresh_labels ( ) -> void :
 var free_left = SettlementRules . free_small_left ( record )
 nodes [ 27 ] . text = str ( free_left )
 nodes [ 38 ] . visible = free_left > 0
 nodes [ 9 ] . visible = not record . opened . has ( str ( SettlementRules . SPECIAL ) )
 var remaining = record . opened . size ( ) < CHESTS . size ( ) and not bool ( record . closed )
 for id in [ 37 , 41 , 42 ] : nodes [ id ] . visible = remaining
func _on_chest_opened ( slot : int ) -> void :
 _finish_chest ( slot )
 _opening -= 1
 if _opening == 0 : _next_award ( )
func _finish_chest ( slot : int ) -> void :
 var chest : LegacyUIButton = nodes [ CHESTS [ slot ] ]
 chest . mouse_filter = Control . MOUSE_FILTER_IGNORE
 chest . animated = false
 var good : Dictionary = record . opened [ str ( slot ) ]
 if good . is_empty ( ) : return
 var widget : Dictionary = widgets [ 40 if slot == SettlementRules . SPECIAL else 39 ] . duplicate ( )
 if slot < SettlementRules . SPECIAL :
  widget . x += block ( CHESTS [ slot ] ) . position . x - block ( CHESTS [ 0 ] ) . position . x
 var card = LegacyUIButton . new ( )
 card . configure ( library , widget , false , item_quality ( int ( good . table ) , int ( good . item ) ) )
 card . feedback = false
 item_icon ( int ( good . table ) , int ( good . item ) , card . size * 0.5 , card )
 var reward = QuestRules . reward ( library , int ( good . table ) , int ( good . item ) )
 if reward . kind in [ "coins" , "ingots" , "xp" ] :
  var quantity = ProfilePageSkin . label ( card , str ( int ( reward . quantity ) ) , Rect2 ( -18 , card . size . y - 3 , card . size . x + 36 , 31 ) , 22 , GOLD )
  quantity . name = "RewardQuantity"
  quantity . horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
  quantity . add_theme_constant_override ( "outline_size" , 4 )
 LegacyFeedback . connect_button ( card )
 card . pressed . connect ( func ( ) :
  if not _busy : _show_detail ( good ) )
 add_child ( card )
func _next_award ( ) -> void :
 if is_instance_valid ( _reward_popup ) :
  _reward_popup . hide ( )
  _reward_popup . queue_free ( )
  _reward_popup = null
 if _pending_awards . is_empty ( ) :
  if record . closed : finished . emit ( )
  else : _busy = false
  return
 var award : Dictionary = _pending_awards . pop_front ( )
 var good : Dictionary = record . opened [ str ( int ( award . slot ) ) ]
 _reward_popup = LegacyForm . new ( )
 _reward_popup . configure ( library , 87 )
 _reward_popup . z_index = 200
 _reward_popup . mouse_filter = Control . MOUSE_FILTER_STOP
 _add_dim ( _reward_popup , 125 )
 var panel = Control . new ( )
 panel . size = size
 panel . mouse_filter = Control . MOUSE_FILTER_IGNORE
 panel . pivot_offset = panel . size * 0.5
 _reward_popup . add_child ( panel )
 ProfilePageSkin . artwork ( panel , "panel" , Rect2 ( 340 , 157 , 600 , 416 ) )
 ProfilePageSkin . heading ( panel , "获得奖励" , Rect2 ( 480 , 170 , 320 , 57 ) , 32 )
 var platform = ProfilePageSkin . artwork ( panel , "settlement-emblem" , Rect2 ( 545 , 250 , 190 , 190 ) )
 platform . modulate . a = 0.82
 var item = QuestRules . reward ( library , int ( good . table ) , int ( good . item ) )
 var caption = str ( item . name )
 if item . kind in [ "coins" , "ingots" , "xp" ] : caption += " × %d" % int ( item . quantity )
 var item_name = ProfilePageSkin . label ( panel , caption , Rect2 ( 411 , 433 , 458 , 43 ) , 23 , GOLD )
 item_name . horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
 var quality = _reward_popup . item_quality ( int ( good . table ) , int ( good . item ) )
 if quality >= 6 :
  item_name . add_theme_color_override ( "font_color" , RedEquipmentRules . COLOR if quality == 7 else PinkEquipmentRules . COLOR )
  _reward_popup . image ( 5 , true ) . art . material = LegacyInventory . RED_GLOW if quality == 7 else LegacyInventory . PINK_GLOW
 if quality == 4 : _reward_popup . image ( 6 , true )
 elif quality == 5 : _reward_popup . image ( 5 , true )
 var card = _reward_popup . button ( 4 , _show_detail . bind ( good ) )
 card . feedback = false
 card . art . show_sequence ( card . normal_action , quality )
 _reward_popup . item_icon ( int ( good . table ) , int ( good . item ) , card . size * 0.5 , card )
 ProfilePageSkin . skin_button ( _reward_popup . button ( 7 , _next_award ) , "确认领取" , true )
 for node in _reward_popup . nodes . values ( ) :
  node . z_index += 9
  node . reparent ( panel , false )
 add_child ( _reward_popup )
 panel . scale = Vector2 . ONE * 0.01
 panel . create_tween ( ) . set_trans ( Tween . TRANS_ELASTIC ) . set_ease ( Tween . EASE_OUT ) . tween_property ( panel , "scale" , Vector2 . ONE , 0.4 )
func _show_detail ( good : Dictionary ) -> void :
 if is_instance_valid ( _detail ) : return
 var selected = QuestRules . reward ( library , int ( good . table ) , int ( good . item ) )
 if int ( good . table ) == 2 :
  var random = RandomNumberGenerator . new ( )
  random . seed = int ( good . seed )
  selected . instance = EquipmentRules . create ( library , int ( good . item ) , 0 , random )
 _detail = LegacyItemDetail . new ( )
 _detail . open ( library , selected , profile , null , true )
 _detail . closed . connect ( _close_detail )
 add_child ( _detail )
func _close_detail ( ) -> void :
 _detail . hide ( )
 _detail . queue_free ( )
 _detail = null
