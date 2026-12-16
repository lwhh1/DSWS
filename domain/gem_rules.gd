class_name GemRules
extends RefCounted
const FIRST_NEW_ID = 91
const MAX_LEVEL = 8
const COLUMNS = [ 13 , 14 , 15 , 16 , 17 , 12 ]
const INCREMENTS = [ 90 , 80 , 30 , 20 , 20 , 300 ]
const NAMES = [ "攻击" , "防御" , "命中" , "闪避" , "暴击" , "气血" ]
const COLORS = [ Color ( "0ed600" ) , Color ( "ff8dcc" ) , Color ( "ff4848" ) ]
static func extend_table ( table : Dictionary ) -> void :
 if table . rows . size ( ) > FIRST_NEW_ID : return
 for level in range ( 6 , 9 ) :
  for kind in 6 :
   var row : Dictionary = table . rows [ 33 + kind ] . duplicate ( true )
   var id = FIRST_NEW_ID + ( level - 6 ) * 6 + kind
   row . id = id
   var values : Array = row . values
   values [ 0 ] = "%d级%s灵石" % [ level , NAMES [ kind ] ]
   values [ 5 ] = level - 1
   var amount = int ( values [ COLUMNS [ kind ] ] ) + ( level - 5 ) * INCREMENTS [ kind ]
   values [ COLUMNS [ kind ] ] = amount
   values [ 1 ] = "%s+%s" % [ NAMES [ kind ] , ( "%.1f%%" % ( amount / 100.0 ) ) if kind == 4 else str ( amount ) ]
   values [ 26 ] = [ 1 , id + 6 ] if level < 8 else [ -1 , -1 ]
   values [ 31 ] = "低级灵石合成"
   table . rows . append ( row )
 for kind in 6 : table . rows [ 33 + kind ] . values [ 26 ] = [ 1 , FIRST_NEW_ID + kind ]
static func level ( library : LegacyLibrary , id : int ) -> int :
 var values : Array = library . row ( 1 , id ) . values
 return int ( values [ 5 ] ) + 1 if int ( values [ 6 ] ) == 1 else 0
