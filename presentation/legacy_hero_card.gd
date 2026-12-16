class_name LegacyHeroCard
extends LegacyUIButton
var selected : bool = false
func _process ( delta : float ) -> void :
 if not is_visible_in_tree ( ) : return
 var offset = art . action - normal_action
 if selected and offset == 0 : art . play ( normal_action + 1 , false )
 elif not selected and offset == 2 : art . play ( normal_action + 3 , false )
 art . advance ( delta * 60 )
 if not art . playing :
  if offset == 1 : art . play ( normal_action + ( 2 if selected else 3 ) , selected )
  elif offset == 3 : art . play ( normal_action + ( 1 if selected else 0 ) , not selected )
