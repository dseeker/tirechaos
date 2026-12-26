extends Node
## Ship a small OFL symbol fallback so the same visible lock, star, play,
## menu and navigation icons work in desktop and the exported Web build.
## No system font, network access, font replacement, or per-frame shaping.
var arrows:Font
var symbols:Font
var display:Font
const ICONS:Array[String]=["←","↑","→","↓","▦","▶","★","☆","☰","✓","🔒"]
var _coverage:Dictionary={}
func _enter_tree()->void:
	# First editor import has not created the font resources yet. Runtime
	# loads the imported local resources after Godot completes scanning.
	arrows=load("res://assets/fonts/UI-Arrows.ttf") as Font
	symbols=load("res://assets/fonts/UI-Symbols.ttf") as Font
	display=load("res://assets/fonts/BebasNeue-Regular.ttf") as Font
	if arrows==null or symbols==null or display==null:
		push_error("Bundled UI symbol fonts missing")
		return
	var fallback:Font=ThemeDB.fallback_font
	var default_theme:Theme=ThemeDB.get_default_theme()
	var extras:Array[Font]=[arrows,symbols]
	_add(fallback,extras)
	if default_theme!=null:_add(default_theme.default_font,extras)
	var project_theme:Theme=ThemeDB.get_project_theme()
	if project_theme!=null:_add(project_theme.default_font,extras)
	# Keep Bébas for heading letters. The base UI text face is last fallback.
	var display_extras:Array[Font]=[arrows,symbols]
	if fallback!=null and fallback!=display:display_extras.append(fallback)
	_add(display,display_extras)
func _add(font:Font,extras:Array[Font])->void:
	if font==null:return
	var fallbacks:Array[Font]=font.fallbacks
	for extra in extras:
		if extra!=font and not fallbacks.has(extra):fallbacks.append(extra)
	font.fallbacks=fallbacks
func _shape(font:Font,icon:String)->bool:
	if font==null:return false
	var line:=TextLine.new()
	if not line.add_string(icon,font,24):return false
	var glyphs:Array[Dictionary]=TextServerManager.get_primary_interface().shaped_text_get_glyphs(line.get_rid())
	for glyph in glyphs:
		var rid:RID=glyph.get("font_rid",RID())
		if rid.is_valid() and int(glyph.get("index",0))>0 and float(glyph.get("advance",0.0))>0.0:return true
	return false
func coverage()->Dictionary:
	# Called by QA only, never on a normal frame. Cache actual shaped glyphs.
	if not _coverage.is_empty():return _coverage
	var label:=Label.new()
	add_child(label)
	var normals:Font=label.get_theme_font("font")
	var faces:Dictionary={"control":normals,"fallback":ThemeDB.fallback_font,"display":display}
	var missing:Array[String]=[]
	var shaped:=0
	for key in faces:
		for icon in ICONS:
			if _shape(faces[key],icon):shaped+=1
			else:missing.append(str(key)+":"+icon)
	var bundled:=0
	for i in ICONS.size():
		if _shape(arrows if i<4 else symbols,ICONS[i]):bundled+=1
		else:missing.append("bundled:"+ICONS[i])
	label.queue_free()
	_coverage={"complete":missing.is_empty(),"shaped":shaped,"expected":faces.size()*ICONS.size(),"bundled":bundled,"missing":missing}
	return _coverage
