class_name LegacyDailyQuests
extends LegacyForm
signal closed
signal claim_requested ( id : String , day : int )
var profile : Dictionary
var day : int
var cards : Dictionary = { }
var date_label : Label
var reward_summary : Label
var clock_elapsed = 0.0
func open ( content : LegacyLibrary , state : Dictionary ) -> void :
 configure ( content , 23 )
 ImperialPageSkin . shell ( self , "日常任务" , "每日历练  ·  三重挑战" )
 ImperialPageSkin . button ( self , "返回任务" , Rect2 ( 1047 , 57 , 158 , 44 ) , func ( ) : closed . emit ( ) )
 date_label = ImperialPageSkin . label ( self , "" , Rect2 ( 92 , 133 , 590 , 29 ) , 19 , ImperialPageSkin . MUTED )
 reward_summary = ImperialPageSkin . label ( self , "" , Rect2 ( 782 , 133 , 415 , 29 ) , 19 , ImperialPageSkin . GOLD )
 reward_summary . horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
 for index in 3 :
  var task : Dictionary = DailyQuestRules . TASKS [ index ]
  var x = 92 + index * 376
  ImperialPageSkin . picture ( self , "card.png" , Rect2 ( x , 177 , 344 , 424 ) , 3 )
  ImperialPageSkin . seal ( self , Rect2 ( x + 120 , 232 , 104 , 104 ) , [ "斗" , "战" , "胜" ] [ index ] )
  ImperialPageSkin . title ( self , task . name , Rect2 ( x + 26 , 345 , 292 , 38 ) , 28 , true )
  ImperialPageSkin . label ( self , [ "任意模式累计击杀BOSS" , "任意模式累计击杀敌人" , "任意模式累计完成通关" ] [ index ] , Rect2 ( x + 25 , 387 , 294 , 25 ) , 18 , ImperialPageSkin . MUTED , true )
  var progress = ProgressBar . new ( )
  progress . position = Vector2 ( x + 46 , 458 )
  progress . size = Vector2 ( 252 , 11 )
  progress . max_value = int ( task . target )
  progress . show_percentage = false
  progress . add_theme_font_size_override ( "font_size" , 1 )
  var track = StyleBoxFlat . new ( )
  track . bg_color = Color ( "06131b" )
  track . border_color = Color ( "8b774e" )
  track . set_border_width_all ( 1 )
  track . set_corner_radius_all ( 2 )
  var fill = StyleBoxFlat . new ( )
  fill . bg_color = Color ( "6fb3a1" )
  fill . border_color = Color ( "b9d3aa" )
  fill . set_border_width_all ( 1 )
  fill . set_corner_radius_all ( 2 )
  progress . add_theme_stylebox_override ( "background" , track )
  progress . add_theme_stylebox_override ( "fill" , fill )
  progress . size = Vector2 ( 252 , 11 )
  progress . mouse_filter = Control . MOUSE_FILTER_IGNORE
  progress . z_index = 20
  add_child ( progress )
  progress . set_deferred ( "size" , Vector2 ( 252 , 11 ) )
  var amount = ImperialPageSkin . label ( self , "" , Rect2 ( x + 35 , 418 , 274 , 32 ) , 23 , ImperialPageSkin . INK , true )
  ImperialPageSkin . label ( self , "奖励  100 元宝" , Rect2 ( x + 35 , 483 , 274 , 29 ) , 22 , ImperialPageSkin . GOLD , true )
  var claim = ImperialPageSkin . button ( self , "领取奖励" , Rect2 ( x + 37 , 526 , 270 , 47 ) , func ( ) : claim_requested . emit ( task . id , day ) , true )
  cards [ task . id ] = { "bar" : progress , "amount" : amount , "button" : claim }
 ImperialPageSkin . label ( self , "每日 00:00 刷新   ·   BOSS 同时计入敌人击杀   ·   每项奖励每日限领一次" , Rect2 ( 96 , 606 , 1088 , 29 ) , 17 , ImperialPageSkin . MUTED , true )
 refresh_profile ( state )
func refresh_profile ( state : Dictionary ) -> void :
 profile = state
 day = SigninRules . local_day ( )
 var daily = DailyQuestRules . record ( state , day )
 date_label . text = "%04d年%02d月%02d日 · 今日挑战" % [ day / 10000 , day / 100 % 100 , day % 100 ]
 var completed = 0
 for task in DailyQuestRules . TASKS :
  var card : Dictionary = cards [ task . id ]
  card . bar . value = int ( daily [ task . id ] )
  card . amount . text = "%d / %d" % [ int ( daily [ task . id ] ) , int ( task . target ) ]
  card . button . disabled = not DailyQuestRules . can_claim ( state , task . id , day )
  card . button . text = "已领取" if daily . claimed . has ( task . id ) else ( "领取奖励" if not card . button . disabled else "未完成" )
  if int ( daily [ task . id ] ) >= int ( task . target ) : completed += 1
 reward_summary . text = "已完成 %d / 3   ·   已领取 %d / 300 元宝" % [ completed , daily . claimed . size ( ) * DailyQuestRules . REWARD ]
func _process ( delta : float ) -> void :
 clock_elapsed += delta
 if clock_elapsed < 1.0 : return
 clock_elapsed = 0.0
 if SigninRules . local_day ( ) != day : refresh_profile ( profile )
