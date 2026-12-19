class_name LegacyConfirmation
extends LegacyForm
signal confirmed
signal cancelled
var panel = Control . new ( )
var body = RichTextLabel . new ( )
var accept_button : LegacyUIButton
var cancel_button : LegacyUIButton
var equipment_preview : Node2D
var preview_height : float = 0
var _accept_caption : Label
var _center_prompt : bool = false
var quantity_edit : LineEdit
var purchase_quantity : int = 0
var grant_amount : int = 0
var unlock_plan : Dictionary = { }
func open ( content : LegacyLibrary , title : String , subtitle : String ) -> void :
 _build ( content , Vector2 ( 400 , 200 ) )
 body . text = "[center][color=#ffdb96]" + title + "[/color]\n[font_size=20][color=#e0e7ed]" + subtitle + "[/color][/font_size][/center]"
func open_money_entry ( content : LegacyLibrary , description : String ) -> void :
 _build ( content , Vector2 ( 400 , 200 ) )
 body . text = "[center]" + description + "[/center]"
func open_reforge ( content : LegacyLibrary , item_name : String , level : int , gem_count : int ) -> void :
 _build ( content , Vector2 ( 580 , 330 ) , 2 , 24 , [ "确认重铸" , "取消" ] )
 add_original_backdrop ( ) . z_index = -2
 for child in panel . get_children ( ) :
  if child is NinePatchRect : child . hide ( )
 ImperialPageSkin . panel ( panel , Rect2 ( Vector2 . ZERO , panel . size ) , -1 )
 body . hide ( )
 ImperialPageSkin . title ( panel , "确认装备重铸" , Rect2 ( 30 , 22 , 520 , 38 ) , 30 , true )
 var name_label = ImperialPageSkin . label ( panel , item_name , Rect2 ( 30 , 72 , 520 , 30 ) , 23 , ImperialPageSkin . GOLD , true )
 name_label . clip_text = true
 ImperialPageSkin . rule ( panel , Rect2 ( 32 , 112 , 516 , 1 ) )
 ImperialPageSkin . label ( panel , "强化 +%d → +0  ·  %d 颗宝石返还背包" % [ level , gem_count ] , Rect2 ( 30 , 126 , 520 , 32 ) , 21 , ImperialPageSkin . INK , true )
 ImperialPageSkin . label ( panel , "词条、原有基础数值和已开启孔位全部保留" , Rect2 ( 30 , 167 , 520 , 27 ) , 18 , ImperialPageSkin . MUTED , true )
 ImperialPageSkin . label ( panel , "已消耗的强化材料与铜钱不返还" , Rect2 ( 30 , 207 , 520 , 28 ) , 20 , ImperialPageSkin . ROSE , true )
 ImperialPageSkin . decorate_button ( accept_button , true )
 ImperialPageSkin . decorate_button ( cancel_button )
 _accept_caption . add_theme_font_size_override ( "font_size" , 22 )
 for child in cancel_button . get_children ( ) :
  if child is Label : child . add_theme_font_size_override ( "font_size" , 22 )
func open_retreat ( content : LegacyLibrary ) -> void :
 _build ( content , Vector2 ( 400 , 200 ) , 2 , 23 , [ "是" , "否" ] )
 _center_prompt = true
 body . add_theme_font_size_override ( "normal_font_size" , 30 )
 body . text = "[center]" + str ( library . read_json ( "ui/strings.json" ) . GT_GAME_EXIT ) + "[/center]"
func open_success ( content : LegacyLibrary , text_id : String ) -> void :
 _build ( content , Vector2 ( 400 , 200 ) , 1 , 40 )
 body . text = "[center]" + str ( library . read_json ( "ui/strings.json" ) [ text_id ] ) + "[/center]"
func open_coin_gift_intro ( content : LegacyLibrary , price : int , summary : String ) -> void :
 _build ( content , Vector2 ( 460 , 260 ) , 2 , 20 , [ "购买" , "取消" ] )
 add_original_backdrop ( ) . z_index = -1
 body . size . x = 440
 body . text = "[center][color=#ffdb96][font_size=28]铜钱礼包[/font_size][/color]\n[font_size=21]售价 %d 元宝 / 个\n%s[/font_size][/center]" % [ int ( price ) , summary ]
 accept_button . name = "CoinGiftBuyButton"
 cancel_button . name = "CoinGiftCancelButton"
func open_shop_quantity ( content : LegacyLibrary , title : String , cost : Dictionary , units : int ,
  unit_name : String = "个" , detail : String = "" , available : int = -1 ) -> void :
 _build ( content , Vector2 ( 460 , 280 ) , 2 , 20 , [ "购买" , "取消" ] )
 add_original_backdrop ( ) . z_index = -1
 body . size . x = 440
 body . hide ( )
 ProfilePageSkin . heading ( panel , title , Rect2 ( 30 , 13 , 400 , 51 ) , 25 )
 quantity_edit = LineEdit . new ( )
 quantity_edit . name = "PurchaseQuantity"
 quantity_edit . position = Vector2 ( 153 , 78 )
 quantity_edit . size = Vector2 ( 154 , 46 )
 quantity_edit . alignment = HORIZONTAL_ALIGNMENT_CENTER
 quantity_edit . virtual_keyboard_type = LineEdit . KEYBOARD_TYPE_NUMBER
 quantity_edit . virtual_keyboard_enabled = true
 quantity_edit . virtual_keyboard_show_on_focus = true
 quantity_edit . keep_editing_on_text_submit = false
 quantity_edit . select_all_on_focus = true
 quantity_edit . max_length = 12
 quantity_edit . placeholder_text = "购买份数"
 quantity_edit . text = "1"
 quantity_edit . add_theme_font_override ( "font" , load ( LegacyLibrary . ROOT + "font.ttf" ) )
 quantity_edit . add_theme_font_size_override ( "font_size" , 25 )
 var field = StyleBoxFlat . new ( )
 field . bg_color = Color ( "081326" )
 field . border_color = Color ( "b68c53" )
 field . set_border_width_all ( 2 )
 field . set_corner_radius_all ( 5 )
 quantity_edit . add_theme_stylebox_override ( "normal" , field )
 panel . add_child ( quantity_edit )
 var caption = label ( 8 , "购买份数" , 20 , HORIZONTAL_ALIGNMENT_RIGHT )
 caption . position = Vector2 ( 26 , 78 )
 caption . size = Vector2 ( 112 , 46 )
 caption . reparent ( panel , false )
 var total = label ( 8 , "" , 22 , HORIZONTAL_ALIGNMENT_CENTER )
 total . name = "PurchaseTotal"
 total . position = Vector2 ( 12 , 132 )
 total . size = Vector2 ( 436 , 42 )
 total . reparent ( panel , false )
 var detail_label : Label = null
 if not detail . is_empty ( ) :
  detail_label = label ( 8 , detail , 17 , HORIZONTAL_ALIGNMENT_CENTER )
  detail_label . name = "PurchaseDetail"
  detail_label . position = Vector2 ( 12 , 174 )
  detail_label . size = Vector2 ( 436 , 28 )
  detail_label . reparent ( panel , false )
  detail_label . add_theme_color_override ( "font_color" , Color ( "e0e7ed" ) )
 var currency = "元宝" if cost . currency == "ingots" else "铜钱"
 var update = func ( value : String ) :
  var raw = value . strip_edges ( )
  var quantity = raw . to_int ( ) if raw . is_valid_int ( ) else 0
  purchase_quantity = 0
  var in_range = quantity >= 1 and quantity <= PurchaseService . MAX_SHOP_QUANTITY
  var total_cost = int ( cost . amount ) * quantity
  if in_range and available < 0 and int ( available ) != -1 :
   total . text = "存档货币数据异常。"
  elif in_range and available >= 0 and total_cost > available :
   total . text = "%s不足：需要 %d，当前 %d" % [ currency , total_cost , available ]
  elif in_range :
   purchase_quantity = quantity
   total . text = "共 %d %s    合计 %d %s" % [ units * quantity , unit_name , total_cost , currency ]
  else :
   total . text = "请输入 1～%d 份" % PurchaseService . MAX_SHOP_QUANTITY
  accept_button . disabled = purchase_quantity == 0
  if accept_button . disabled : _accept_caption . modulate = Color ( 0.6 , 0.6 , 0.6 )
  else : _accept_caption . modulate = Color . WHITE
 accept_button . name = "PurchaseAcceptButton"
 cancel_button . name = "PurchaseCancelButton"
 quantity_edit . text_changed . connect ( update )
 quantity_edit . text_submitted . connect ( func ( _text ) :
  quantity_edit . release_focus ( )
  DisplayServer . virtual_keyboard_hide ( )
  if is_instance_valid ( accept_button ) and not accept_button . disabled : accept_button . emit_signal ( "pressed" ) )
 quantity_edit . focus_entered . connect ( func ( ) : set_process ( true ) )
 quantity_edit . focus_exited . connect ( func ( ) :
  panel . position . y = ( size . y - panel . size . y ) * 0.5
  set_process ( false ) )
 update . call ( quantity_edit . text )
func open_yuanbao_grant ( content : LegacyLibrary , max_amount : int = RewardBoostRules . WELFARE_YUANBAO_MAX_GRANT ,
  current_balance : int = 0 ) -> void :
 _build ( content , Vector2 ( 460 , 260 ) , 2 , 20 , [ "领取" , "取消" ] )
 add_original_backdrop ( ) . z_index = -1
 body . hide ( )
 ProfilePageSkin . heading ( panel , "获得元宝" , Rect2 ( 30 , 13 , 400 , 51 ) , 25 )
 quantity_edit = LineEdit . new ( )
 quantity_edit . name = "GrantQuantity"
 quantity_edit . position = Vector2 ( 153 , 78 )
 quantity_edit . size = Vector2 ( 154 , 46 )
 quantity_edit . alignment = HORIZONTAL_ALIGNMENT_CENTER
 quantity_edit . virtual_keyboard_type = LineEdit . KEYBOARD_TYPE_NUMBER
 quantity_edit . virtual_keyboard_enabled = true
 quantity_edit . virtual_keyboard_show_on_focus = true
 quantity_edit . keep_editing_on_text_submit = false
 quantity_edit . select_all_on_focus = true
 quantity_edit . max_length = 12
 quantity_edit . placeholder_text = "元宝数量"
 quantity_edit . text = "100"
 quantity_edit . add_theme_font_override ( "font" , load ( LegacyLibrary . ROOT + "font.ttf" ) )
 quantity_edit . add_theme_font_size_override ( "font_size" , 25 )
 var field = StyleBoxFlat . new ( )
 field . bg_color = Color ( "081326" )
 field . border_color = Color ( "b68c53" )
 field . set_border_width_all ( 2 )
 field . set_corner_radius_all ( 5 )
 quantity_edit . add_theme_stylebox_override ( "normal" , field )
 panel . add_child ( quantity_edit )
 var caption = label ( 8 , "获得元宝" , 20 , HORIZONTAL_ALIGNMENT_RIGHT )
 caption . position = Vector2 ( 26 , 78 )
 caption . size = Vector2 ( 112 , 46 )
 caption . reparent ( panel , false )
 var total = label ( 8 , "" , 22 , HORIZONTAL_ALIGNMENT_CENTER )
 total . name = "GrantPreview"
 total . position = Vector2 ( 12 , 132 )
 total . size = Vector2 ( 436 , 42 )
 total . reparent ( panel , false )
 var detail = label ( 8 , "输入多少得多少，不限次数", 17 , HORIZONTAL_ALIGNMENT_CENTER )
 detail . name = "GrantDetail"
 detail . position = Vector2 ( 12 , 174 )
 detail . size = Vector2 ( 436 , 28 )
 detail . reparent ( panel , false )
 detail . add_theme_color_override ( "font_color" , Color ( "e0e7ed" ) )
 var remaining = maxi ( 0 , RewardBoostRules . WELFARE_YUANBAO_SAFE_CAP - maxi ( 0 , current_balance ) )
 var effective_max = mini ( maxi ( 0 , max_amount ) , remaining )
 var update = func ( value : String ) :
  grant_amount = 0
  if current_balance < 0 :
   total . text = "元宝数据异常。"
  else :
   var parsed = RewardBoostRules . parse_welfare_yuanbao_grant ( value )
   if not bool ( parsed . get ( "ok" , false ) ) :
    total . text = str ( parsed . get ( "message" , "请输入正整数。" ) )
   elif int ( parsed . amount ) > effective_max :
    total . text = "元宝已达上限。" if remaining <= 0 else "当前最多可领取 %d 元宝。" % effective_max
   else :
    grant_amount = int ( parsed . amount )
    total . text = "将获得 %d 元宝" % grant_amount
  accept_button . disabled = grant_amount == 0
  if accept_button . disabled : _accept_caption . modulate = Color ( 0.6 , 0.6 , 0.6 )
  else : _accept_caption . modulate = Color . WHITE
 accept_button . name = "YuanbaoGrantButton"
 cancel_button . name = "YuanbaoCancelButton"
 quantity_edit . text_changed . connect ( update )
 quantity_edit . text_submitted . connect ( func ( _text ) :
  quantity_edit . release_focus ( )
  DisplayServer . virtual_keyboard_hide ( )
  if is_instance_valid ( accept_button ) and not accept_button . disabled : accept_button . emit_signal ( "pressed" ) )
 quantity_edit . focus_entered . connect ( func ( ) : set_process ( true ) )
 quantity_edit . focus_exited . connect ( func ( ) :
  panel . position . y = ( size . y - panel . size . y ) * 0.5
  set_process ( false ) )
 update . call ( quantity_edit . text )
func open_inventory_unlock ( content : LegacyLibrary , inventory : InventoryService , category : int ) -> void :
 _build ( content , Vector2 ( 500 , 320 ) , 2 , 20 , [ "解锁" , "取消" ] )
 add_original_backdrop ( ) . z_index = -1
 body . hide ( )
 ProfilePageSkin . heading ( panel , "解锁仓库格子" if category == 2 else "解锁背包格子" , Rect2 ( 30 , 13 , 440 , 51 ) , 25 )
 quantity_edit = LineEdit . new ( )
 quantity_edit . name = "UnlockQuantity"
 quantity_edit . position = Vector2 ( 180 , 78 )
 quantity_edit . size = Vector2 ( 160 , 46 )
 quantity_edit . alignment = HORIZONTAL_ALIGNMENT_CENTER
 quantity_edit . virtual_keyboard_type = LineEdit . KEYBOARD_TYPE_NUMBER
 quantity_edit . virtual_keyboard_enabled = true
 quantity_edit . virtual_keyboard_show_on_focus = true
 quantity_edit . keep_editing_on_text_submit = false
 quantity_edit . select_all_on_focus = true
 quantity_edit . max_length = 12
 quantity_edit . text = "4"
 quantity_edit . placeholder_text = "解锁格数"
 quantity_edit . add_theme_font_override ( "font" , load ( LegacyLibrary . ROOT + "font.ttf" ) )
 quantity_edit . add_theme_font_size_override ( "font_size" , 25 )
 var field = StyleBoxFlat . new ( )
 field . bg_color = Color ( "081326" )
 field . border_color = Color ( "b68c53" )
 field . set_border_width_all ( 2 )
 field . set_corner_radius_all ( 5 )
 quantity_edit . add_theme_stylebox_override ( "normal" , field )
 panel . add_child ( quantity_edit )
 ProfilePageSkin . label ( panel , "解锁格数" , Rect2 ( 55 , 78 , 120 , 46 ) , 22 )
 var total = ProfilePageSkin . label ( panel , "" , Rect2 ( 20 , 139 , 460 , 37 ) , 23 , ProfilePageSkin . GOLD )
 total . name = "UnlockTotal"
 total . horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
 var note = ProfilePageSkin . label ( panel , "" , Rect2 ( 20 , 184 , 460 , 50 ) , 18 , ProfilePageSkin . MUTED )
 note . horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
 note . autowrap_mode = TextServer . AUTOWRAP_WORD_SMART
 var update = func ( value : String ) :
  var requested = value . to_int ( ) if value . is_valid_int ( ) else 0
  unlock_plan = inventory . unlock_preview ( category , requested )
  var count = int ( unlock_plan . get ( "count" , 0 ) )
  if requested > count and count > 0 :
   quantity_edit . text = str ( count )
   quantity_edit . caret_column = quantity_edit . text . length ( )
  total . text = "解锁 %d 格 · 消耗 %d 元宝" % [ count , int ( unlock_plan . get ( "cost" , 0 ) ) ]
  note . text = "剩余 %d 格可解锁 · 持有 %d 元宝" % [ int ( unlock_plan . get ( "remaining" , 0 ) ) , int ( inventory . saves . state . ingots ) ]
  if not unlock_plan . ok : note . text += "\n" + str ( unlock_plan . message )
  accept_button . disabled = not unlock_plan . ok
  _accept_caption . modulate = Color . WHITE if unlock_plan . ok else Color ( 0.6 , 0.6 , 0.6 )
 quantity_edit . text_changed . connect ( update )
 quantity_edit . text_submitted . connect ( func ( _text ) :
  quantity_edit . release_focus ( )
  DisplayServer . virtual_keyboard_hide ( )
  if is_instance_valid ( accept_button ) and not accept_button . disabled : accept_button . emit_signal ( "pressed" ) )
 quantity_edit . focus_entered . connect ( func ( ) : set_process ( true ) )
 quantity_edit . focus_exited . connect ( func ( ) :
  panel . position . y = ( size . y - panel . size . y ) * 0.5
  set_process ( false ) )
 update . call ( quantity_edit . text )
func open_settlement_cost ( content : LegacyLibrary , prompt : String , price : int ) -> void :
 _build ( content , Vector2 ( 400 , 200 ) )
 body . text = "[center]" + prompt + "[/center]"
 equipment_preview = Node2D . new ( )
 panel . add_child ( equipment_preview )
 var currency = LegacyActor . new ( )
 var reference : Array = library . row ( 0 , 0 ) . values [ 10 ]
 currency . configure ( library , int ( reference [ 0 ] ) , true )
 currency . show_sequence ( int ( reference [ 1 ] ) , 0 )
 currency . position . x = -18
 equipment_preview . add_child ( currency )
 var amount = label ( 8 , str ( price ) , 25 )
 amount . position = Vector2 ( 3 , -22 )
 amount . reparent ( equipment_preview , false )
 preview_height = 28
func open_soul_unlock ( content : LegacyLibrary , price : int ) -> void :
 _build ( content , Vector2 ( 400 , 200 ) )
 _center_prompt = true
 body . text = "[center]" + str ( library . read_json ( "ui/strings.json" ) . GT_UNLOCK_SOUL ) + "[/center]"
 accept_button . position . x = panel . size . x * 0.25 - accept_button . size . x * 0.5
 cancel_button . position . x = panel . size . x * 0.75 - cancel_button . size . x * 0.5
 _accept_caption . text = str ( price )
 _accept_caption . position . x = accept_button . size . x * 0.5
 _accept_caption . size . x = accept_button . size . x * 0.5
 var reference : Array = library . row ( 0 , 0 ) . values [ 10 ]
 var currency = LegacyActor . new ( )
 currency . name = "UnlockCurrency"
 currency . configure ( library , int ( reference [ 0 ] ) , true , -1 )
 currency . show_sequence ( int ( reference [ 1 ] ) , 0 )
 currency . position = accept_button . size * Vector2 ( 0.25 , 0.5 )
 currency . scale = Vector2 . ONE * 0.8
 accept_button . add_child ( currency )
func open_sale ( content : LegacyLibrary , entry : Dictionary ) -> void :
 _build ( content , Vector2 ( 400 , 300 ) )
 body . text = "[center]" + str ( library . read_json ( "ui/strings.json" ) . GT_IS_SOLD ) + "[/center]"
 equipment_preview = Node2D . new ( )
 panel . add_child ( equipment_preview )
 var icon = item_icon ( int ( entry . table ) , int ( entry . item ) , Vector2 . ZERO , equipment_preview )
 if icon != null : icon . z_index = 1
 var frame = LegacyActor . new ( )
 frame . configure ( library , 10 , true )
 frame . show_sequence ( 19 , item_quality ( int ( entry . table ) , int ( entry . item ) ) )
 frame . z_index = 0
 equipment_preview . add_child ( frame )
 preview_height = 85
func _build ( content : LegacyLibrary , dimensions : Vector2 , button_count : int = 2 , bottom_margin : float = 20 , captions : Array [ String ] = [ ] ) -> void :
 configure ( content , 61 )
 mouse_filter = Control . MOUSE_FILTER_STOP
 z_index = 500
 panel . position = ( size - dimensions ) * 0.5
 panel . size = dimensions
 panel . pivot_offset = panel . size * 0.5
 panel . mouse_filter = Control . MOUSE_FILTER_IGNORE
 add_child ( panel )
 var background = NinePatchRect . new ( )
 background . texture = load ( LegacyLibrary . UI_ART_ROOT + "hud/k.png" )
 background . size = panel . size
 if background . texture != null :
  var margins = background . texture . get_size ( ) / 3.0
  background . patch_margin_left = int ( margins . x )
  background . patch_margin_right = int ( margins . x )
  background . patch_margin_top = int ( margins . y )
  background . patch_margin_bottom = int ( margins . y )
 background . mouse_filter = Control . MOUSE_FILTER_IGNORE
 panel . add_child ( background )
 body . position . x = 10
 body . size . x = 380
 body . fit_content = true
 body . scroll_active = false
 body . bbcode_enabled = true
 body . add_theme_font_override ( "normal_font" , load ( LegacyLibrary . ROOT + "font.ttf" ) )
 body . add_theme_font_size_override ( "normal_font_size" , 25 )
 body . mouse_filter = Control . MOUSE_FILTER_IGNORE
 panel . add_child ( body )
 var strings : Dictionary = library . read_json ( "ui/strings.json" )
 for index in button_count :
  var node = button ( 8 , func ( ) :
   if index == 0 : confirmed . emit ( )
   else : cancelled . emit ( )
   queue_free ( ) )
  node . position = Vector2 ( panel . size . x / ( button_count + 1 ) * ( index + 1 ) - node . size . x * 0.5 , panel . size . y - bottom_margin - node . size . y )
  node . reparent ( panel , false )
  ProfilePageSkin . skin_button ( node , "" , index == 0 )
  var caption_text : String = strings . GT_SURE if index == 0 else strings . GT_CLOSE
  var caption_size = int ( node . size . y ) - 20
  if not captions . is_empty ( ) :
   caption_text = captions [ index ]
   caption_size = 30
  var caption = label ( 8 , caption_text , caption_size , HORIZONTAL_ALIGNMENT_CENTER )
  caption . position = Vector2 . ZERO
  caption . size = node . size
  caption . reparent ( node , false )
  ArtTypography . heading ( caption , caption_size )
  if index == 0 :
   caption . add_theme_color_override ( "font_color" , Color ( "1b160e" ) )
   caption . add_theme_color_override ( "font_shadow_color" , Color . TRANSPARENT )
   accept_button = node
   _accept_caption = caption
  else : cancel_button = node
func _ready ( ) -> void :
 set_process ( false )
 panel . scale = Vector2 . ONE * 0.01
 var tween = create_tween ( ) . set_trans ( Tween . TRANS_BACK ) . set_ease ( Tween . EASE_OUT )
 tween . tween_property ( panel , "scale" , Vector2 . ONE , 0.2 )
 await get_tree ( ) . process_frame
 if is_queued_for_deletion ( ) : return
 _layout_body ( )
func _layout_body ( ) -> void :
 if is_instance_valid ( quantity_edit ) :
  body . position . y = 22
  return
 if _center_prompt :
  body . position . y = ( panel . size . y - body . get_content_height ( ) ) * 0.5
  return
 var content_height = body . get_content_height ( ) + ( 15 + preview_height if equipment_preview != null else 0 )
 body . position . y = ( panel . size . y - 20 - 41 - content_height ) * 0.5
 if equipment_preview != null :
  equipment_preview . position = Vector2 ( panel . size . x * 0.5 , body . position . y + body . get_content_height ( ) + 15 + preview_height * 0.5 )
func _process ( _delta : float ) -> void :
 var height = DisplayServer . virtual_keyboard_get_height ( )
 var base_y = ( size . y - panel . size . y ) * 0.5
 var scale_y = maxf ( 0.01 , get_screen_transform ( ) . y . length ( ) )
 var bottom = ( get_screen_transform ( ) * Vector2 ( 0 , base_y + quantity_edit . position . y + quantity_edit . size . y ) ) . y
 var keyboard_top = float ( get_viewport ( ) . get_window ( ) . size . y - height )
 panel . position . y = base_y - clampf ( ( bottom - keyboard_top + 12 ) / scale_y , 0 , base_y - 12 ) if height > 0 else base_y
