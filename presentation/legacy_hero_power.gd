class_name LegacyHeroPower
extends RefCounted
static func f32 ( value : float ) -> float :
 return PackedFloat32Array ( [ value ] ) [ 0 ]
static func base_value ( row : Array , level : int ) -> float :
 var attack = f32 ( float ( CombatRules . hero_base_attack ( row , level ) ) )
 var defense = f32 ( float ( CombatRules . hero_base_defense ( row , level ) ) )
 var power = f32 ( f32 ( attack / f32 ( 1.2 ) ) + f32 ( defense * 0.5 ) )
 for column in [ 0 , 4 ] :
  power = f32 ( power + f32 ( f32 ( int ( row [ column ] ) + int ( row [ column + 1 ] ) * level ) * f32 ( 0.15 ) ) )
 for pair in [ [ 8 , 33 ] , [ 10 , 34 ] , [ 12 , 35 ] ] :
  var attribute = f32 ( int ( row [ pair [ 0 ] ] ) + int ( row [ pair [ 0 ] + 1 ] ) * level )
  var extra = f32 ( attribute - f32 ( int ( row [ pair [ 1 ] ] ) ) )
  power = f32 ( power + f32 ( extra * f32 ( 0.1 if pair [ 0 ] == 12 else 0.05 ) ) )
 return f32 ( power + f32 ( f32 ( float ( CombatRules . hero_base_max_hp ( row , level ) ) ) / 25.0 ) )
static func value ( library : LegacyLibrary , profile : Dictionary ) -> int :
 var power = base_value ( library . row ( 3 , int ( profile . hero ) ) . values , int ( profile . level ) )
 var set_counts : Dictionary = { }
 var set_cycles : Dictionary = { }
 var slots : Array = profile . equipped . keys ( )
 slots . sort_custom ( func ( a , b ) : return int ( a ) < int ( b ) )
 for slot in slots :
  for item in profile . equipment :
   if int ( item . uid ) != int ( profile . equipped [ slot ] ) : continue
   power = f32 ( power + f32 ( EquipmentRules . instance_power ( library , item ) ) )
   var link : Array = library . row ( 2 , int ( item . id ) ) . values [ 30 ]
   if int ( link [ 0 ] ) == 13 and int ( link [ 1 ] ) >= 0 :
    var id = int ( link [ 1 ] )
    set_counts [ id ] = int ( set_counts . get ( id , 0 ) ) + 1
    set_cycles [ id ] = maxi ( int ( set_cycles . get ( id , 0 ) ) , EquipmentLevelRules . row_cycle ( library , int ( item . id ) ) )
   break
 var fragment = int ( profile . get ( "active_soul" , -1 ) )
 var level = SoulService . level ( profile , fragment )
 if level >= 0 :
  var row = SoulService . linked_row ( library , fragment )
  if not row . is_empty ( ) :
   var properties = SoulService . properties ( row , level )
   var stats : Dictionary = { }
   for property in properties : stats [ EquipmentRules . STAT_KEYS [ int ( property ) - 13 ] ] = properties [ property ]
   power = f32 ( power + f32 ( EquipmentRules . fight_power ( stats ) ) )
 for set_id in set_counts :
  var cycle = int ( set_cycles . get ( set_id , 0 ) )
  for tier in range ( 1 , mini ( 4 , int ( set_counts [ set_id ] ) ) ) :
   for effect in EquipmentRules . suit_effects ( library , int ( set_id ) , tier + 1 , cycle ) :
    power = f32 ( power + f32 ( f32 ( int ( library . row ( 5 , effect ) . values [ 14 ] ) ) * 10.0 ) )
 return int ( power )
