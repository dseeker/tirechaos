class_name DolomiteSurveyArt
extends RefCounted
## Registered ground material and habitat atlas from actual official RGB/CIR,
## geology and potential forest polygons. No surveyed elevation edits.
const PATH:="res://assets/elevation/dolomite_survey_art/"
const ORIGIN:=Vector2(-4213.25,-4201.25)
const WIDTH:=8402.5
static var atlas:Image
static func allowed()->bool:
	return "--dolomite-survey-art" in OS.get_cmdline_user_args() and ResourceLoader.exists(PATH+"schlern_macro.jpg") and ResourceLoader.exists(PATH+"schlern_habitat.png")
static func initialize()->bool:
	if not allowed():return false
	if atlas!=null:return not atlas.is_empty()
	var tex:=load(PATH+"schlern_habitat.png") as Texture2D
	if tex==null:return false
	atlas=tex.get_image()
	if atlas.is_compressed():atlas.decompress()
	return not atlas.is_empty()
static func sample(p:Vector2)->Color:
	if not initialize():return Color(0,0,.25,0)
	var uv:=(p-ORIGIN)/WIDTH
	var ix:=clampi(floori(uv.x*atlas.get_width()),0,atlas.get_width()-1)
	var iy:=clampi(floori(uv.y*atlas.get_height()),0,atlas.get_height()-1)
	return atlas.get_pixel(ix,iy)
static func lithology(c:Color)->int:return roundi(c.b*4.0)
static func forest_group(c:Color)->int:return roundi(c.a*8.0)
