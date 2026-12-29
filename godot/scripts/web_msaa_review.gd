extends RefCounted
## High Web only, independent of resolution scale or shadow geometry.
## The configured MSAA request may fall back on unsupported hardware.
const FEATURE:=&"web_msaa_review"
static func choice(tier:int,web:bool,active:bool,desktop_mode:Viewport.MSAA)->Viewport.MSAA:
	if not web:return desktop_mode
	return Viewport.MSAA_2X if active and tier==2 else Viewport.MSAA_DISABLED
