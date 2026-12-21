class_name PinkEquipmentRules
extends RefCounted
const QUALITY = 6
const FIRST_ITEM = 1523
const FIRST_SUIT = 44
const COLOR = Color ( "ff8dcc" )
static func boost ( value : int ) -> int :
 return ( value * 115 + 50 ) / 100 if value > 0 else value
static func extend_tables ( tables : Array ) -> void :
 if tables [ 2 ] . rows . size ( ) > FIRST_ITEM : return
 var items : Dictionary = { }
 var suits : Dictionary = { }
 for row in tables [ 2 ] . rows . duplicate ( ) :
  if int ( row . values [ 2 ] ) != 5 or int ( row . values [ 30 ] [ 1 ] ) < 0 : continue
  var pink : Dictionary = row . duplicate ( true )
  pink . id = tables [ 2 ] . rows . size ( )
  pink . green_source = int ( row . id )
  pink . values [ 0 ] = "粉·" + str ( row . values [ 0 ] )
  pink . values [ 2 ] = QUALITY
  for column in range ( 12 , 30 ) : pink . values [ column ] = boost ( int ( row . values [ column ] ) )
  items [ int ( row . id ) ] = int ( pink . id )
  tables [ 2 ] . rows . append ( pink )
 var effects : Dictionary = { }
 var number = RegEx . new ( )
 number . compile ( "[0-9]+" )
 for original in tables [ 13 ] . rows . duplicate ( ) :
  var pink : Dictionary = original . duplicate ( true )
  pink . id = tables [ 13 ] . rows . size ( )
  pink . values [ 0 ] = "粉·" + str ( original . values [ 0 ] )
  suits [ int ( original . id ) ] = int ( pink . id )
  for slot in range ( 1 , 4 ) :
   var group : Dictionary = tables [ 21 ] . rows [ int ( original . values [ slot ] [ 1 ] ) ] . duplicate ( true )
   group . id = tables [ 21 ] . rows . size ( )
   for link in group . links :
    var source = int ( link [ 1 ] )
    if not effects . has ( source ) :
     var effect : Dictionary = tables [ 5 ] . rows [ source ] . duplicate ( true )
     effect . id = tables [ 5 ] . rows . size ( )
     effect . values [ 0 ] = "粉·" + str ( effect . values [ 0 ] )
     var old_value = int ( effect . values [ 5 ] )
     effect . values [ 5 ] = boost ( old_value )
     effect . values [ 14 ] = boost ( int ( effect . values [ 14 ] ) )
     effect . values [ 1 ] = EquipmentExpansionRules . replace_number ( str ( effect . values [ 1 ] ) , old_value , int ( effect . values [ 5 ] ) )
     effects [ source ] = int ( effect . id )
     tables [ 5 ] . rows . append ( effect )
    link [ 1 ] = effects [ source ]
   tables [ 21 ] . rows . append ( group )
   pink . values [ slot ] = [ 21 , int ( group . id ) ]
  for slot in range ( 4 , pink . values . size ( ) ) : pink . values [ slot ] = [ 2 , items [ int ( pink . values [ slot ] [ 1 ] ) ] ]
  tables [ 13 ] . rows . append ( pink )
 for id in items . values ( ) :
  var row : Dictionary = tables [ 2 ] . rows [ int ( id ) ]
  row . values [ 30 ] = [ 13 , suits [ int ( row . values [ 30 ] [ 1 ] ) ] ]
static func pink_id ( library : LegacyLibrary , green : int ) -> int :
 for id in range ( FIRST_ITEM , library . tables [ 2 ] . rows . size ( ) ) :
  if int ( library . row ( 2 , id ) . get ( "green_source" , -1 ) ) == green : return id
 return -1
