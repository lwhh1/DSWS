class_name EquipmentRules
extends RefCounted
const STAT_KEYS = [ "max_hp" , "defense_percent" , "max_resource" , "attack" , "defense" , "attack_percent" , "hit" , "dodge" , "critical" ]
const GEM_COLUMNS = { "max_hp" : 12 , "attack" : 13 , "defense" : 14 , "hit" : 15 , "dodge" : 16 , "critical" : 17 }
const STATIC_EFFECT_STATS = { 1 : "max_hp" , 2 : "max_resource" , 3 : "attack" , 4 : "defense" , 5 : "hit" ,
 6 : "dodge" , 7 : "critical" , 8 : "attack_percent" , 9 : "defense_percent" }
const MAX_SOCKETS = 6
const MAX_AFFIXES = 6
const DRILL_CHANCES = [ 100 , 85 , 70 , 55 , 40 , 25 ]
const ASSIGN_CHANCES = [ 100 , 90 , 80 , 70 , 60 , 50 ]
const ADVANCED_COLOR = Color ( "ff8dcc" )
const SPECIAL_TYPES = [ 16 , 22 , 23 , 25 , 26 , 27 ]
const SPECIAL_OFFSETS = [ 15 , 23 , 24 , 26 , 27 , 28 ]
static func affix_tier ( library : LegacyLibrary , item : Dictionary ) -> int :
 var row = library . row ( 2 , int ( item . id ) )
 for link in row . links :
  if int ( link [ 0 ] ) == 5 and int ( link [ 1 ] ) < 210 : return int ( link [ 1 ] ) / 42
 return clampi ( ( int ( row . values [ 5 ] ) - 1 ) / 10 , 0 , 4 )
static func assignment_candidates ( library : LegacyLibrary , item : Dictionary , special : bool ) -> Array [ int ] :
 var candidates : Array [ int ] = [ ]
 var existing : Array = item . get ( "rare_attributes" , [ ] )
 var tier = affix_tier ( library , item )
 if special :
  for offset in SPECIAL_OFFSETS :
   var id = tier * 42 + int ( offset )
   if not CombatRules . has_id ( existing , id ) : candidates . append ( id )
 else :
  for id in refine_candidates ( library , item ) :
   if int ( library . row ( 5 , id ) . values [ 4 ] ) not in SPECIAL_TYPES : candidates . append ( id )
  if candidates . is_empty ( ) :
   for offset in 42 :
    var id = tier * 42 + offset
    if int ( library . row ( 5 , id ) . values [ 4 ] ) not in SPECIAL_TYPES and not CombatRules . has_id ( existing , id ) : candidates . append ( id )
 return candidates
static func pick_assigned_affix ( library : LegacyLibrary , item : Dictionary , index : int , random : RandomNumberGenerator ) -> int :
 var special = index >= 4 and random . randi_range ( 0 , 99 ) < 50
 var candidates = assignment_candidates ( library , item , special )
 return refine_pick ( library , candidates , random )
static func roll_value ( lower : int , upper : int , random : RandomNumberGenerator ) -> int :
 if upper - lower == -1 : return 0
 return scaled_roll ( lower , upper , int ( random . randi ( ) >> 1 ) )
static func scaled_roll ( lower : int , upper : int , rand31 : int ) -> int :
 var values : Vector3 = Vector3 ( float ( rand31 ) / 2147483648.0 , upper - lower + 1 , lower )
 values . x *= values . y
 values . x += values . z
 return int ( values . x )
static func roll_base ( values : Array , random : RandomNumberGenerator ) -> Dictionary :
 var result : Dictionary = { }
 for index in STAT_KEYS . size ( ) :
  result [ STAT_KEYS [ index ] ] = roll_value ( int ( values [ 12 + index * 2 ] ) , int ( values [ 13 + index * 2 ] ) , random )
 return result
static func roll_rare ( library : LegacyLibrary , row : Dictionary , random : RandomNumberGenerator , fixed_count : int = 0 ) -> Array [ int ] :
 var count = int ( row . values [ 36 ] )
 if int ( row . values [ 38 ] ) == 0 : count = roll_value ( 0 , count , random )
 if fixed_count > 0 : count = fixed_count
 var selected : Array [ int ] = [ ]
 if count > row . links . size ( ) : return selected
 var weights : Dictionary = { }
 var total = 0
 for link in row . links :
  if int ( link [ 0 ] ) != 5 : continue
  var id = int ( link [ 1 ] )
  var weight = int ( library . row ( 5 , id ) . values [ 2 ] )
  weights [ id ] = weight
  total += weight
 var candidates = weights . keys ( )
 candidates . sort ( )
 for _index in maxi ( 0 , count ) :
  if candidates . is_empty ( ) or total <= 0 : break
  var value = roll_value ( 0 , total - 1 , random )
  var accumulated = 0
  for id in candidates :
   var weight = int ( weights [ id ] )
   if weight > 0 and value >= accumulated and value < accumulated + weight :
    selected . append ( int ( id ) )
    candidates . erase ( id )
    total -= weight
    break
   accumulated += weight
 return selected
static func create ( library : LegacyLibrary , id : int , uid : int , random : RandomNumberGenerator ,
  fixed_sockets : int = 0 , fixed_rare : int = 0 ) -> Dictionary :
 var row = library . row ( 2 , id )
 var base = roll_base ( row . values , random )
 var socket_count = fixed_sockets if fixed_sockets > 0 else roll_value ( 0 , int ( row . values [ 35 ] ) , random )
 var item := { "uid" : uid , "id" : id , "level" : 0 , "refine" : 0 , "stats" : base . duplicate ( ) , "base_stats" : base ,
  "socket_count" : socket_count , "gems" : [ -1 , -1 , -1 , -1 ] , "rare_attributes" : roll_rare ( library , row , random , fixed_rare ) ,
  "strengthen_qualities" : [ ] , "generation_version" : 1 , "equip_row_layout" : 3 }
 item [ "weapon_special_effects" ] = WeaponSpecialEffectRules . roll_for_item ( library , id , uid )
 item [ "weapon_special_version" ] = WeaponSpecialEffectRules . EFFECT_VERSION
 return item
static func complete_instance ( library : LegacyLibrary , item : Dictionary ) -> bool :
 if item . has_all ( [ "stats" , "base_stats" , "socket_count" , "rare_attributes" , "strengthen_qualities" , "generation_version" ] ) and item . get ( "gems" , [ ] ) . size ( ) >= 4 and item . has ( "weapon_special_effects" ) :
  return false
 var changed = false
 var random = RandomNumberGenerator . new ( )
 random . seed = int ( item . uid ) * 7919 + int ( item . id )
 var generated = create ( library , int ( item . id ) , int ( item . uid ) , random )
 for key in [ "stats" , "socket_count" , "rare_attributes" , "strengthen_qualities" , "generation_version" ] :
  if not item . has ( key ) :
   item [ key ] = generated [ key ]
   changed = true
 if not item . has ( "base_stats" ) :
  item . base_stats = item . stats . duplicate ( true )
  changed = true
 var gems : Array = item . get ( "gems" , [ ] )
 if gems . size ( ) < 4 :
  gems = gems . duplicate ( )
  while gems . size ( ) < 4 : gems . append ( -1 )
  item . gems = gems
  changed = true
 if not item . has ( "weapon_special_effects" ) :
  WeaponSpecialEffectRules . ensure_instance ( library , item )
  changed = true
 return changed
static func strengthen_config ( library : LegacyLibrary , item : Dictionary ) -> Array :
 var values : Array = library . row ( 2 , int ( item . id ) ) . values
 var level = int ( item . get ( "level" , 0 ) )
 if level < 0 or level >= int ( values [ 34 ] ) : return [ ]
 var levels : Array = library . row ( 15 , int ( values [ 33 ] [ 1 ] ) ) . values
 if level >= levels . size ( ) or int ( levels [ level ] [ 1 ] ) < 0 : return [ ]
 return library . row ( 16 , int ( levels [ level ] [ 1 ] ) ) . values
static func strengthen_cost ( config : Array , required_level : int ) -> int :
 var rank = maxi ( 1 , required_level / 5 )
 var base = int ( config [ 3 ] )
 var factor = _f32 ( _f32 ( int ( config [ 4 ] ) + 100 ) / 100.0 )
 return base + int ( _f32 ( base ) * pow ( factor , rank ) )
static func strengthen_quality ( config : Array , lucky : Array , random : RandomNumberGenerator ) -> int :
 for quality in 3 :
  var bonus = int ( lucky [ 9 + quality ] ) if not lucky . is_empty ( ) else 0
  if roll_value ( 0 , 100 , random ) < int ( config [ 11 + quality ] ) + bonus : return quality
 return 3
static func strengthen_gain ( base : int , config : Array , quality : int ) -> int :
 var rate = _f32 ( _f32 ( int ( config [ 14 + quality ] ) ) / 100.0 )
 return int ( _f32 ( _f32 ( _f32 ( base ) * rate ) / 100.0 ) )
static func apply_script_strengthen ( library : LegacyLibrary , item : Dictionary , level : int , quality : int ) -> void :
 var values : Array = library . row ( 2 , int ( item . id ) ) . values
 if level <= 0 or level > int ( values [ 34 ] ) : return
 item . level = level
 var config = strengthen_config ( library , item )
 if config . is_empty ( ) : return
 var stat = "attack" if int ( values [ 11 ] ) == 0 else "defense"
 var gain = strengthen_gain ( int ( item . base_stats . get ( stat , 0 ) ) , config , quality )
 item . stats [ stat ] = int ( item . stats . get ( stat , 0 ) ) + gain * level
 for _step in level : item . strengthen_qualities . append ( quality )
static func mounted_stats ( library : LegacyLibrary , item : Dictionary ) -> Dictionary :
 var result : Dictionary = { }
 for id in item . get ( "gems" , [ ] ) :
  if int ( id ) < 0 : continue
  var values : Array = library . row ( 1 , int ( id ) ) . values
  for key in GEM_COLUMNS : result [ key ] = int ( result . get ( key , 0 ) ) + int ( values [ GEM_COLUMNS [ key ] ] )
 return result
static func suit_effects ( library : LegacyLibrary , set_id : int , pieces : int , cycle : int = 0 ) -> Array [ int ] :
 var effects : Array [ int ] = [ ]
 if cycle > 0 :
  var cyclic : Array [ int ] = EquipmentLevelRules . suit_effect_ids_for_cycle ( library , set_id , pieces , cycle )
  if not cyclic . is_empty ( ) : return cyclic
 var link : Array = library . row ( 13 , set_id ) . values [ pieces - 1 ]
 if int ( link [ 0 ] ) != 21 or int ( link [ 1 ] ) < 0 : return effects
 for effect in library . row ( 21 , int ( link [ 1 ] ) ) . links :
  if int ( effect [ 0 ] ) == 5 and int ( effect [ 1 ] ) >= 0 : effects . append ( int ( effect [ 1 ] ) )
 return effects
static func active_suit_effects ( library : LegacyLibrary , equipped_items : Array ) -> Array [ int ] :
 var piece_counts : Dictionary = { }
 var set_cycles : Dictionary = { }
 var seen : Dictionary = { }
 for item in equipped_items :
  if not item . has ( "id" ) : continue
  var suit_row = library . row ( 2 , int ( item . id ) )
  if int ( suit_row . values [ 11 ] ) == 0 : continue
  var link : Array = suit_row . values [ 30 ]
  if int ( link [ 0 ] ) != 13 or int ( link [ 1 ] ) < 0 : continue
  var set_id = int ( link [ 1 ] )
  if not seen . has ( set_id ) : seen [ set_id ] = { }
  var piece_key = str ( int ( suit_row . values [ 11 ] ) ) + ":" + str ( int ( item . id ) )
  if seen [ set_id ] . has ( piece_key ) : continue
  seen [ set_id ] [ piece_key ] = true
  piece_counts [ set_id ] = int ( piece_counts . get ( set_id , 0 ) ) + 1
  set_cycles [ set_id ] = maxi ( int ( set_cycles . get ( set_id , 0 ) ) , EquipmentLevelRules . row_cycle ( library , int ( item . id ) ) )
 var result : Array [ int ] = [ ]
 var sets = piece_counts . keys ( )
 sets . sort ( )
 for set_id in sets :
  var cycle = int ( set_cycles . get ( set_id , 0 ) )
  for pieces in range ( 2 , mini ( 4 , piece_counts [ set_id ] ) + 1 ) :
   result . append_array ( suit_effects ( library , set_id , pieces , cycle ) )
 return result
static func equipped_effects ( library : LegacyLibrary , equipped_items : Array ) -> Dictionary :
 var ids : Array = [ ]
 for item in equipped_items :
  ids . append_array ( item . get ( "rare_attributes" , [ ] ) )
  ids . append_array ( item . get ( "weapon_special_effects" , [ ] ) )
 ids . append_array ( active_suit_effects ( library , equipped_items ) )
 return merge_effects ( library , ids )
static func merge_effects ( library : LegacyLibrary , ids : Array ) -> Dictionary :
 var result : Dictionary = { }
 for id in ids :
  var v : Array = library . row ( 5 , int ( id ) ) . values
  var type = int ( v [ 4 ] )
  var numbers = Vector4i ( int ( v [ 3 ] ) , int ( v [ 5 ] ) , int ( v [ 6 ] ) , int ( v [ 7 ] ) )
  if result . has ( type ) :
   var previous : Vector4i = result [ type ] . numbers
   result [ type ] . numbers = previous + numbers if int ( v [ 9 ] ) != 0 else previous . max ( numbers )
  else :
   result [ type ] = { "numbers" : numbers , "interval" : int ( v [ 8 ] ) }
 return result
static func static_stats ( effects : Dictionary ) -> Dictionary :
 var result : Dictionary = { }
 for type in STATIC_EFFECT_STATS :
  if effects . has ( type ) : result [ STATIC_EFFECT_STATS [ type ] ] = effects [ type ] . numbers . y
 return result
static func damage_effects ( effects : Dictionary ) -> Dictionary :
 var result : Dictionary = { }
 for type in range ( 10 , 21 ) :
  if not effects . has ( type ) : continue
  var v : Vector4i = effects [ type ] . numbers
  result [ str ( type ) ] = { "chance" : v . x , "value" : v . y }
 return result
static func refine_candidates ( library : LegacyLibrary , item : Dictionary ) -> Array [ int ] :
 var candidates : Array [ int ] = [ ]
 var current : Array = item . get ( "rare_attributes" , [ ] )
 for link in library . row ( 2 , int ( item . id ) ) . links :
  if int ( link [ 0 ] ) == 5 and not CombatRules . has_id ( current , int ( link [ 1 ] ) ) :
   candidates . append ( int ( link [ 1 ] ) )
 return candidates
static func refine_pick ( library : LegacyLibrary , candidates : Array [ int ] , random : RandomNumberGenerator ) -> int :
 var total = 0
 for id in candidates : total += int ( library . row ( 5 , id ) . values [ 2 ] )
 if total <= 0 : return -1
 var value = roll_value ( 0 , total - 1 , random )
 var accumulated = 0
 for id in candidates :
  var weight = int ( library . row ( 5 , id ) . values [ 2 ] )
  if value >= accumulated and value < accumulated + weight : return id
  accumulated += weight
 return -1
static func instance_power ( library : LegacyLibrary , item : Dictionary ) -> int :
 var power = fight_power ( item . get ( "stats" , { } ) , mounted_stats ( library , item ) )
 for id in item . get ( "rare_attributes" , [ ] ) :
  power = int ( _f32 ( _f32 ( power ) + _f32 ( int ( library . row ( 5 , int ( id ) ) . values [ 14 ] ) ) ) )
 return power
static func fight_power ( stats : Dictionary , mounted : Dictionary = { } , rare_bonus : int = 0 ) -> int :
 var attack = _f32 ( int ( stats . get ( "attack" , 0 ) ) + int ( mounted . get ( "attack" , 0 ) ) )
 var defense = _f32 ( int ( stats . get ( "defense" , 0 ) ) + int ( mounted . get ( "defense" , 0 ) ) )
 var power = _f32 ( attack / _f32 ( 1.2 ) )
 power = _f32 ( power + _f32 ( defense * 0.5 ) )
 for key in [ "attack_percent" , "defense_percent" ] :
  power = _f32 ( power + _f32 ( _f32 ( int ( stats . get ( key , 0 ) ) ) * _f32 ( 0.15 ) ) )
 for key in [ "hit" , "dodge" , "critical" ] :
  var coefficient = 0.1 if key == "critical" else 0.05
  var value = _f32 ( int ( stats . get ( key , 0 ) ) + int ( mounted . get ( key , 0 ) ) )
  power = _f32 ( power + _f32 ( value * _f32 ( coefficient ) ) )
 power = _f32 ( power + _f32 ( _f32 ( int ( stats . get ( "max_hp" , 0 ) ) + int ( mounted . get ( "max_hp" , 0 ) ) ) / 25.0 ) )
 return int ( power ) + rare_bonus
static func _f32 ( value : float ) -> float :
 return PackedFloat32Array ( [ value ] ) [ 0 ]
