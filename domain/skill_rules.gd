class_name SkillRules
extends RefCounted
static func bases ( library : LegacyLibrary , hero : int ) -> Array [ int ] :
 var result : Array [ int ] = [ ]
 if hero < 0 or hero >= library . tables [ 3 ] . rows . size ( ) : return result
 for link in library . row ( 3 , hero ) . links :
  if int ( link [ 0 ] ) == 6 : result . append ( int ( link [ 1 ] ) )
 return result
static func base_id ( library : LegacyLibrary , hero : int , index : int ) -> int :
 for id in bases ( library , hero ) :
  if int ( library . row ( 6 , id ) . values [ 4 ] ) == index : return id
 return -1
static func owns_row ( library : LegacyLibrary , hero : int , index : int , id : int ) -> bool :
 var base = base_id ( library , hero , index )
 if base < 0 or id < 0 or id >= library . tables [ 6 ] . rows . size ( ) : return false
 if int ( library . row ( 6 , base ) . values [ 5 ] ) == 2 : return id == base
 return int ( library . row ( 6 , id ) . values [ 4 ] ) == index
static func record ( library : LegacyLibrary , state : Dictionary , index : int ) -> Dictionary :
 if index < 0 : return { }
 var base = base_id ( library , int ( state . hero ) , index )
 if base < 0 : return { }
 var row = base
 var special = int ( library . row ( 6 , base ) . values [ 5 ] ) == 2
 var level = 1 if special else 0
 for key in state . get ( "skills" , { } ) :
  var id = int ( str ( key ) )
  var stored = int ( state . skills [ key ] )
  if id < 0 or id >= library . tables [ 6 ] . rows . size ( ) : continue
  if int ( library . row ( 6 , id ) . values [ 4 ] ) == index and ( not special or id == base ) and stored > 0 and stored >= level :
   row = id
   level = stored
 return { "base" : base , "row" : row , "index" : index , "level" : level , "values" : library . row ( 6 , row ) . values }
static func learn_preview ( library : LegacyLibrary , state : Dictionary , index : int ) -> Dictionary :
 var skill = record ( library , state , index )
 if skill . is_empty ( ) : return { "ok" : false , "message" : "技能不存在。" }
 var values : Array = skill . values
 var target = int ( values [ 17 ] [ 1 ] ) if int ( skill . level ) > 0 and int ( values [ 17 ] [ 1 ] ) >= 0 else int ( skill . row )
 var required_level = int ( library . row ( 6 , target ) . values [ 10 ] )
 var result = { "ok" : false , "message" : "" , "index" : index , "row" : skill . row , "level" : skill . level ,
  "next_row" : target , "next_level" : int ( skill . level ) + 1 , "maximum" : int ( values [ 3 ] ) ,
  "required_level" : required_level , "points" : int ( values [ 27 ] ) , "coins" : int ( values [ 35 ] ) ,
  "prerequisite" : int ( values [ 18 ] ) , "prerequisite_level" : int ( values [ 19 ] ) , "name" : str ( values [ 0 ] ) }
 if result . prerequisite >= 0 :
  var previous = record ( library , state , int ( result . prerequisite ) )
  if previous . is_empty ( ) or int ( previous . level ) < result . prerequisite_level :
   result . message = "需要%s达到%d级" % [ str ( previous . values [ 0 ] ) if not previous . is_empty ( ) else "前置技能" , result . prerequisite_level ]
   return result
 if int ( state . level ) < required_level : result . message = "需要角色达到%d级" % required_level
 elif int ( skill . level ) >= result . maximum : result . message = "技能已满级"
 elif int ( state . get ( "skill_points" , 0 ) ) < result . points : result . message = "技能点不足"
 elif int ( state . coins ) < result . coins : result . message = "铜钱不足"
 else : result . ok = true
 return result
static func resource_cost ( library : LegacyLibrary , row : int ) -> int :
 var values : Array = library . row ( 6 , row ) . values
 var index = int ( values [ 4 ] )
 var base = base_id ( library , 0 , index )
 if base >= 0 and owns_row ( library , 0 , index , row ) : return int ( library . row ( 6 , base ) . values [ 14 ] )
 return int ( values [ 14 ] )
static func has_available_upgrade ( library : LegacyLibrary , state : Dictionary ) -> bool :
 for base in bases ( library , int ( state . hero ) ) :
  var values : Array = library . row ( 6 , base ) . values
  if int ( values [ 5 ] ) != 2 and learn_preview ( library , state , int ( values [ 4 ] ) ) . ok : return true
 return false
static func set_record ( library : LegacyLibrary , next : Dictionary , index : int , row : int , level : int ) -> void :
 if not next . has ( "skills" ) : next . skills = { }
 for key in next . skills . keys ( ) :
  if owns_row ( library , int ( next . hero ) , index , int ( str ( key ) ) ) : next . skills . erase ( key )
 next . skills [ str ( row ) ] = level
static func deploy_preview ( library : LegacyLibrary , state : Dictionary , index : int , key : int ) -> Dictionary :
 var skill = record ( library , state , index )
 if skill . is_empty ( ) or key < 0 or key > 7 : return { "ok" : false , "message" : "技能栏位置无效。" }
 if int ( skill . level ) <= 0 : return { "ok" : false , "message" : "技能尚未学习" }
 if int ( skill . values [ 29 ] ) != -1 : return { "ok" : false , "message" : "此技能不能单独配置" }
 if int ( skill . values [ 5 ] ) == 2 : return { "ok" : false , "message" : "此技能使用专属按键" }
 return { "ok" : true , "message" : "" , "index" : index , "key" : key , "row" : skill . row }
static func set_slot ( next : Dictionary , key : int , index : int ) -> void :
 if not next . has ( "skill_slots" ) : next . skill_slots = { }
 for existing in next . skill_slots . keys ( ) :
  if int ( next . skill_slots [ existing ] ) == index : next . skill_slots . erase ( existing )
 next . skill_slots [ str ( key ) ] = index
 var combat : Variant = next . get ( "combat" )
 if combat is Dictionary and combat . get ( "skill_links" ) is Array :
  var kept : Array = [ ]
  for link in combat . skill_links :
   if link is Dictionary and link . has_all ( [ "key" , "parent" ] ) and next . skill_slots . get ( str ( int ( link . key ) ) ) == link . parent :
    kept . append ( link )
  if kept . is_empty ( ) : combat . erase ( "skill_links" )
  else : combat . skill_links = kept
static func assigned_row ( library : LegacyLibrary , state : Dictionary , key : int ) -> int :
 if key < 0 or key > 8 : return -1
 var index = int ( state . get ( "skill_slots" , { } ) . get ( str ( key ) , 18 if key == 8 else -1 ) )
 var skill = record ( library , state , index )
 if skill . is_empty ( ) or ( int ( skill . level ) <= 0 and not state . has ( "trial_skill_ids" ) ) : return -1
 return int ( skill . row )
static func followup ( library : LegacyLibrary , state : Dictionary , parent : Array ) -> Dictionary :
 var child = record ( library , state , int ( parent [ 28 ] ) )
 if child . is_empty ( ) or int ( child . level ) <= 0 or int ( child . values [ 29 ] ) != int ( parent [ 4 ] ) : return { }
 return child
static func saved_link ( library : LegacyLibrary , state : Dictionary , link : Variant ) -> Dictionary :
 if not link is Dictionary or not SaveValidator . integer ( link . get ( "key" ) , 0 , 7 ) : return { }
 for field in [ "parent" , "child" , "remaining" ] :
  if not SaveValidator . integer ( link . get ( field ) ) : return { }
 var row = assigned_row ( library , state , int ( link . key ) )
 if row < 0 : return { }
 var parent : Array = library . row ( 6 , row ) . values
 if int ( parent [ 4 ] ) != int ( link . parent ) or int ( parent [ 28 ] ) != int ( link . child ) : return { }
 var child = followup ( library , state , parent )
 var window = int ( parent [ 25 ] )
 if child . is_empty ( ) or not SaveValidator . integer ( link . remaining , 1 if window > 0 else 0 , window ) : return { }
 return { "row" : int ( child . row ) , "window" : window }
static func can_interrupt ( library : LegacyLibrary , active_row : int , target_index : int ) -> bool :
 var values : Array = library . row ( 6 , active_row ) . values
 return int ( values [ 31 ] ) == 0 and target_index != int ( values [ 28 ] )
static func grant_script ( library : LegacyLibrary , next : Dictionary , row : int , key : int ) -> bool :
 if row < 0 or row >= library . tables [ 6 ] . rows . size ( ) or key < 0 or key > 8 : return false
 var values : Array = library . row ( 6 , row ) . values
 var index = int ( values [ 4 ] )
 if not owns_row ( library , int ( next . hero ) , index , row ) : return false
 set_record ( library , next , index , row , int ( values [ 10 ] ) )
 set_slot ( next , key , index )
 return true
static func validate_slots ( library : LegacyLibrary , state : Dictionary ) -> String :
 if not state . has ( "skill_slots" ) : return ""
 if not state . skill_slots is Dictionary : return "技能栏记录无效。"
 var seen : Array [ int ] = [ ]
 for key in state . skill_slots :
  if not key is String or not key . is_valid_int ( ) or str ( int ( key ) ) != key or int ( key ) < 0 or int ( key ) > 8 :
   return "技能栏位置无效。"
  var index = state . skill_slots [ key ]
  if not SaveValidator . integer ( index , 0 ) : return "技能栏编号无效。"
  var skill = record ( library , state , int ( index ) )
  if skill . is_empty ( ) or int ( skill . level ) <= 0 or seen . has ( int ( index ) ) : return "技能栏包含未学习、其他职业或重复技能。"
  if int ( key ) == 8 and int ( skill . values [ 5 ] ) != 2 : return "专属技能栏配置无效。"
  var training_binding = int ( state . hero ) == 2 and key == "4" and int ( skill . row ) == 211 and int ( state . get ( "scene_id" , -1 ) ) in [ 328 , 329 , 330 ]
  if int ( key ) < 8 and ( int ( skill . values [ 5 ] ) == 2 or ( int ( skill . values [ 29 ] ) != -1 and not training_binding ) ) :
   return "附属或专属技能不能占用普通技能栏。"
  seen . append ( int ( index ) )
 return ""
