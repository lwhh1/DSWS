class_name ProfileSlotList
extends ScrollContainer
signal slot_pressed ( index : int )
signal focus_applied
var body = Control . new ( )
var stores : Array [ SaveStore ] = [ ]
var visible_count : int = 0
var selected : int = 0
var locked : bool = false
var visible_cards : Dictionary = { }
var pending_focus : Callable
const ROW_HEIGHT : float = 122
const CARD_HEIGHT : float = 110
const GAP : float = 16
func _init ( ) -> void :
 horizontal_scroll_mode = ScrollContainer . SCROLL_MODE_DISABLED
 vertical_scroll_mode = ScrollContainer . SCROLL_MODE_AUTO
 clip_contents = true
 body . size_flags_horizontal = Control . SIZE_EXPAND_FILL
 body . mouse_filter = Control . MOUSE_FILTER_PASS
 add_child ( body )
func _ready ( ) -> void :
 get_v_scroll_bar ( ) . value_changed . connect ( func ( _value ) : _refresh_visible ( ) )
 resized . connect ( _refresh_visible )
 body . resized . connect ( _refresh_visible )
 _refresh_visible . call_deferred ( )
func show_slots ( values : Array [ SaveStore ] , count : int , selection : int , disabled_state : bool ) -> void :
 stores = values
 visible_count = count
 selected = selection
 locked = disabled_state
 body . custom_minimum_size . y = ceili ( visible_count / 2.0 ) * ROW_HEIGHT - 12
 _refresh_visible . call_deferred ( )
func focus_slot ( index : int ) -> void :
 if not is_inside_tree ( ) : return
 if pending_focus . is_valid ( ) and get_tree ( ) . process_frame . is_connected ( pending_focus ) :
  get_tree ( ) . process_frame . disconnect ( pending_focus )
 pending_focus = _focus_after_layout . bind ( index )
 get_tree ( ) . process_frame . connect ( pending_focus , CONNECT_ONE_SHOT )
func _focus_after_layout ( index : int ) -> void :
 if index != selected or index >= visible_count : return
 var top = floori ( index / 2.0 ) * ROW_HEIGHT
 if top < scroll_vertical : scroll_vertical = int ( top )
 elif top + CARD_HEIGHT > scroll_vertical + size . y : scroll_vertical = int ( top + CARD_HEIGHT - size . y )
 _refresh_visible ( )
 focus_applied . emit ( )
func _exit_tree ( ) -> void :
 if pending_focus . is_valid ( ) and get_tree ( ) . process_frame . is_connected ( pending_focus ) :
  get_tree ( ) . process_frame . disconnect ( pending_focus )
 pending_focus = Callable ( )
func _refresh_visible ( ) -> void :
 if not is_inside_tree ( ) or stores . is_empty ( ) : return
 var first_row = maxi ( 0 , floori ( scroll_vertical / ROW_HEIGHT ) )
 var last_row = mini ( ceili ( visible_count / 2.0 ) , first_row + ceili ( size . y / ROW_HEIGHT ) + 1 )
 var needed : Array [ int ] = [ ]
 for index in range ( first_row * 2 , mini ( visible_count , last_row * 2 ) ) : needed . append ( index )
 for index in visible_cards . keys ( ) :
  if not index in needed :
   visible_cards [ index ] . free ( )
   visible_cards . erase ( index )
 var width = ( body . size . x - GAP ) / 2.0
 for index in needed :
  var card : ProfileSlotCard
  if visible_cards . has ( index ) : card = visible_cards [ index ]
  else :
   card = ProfileSlotCard . new ( )
   body . add_child ( card )
   LegacyFeedback . connect_button ( card )
   card . pressed . connect ( func ( ) : slot_pressed . emit ( card . slot_index ) )
   visible_cards [ index ] = card
  card . position = Vector2 ( ( index % 2 ) * ( width + GAP ) , floori ( index / 2.0 ) * ROW_HEIGHT )
  card . size = Vector2 ( width , CARD_HEIGHT )
  card . disabled = locked
  card . show_slot ( index , stores [ index ] , selected == index )
