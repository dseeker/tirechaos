class_name CareerNavigationClarity
extends RefCounted
## Optional presentation/navigation consistency for ordinary native next-gen
## Descent and Free Exploration. Never writes physics, score, camera, career
## selection, or progress. Existing controls and global modal authority stay.
const FLAG:=&"career_desktop_navigation_clarity_review"
static func enabled()->bool:
	return ExperimentalFeatures.runtime_requested(FLAG) and ExperimentalFeatures.unavailable_reason(FLAG).is_empty() and not OS.has_feature("web") and not OS.has_feature("mobile")
static func enabled_for(game:Node)->bool:
	return enabled() and is_instance_valid(game) and "next_gen_career" in game and bool(game.get("next_gen_career"))
static func short_help(exploring:bool,interactive:bool=false)->String:
	if exploring:return "SPACE Launch  ·  G Map  ·  F8 Menu  ·  C Camera  ·  F7 Capture  ·  NO CAREER RECORDS"
	return ("Set aim & power  ·  SPACE Launch  ·  G Garage  ·  F8 Menu  ·  C Camera" if interactive else "SPACE Launch  ·  G Garage  ·  F8 Menu  ·  C Camera  ·  Esc Pause")
static func compact_help(exploring:bool)->String:
	return "SPACE Launch · G Map · F8 Menu · C Cam · NO CAREER RECORDS" if exploring else "SPACE Launch · G Garage · F8 Menu · C Cam · Esc Pause"
static func full_help(exploring:bool)->String:
	if exploring:return "Drag the landscape to aim/power and release; Space: Launch / Continue; G: Explore Map; F8: Main Menu; C: Camera; P or Esc: Pause; R: Reload region when READY; V: Replay; F7: Save local GPU capture; F12: Settings. No career records."
	return "Drag the landscape to aim/power and release; Space: Launch / Continue; T: Timing; C: Camera; P: Pause / Hold Result; Esc: Pause Menu; R: Reset Stage/Score; G: Garage; F8: Main Menu / Modes; V: Replay; M: Audio; L: Lens; F7: Save local GPU capture; F12: Settings."
