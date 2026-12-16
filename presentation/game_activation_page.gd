class_name GameActivationPage
extends Control
signal dismissed
signal cancelled
signal validated
const UPGRADE_TEXT = "您的密钥权益不足，请联系作者升级密钥！"
var device_label : LineEdit
var key_input : LineEdit
var submit_button : Button
var cancel_button : Button
var upgrading : bool
var _entitlement_upgrade : bool
var _status : Label
var _license : GameLicense
var _form : Control
var _frame_top : float
func _ready ( ) -> void :
 set_process ( OS . has_feature ( "android" ) )
func open ( license : GameLicense , guidance : String ) -> void :
 _cover ( license , Rect2 ( 248 , 125 , 784 , 470 ) )
 ProfilePageSkin . heading ( _form , "密钥校验" , Rect2 ( 363 , 145 , 554 , 53 ) , 29 )
 var prompt = ProfilePageSkin . label ( _form , guidance , Rect2 ( 293 , 208 , 694 , 38 ) , 21 , ProfilePageSkin . GOLD )
 prompt . name = "LicenseGatePrompt"
 _add_device_fields ( )
 ProfilePageSkin . label ( _form , "游戏卡密" , Rect2 ( 293 , 353 , 200 , 33 ) , 19 )
 _add_key_field ( Rect2 ( 293 , 394 , 528 , 49 ) , "输入新卡密；已激活可留空联网复核" )
 ProfilePageSkin . button ( _form , "粘贴密钥" , Rect2 ( 835 , 394 , 152 , 49 ) , _paste_key )
 _status = ProfilePageSkin . label ( _form , license . status_text ( ) , Rect2 ( 293 , 451 , 695 , 50 ) , 19 , ProfilePageSkin . MUTED )
 _status . autowrap_mode = TextServer . AUTOWRAP_WORD_SMART
 submit_button = ProfilePageSkin . button ( _form , "确定" , Rect2 ( 653 , 514 , 334 , 52 ) , _submit )
 submit_button . name = "GameLicenseSubmit"
 ProfilePageSkin . skin_button ( submit_button , "确定" , true )
 submit_button . disabled = license . device_number . is_empty ( )
 cancel_button = ProfilePageSkin . button ( _form , "取消" , Rect2 ( 293 , 514 , 334 , 52 ) , func ( ) : dismissed . emit ( ) )
func open_upgrade ( license : GameLicense ) -> void :
 upgrading = true
 _cover ( license , Rect2 ( 289 , 208 , 702 , 302 ) )
 var message = ProfilePageSkin . label ( _form , UPGRADE_TEXT , Rect2 ( 327 , 233 , 626 , 48 ) , 24 , ProfilePageSkin . GOLD )
 message . name = "LicenseUpgradePrompt"
 message . horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
 _add_key_field ( Rect2 ( 327 , 296 , 626 , 51 ) , "请输入或粘贴完整密钥" )
 _status = ProfilePageSkin . label ( _form , "" , Rect2 ( 327 , 354 , 626 , 49 ) , 18 , ProfilePageSkin . MUTED )
 cancel_button = ProfilePageSkin . button ( _form , "取消" , Rect2 ( 327 , 425 , 302 , 54 ) , func ( ) : cancelled . emit ( ) )
 submit_button = ProfilePageSkin . button ( _form , "确定" , Rect2 ( 649 , 425 , 304 , 54 ) , _submit )
 submit_button . name = "GameLicenseSubmit"
 ProfilePageSkin . skin_button ( submit_button , "确定" , true )
 PresentationTiming . observe ( self , "GameLicenseUpgrade" , Time . get_ticks_usec ( ) )
func open_entitlements ( license : GameLicense ) -> void :
 var highest = license . is_active ( ) and license . scope == GameLicense . ALL_VERSIONS and license . expires_at == 0
 _cover ( license , Rect2 ( 248 , 125 , 784 , 470 ) )
 ProfilePageSkin . heading ( _form , "当前卡密权益" , Rect2 ( 363 , 145 , 554 , 53 ) , 29 )
 var current = ProfilePageSkin . label ( _form , license . entitlement_text ( ) , Rect2 ( 293 , 195 , 694 , 50 ) , 19 , ProfilePageSkin . GOLD )
 current . name = "CurrentLicenseEntitlement"
 current . horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
 _add_device_fields ( )
 _status = ProfilePageSkin . label ( _form , license . status_text ( ) if license . is_active ( ) else "" , Rect2 ( 293 , 453 , 694 , 42 ) , 18 , ProfilePageSkin . MUTED )
 if highest :
  var message = ProfilePageSkin . label ( _form , "当前已经是最高权益" , Rect2 ( 293 , 372 , 694 , 54 ) , 23 )
  message . name = "HighestLicenseEntitlement"
  message . horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
  cancel_button = ProfilePageSkin . button ( _form , "关闭" , Rect2 ( 492 , 514 , 296 , 52 ) , func ( ) : dismissed . emit ( ) )
  return
 _entitlement_upgrade = license . is_active ( ) and license . scope != GameLicense . ALL_VERSIONS and license . expires_at == 0
 ProfilePageSkin . label ( _form , "卡密权益升级" if _entitlement_upgrade else "卡密激活与升级" , Rect2 ( 293 , 353 , 694 , 33 ) , 20 )
 _add_key_field ( Rect2 ( 293 , 394 , 528 , 49 ) , "粘贴全版本通用卡密" if _entitlement_upgrade else "输入新卡密；已激活可留空联网复核" )
 ProfilePageSkin . button ( _form , "粘贴卡密" , Rect2 ( 835 , 394 , 152 , 49 ) , _paste_key )
 cancel_button = ProfilePageSkin . button ( _form , "关闭" , Rect2 ( 293 , 514 , 334 , 52 ) , func ( ) : dismissed . emit ( ) )
 var action = "升级权益" if _entitlement_upgrade else "校验卡密"
 submit_button = ProfilePageSkin . button ( _form , action , Rect2 ( 653 , 514 , 334 , 52 ) , _submit )
 submit_button . name = "GameLicenseSubmit"
 submit_button . disabled = license . device_number . is_empty ( )
 ProfilePageSkin . skin_button ( submit_button , action , true )
func _add_device_fields ( ) -> void :
 ProfilePageSkin . label ( _form , "当前设备号" , Rect2 ( 293 , 251 , 165 , 32 ) , 19 )
 var version = ProfilePageSkin . label ( _form , "游戏版本  " + _license . version , Rect2 ( 732 , 251 , 255 , 32 ) , 19 , ProfilePageSkin . GOLD )
 version . horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
 device_label = _field ( Rect2 ( 293 , 290 , 528 , 48 ) )
 device_label . name = "GameDeviceNumber"
 device_label . editable = false
 device_label . virtual_keyboard_enabled = false
 device_label . text = _license . device_number if not _license . device_number . is_empty ( ) else "暂时无法读取设备号"
 var copy = ProfilePageSkin . button ( _form , "复制设备号" , Rect2 ( 835 , 290 , 152 , 48 ) , _copy_device )
 copy . disabled = _license . device_number . is_empty ( )
func _cover ( license : GameLicense , frame : Rect2 ) -> void :
 _license = license
 size = GameDisplay . DESIGN_SIZE
 mouse_filter = Control . MOUSE_FILTER_STOP
 z_index = 100
 var shade = ColorRect . new ( )
 shade . color = Color ( 0.02 , 0.04 , 0.08 , 0.76 )
 add_child ( shade )
 GameDisplay . keep_covered ( shade )
 _frame_top = frame . position . y
 _form = Control . new ( )
 _form . mouse_filter = Control . MOUSE_FILTER_IGNORE
 add_child ( _form )
 ProfilePageSkin . artwork ( _form , "panel" , frame )
func _field ( area : Rect2 ) -> LineEdit :
 var field = LineEdit . new ( )
 field . theme = ProfilePageSkin . theme ( )
 field . add_theme_font_size_override ( "font_size" , 19 )
 field . virtual_keyboard_enabled = true
 field . virtual_keyboard_show_on_focus = true
 field . virtual_keyboard_type = LineEdit . KEYBOARD_TYPE_DEFAULT
 field . keep_editing_on_text_submit = false
 field . position = area . position
 field . size = area . size
 _form . add_child ( field )
 return field
func _add_key_field ( area : Rect2 , placeholder : String ) -> void :
 key_input = _field ( area )
 key_input . name = "GameLicenseInput"
 key_input . placeholder_text = placeholder
 key_input . max_length = 512
 key_input . text_submitted . connect ( func ( _text : String ) :
  key_input . release_focus ( )
  DisplayServer . virtual_keyboard_hide ( )
  _submit ( ) )
func _process ( _delta : float ) -> void :
 if key_input == null : return
 var height = DisplayServer . virtual_keyboard_get_height ( )
 if height <= 0 or not key_input . has_focus ( ) :
  _form . position . y = 0.0
  return
 var transform = get_screen_transform ( )
 var bottom = ( transform * Vector2 ( 0 , submit_button . position . y + submit_button . size . y ) ) . y
 var keyboard_top = float ( get_viewport ( ) . get_window ( ) . size . y - height )
 _form . position . y = - clampf ( ( bottom - keyboard_top + 12.0 ) / maxf ( 0.01 , transform . y . length ( ) ) , 0.0 , _frame_top - 12.0 )
func _copy_device ( ) -> void :
 if _license . device_number . is_empty ( ) : return
 DisplayServer . clipboard_set ( _license . device_number )
 _status . text = "设备号已复制。"
func _paste_key ( ) -> void :
 var pasted = DisplayServer . clipboard_get ( ) . strip_edges ( )
 if pasted . is_empty ( ) :
  _status . text = "剪贴板没有密钥。"
 else : key_input . text = pasted
func _submit ( ) -> void :
 if submit_button . disabled : return
 submit_button . disabled = true
 _status . text = "正在联网校验，请稍候…"
 var result = await _license . activate ( key_input . text , _entitlement_upgrade )
 if is_queued_for_deletion ( ) : return
 submit_button . disabled = false
 match result :
  GameLicense . Result . OK :
   key_input . clear ( )
   key_input . release_focus ( )
   DisplayServer . virtual_keyboard_hide ( )
   if upgrading : dismissed . emit ( )
   else : validated . emit ( )
  _ : _status . text = _license . status_text ( )
