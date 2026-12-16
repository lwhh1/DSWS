class_name LegacyKeyState
extends RefCounted
var states : Dictionary = { }
func set_state ( key : int , control : int ) -> void :
 if key < 0 or key >= 10 or control < 1 or control > 3 : return
 var state : PackedInt32Array = states . get ( key , PackedInt32Array ( [ 0 , 0 , 0 , 0 , 0 , 0 ] ) )
 match control :
  1 :
   state [ 0 ] = 1
   state [ 1 ] = 0
   state [ 4 ] = 1
   state [ 5 ] = 0
  2 :
   state [ 2 ] = 1
   state [ 3 ] = 0
  3 :
   state [ 4 ] = 1
   state [ 5 ] += 1
 states [ key ] = state
func test_state ( key : int , control : int ) -> bool :
 if key < 0 or key >= 10 or control < 0 or control > 3 : return false
 if not states . has ( key ) : return control == 0
 var state : PackedInt32Array = states [ key ]
 match control :
  0 : return state [ 0 ] == 0 and state [ 2 ] == 0 and state [ 4 ] == 0
  1 : return state [ 0 ] != 0
  2 : return state [ 2 ] != 0
  3 : return state [ 4 ] != 0
 return false
func advance ( ) -> void :
 for key in states :
  var state : PackedInt32Array = states [ key ]
  if state [ 0 ] != 0 :
   state [ 1 ] += 1
   if state [ 1 ] > 1 :
    state [ 0 ] = 0
    state [ 1 ] = 0
  if state [ 2 ] != 0 :
   state [ 3 ] += 1
   if state [ 3 ] > 1 :
    state [ 2 ] = 0
    state [ 3 ] = 0
    state [ 4 ] = 0
    state [ 5 ] = 0
  states [ key ] = state
func cancel ( key : int ) -> void :
 states . erase ( key )
func consume_press ( key : int ) -> void :
 if not states . has ( key ) : return
 var state : PackedInt32Array = states [ key ]
 state [ 0 ] = 0
 state [ 1 ] = 0
 states [ key ] = state
func clear ( ) -> void :
 states . clear ( )
func pending_edges ( ) -> Array :
 var result : Array = [ ]
 for key in states :
  var state : PackedInt32Array = states [ key ]
  if state [ 0 ] != 0 or state [ 2 ] != 0 :
   result . append ( [ key , state [ 0 ] , state [ 2 ] ] )
 return result
