class_name SkillService
extends RefCounted
var content : LegacyLibrary
var saves : SaveStore
var busy : bool = false
func _init ( library : LegacyLibrary , store : SaveStore ) -> void :
 content = library
 saves = store
func learn ( index : int , expected_revision : int , checkpoint : Callable = Callable ( ) ) -> Dictionary :
 if busy or expected_revision != saves . revision : return { "ok" : false , "message" : "技能状态已更新，请重新选择。" }
 var plan = SkillRules . learn_preview ( content , saves . state , index )
 if not plan . ok : return plan
 var next = saves . state . duplicate ( true )
 next . skill_points = int ( next . get ( "skill_points" , 0 ) ) - int ( plan . points )
 next . coins = int ( next . coins ) - int ( plan . coins )
 SkillRules . set_record ( content , next , index , int ( plan . next_row ) , int ( plan . next_level ) )
 return _commit ( next , { "ok" : true , "message" : "技能学习成功" , "index" : index , "row" : plan . next_row , "level" : plan . next_level } , checkpoint )
func deploy ( index : int , key : int , expected_revision : int , checkpoint : Callable = Callable ( ) ) -> Dictionary :
 if busy or expected_revision != saves . revision : return { "ok" : false , "message" : "技能状态已更新，请重新选择。" }
 var plan = SkillRules . deploy_preview ( content , saves . state , index , key )
 if not plan . ok : return plan
 if int ( saves . state . get ( "skill_slots" , { } ) . get ( str ( key ) , -1 ) ) == index :
  var existing = { "ok" : true , "message" : "技能已配置" , "unchanged" : true }
  return _commit ( saves . state . duplicate ( true ) , existing , checkpoint ) if checkpoint . is_valid ( ) else existing
 var next = saves . state . duplicate ( true )
 SkillRules . set_slot ( next , key , index )
 return _commit ( next , { "ok" : true , "message" : "技能已配置" , "index" : index , "key" : key } , checkpoint )
func _commit ( next : Dictionary , result : Dictionary , checkpoint : Callable ) -> Dictionary :
 busy = true
 if checkpoint . is_valid ( ) : checkpoint . call ( next )
 var success = saves . commit ( next )
 busy = false
 return result if success else { "ok" : false , "message" : saves . last_error }
