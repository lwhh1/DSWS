class_name EquipmentIconStyle
extends RefCounted

const TINT_SHADER = preload ( "res://presentation/equipment_icon_tint.gdshader" )

static var _materials: Dictionary = { }

static func material ( style : Dictionary ) -> ShaderMaterial :
	var key := "%.4f:%.2f:%.2f" % [ float ( style . hue_shift ) , float ( style . saturation ) , float ( style . brightness ) ]
	if not _materials . has ( key ) :
		var mat := ShaderMaterial . new ( )
		mat . shader = TINT_SHADER
		mat . set_shader_parameter ( "hue_shift" , float ( style . hue_shift ) )
		mat . set_shader_parameter ( "saturation_mul" , float ( style . saturation ) )
		mat . set_shader_parameter ( "brightness_mul" , float ( style . brightness ) )
		_materials [ key ] = mat
	return _materials [ key ]

## 给装备图标套用套装配色（仅 table 2 套装件；非套装保持原贴图）。
static func apply ( actor : LegacyActor , library : LegacyLibrary , table : int , item_id : int ) -> void :
	if actor == null or table != 2 :
		return
	var row : Dictionary = library . row ( 2 , item_id )
	if row . is_empty ( ) :
		return
	var style : Dictionary = EquipmentIconStyleRules . style_for_row ( library , row )
	if not bool ( style . get ( "enabled" , false ) ) :
		return
	actor . material = material ( style )
