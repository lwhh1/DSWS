class_name LegacyEquipmentWiki
extends Control
const BROWN = Color ( "e4b474" )
const STAT_NAMES = { "max_hp" : "GT_MAXHP" , "max_resource" : "GT_MAXMP" , "attack" : "GT_ATTACK" , "defense" : "GT_DEFENCE" , "attack_percent" : "GT_MORALE" , "defense_percent" : "GT_CONSTITUTION" , "hit" : "GT_HIT" , "dodge" : "GT_DODGE" , "critical" : "GT_CRIT" }
var labels : Dictionary = { }
var attribute_labels : Array [ LegacyWikiLabel ] = [ ]
var rare_labels : Array [ LegacyWikiLabel ] = [ ]
var mount_labels : Array [ LegacyWikiLabel ] = [ ]
var suit_labels : Array [ LegacyWikiLabel ] = [ ]
var special_labels : Array [ LegacyWikiLabel ] = [ ]
var comparisons : Dictionary = { }
var socket_icons : Array [ LegacyActor ] = [ ]
var socket_boxes : Array [ Rect2 ] = [ ]
var scroll = ScrollContainer . new ( )
var attributes = Control . new ( )
var footer = Control . new ( )
var title_background : TextureRect
var separators : Array [ TextureRect ] = [ ]
var icon : LegacyActor
var quality_frame : LegacyActor
var stars : Array [ LegacyActor ] = [ ]
var _icon_size : Vector2
var _star_box : Rect2
var construction_metrics : Dictionary = { "text_configure_usec" : { } , "text_measure_usec" : { } , "text_attach_usec" : { } , "image_load_usec" : 0 , "layout_usec" : 0 }
func configure ( library : LegacyLibrary , item : Dictionary , profile : Dictionary , dimensions : Vector2 ) -> void :
 size = dimensions
 mouse_filter = Control . MOUSE_FILTER_STOP
 var values : Array = library . row ( 2 , int ( item . id ) ) . values
 var strings : Dictionary = library . read_json ( "ui/strings.json" )
 var quality = clampi ( int ( values [ 2 ] ) , 0 , LegacySundryWiki . QUALITY_COLORS . size ( ) - 1 )
 var color : Color = LegacySundryWiki . QUALITY_COLORS [ quality ]
 title_background = _image ( self , "biaotidi.png" )
 title_background . z_index = -1
 var qualities : Array = item . get ( "strengthen_qualities" , [ ] )
 var name_text = str ( values [ 0 ] ) + ( " +%d" % qualities . size ( ) if not qualities . is_empty ( ) else "" )
 _text ( self , "name" , name_text , 30 , color , 0 ) . horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
 icon = LegacyActor . new ( )
 icon . configure ( library , int ( values [ 7 ] [ 0 ] ) )
 icon . show_sequence ( int ( values [ 7 ] [ 1 ] ) , 0 )
 EquipmentIconStyle . apply ( icon , library , 2 , int ( item . id ) )
 var box : Array = icon . record . body_boxes [ int ( icon . record . frame_box_indices [ icon . frame_id ] [ 0 ] ) ]
 _icon_size = Vector2 ( float ( box [ 2 ] ) - float ( box [ 0 ] ) , float ( box [ 3 ] ) - float ( box [ 1 ] ) )
 icon . z_index = 1
 add_child ( icon )
 quality_frame = LegacyActor . new ( )
 quality_frame . configure ( library , 10 , true )
 quality_frame . show_sequence ( 19 , quality )
 add_child ( quality_frame )
 var role_names = [ strings . GT_GOD , strings . GT_MONKEY , strings . GT_FOX , strings . GT_BONE ]
 var right_x = 15 + _icon_size . x
 _text ( self , "occupation" , strings . GT_OCCUPATION + str ( role_names [ int ( values [ 8 ] ) ] ) , 18 , BROWN if int ( values [ 8 ] ) == int ( profile . hero ) else Color . RED , right_x )
 _text ( self , "level_caption" , strings . GT_NEEDLEVEL , 24 , BROWN , right_x )
 _text ( self , "level" , str ( int ( values [ 5 ] ) ) , 24 , BROWN if int ( profile . level ) >= int ( values [ 5 ] ) else Color . RED , 0 )
 var slot_keys = [ "GT_WEAPON" , "GT_BODYARMOR" , "GT_SHOULDERARMOR" , "GT_BELT" , "GT_SHOE" ]
 _text ( self , "slot" , strings [ slot_keys [ int ( values [ 11 ] ) ] ] , 24 , Color ( "f4a701" ) , 0 ) . horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
 _text ( self , "power_caption" , strings . GT_COMBAT , 24 , BROWN , right_x )
 _text ( self , "power" , str ( EquipmentRules . instance_power ( library , item ) ) , 24 , Color . WHITE , 0 )
 var star_animation = int ( library . row ( 0 , 0 ) . values [ 18 ] [ 0 ] )
 for index in int ( values [ 34 ] ) :
  var star = LegacyActor . new ( )
  star . configure ( library , star_animation )
  star . show_sequence ( [ 12 , 7 , 8 , 9 ] [ int ( qualities [ index ] ) ] if index < qualities . size ( ) else 10 , 0 )
  var star_body : Array = star . record . body_boxes [ int ( star . record . frame_box_indices [ star . frame_id ] [ 0 ] ) ]
  _star_box = Rect2 ( float ( star_body [ 0 ] ) , float ( star_body [ 1 ] ) , float ( star_body [ 2 ] ) - float ( star_body [ 0 ] ) , float ( star_body [ 3 ] ) - float ( star_body [ 1 ] ) )
  add_child ( star )
  stars . append ( star )
 separators . append ( _image ( self , "xian.png" ) )
 scroll . horizontal_scroll_mode = ScrollContainer . SCROLL_MODE_DISABLED
 scroll . vertical_scroll_mode = ScrollContainer . SCROLL_MODE_SHOW_NEVER
 attributes . mouse_filter = Control . MOUSE_FILTER_PASS
 scroll . add_child ( attributes )
 add_child ( scroll )
 _text ( attributes , "base_caption" , strings . GT_NORMALPROPERTY + strings . GT_COLON , 24 , BROWN , 10 )
 var equipped : Dictionary = { }
 var equipped_uid = int ( profile . get ( "equipped" , { } ) . get ( str ( int ( values [ 11 ] ) ) , -1 ) )
 for candidate in profile . get ( "equipment" , [ ] ) :
  if int ( candidate . uid ) == equipped_uid :
   equipped = candidate
   break
 for key in STAT_NAMES :
  var value = int ( item . get ( "base_stats" , item . get ( "stats" , { } ) ) . get ( key , 0 ) )
  if value <= 0 : continue
  var displayed = ( "%.2f" % ( float ( value ) / 100.0 ) ) . trim_suffix ( "0" ) . trim_suffix ( "0" ) . trim_suffix ( "." ) + "%" if key == "critical" else str ( value )
  var strengthened = int ( item . get ( "stats" , { } ) . get ( key , 0 ) ) - value
  if key in [ "attack" , "defense" ] and strengthened > 0 : displayed += "(+%d)" % strengthened
  var label = _text ( attributes , key , strings [ STAT_NAMES [ key ] ] + strings . GT_PLUS + displayed , 20 , Color . WHITE , 20 )
  attribute_labels . append ( label )
  var difference = value - int ( equipped . get ( "base_stats" , equipped . get ( "stats" , { } ) ) . get ( key , 0 ) )
  if difference != 0 : _add_comparison ( library , key , label , difference )
 var socket_count = clampi ( int ( item . get ( "socket_count" , 0 ) ) , 0 , EquipmentRules . MAX_SOCKETS )
 if socket_count > 0 :
  _text ( attributes , "mount_caption" , "镶嵌属性" + strings . GT_COLON , 24 , BROWN , 10 )
  var gems : Array = item . get ( "gems" , [ ] )
  for index in socket_count :
   var gem_id = int ( gems [ index ] ) if index < gems . size ( ) else -1
   var socket = LegacyActor . new ( )
   if gem_id >= 0 :
    var reference : Array = library . row ( 1 , gem_id ) . values [ 4 ]
    socket . configure ( library , int ( reference [ 0 ] ) )
    socket . show_sequence ( int ( reference [ 1 ] ) , 0 )
    socket . scale = Vector2 ( 0.3 , 0.3 )
   else :
    socket . configure ( library , star_animation )
    socket . show_sequence ( 11 , 0 )
   var body : Array = socket . record . body_boxes [ int ( socket . record . frame_box_indices [ socket . frame_id ] [ 0 ] ) ]
   socket_boxes . append ( Rect2 ( Vector2 ( float ( body [ 0 ] ) , float ( body [ 1 ] ) ) * socket . scale , Vector2 ( float ( body [ 2 ] ) - float ( body [ 0 ] ) , float ( body [ 3 ] ) - float ( body [ 1 ] ) ) * socket . scale ) )
   attributes . add_child ( socket )
   socket_icons . append ( socket )
  _text ( attributes , "socket_caption" , strings . GT_MOSAICHOLENUM , 20 , Color . WHITE , 20 )
  _text ( attributes , "socket_count" , str ( socket_count ) , 20 , Color ( "0ed600" ) , 0 )
  var mounted = EquipmentRules . mounted_stats ( library , item )
  for key in EquipmentRules . GEM_COLUMNS :
   var value = int ( mounted . get ( key , 0 ) )
   if value <= 0 : continue
   var displayed = ( "%.2f" % ( float ( value ) / 100.0 ) ) . trim_suffix ( "0" ) . trim_suffix ( "0" ) . trim_suffix ( "." ) + "%" if key == "critical" else str ( value )
   mount_labels . append ( _text ( attributes , "mount_" + key , strings [ STAT_NAMES [ key ] ] + strings . GT_PLUS + displayed , 20 , Color . WHITE , 20 ) )
 var rare : Array = item . get ( "rare_attributes" , [ ] )
 if not rare . is_empty ( ) :
  _text ( attributes , "rare_caption" , strings . GT_RAREPROPERTY + strings . GT_COLON , 24 , BROWN , 10 )
  for index in rare . size ( ) :
   var text = str ( library . row ( 5 , int ( rare [ index ] ) ) . values [ 1 ] )
   rare_labels . append ( _text ( attributes , "rare_%d" % index , text , 20 , EquipmentRules . ADVANCED_COLOR if index >= 4 else Color ( "fcff00" ) , 20 ) )
 if int ( values [ 11 ] ) == 0 :
  _add_weapon_special ( library , item , strings )
 else :
  _add_suit ( library , values [ 30 ] , profile , strings , EquipmentLevelRules . row_cycle ( library , int ( item . id ) ) )
 footer . mouse_filter = Control . MOUSE_FILTER_IGNORE
 add_child ( footer )
 separators . append ( _image ( footer , "xian.png" ) )
 _text ( footer , "description" , str ( values [ 6 ] ) , 20 , BROWN , 10 )
 separators . append ( _image ( footer , "xian.png" ) )
 _text ( footer , "price" , strings . GT_SELLPRICE + str ( int ( values [ 1 ] ) ) , 20 , Color . WHITE , 10 )
func _add_comparison ( library : LegacyLibrary , key : String , label : LegacyWikiLabel , difference : int ) -> void :
 var reference : Array = library . row ( 0 , 0 ) . values [ 30 if difference > 0 else 31 ]
 var arrow = LegacyActor . new ( )
 arrow . configure ( library , int ( reference [ 0 ] ) )
 arrow . show_sequence ( int ( reference [ 1 ] ) , 0 )
 var body : Array = arrow . record . body_boxes [ int ( arrow . record . frame_box_indices [ arrow . frame_id ] [ 0 ] ) ]
 var box = Rect2 ( float ( body [ 0 ] ) , float ( body [ 1 ] ) , float ( body [ 2 ] ) - float ( body [ 0 ] ) , float ( body [ 3 ] ) - float ( body [ 1 ] ) )
 var text_width = label . get_theme_font ( "font" ) . get_string_size ( label . text , HORIZONTAL_ALIGNMENT_LEFT , -1 , 20 ) . x
 var x = label . position . x + text_width + 20
 arrow . position . x = x - box . position . x
 attributes . add_child ( arrow )
 var amount = str ( absi ( difference ) )
 if key == "critical" : amount = ( "%.2f" % ( absf ( difference ) / 100.0 ) ) . trim_suffix ( "0" ) . trim_suffix ( "0" ) . trim_suffix ( "." )
 var value = _text ( attributes , "compare_" + key , amount , 20 , Color ( "0ed600" ) if difference > 0 else Color . RED , x + box . size . x )
 comparisons [ key ] = { "arrow" : arrow , "box" : box , "value" : value }
static func _suit_quality ( library : LegacyLibrary , set_id : int ) -> int :
 var values : Array = library . row ( 13 , set_id ) . values
 if values . size ( ) <= 4 : return 5
 var item_id = int ( values [ 4 ] [ 1 ] )
 if item_id < 0 or item_id >= library . tables [ 2 ] . rows . size ( ) : return 5
 return int ( library . row ( 2 , item_id ) . values [ 2 ] )
func _add_suit ( library : LegacyLibrary , link : Array , profile : Dictionary , strings : Dictionary , cycle : int = 0 ) -> void :
 if int ( link [ 0 ] ) != 13 or int ( link [ 1 ] ) < 0 : return
 var set_id = int ( link [ 1 ] )
 var suit_quality = _suit_quality ( library , set_id )
 var suit_color = RedEquipmentRules . COLOR if suit_quality == 7 else ( PinkEquipmentRules . COLOR if suit_quality == 6 else Color ( "0ed600" ) )
 var worn_color = Color ( "228b22" ) if suit_quality == 5 else suit_color
 var values : Array = library . row ( 13 , set_id ) . values
 var remaining : Array [ int ] = [ ]
 for member in values . slice ( 4 ) : remaining . append ( int ( member [ 1 ] ) )
 var worn : Array [ int ] = [ ]
 var count = 0
 var active_cycle = cycle
 var equipped : Dictionary = profile . get ( "equipped" , { } )
 for slot in 5 :
  if slot == 0 : continue
  var uid = int ( equipped . get ( str ( slot ) , -1 ) )
  for entry in profile . get ( "equipment" , [ ] ) :
   if int ( entry . uid ) != uid : continue
   var entry_link : Array = library . row ( 2 , int ( entry . id ) ) . values [ 30 ]
   if entry_link == link :
    count += 1
    active_cycle = maxi ( active_cycle , EquipmentLevelRules . row_cycle ( library , int ( entry . id ) ) )
   if remaining . has ( int ( entry . id ) ) :
    worn . append ( int ( entry . id ) )
    remaining . erase ( int ( entry . id ) )
   break
 _text ( attributes , "suit_caption" , str ( values [ 0 ] ) , 24 , suit_color , 10 )
 var index = 0
 for member in worn + remaining :
  var color = worn_color if index < worn . size ( ) else Color ( "555555" )
  suit_labels . append ( _text ( attributes , "suit_piece_%d" % index , str ( library . row ( 2 , member ) . values [ 0 ] ) , 20 , color , 20 ) )
  index += 1
 for pieces in range ( 2 , 5 ) :
  var effects = EquipmentRules . suit_effects ( library , set_id , pieces , active_cycle )
  if effects . is_empty ( ) : continue
  var active = count >= pieces
  suit_labels . append ( _text ( attributes , "suit_tier_%d" % pieces , strings [ "GT_CRITRATEUP%d" % pieces ] , 20 ,
   BROWN if active else Color ( "555555" ) , 20 ) )
  for effect in effects :
   suit_labels . append ( _text ( attributes , "suit_effect_%d_%d" % [ pieces , effect ] , str ( library . row ( 5 , effect ) . values [ 1 ] ) , 20 ,
    suit_color if active else Color ( "555555" ) , 20 ) )
func _add_weapon_special ( library : LegacyLibrary , item : Dictionary , _strings : Dictionary ) -> void :
 var effect_ids : Array = item . get ( "weapon_special_effects" , [ ] )
 if effect_ids . is_empty ( ) : return
 var row_values : Array = library . row ( 2 , int ( item . id ) ) . values
 var quality := int ( row_values [ 2 ] )
 var fx_color = RedEquipmentRules . COLOR if quality == 7 else ( PinkEquipmentRules . COLOR if quality == 6 else Color ( "0ed600" ) )
 _text ( attributes , "weapon_special_caption" , "武器特殊效果：" , 24 , BROWN , 10 )
 for index in effect_ids . size ( ) :
  var effect_id := int ( effect_ids [ index ] )
  var effect_row : Array = library . row ( 5 , effect_id ) . values
  special_labels . append ( _text ( attributes , "weapon_special_name_%d" % index , str ( effect_row [ 0 ] ) , 24 , fx_color , 20 ) )
  special_labels . append ( _text ( attributes , "weapon_special_desc_%d" % index , str ( effect_row [ 1 ] ) , 20 , Color . WHITE , 20 ) )
func _ready ( ) -> void :
 _layout . call_deferred ( )
func _layout ( ) -> void :
 var started = Time . get_ticks_usec ( )
 for label in labels . values ( ) : label . measure ( )
 var title_height = maxf ( labels . name . size . y , title_background . size . y )
 labels . name . position . y = ( title_height - labels . name . size . y ) * 0.5
 title_background . position . y = ( title_height - title_background . size . y ) * 0.5
 var y = title_height + 10
 var header_y = y
 labels . occupation . position . y = y
 y += labels . occupation . size . y + 5
 labels . level_caption . position . y = y
 labels . level . position = Vector2 ( labels . level_caption . position . x + labels . level_caption . get_minimum_size ( ) . x , y )
 labels . level . size . x = size . x - labels . level . position . x
 labels . slot . position . y = y
 y += labels . level_caption . size . y + 5
 labels . power_caption . position . y = y
 labels . power . position = Vector2 ( labels . power_caption . position . x + labels . power_caption . get_minimum_size ( ) . x , y )
 labels . power . size . x = size . x - labels . power . position . x
 y += labels . power_caption . size . y
 var header_height = maxf ( _icon_size . y , y - header_y )
 icon . position = Vector2 ( 10 + _icon_size . x * 0.5 , header_y + header_height * 0.5 )
 quality_frame . position = icon . position
 y = header_y + header_height
 for index in stars . size ( ) : stars [ index ] . position = Vector2 ( index * _star_box . size . x - _star_box . position . x , y - _star_box . position . y )
 y += _star_box . size . y + 20
 separators [ 0 ] . position . y = y
 var scroll_top = y + separators [ 0 ] . size . y + 10
 labels . base_caption . position . y = 0
 y = labels . base_caption . size . y + 10
 for label in attribute_labels :
  var key = str ( labels . find_key ( label ) )
  var row_height = label . size . y
  if comparisons . has ( key ) :
   var comparison : Dictionary = comparisons [ key ]
   row_height = maxf ( row_height , maxf ( comparison . box . size . y , comparison . value . size . y ) )
   comparison . arrow . position . y = y + ( row_height - comparison . box . size . y ) * 0.5 - comparison . box . position . y
   comparison . value . position . y = y + ( row_height - comparison . value . size . y ) * 0.5
  label . position . y = y + ( row_height - label . size . y ) * 0.5
  y += row_height
 if labels . has ( "mount_caption" ) :
  y += 10
  var line_height = labels . mount_caption . size . y
  for box in socket_boxes : line_height = maxf ( line_height , box . size . y )
  labels . mount_caption . position . y = y + ( line_height - labels . mount_caption . size . y ) * 0.5
  var x = labels . mount_caption . position . x + labels . mount_caption . get_minimum_size ( ) . x + 10
  for index in socket_icons . size ( ) :
   var box = socket_boxes [ index ]
   socket_icons [ index ] . position = Vector2 ( x , y + ( line_height - box . size . y ) * 0.5 ) - box . position
   x += box . size . x
  y += line_height + 10
  labels . socket_caption . position . y = y
  labels . socket_count . position = Vector2 ( labels . socket_caption . position . x + labels . socket_caption . get_minimum_size ( ) . x + 5 , y )
  labels . socket_count . size . x = size . x - labels . socket_count . position . x
  y += labels . socket_caption . size . y
  if not mount_labels . is_empty ( ) : y += 10
  for label in mount_labels :
   label . position . y = y
   y += label . size . y
 if labels . has ( "rare_caption" ) :
  y += 10
  labels . rare_caption . position . y = y
  y += labels . rare_caption . size . y
  for label in rare_labels :
   label . position . y = y
   y += label . size . y
 if labels . has ( "weapon_special_caption" ) :
  y += 10
  labels . weapon_special_caption . position . y = y
  y += labels . weapon_special_caption . size . y + 10
  for label in special_labels :
   label . position . y = y
   y += label . size . y
 if labels . has ( "suit_caption" ) :
  y += 10
  labels . suit_caption . position . y = y
  y += labels . suit_caption . size . y + 10
  for label in suit_labels :
   if label == labels . get ( "suit_tier_2" ) : y += 5
   label . position . y = y
   y += label . size . y
 attributes . custom_minimum_size = Vector2 ( size . x , y )
 separators [ 1 ] . position . y = 10
 labels . description . position . y = 10 + separators [ 1 ] . size . y + 10
 separators [ 2 ] . position . y = labels . description . position . y + labels . description . size . y + 10
 labels . price . position . y = separators [ 2 ] . position . y + separators [ 2 ] . size . y + 10
 var footer_height = labels . price . position . y + labels . price . size . y
 footer . position = Vector2 ( 0 , size . y - footer_height )
 footer . size = Vector2 ( size . x , footer_height )
 scroll . position = Vector2 ( 0 , scroll_top )
 scroll . size = Vector2 ( size . x , maxf ( 0 , footer . position . y - scroll_top ) )
 construction_metrics . layout_usec = Time . get_ticks_usec ( ) - started
func _text ( parent : Control , key : String , value : String , font_size : int , color : Color , x : float ) -> LegacyWikiLabel :
 var started = Time . get_ticks_usec ( )
 var label = LegacyWikiLabel . new ( )
 label . configure ( value , font_size , color , size . x - x )
 label . position . x = x
 var configured_at = Time . get_ticks_usec ( )
 var font = label . get_theme_font ( "font" )
 if font . get_string_size ( value , HORIZONTAL_ALIGNMENT_LEFT , -1 , font_size ) . x > size . x - x :
  label . autowrap_mode = TextServer . AUTOWRAP_WORD_SMART
 var measured_at = Time . get_ticks_usec ( )
 parent . add_child ( label )
 labels [ key ] = label
 construction_metrics . text_configure_usec [ font_size ] = int ( construction_metrics . text_configure_usec . get ( font_size , 0 ) ) + configured_at - started
 construction_metrics . text_measure_usec [ font_size ] = int ( construction_metrics . text_measure_usec . get ( font_size , 0 ) ) + measured_at - configured_at
 construction_metrics . text_attach_usec [ font_size ] = int ( construction_metrics . text_attach_usec . get ( font_size , 0 ) ) + Time . get_ticks_usec ( ) - measured_at
 return label
func _image ( parent : Control , filename : String ) -> TextureRect :
 var started = Time . get_ticks_usec ( )
 var image = TextureRect . new ( )
 var texture : Texture2D = load ( LegacyLibrary . UI_ART_ROOT + "hud/" + filename )
 image . texture = texture
 image . expand_mode = TextureRect . EXPAND_IGNORE_SIZE
 image . stretch_mode = TextureRect . STRETCH_SCALE
 image . size = Vector2 ( size . x , texture . get_height ( ) )
 image . mouse_filter = Control . MOUSE_FILTER_IGNORE
 parent . add_child ( image )
 construction_metrics . image_load_usec += Time . get_ticks_usec ( ) - started
 return image
