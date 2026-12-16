class_name GrandSlamArena
extends RefCounted
const ART_PATH = "res://assets/map_art/rooms/grand-slam-arena.png"
const PIXEL_SIZE = Vector2 ( 3072 , 1408 )
const ENTRY = Vector2 ( 420 , 1000 )
const EXIT = Vector2 ( 2780 , 1050 )
static func map_data ( library : LegacyLibrary ) -> Dictionary :
 var map : Dictionary = library . read_json ( "maps/239.json" ) . duplicate ( true )
 map . width = 96
 map . height = 44
 map . layers = [ ]
 map . collision = [ ]
 for y in 44 :
  for x in 96 : map . collision . append ( 1 if y in [ 20 , 42 ] else 0 )
 return map
static func boss_position ( index : int ) -> Vector2 :
 return Vector2 ( 920 + ( index % 5 ) * 365 , 760 + ( index / 5 ) * 215 )
