class_name LegacyFeedback
extends RefCounted
const SOUL_UNLOCK = 87
const CHEST = 88
const CURRENCY = 5003
const ITEM = 5005
const BUTTON = 5006
const LEVEL_UP = 5008
const IMPACT = 5009
const JEWEL = 5010
const BUTTON_STREAM = preload ( "res://assets/legacy/audio/button.mp3" )
const SOUL_UNLOCK_STREAM = preload ( "res://assets/legacy/sound/jiefeng.mp3" )
const CHEST_STREAM = preload ( "res://assets/legacy/sound/baoxiang.mp3" )
static func reward_cues ( content : LegacyLibrary , rewards : Array , levels_gained : int = 0 ) -> Array [ int ] :
 var handles : Array [ int ] = [ ]
 for reward in rewards :
  var package_good = reward . has ( "table" )
  if package_good and not handles . has ( ITEM ) : handles . append ( ITEM )
  if str ( reward . kind ) in [ "coins" , "ingots" ] :
   if not handles . has ( CURRENCY ) : handles . append ( CURRENCY )
  elif int ( reward . get ( "table" , -1 ) ) == 1 and int ( content . row ( 1 , int ( reward . item ) ) . values [ 6 ] ) == 1 :
   if not handles . has ( JEWEL ) : handles . append ( JEWEL )
 if levels_gained > 0 : handles . append ( LEVEL_UP )
 return handles
static func connect_button ( button : Button ) -> void :
 button . pressed . connect ( _play_button . bind ( button ) )
static func _play_button ( button : Button ) -> void :
 if button . disabled or not button . is_inside_tree ( ) or not button . is_visible_in_tree ( ) : return
 var host : = button . get_parent ( )
 while host != null :
  if host . has_method ( "play_interface_button" ) :
   host . play_interface_button ( )
   return
  host = host . get_parent ( )
