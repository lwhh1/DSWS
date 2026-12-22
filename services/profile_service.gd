class_name ProfileService
extends RefCounted
static func new_hero ( library : LegacyLibrary , hero : int , hero_name : String ) -> Dictionary :
 var next = SaveStore . fresh_state ( )
 next . hero = hero
 next . hero_name = hero_name
 next . scene_id = int ( library . row ( 3 , hero ) . values [ 20 ] )
 next . map_id = next . scene_id
 next . position = [ -1 , -1 ]
 next . intro_received = false
 return next
static func trial ( library : LegacyLibrary , hero : int ) -> Dictionary :
 var reference : Array = library . row ( 3 , hero ) . values [ 42 ]
 if int ( reference [ 0 ] ) != 53 : return { }
 var definition = library . row ( 53 , int ( reference [ 1 ] ) )
 var next = new_hero ( library , hero , "试玩" )
 next . scene_id = int ( definition . values [ 0 ] )
 next . map_id = next . scene_id
 next . level = int ( definition . values [ 1 ] )
 next . intro_received = true
 for link in definition . links :
  if int ( link [ 0 ] ) == 2 :
   var item = int ( link [ 1 ] )
   PurchaseService . grant ( next , [ { "kind" : "equipment" , "item" : item , "quantity" : 1 } ] , library , Time . get_ticks_usec ( ) )
   next . equipped [ str ( int ( library . row ( 2 , item ) . values [ 11 ] ) ) ] = int ( next . equipment [ -1 ] . uid )
  elif int ( link [ 0 ] ) == 6 :
   if not next . has ( "trial_skill_ids" ) : next . trial_skill_ids = [ ]
   next . trial_skill_ids . append ( int ( link [ 1 ] ) )
   SkillRules . set_slot ( next , next . trial_skill_ids . size ( ) - 1 , int ( library . row ( 6 , int ( link [ 1 ] ) ) . values [ 4 ] ) )
 return next
static func prepare ( library : LegacyLibrary , store : SaveStore ) -> bool :
 var next = store . state . duplicate ( true )
 return store . commit ( next ) if complete ( library , next ) else true
static func complete ( library : LegacyLibrary , next : Dictionary ) -> bool :
 # 旧 v2 动态 id 必须先重映射，避免后续 complete_instance 按错位武器行补特效。
 var changed = EquipmentLevelMigrationRules . remap_state ( library , next )
 EquipmentLevelRules . ensure_for_state ( library , next )
 if not next . get ( "intro_received" , false ) and not next . has ( "hero_name" ) :
  var script_scene = { 0 : 0 , 1 : 1 } . get ( int ( next . hero ) , -1 )
  var script_index = { 0 : 4 , 1 : 3 } . get ( int ( next . hero ) , -1 )
  if script_scene >= 0 :
   var scripts : Array = library . read_json ( "logic/scripts.json" )
   var rewards : Array = [ ]
   for command in scripts [ script_scene ] . scripts [ script_index ] [ 0 ] . commands :
    if int ( command . opcode ) == 8 :
     rewards . append ( { "kind" : "equipment" , "item" : int ( command . args [ 1 ] ) , "quantity" : int ( command . args [ 2 ] ) } )
   var first_uid = int ( next . next_item_id )
   PurchaseService . grant ( next , rewards , library , Time . get_ticks_usec ( ) )
   for item in next . equipment :
    if int ( item . uid ) >= first_uid :
     var slot = str ( int ( library . row ( 2 , int ( item . id ) ) . values [ 11 ] ) )
     if not next . equipped . has ( slot ) :
      next . equipped [ slot ] = int ( item . uid )
   next . intro_received = true
   changed = true
 for item in next . equipment :
  changed = EquipmentRules . complete_instance ( library , item ) or changed
 for field in [ "storage_equipment" , "pouch_equipment" ] :
  for item in next . get ( field , [ ] ) : changed = EquipmentRules . complete_instance ( library , item ) or changed
 changed = EquipmentLevelMigrationRules . migrate_state ( library , next ) or changed
 return changed
