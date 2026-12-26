extends RefCounted
## Native opt-in art experiment. The canonical physical road layout, DTM,
## physical targets and colliders never read this visual cover role source.
const ROAD=preload("res://scripts/swiss/swiss_last_light_road_layout.gd")
const FLAG:="--swiss-last-light-measured-cover"
const FILE:="res://tools/source_data/swiss_cover_r4/experimental_measured_cover_role_10cm.png"
const PNG_SHA:="d84d977eeee4424995e1787633917190a877524404b2c45508270f61565f1f77"
const RAW_SHA:="595da1b77ade5f095cc10bf0bfcc78f234918adf1441355adbf8ca7fde8db5ec"
static func enabled()->bool:
	return ROAD.art() and FLAG in OS.get_cmdline_user_args() and "--swiss-last-light-ground-cover" in OS.get_cmdline_user_args() and "--swiss-last-light-live-blades" in OS.get_cmdline_user_args()
static func verified_image()->Image:
	if not enabled() or not FileAccess.file_exists(FILE) or FileAccess.get_sha256(FILE)!=PNG_SHA:return null
	var image:=Image.new()
	if image.load(ProjectSettings.globalize_path(FILE))!=OK or image.get_size()!=Vector2i(1600,1600):return null
	image.convert(Image.FORMAT_RGB8)
	var ctx:=HashingContext.new();ctx.start(HashingContext.HASH_SHA256);ctx.update(image.get_data())
	if ctx.finish().hex_encode()!=RAW_SHA:return null
	return image
static func verified_texture()->ImageTexture:
	var image:=verified_image()
	if image==null or image.generate_mipmaps()!=OK:return null
	return ImageTexture.create_from_image(image)
