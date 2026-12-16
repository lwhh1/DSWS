class_name LegacyWiki
extends RefCounted
static func text ( source : String ) -> String :
 var tokens = RegEx . new ( )
 tokens . compile ( "\\[([^\\]]*)\\]" )
 var result = ""
 var cursor = 0
 for token in tokens . search_all ( source ) :
  result += source . substr ( cursor , token . get_start ( ) - cursor )
  var body = token . get_string ( 1 )
  if body . begins_with ( "absLF" ) :
   result += "\n"
  elif body . begins_with ( "LF<height:" ) :
   var height = body . trim_prefix ( "LF<height:" ) . get_slice ( ">" , 0 ) . to_int ( )
   result += "[font_size=%d]\n[/font_size]" % maxi ( 1 , height )
  elif body . begins_with ( "LF" ) :
   result += "\n"
  elif body . begins_with ( "scrollO" ) or body . begins_with ( "scrollE" ) :
   pass
  elif body . begins_with ( "text<" ) :
   var end = body . find ( ">" )
   var style = body . substr ( 5 , end - 5 )
   var content = body . substr ( end + 1 )
   var close = ""
   for pair in style . split ( ";" , false ) :
    var parts = pair . split ( ":" )
    if parts . size ( ) != 2 : continue
    if parts [ 0 ] == "font-size" :
     result += "[font_size=%s]" % parts [ 1 ]
     close = "[/font_size]" + close
    elif parts [ 0 ] == "font-color" :
     result += "[color=#%s]" % parts [ 1 ] . trim_prefix ( "0x" )
     close = "[/color]" + close
   result += content + close
  else :
   result += body
  cursor = token . get_end ( )
 return result + source . substr ( cursor )
