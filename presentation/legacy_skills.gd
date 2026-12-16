class_name LegacySkills
extends LegacyForm
signal closed
signal profile_changed
signal message_requested ( message : String )
const TREE_FORMS = [ 24 , 25 , 26 , 76 ]
const SLOTS_PER_BANK = 4
const BANK_COUNT = 2
const SLOT_DIAMETER = 66.0
const SLOT_CENTER_Y = 56.0
const SLOT_HEIGHT = 112.0
const DETAIL_FRAME = Rect2 ( 648 , 283 , 443 , 265 )
static var _slot_styles : Dictionary = { }
var service : SkillService
var profile : Dictionary
var revision : int
var selected : int = -1
var bank : int = 0
var tree = ScrollContainer . new ( )
var tree_page = Control . new ( )
var tree_cells : Dictionary = { }
var slot_panel : Panel
var slots : Array [ Button ] = [ ]
var slot_labels : Array [ Label ] = [ ]
var slot_contents : Array [ Label ] = [ ]
var slot_icons : Array [ LegacyActor ] = [ ]
var bank_buttons : Array [ Button ] = [ ]
var points_label : Label
var point_cost : Label
var coin_cost : Label
var learn_button : LegacyUIButton
var unavailable_button : LegacyUIButton
var wiki : LegacySkillWiki
var preview : LegacyActor
var busy : bool = false
var learn_checkpoint : Callable
var deploy_checkpoint : Callable
var backdrop : ColorRect
func open ( content : LegacyLibrary , store : SaveStore ) -> void :
 configure ( content , 16 )
 service = SkillService . new ( content , store )
 profile = store . state
 revision = store . revision
 backdrop = add_original_backdrop ( )
 ProfilePageSkin . page_heading ( self , 2 , "技能" , Rect2 ( 469 , 56 , 342 , 52 ) , 31 )
 _recess ( block ( 15 ) . grow ( 2 ) )
 _recess ( Rect2 ( 191 , 91 , 247 , 40 ) )
 _recess ( DETAIL_FRAME )
 _recess ( Rect2 ( DETAIL_FRAME . position . x , 555 , DETAIL_FRAME . size . x , 107 ) )
 var points_caption = ProfilePageSkin . label ( self , "技能点" , Rect2 ( 210 , 92 , 92 , 37 ) , 20 , ProfilePageSkin . GOLD )
 points_caption . z_index = 4
 image ( 17 , false , int ( profile . hero ) ) . position = Vector2 ( 680 , 127 )
 button ( 20 , func ( ) : closed . emit ( ) )
 points_label = label ( 3 , str ( int ( profile . get ( "skill_points" , 0 ) ) ) , 24 , HORIZONTAL_ALIGNMENT_CENTER )
 points_label . z_index = 4
 label ( 11 , "消耗技能点" , 20 , HORIZONTAL_ALIGNMENT_CENTER ) . add_theme_color_override ( "font_color" , ProfilePageSkin . GOLD )
 label ( 14 , "消耗铜板" , 20 , HORIZONTAL_ALIGNMENT_CENTER ) . add_theme_color_override ( "font_color" , ProfilePageSkin . GOLD )
 point_cost = label ( 12 , "" , 24 , HORIZONTAL_ALIGNMENT_CENTER )
 coin_cost = label ( 13 , "" , 24 , HORIZONTAL_ALIGNMENT_CENTER )
 point_cost . add_theme_color_override ( "font_color" , Color ( "a6e1bd" ) )
 coin_cost . add_theme_color_override ( "font_color" , Color ( "a6e1bd" ) )
 learn_button = button ( 36 , _learn )
 unavailable_button = button ( 21 , _learn )
 ProfilePageSkin . skin_button ( learn_button , "升级技能" , true )
 ProfilePageSkin . skin_button ( unavailable_button , "升级技能" )
 _build_tree ( )
 construction_section ( "skill_tree" )
 _build_slots ( )
 construction_section ( "skill_slots" )
 refresh ( )
 construction_section ( "skill_preview_wiki" )
 _report ( "open" )
func _recess ( area : Rect2 ) -> Panel :
 var surface = Panel . new ( )
 surface . position = area . position
 surface . size = area . size
 surface . z_index = 3
 surface . mouse_filter = Control . MOUSE_FILTER_IGNORE
 var fill = StyleBoxFlat . new ( )
 fill . bg_color = Color ( "050d17cf" )
 fill . set_corner_radius_all ( 13 )
 surface . add_theme_stylebox_override ( "panel" , fill )
 add_child ( surface )
 return surface
func _build_tree ( ) -> void :
 tree . position = block ( 15 ) . position
 tree . size = block ( 15 ) . size
 tree . z_index = int ( widgets [ 15 ] . layer )
 tree . horizontal_scroll_mode = ScrollContainer . SCROLL_MODE_DISABLED
 tree . vertical_scroll_mode = ScrollContainer . SCROLL_MODE_SHOW_NEVER
 add_child ( tree )
 var forms : Array = library . read_json ( "ui/forms.json" ) . forms
 var origin : Dictionary = forms [ 24 ] . widgets [ 1 ]
 tree_page . custom_minimum_size = Vector2 ( origin . width , origin . height )
 tree_page . mouse_filter = Control . MOUSE_FILTER_PASS
 tree . add_child ( tree_page )
 for source in forms [ TREE_FORMS [ int ( profile . hero ) ] ] . widgets :
  if int ( source . id ) == 0 or int ( source . bs ) >= 1000 : continue
  var data : Dictionary = source . duplicate ( )
  data . x = float ( data . x ) - float ( origin . x )
  data . y = float ( data . y ) - float ( origin . y )
  var node = LegacyUIButton . new ( )
  node . configure ( library , data )
  node . feedback = false
  node . mouse_filter = Control . MOUSE_FILTER_IGNORE
  tree_page . add_child ( node )
  if int ( source . bs ) <= 0 : continue
  var index = int ( source . bs ) - 1
  var skill = SkillRules . record ( library , profile , index )
  if skill . is_empty ( ) : continue
  node . mouse_filter = Control . MOUSE_FILTER_PASS
  LegacyFeedback . connect_button ( node )
  node . pressed . connect ( _select . bind ( index ) )
  if selected < 0 : selected = index
  var icon = item_icon ( 6 , int ( skill . row ) , node . size * 0.5 , node )
  var overlays : Dictionary = { }
  for id in [ 31 , 32 , 33 , 34 , 45 ] :
   var art = _decoration ( id , node , block ( id ) . position - block ( 1 ) . position , id == 31 )
   overlays [ id ] = art
  var rank = LegacyWikiLabel . new ( )
  rank . configure ( "" , 20 , Color . WHITE , block ( 33 ) . size . x )
  rank . position = block ( 33 ) . position - block ( 1 ) . position
  rank . size = block ( 33 ) . size
  rank . z_index = 34
  rank . horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
  rank . vertical_alignment = VERTICAL_ALIGNMENT_CENTER
  node . add_child ( rank )
  tree_cells [ index ] = { "button" : node , "icon" : icon , "overlays" : overlays , "rank" : rank }
func _decoration ( id : int , parent : Control , point : Vector2 , animate : bool = false ) -> LegacyUIButton :
 var art = LegacyUIButton . new ( )
 art . configure ( library , widgets [ id ] , animate )
 art . position = point
 art . mouse_filter = Control . MOUSE_FILTER_IGNORE
 art . feedback = false
 parent . add_child ( art )
 return art
func _build_slots ( ) -> void :
 var tree_frame = block ( 15 ) . grow ( 2 )
 slot_panel = _recess ( Rect2 ( tree_frame . position . x , 494 , tree_frame . size . x , 168 ) )
 const PADDING = 13.0
 const GAP = 10.0
 ProfilePageSkin . label ( slot_panel , "技能槽" , Rect2 ( PADDING , 8 , 136 , 36 ) , 21 , ProfilePageSkin . GOLD )
 var bank_width = 79.0
 var bank_origin = slot_panel . size . x - PADDING - BANK_COUNT * bank_width - GAP
 var group = ButtonGroup . new ( )
 for index in BANK_COUNT :
  var area = Rect2 ( bank_origin + index * ( bank_width + GAP ) , 8 , bank_width , 38 )
  var button_node = ProfilePageSkin . button ( slot_panel , "第%d组" % ( index + 1 ) , area , _select_bank . bind ( index ) )
  button_node . toggle_mode = true
  button_node . button_group = group
  ProfilePageSkin . emphasize_toggle ( button_node )
  bank_buttons . append ( button_node )
 var slot_width = ( slot_panel . size . x - 2 * PADDING - ( SLOTS_PER_BANK - 1 ) * GAP ) / SLOTS_PER_BANK
 if _slot_styles . is_empty ( ) :
  var inset = ( SLOT_DIAMETER - slot_width ) * 0.5
  for state in [ "normal" , "ready" , "active" , "pressed" ] :
   var surface = ProfilePageSkin . control_style ( "socket-" + state )
   surface . set_expand_margin ( SIDE_LEFT , inset )
   surface . set_expand_margin ( SIDE_RIGHT , inset )
   surface . set_expand_margin ( SIDE_TOP , SLOT_DIAMETER * 0.5 - SLOT_CENTER_Y )
   surface . set_expand_margin ( SIDE_BOTTOM , SLOT_CENTER_Y + SLOT_DIAMETER * 0.5 - SLOT_HEIGHT )
   _slot_styles [ state ] = surface
 for key in BANK_COUNT * SLOTS_PER_BANK :
  var x = PADDING + ( key % SLOTS_PER_BANK ) * ( slot_width + GAP )
  var slot = ProfilePageSkin . button ( slot_panel , "" , Rect2 ( x , 53 , slot_width , SLOT_HEIGHT ) , _deploy . bind ( key ) )
  slot . add_theme_stylebox_override ( "hover" , _slot_styles . ready )
  slot . add_theme_stylebox_override ( "pressed" , _slot_styles . pressed )
  slots . append ( slot )
  var number = ProfilePageSkin . label ( slot , str ( key + 1 ) , Rect2 ( 0 , 0 , slot_width , 23 ) , 15 , ProfilePageSkin . GOLD )
  number . horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
  slot_labels . append ( number )
  var caption = ProfilePageSkin . label ( slot , "" , Rect2 ( 6 , SLOT_CENTER_Y + SLOT_DIAMETER * 0.5 , slot_width - 12 , 23 ) , 15 )
  caption . horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
  caption . text_overrun_behavior = TextServer . OVERRUN_TRIM_ELLIPSIS
  slot_contents . append ( caption )
  slot_icons . append ( null )
func _select_bank ( index : int ) -> void :
 if bank == index : return
 bank = index
 _refresh_slots ( )
 _report ( "bank" )
func _select ( index : int ) -> void :
 if busy : return
 selected = index
 refresh ( )
 _report ( "select" )
func guide_skill ( rect : Rect2 ) -> int :
 for index in tree_cells :
  var cell : LegacyUIButton = tree_cells [ index ] . button
  if Rect2 ( tree . position + cell . position , cell . size ) . has_point ( rect . get_center ( ) ) : return int ( index )
 return -1
func guide_select ( index : int ) -> void :
 if selected != index : _select ( index )
 elif revision != service . saves . revision : refresh ( )
func refresh ( ) -> void :
 profile = service . saves . state
 revision = service . saves . revision
 points_label . text = str ( int ( profile . get ( "skill_points" , 0 ) ) )
 for index in tree_cells :
  var cell : Dictionary = tree_cells [ index ]
  var skill = SkillRules . record ( library , profile , int ( index ) )
  var values : Array = skill . values
  var locked = int ( profile . level ) < int ( values [ 10 ] )
  if int ( values [ 18 ] ) >= 0 :
   var parent = SkillRules . record ( library , profile , int ( values [ 18 ] ) )
   locked = locked or parent . is_empty ( ) or int ( parent . level ) < int ( values [ 19 ] )
  var maximum = int ( skill . level ) >= int ( values [ 3 ] )
  cell . button . normal_action = 7 if index == selected else 5
  cell . button . art . show_sequence ( cell . button . normal_action , 0 )
  cell . overlays [ 31 ] . visible = not locked and not maximum and int ( profile . get ( "skill_points" , 0 ) ) > 0
  cell . overlays [ 32 ] . visible = locked
  cell . overlays [ 34 ] . visible = locked
  cell . overlays [ 45 ] . visible = profile . get ( "skill_slots" , { } ) . values ( ) . any ( func ( value ) : return int ( value ) == index )
  cell . rank . text = "满" if maximum else str ( int ( skill . level ) )
 _refresh_slots ( )
 _refresh_selected ( )
func _refresh_slots ( ) -> void :
 var deployable = SkillRules . deploy_preview ( library , profile , selected , 0 ) . ok
 var bindings : Dictionary = profile . get ( "skill_slots" , { } )
 for index in BANK_COUNT : bank_buttons [ index ] . set_pressed_no_signal ( index == bank )
 for key in slots . size ( ) :
  var slot = slots [ key ]
  slot . visible = key / SLOTS_PER_BANK == bank
  var row = SkillRules . assigned_row ( library , profile , key )
  var index = int ( bindings . get ( str ( key ) , -1 ) )
  var active = row >= 0 and index == selected
  var state = "active" if active else "normal"
  if row < 0 and deployable : state = "ready"
  slot . add_theme_stylebox_override ( "normal" , _slot_styles [ state ] )
  if int ( slot . get_meta ( "skill_row" , -2 ) ) != row :
   if is_instance_valid ( slot_icons [ key ] ) : slot_icons [ key ] . free ( )
   slot_icons [ key ] = null
   if row >= 0 :
    slot_icons [ key ] = _build_slot_icon ( slot , row )
   slot . set_meta ( "skill_row" , row )
  var caption = slot_contents [ key ]
  if row >= 0 :
   caption . position . y = SLOT_CENTER_Y + SLOT_DIAMETER * 0.5
   var base = SkillRules . base_id ( library , int ( profile . hero ) , index )
   caption . text = str ( library . row ( 6 , base ) . values [ 0 ] )
   caption . add_theme_color_override ( "font_color" , ProfilePageSkin . GOLD if active else ProfilePageSkin . INK )
  else :
   caption . position . y = SLOT_CENTER_Y - caption . size . y * 0.5
   caption . text = "可配置" if deployable else "空槽"
   caption . add_theme_color_override ( "font_color" , ProfilePageSkin . GOLD if deployable else ProfilePageSkin . MUTED )
func _build_slot_icon ( slot : Button , row : int ) -> LegacyActor :
 var reference : Array = library . row ( 6 , row ) . values [ 26 ]
 var icon = LegacyActor . new ( )
 icon . skill_icon = true
 icon . configure ( library , int ( reference [ 0 ] ) , false , -1 )
 icon . show_sequence ( int ( reference [ 1 ] ) , 0 )
 var bounds = Rect2 ( )
 for command in icon . commands :
  var dimensions : Vector2 = command [ 4 ] if command . size ( ) > 4 else command [ 1 ] . size
  var part : Rect2 = command [ 2 ] * Rect2 ( - dimensions * 0.5 , dimensions )
  bounds = bounds . merge ( part ) if bounds . has_area ( ) else part
 var zoom = minf ( 1.0 , 44.0 / maxf ( 1.0 , maxf ( bounds . size . x , bounds . size . y ) ) )
 icon . scale = Vector2 . ONE * zoom
 icon . position = Vector2 ( slot . size . x * 0.5 , SLOT_CENTER_Y ) - bounds . get_center ( ) * zoom
 icon . texture_filter = CanvasItem . TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
 slot . add_child ( icon )
 return icon
func _refresh_selected ( ) -> void :
 var skill = SkillRules . record ( library , profile , selected )
 if skill . is_empty ( ) : return
 var plan = SkillRules . learn_preview ( library , profile , selected )
 point_cost . text = str ( int ( plan . points ) )
 coin_cost . text = str ( int ( plan . coins ) )
 learn_button . visible = plan . ok
 unavailable_button . visible = not plan . ok
 if is_instance_valid ( wiki ) : wiki . free ( )
 wiki = LegacySkillWiki . new ( )
 var detail = DETAIL_FRAME . grow_individual ( -16 , -11 , -16 , -11 )
 wiki . configure ( library , skill , detail . size )
 wiki . position = detail . position
 wiki . z_index = int ( widgets [ 19 ] . layer )
 add_child ( wiki )
 var ref : Array = skill . values [ 38 ]
 if is_instance_valid ( preview ) : preview . free ( )
 preview = null
 if int ( ref [ 0 ] ) >= 0 :
  preview = LegacyActor . new ( )
  preview . configure ( library , int ( ref [ 0 ] ) , false , -1 )
  if preview . animation_id == int ( library . row ( 3 , int ( profile . hero ) ) . values [ 19 ] [ 0 ] ) :
   preview . apply_equipment ( profile )
  preview . play ( int ( ref [ 1 ] ) , false )
  preview . position = block ( 18 ) . position + Vector2 ( 0 , block ( 18 ) . size . y )
  preview . scale = Vector2 . ONE * float ( skill . values [ 39 ] ) / 100.0
  preview . z_index = int ( widgets [ 18 ] . layer )
  add_child ( preview )
func _process ( delta : float ) -> void :
 if is_instance_valid ( preview ) and preview . playing and is_visible_in_tree ( ) : preview . advance ( delta * 40.0 )
func _learn ( ) -> void :
 if busy : return
 busy = true
 var result = service . learn ( selected , revision , learn_checkpoint )
 refresh ( )
 if result . ok : profile_changed . emit ( )
 else : message_requested . emit ( str ( result . message ) )
 print ( "DSXY_SKILL_RESULT " + JSON . stringify ( { "action" : "learn" , "result" : result } ) )
 _report ( "learn" )
 _unlock . call_deferred ( )
func _deploy ( key : int ) -> void :
 if busy : return
 busy = true
 var result = service . deploy ( selected , key , revision , deploy_checkpoint )
 refresh ( )
 if result . ok : profile_changed . emit ( )
 else : message_requested . emit ( str ( result . message ) )
 print ( "DSXY_SKILL_RESULT " + JSON . stringify ( { "action" : "deploy" , "result" : result } ) )
 _report ( "deploy" )
 _unlock . call_deferred ( )
func _unlock ( ) -> void : busy = false
func _report ( action : String ) -> void :
 var visible_slots : Array = [ ]
 for key in range ( bank * SLOTS_PER_BANK , ( bank + 1 ) * SLOTS_PER_BANK ) :
  visible_slots . append ( { "key" : key , "rect" : _slot_rect ( slots [ key ] ) } )
 print ( "DSXY_SKILL_LAYOUT " + JSON . stringify ( { "action" : action , "hero" : profile . hero , "selected" : selected , "bank" : bank ,
  "points" : int ( profile . get ( "skill_points" , 0 ) ) , "coins" : profile . coins , "skills" : profile . get ( "skills" , { } ) , "slots" : profile . get ( "skill_slots" , { } ) , "revision" : revision ,
  "slot_buttons" : visible_slots , "bank_buttons" : bank_buttons . map ( _slot_rect ) ,
  "slot_panel" : [ slot_panel . position . x , slot_panel . position . y , slot_panel . size . x , slot_panel . size . y ] } ) )
func _slot_rect ( control : Control ) -> Array :
 var origin = slot_panel . position + control . position
 return [ origin . x , origin . y , control . size . x , control . size . y ]
