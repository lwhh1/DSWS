class_name TrialSaveStore
extends SaveStore
func _init ( initial : Dictionary ) -> void :
 super ( "memory://trial" )
 state = initial . duplicate ( true )
func open ( _create_if_missing : bool = true ) -> bool : return not state . is_empty ( )
func commit ( next_state : Dictionary ) -> bool :
 state = next_state . duplicate ( true )
 revision += 1
 return true
