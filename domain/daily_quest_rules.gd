class_name DailyQuestRules
extends RefCounted
const TASKS = [
 { "id" : "bosses" , "name" : "斗神狂人" , "target" : 20 , "description" : "任何模式累计击杀20个BOSS" } ,
 { "id" : "enemies" , "name" : "杀戮狂人" , "target" : 500 , "description" : "任何模式累计击杀500个敌人" } ,
 { "id" : "clears" , "name" : "通关狂人" , "target" : 15 , "description" : "任意模式累计通关15关" } ,
]
const REWARD = 100
static func record ( state : Dictionary , day : int ) -> Dictionary :
 var saved : Dictionary = state . get ( "daily_tasks" , { } )
 if int ( saved . get ( "day" , 0 ) ) == day : return saved . duplicate ( true )
 return { "day" : day , "bosses" : 0 , "enemies" : 0 , "clears" : 0 , "claimed" : [ ] }
static func add ( state : Dictionary , key : String , count : int , day : int ) -> void :
 var daily = record ( state , day )
 for task in TASKS :
  if task . id == key : daily [ key ] = mini ( int ( task . target ) , int ( daily [ key ] ) + maxi ( 0 , count ) )
 state . daily_tasks = daily
static func can_claim ( state : Dictionary , id : String , day : int ) -> bool :
 var daily = record ( state , day )
 for task in TASKS :
  if task . id == id : return int ( daily [ id ] ) >= int ( task . target ) and not daily . claimed . has ( id )
 return false
static func any_claimable ( state : Dictionary , day : int ) -> bool :
 return TASKS . any ( func ( task ) : return can_claim ( state , task . id , day ) )
static func claim ( state : Dictionary , id : String , day : int ) -> bool :
 if not can_claim ( state , id , day ) : return false
 state . daily_tasks = record ( state , day )
 state . daily_tasks . claimed . append ( id )
 state . ingots = int ( state . ingots ) + REWARD
 return true
static func merge_kills ( state : Dictionary , current : Dictionary , previous : Dictionary , day : int ) -> void :
 state . daily_tasks = record ( state , day )
 if int ( current . get ( "day" , 0 ) ) != day : return
 for key in [ "bosses" , "enemies" ] :
  var prior = int ( previous . get ( key , 0 ) ) if int ( previous . get ( "day" , 0 ) ) == day else 0
  add ( state , key , maxi ( 0 , int ( current . get ( key , 0 ) ) - prior ) , day )
static func valid ( value : Variant ) -> bool :
 if not value is Dictionary or not SaveValidator . integer ( value . get ( "day" ) , 19700101 , 99991231 ) : return false
 if not value . get ( "claimed" ) is Array or value . claimed . size ( ) > 3 : return false
 var allowed : Array [ String ] = [ ]
 for task in TASKS :
  if not SaveValidator . integer ( value . get ( task . id ) , 0 , int ( task . target ) ) : return false
  allowed . append ( task . id )
 var seen : Array = [ ]
 for id in value . claimed :
  if not id is String or not allowed . has ( id ) or seen . has ( id ) : return false
  for task in TASKS :
   if task . id == id and int ( value [ id ] ) < int ( task . target ) : return false
  seen . append ( id )
 return true
