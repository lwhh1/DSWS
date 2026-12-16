class_name LegacyTitle
extends LegacyForm
signal start_requested
signal options_requested
signal about_requested
signal entitlements_requested
func open ( content : LegacyLibrary , show_license_controls : bool = false ) -> void :
 configure ( content , 6 )
 widgets = widgets . duplicate ( true )
 mouse_filter = Control . MOUSE_FILTER_STOP
 var background = ProfilePageSkin . artwork ( self , "title-background" , Rect2 ( Vector2 . ZERO , size ) , true )
 background . z_index = int ( widgets [ 1 ] . layer )
 GameDisplay . keep_covered ( background )
 var halo = image ( 2 )
 halo . position = Vector2 ( 462 , 88 )
 halo . scale = Vector2 . ONE * 0.57
 halo . modulate = Color ( 0.37 , 0.58 , 0.81 , 1.0 )
 var logo = ProfilePageSkin . artwork ( self , "title-logo" , Rect2 ( 442 , 204 , 396 , 214 ) )
 logo . name = "GameTitleArtwork"
 logo . stretch_mode = TextureRect . STRETCH_KEEP_ASPECT_CENTERED
 logo . z_index = int ( widgets [ 5 ] . layer )
 widgets [ 6 ] . merge ( { "x" : 475 , "y" : 536 , "width" : 330 , "height" : 79 } , true )
 var start = button ( 6 , func ( ) : start_requested . emit ( ) , true )
 start . art . hide ( )
 var plate = ProfilePageSkin . artwork ( start , "title_button_normal" , Rect2 ( Vector2 . ZERO , start . size ) )
 var released = plate . texture
 var pressed : Texture2D = load ( ProfilePageSkin . ART + "title_button_pressed.png" )
 start . button_down . connect ( func ( ) : plate . texture = pressed )
 start . button_up . connect ( func ( ) : plate . texture = released )
 var caption = ProfilePageSkin . label ( start , "开始游戏" , Rect2 ( 15 , 12 , 300 , 59 ) , 32 , Color ( "ffe9bd" ) )
 caption . horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
 ArtTypography . heading ( caption , 36 )
 var settings = ProfilePageSkin . button ( self , "设置" , Rect2 ( 478 , 637 , 150 , 44 ) , func ( ) : options_requested . emit ( ) )
 var about = ProfilePageSkin . button ( self , "关于" , Rect2 ( 652 , 637 , 150 , 44 ) , func ( ) : about_requested . emit ( ) )
 settings . name = "TitleSettings"
 about . name = "TitleAbout"
 for entry in [ [ settings , "title-settings" ] , [ about , "title-about" ] ] :
  var shortcut : Button = entry [ 0 ]
  shortcut . add_theme_font_size_override ( "font_size" , 21 )
  shortcut . add_theme_color_override ( "font_color" , ProfilePageSkin . GOLD )
  ProfilePageSkin . artwork ( shortcut , entry [ 1 ] , Rect2 ( 16 , 9 , 26 , 26 ) ) . stretch_mode = TextureRect . STRETCH_KEEP_ASPECT_CENTERED
 settings . z_index = 7
 about . z_index = 8
 if show_license_controls :
  var entitlements = ProfilePageSkin . button ( self , "查看权益" , Rect2 ( 532 , 467 , 216 , 46 ) , func ( ) : entitlements_requested . emit ( ) )
  entitlements . name = "TitleLicenseEntitlements"
  entitlements . add_theme_font_size_override ( "font_size" , 22 )
  entitlements . add_theme_color_override ( "font_color" , ProfilePageSkin . GOLD )
  entitlements . z_index = 8
 var tween = visual_tween_loop ( 2.0 )
 tween . tween_property ( halo , "modulate:a" , 0.0 , 1.0 )
 tween . tween_property ( halo , "modulate:a" , 1.0 , 1.0 )
 var sparks = LegacyTitleParticles . new ( )
 sparks . configure ( content )
 sparks . position = Vector2 ( 640 , 864 )
 sparks . modulate = Color ( 0.43 , 0.74 , 1.0 , 0.3 )
 sparks . z_index = 5
 add_child ( sparks )
 print ( "DSXY_TITLE_ACTIONS " + JSON . stringify ( { "start" : geometry ( 6 ) ,
  "settings" : [ settings . position . x , settings . position . y , settings . size . x , settings . size . y ] ,
  "about" : [ about . position . x , about . position . y , about . size . x , about . size . y ] } ) )
