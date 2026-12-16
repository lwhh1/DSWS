class_name ControlLayoutRules
extends RefCounted
const NAMES = { "attack" : "普攻 / 拾取" , "exclusive" : "专属技能" , "skill0" : "技能 1" , "skill1" : "技能 2" ,
 "skill2" : "技能 3" , "skill3" : "技能 4" , "switch" : "切换技能栏" , "soul" : "斗魂变身" , "joystick" : "摇杆" }
static func valid ( value : Variant ) -> bool :
 if not value is Dictionary : return false
 for key in value :
  if not NAMES . has ( key ) or not value [ key ] is Array or value [ key ] . size ( ) != 2 : return false
  if not SaveValidator . number ( value [ key ] [ 0 ] , 0 , 1280 ) or not SaveValidator . number ( value [ key ] [ 1 ] , 0 , 720 ) : return false
 return true
static func center ( layout : Dictionary , key : String , original : Vector2 , extent : Vector2 ) -> Vector2 :
 var point : Array = layout . get ( key , [ original . x , original . y ] )
 return Vector2 ( point [ 0 ] , point [ 1 ] ) . clamp ( extent * 0.5 , Vector2 ( 1280 , 720 ) - extent * 0.5 )
